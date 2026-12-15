/// 交换（Exchange）与可靠传输 MRP（Matter Core Specification §4.10、§4.12）。
///
/// [MatterExchangeManager] 绑定在一个 [DatagramChannel] 上：把收到的报文按会话解开、
/// 去重、确认，再交给对应的 [Exchange]；发出的报文在没有收到确认时按 MRP 的节奏重传。
/// 通道可以更换（[MatterExchangeManager.rebind]）——经网关远程控制时，隧道会话重建后
/// 网关那边的套接字换了，Matter 的安全会话是端到端的，照样可以继续用。
library;

import 'dart:async';
import 'dart:collection';
import 'dart:math';
import 'dart:typed_data';

import 'transport/datagram.dart';
import 'crypto.dart';
import 'message.dart';
import 'session.dart';

/// 日志回调。
typedef MatterLogger = void Function(String message);

void _noLog(String _) {}

/// 对端在 MRP 允许的重传次数内没有确认 / 没有在时限内应答。
class MatterTimeoutException implements Exception {
  const MatterTimeoutException(this.message, {this.delivered = true});

  final String message;

  /// 对端是否确认收到了我们的请求。false 表示请求多半根本没有送到（重发它是安全的）；
  /// true 表示请求送到了、只是应答没有回来（不能盲目重发有副作用的命令）。
  final bool delivered;

  @override
  String toString() => 'MatterTimeoutException: $message';
}

/// 对端用 StatusReport 报告了错误（会话建立被拒绝等）。
class MatterStatusException implements Exception {
  const MatterStatusException(this.status);

  final StatusReport status;

  @override
  String toString() => 'MatterStatusException: ${status.description}';
}

/// 传输路径的时间特性：经网关中转时每个方向都多出一段隧道延迟。
class MatterTransportProfile {
  const MatterTransportProfile({
    this.extraLatency = Duration.zero,
    this.responseTimeout = const Duration(seconds: 30),
  });

  /// 设备和我们在同一个局域网。
  static const MatterTransportProfile direct = MatterTransportProfile();

  /// 经网关远程访问：重传间隔与等待应答的时限都放宽。
  static const MatterTransportProfile tunneled = MatterTransportProfile(
    extraLatency: Duration(milliseconds: 600),
    responseTimeout: Duration(seconds: 45),
  );

  /// 加在每个 MRP 重传间隔上的余量，也加进我们告诉设备的本端轮询间隔里。
  final Duration extraLatency;

  /// 等一条应答的缺省时限。
  final Duration responseTimeout;

  /// 我们告诉设备的本端 MRP 参数：设备据此决定多久没收到确认就重传。
  SessionParameters get localParameters => SessionParameters(
    idleInterval: const Duration(milliseconds: 500) + extraLatency,
    activeInterval: const Duration(milliseconds: 300) + extraLatency,
  );
}

/// MRP 常量（§4.12.8）。
const int _mrpMaxTransmissions = 5;
const double _mrpBackoffBase = 1.6;
const double _mrpBackoffJitter = 0.25;
const double _mrpBackoffMargin = 1.1;
const int _mrpBackoffThreshold = 1;

/// 收到需要确认的报文之后，等多久没有顺路的报文就单独发确认。
const Duration _standaloneAckDelay = Duration(milliseconds: 100);

class _ExchangeKey {
  const _ExchangeKey(this.session, this.exchangeId, this.weInitiated);

  final MatterSession session;
  final int exchangeId;
  final bool weInitiated;

  @override
  bool operator ==(Object other) =>
      other is _ExchangeKey &&
      identical(other.session, session) &&
      other.exchangeId == exchangeId &&
      other.weInitiated == weInitiated;

  @override
  int get hashCode =>
      Object.hash(identityHashCode(session), exchangeId, weInitiated);
}

/// 设备主动发起的交换（订阅上报）交给谁处理。
typedef UnsolicitedHandler =
    void Function(Exchange exchange, ProtocolMessage first);

/// 报文收发、会话表与交换表。
class MatterExchangeManager {
  MatterExchangeManager(
    DatagramChannel channel, {
    this.profile = MatterTransportProfile.direct,
    MatterLogger? log,
  }) : log = log ?? _noLog {
    _bind(channel);
  }

  final MatterTransportProfile profile;
  final MatterLogger log;

  late DatagramChannel _channel;
  StreamSubscription<DatagramPacket>? _subscription;
  bool _closed = false;

  final Random _random = Random.secure();
  final Map<int, SecureSession> _secure = <int, SecureSession>{};
  final Map<int, UnsecuredSession> _unsecured = <int, UnsecuredSession>{};
  final Map<_ExchangeKey, Exchange> _exchanges = <_ExchangeKey, Exchange>{};
  final Map<MatterSession, UnsolicitedHandler> _unsolicited =
      HashMap<MatterSession, UnsolicitedHandler>.identity();

  /// 未加密报文共用的计数器。
  late int _unsecuredCounter = _random.nextInt(0x0fffffff) + 1;
  late int _nextExchangeId = _random.nextInt(0x10000);

  bool get isClosed => _closed;

  /// 当前的通道。
  DatagramChannel get channel => _channel;

  void _bind(DatagramChannel channel) {
    _channel = channel;
    _subscription = channel.incoming.listen(
      _onPacket,
      onError: (Object _) {},
    );
  }

  /// 换一个通道继续（旧通道已经断开）。安全会话保留；设备会在收到我们的下一个报文时
  /// 更新它记住的对端地址。
  Future<void> rebind(DatagramChannel channel) async {
    if (_closed) {
      await channel.close();
      return;
    }
    final old = _subscription;
    _subscription = null;
    await old?.cancel();
    _bind(channel);
  }

  /// 新建一个未加密会话，用来向 [addresses] 上的设备发起 PASE / CASE。
  UnsecuredSession newUnsecuredSession(
    List<DatagramAddress> addresses, {
    SessionParameters peerParameters = const SessionParameters(),
  }) {
    int id;
    do {
      // 临时节点 id：随机的 64 位数，避开 0
      id = (_random.nextInt(0x7fffffff) << 32) | _random.nextInt(0x100000000);
    } while (id == 0 || _unsecured.containsKey(id));
    final session = UnsecuredSession(
      addresses: addresses,
      ephemeralNodeId: id,
      counter: () {
        final value = _unsecuredCounter;
        _unsecuredCounter = (_unsecuredCounter + 1) & 0xffffffff;
        return value;
      },
      peerParameters: peerParameters,
    );
    _unsecured[id] = session;
    return session;
  }

  /// 给一个将要建立的安全会话分配本端的会话 id。
  int allocateSessionId() {
    int id;
    do {
      id = _random.nextInt(0xffff) + 1;
    } while (_secure.containsKey(id));
    return id;
  }

  /// 登记建立好的安全会话。
  void addSession(SecureSession session) {
    _secure[session.localSessionId] = session;
  }

  /// 丢弃一个会话：它上面的交换全部失败。
  void removeSession(MatterSession session, {Object? reason}) {
    session.markClosed();
    if (session is SecureSession) {
      if (identical(_secure[session.localSessionId], session)) {
        _secure.remove(session.localSessionId);
      }
    } else if (session is UnsecuredSession) {
      _unsecured.remove(session.ephemeralNodeId);
    }
    _unsolicited.remove(session);
    final error = reason ?? const MatterSessionClosedException();
    for (final exchange in _exchanges.values.toList()) {
      if (identical(exchange.session, session)) exchange._fail(error);
    }
  }

  /// 设备在 [session] 上主动发起交换时调用 [handler]（订阅上报）。
  void setUnsolicitedHandler(MatterSession session, UnsolicitedHandler? handler) {
    if (handler == null) {
      _unsolicited.remove(session);
    } else {
      _unsolicited[session] = handler;
    }
  }

  /// 在 [session] 上发起一个新的交换。
  Exchange newExchange(MatterSession session, int protocolId) {
    if (_closed) throw const MatterSessionClosedException('manager closed');
    if (session.isClosed) throw const MatterSessionClosedException();
    int id;
    do {
      id = _nextExchangeId;
      _nextExchangeId = (_nextExchangeId + 1) & 0xffff;
    } while (_exchanges.containsKey(_ExchangeKey(session, id, true)));
    final exchange = Exchange._(this, session, id, true, protocolId);
    _exchanges[_ExchangeKey(session, id, true)] = exchange;
    return exchange;
  }

  void _transmit(MatterSession session, Uint8List packet) {
    if (_closed) return;
    session.lastSent = DateTime.now();
    for (final address in session.destinations) {
      _channel.send(address, packet);
    }
  }

  void _onPacket(DatagramPacket datagram) {
    if (_closed) return;
    final packet = datagram.data;
    final MessageHeader header;
    final int headerLength;
    try {
      (header, headerLength) = MessageHeader.decode(packet);
    } on MatterMessageException {
      return;
    }
    if (header.isGroup) return;

    final MatterSession? session;
    if (header.sessionId == 0) {
      final destination = header.destinationNodeId;
      session = destination == null ? null : _unsecured[destination];
    } else {
      session = _secure[header.sessionId];
    }
    if (session == null || session.isClosed) return;

    final ProtocolMessage message;
    try {
      message = session.decode(header, packet, headerLength);
    } on MatterCryptoException {
      return;
    } on MatterMessageException {
      return;
    }
    // 通过了认证（或属于我们发起的未加密握手）：对端就在这个地址上
    session.lastReceived = DateTime.now();
    if (session.peerAddress != datagram.address) {
      session.peerAddress = datagram.address;
    }

    final key = _ExchangeKey(session, message.exchangeId, !message.isInitiator);
    final exchange = _exchanges[key];

    // 确认先处理：即使这是一个重复的报文，它带的确认也是有效的
    final acked = message.ackedMessageCounter;
    if (acked != null) exchange?._onAck(acked);

    if (!session.acceptCounter(header.messageCounter)) {
      // 重复的报文：对端没有收到我们的确认，再确认一次
      if (message.requiresAck) {
        _sendStandaloneAck(
          session,
          message.exchangeId,
          !message.isInitiator,
          header.messageCounter,
        );
      }
      return;
    }

    if (exchange != null) {
      exchange._onMessage(message, header.messageCounter);
      return;
    }
    if (message.isStandaloneAck) return;

    final handler = message.isInitiator ? _unsolicited[session] : null;
    if (handler == null) {
      // 没有人等这条消息（交换已经结束）：确认掉，免得对端一直重传
      if (message.requiresAck) {
        _sendStandaloneAck(
          session,
          message.exchangeId,
          !message.isInitiator,
          header.messageCounter,
        );
      }
      return;
    }
    final incoming = Exchange._(
      this,
      session,
      message.exchangeId,
      false,
      message.protocolId,
    );
    _exchanges[key] = incoming;
    incoming._onMessage(message, header.messageCounter, deliver: false);
    try {
      handler(incoming, message);
    } catch (e) {
      log('matter: unsolicited message handler failed: $e');
      unawaited(incoming.close());
    }
  }

  void _sendStandaloneAck(
    MatterSession session,
    int exchangeId,
    bool weInitiated,
    int ackedCounter,
  ) {
    final ack = ProtocolMessage(
      protocolId: MatterProtocol.secureChannel,
      opcode: SecureChannelOpcode.standaloneAck,
      exchangeId: exchangeId,
      isInitiator: weInitiated,
      ackedMessageCounter: ackedCounter,
      payload: Uint8List(0),
    );
    try {
      _transmit(session, session.encode(ack, session.nextCounter()));
    } catch (e) {
      log('matter: cannot send an acknowledgement: $e');
    }
  }

  /// 第 [attempt] 次重传（0 起）之前要等多久。
  Duration _retransmitDelay(MatterSession session, int attempt) {
    final parameters = session.peerParameters;
    final base = session.peerIsActive
        ? parameters.activeInterval
        : parameters.idleInterval;
    final exponent = max(0, attempt - _mrpBackoffThreshold);
    final factor =
        _mrpBackoffMargin *
        pow(_mrpBackoffBase, exponent) *
        (1 + _random.nextDouble() * _mrpBackoffJitter);
    return Duration(microseconds: (base.inMicroseconds * factor).round()) +
        profile.extraLatency;
  }

  /// 关闭：全部交换失败，通道关闭。
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    const error = MatterSessionClosedException('manager closed');
    for (final exchange in _exchanges.values.toList()) {
      exchange._fail(error);
    }
    _exchanges.clear();
    for (final session in [..._secure.values, ..._unsecured.values]) {
      session.markClosed();
    }
    _secure.clear();
    _unsecured.clear();
    _unsolicited.clear();
    await _subscription?.cancel();
    _subscription = null;
    await _channel.close();
  }
}

class _Pending {
  _Pending(this.counter, this.packet);

  final int counter;
  final Uint8List packet;
  final Completer<void> acked = Completer<void>();
  Timer? timer;
  int transmissions = 1;
}

/// 一次交换：一问一答，或者一串有来有往的消息。
class Exchange {
  Exchange._(
    this._manager,
    this.session,
    this.id,
    this.isInitiator,
    this.protocolId,
  );

  final MatterExchangeManager _manager;
  final MatterSession session;
  final int id;

  /// 这个交换是不是由本端发起的。
  final bool isInitiator;

  final int protocolId;

  final Queue<ProtocolMessage> _inbox = Queue<ProtocolMessage>();
  Completer<void>? _waiter;
  Object? _error;
  bool _closed = false;

  _Pending? _pending;
  int? _ackToSend;
  Timer? _ackTimer;

  bool get isClosed => _closed;

  void _onAck(int counter) {
    final pending = _pending;
    if (pending == null || pending.counter != counter) return;
    pending.timer?.cancel();
    _pending = null;
    if (!pending.acked.isCompleted) pending.acked.complete();
  }

  void _onMessage(ProtocolMessage message, int counter, {bool deliver = true}) {
    if (message.requiresAck) {
      // 上一个还没来得及确认的报文先单独确认掉
      _flushAck();
      _ackToSend = counter;
      _ackTimer = Timer(_standaloneAckDelay, _flushAck);
    }
    if (message.isStandaloneAck) return;
    if (deliver && !_closed) {
      _inbox.add(message);
      _wake();
    }
  }

  void _wake() {
    final waiter = _waiter;
    if (waiter != null && !waiter.isCompleted) {
      _waiter = null;
      waiter.complete();
    }
  }

  void _flushAck() {
    _ackTimer?.cancel();
    _ackTimer = null;
    final counter = _ackToSend;
    if (counter == null) return;
    _ackToSend = null;
    if (session.isClosed) return;
    _manager._sendStandaloneAck(session, id, isInitiator, counter);
  }

  void _fail(Object error) {
    if (_closed) return;
    _error ??= error;
    _closed = true;
    _ackTimer?.cancel();
    _ackTimer = null;
    _ackToSend = null;
    final pending = _pending;
    _pending = null;
    if (pending != null) {
      pending.timer?.cancel();
      if (!pending.acked.isCompleted) {
        pending.acked.completeError(error);
        // 没有人等这个确认时不让错误变成未处理的异常
        pending.acked.future.ignore();
      }
    }
    _manager._exchanges.remove(_ExchangeKey(session, id, isInitiator));
    _wake();
  }

  void _scheduleRetransmit(_Pending pending) {
    final delay = _manager._retransmitDelay(session, pending.transmissions - 1);
    pending.timer = Timer(delay, () {
      if (!identical(_pending, pending) || _closed) return;
      if (pending.transmissions >= _mrpMaxTransmissions) {
        _fail(
          MatterTimeoutException(
            'no acknowledgement after ${pending.transmissions} transmissions',
            delivered: false,
          ),
        );
        return;
      }
      pending.transmissions++;
      _manager._transmit(session, pending.packet);
      _scheduleRetransmit(pending);
    });
  }

  /// 发一条消息。[reliable] 时要求对端确认，并在没有确认时重传；
  /// 本方法在报文交给通道后就返回，不等确认。
  ///
  /// 上一条可靠消息还没有被确认时先等它（一个交换同一时刻只有一条待确认的消息）。
  Future<void> send(
    int opcode,
    Uint8List payload, {
    bool reliable = true,
    int? protocolId,
  }) async {
    while (true) {
      final error = _error;
      if (error != null) throw error;
      if (_closed) throw const MatterSessionClosedException('exchange closed');
      final previous = _pending;
      if (previous == null) break;
      await previous.acked.future;
    }
    if (session.isClosed) throw const MatterSessionClosedException();
    _ackTimer?.cancel();
    _ackTimer = null;
    final ack = _ackToSend;
    _ackToSend = null;
    final message = ProtocolMessage(
      protocolId: protocolId ?? this.protocolId,
      opcode: opcode,
      exchangeId: id,
      isInitiator: isInitiator,
      requiresAck: reliable,
      ackedMessageCounter: ack,
      payload: payload,
    );
    final counter = session.nextCounter();
    final packet = session.encode(message, counter);
    if (reliable) {
      final pending = _Pending(counter, packet);
      pending.acked.future.ignore();
      _pending = pending;
      _scheduleRetransmit(pending);
    }
    _manager._transmit(session, packet);
  }

  /// 等下一条消息。超时抛 [MatterTimeoutException]；交换失败（重传耗尽、会话关闭）
  /// 时抛对应的错误。
  Future<ProtocolMessage> receive({Duration? timeout}) async {
    final limit = timeout ?? _manager.profile.responseTimeout;
    final deadline = DateTime.now().add(limit);
    while (true) {
      if (_inbox.isNotEmpty) return _inbox.removeFirst();
      final error = _error;
      if (error != null) throw error;
      if (_closed) throw const MatterSessionClosedException('exchange closed');
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        throw MatterTimeoutException(
          'no response within ${limit.inMilliseconds} ms',
        );
      }
      final waiter = _waiter ??= Completer<void>();
      await waiter.future.timeout(remaining, onTimeout: () {});
    }
  }

  /// 等一条指定操作码的消息；收到 StatusReport 时按错误处理。
  Future<ProtocolMessage> expect(int opcode, {Duration? timeout}) async {
    final message = await receive(timeout: timeout);
    if (message.opcode == opcode && message.protocolId == protocolId) {
      return message;
    }
    if (message.protocolId == MatterProtocol.secureChannel &&
        message.opcode == SecureChannelOpcode.statusReport) {
      throw MatterStatusException(StatusReport.decode(message.payload));
    }
    throw MatterMessageException(
      'expected opcode 0x${opcode.toRadixString(16)}, got $message',
    );
  }

  /// 结束交换：把欠对端的确认发掉，并等我们最后一条可靠消息被确认（等不到也不报错）。
  Future<void> close() async {
    if (_closed) return;
    _flushAck();
    final pending = _pending;
    if (pending != null) {
      try {
        await pending.acked.future;
      } catch (_) {
        // 对端一直没有确认：交换照样结束
      }
    }
    if (_closed) return;
    _closed = true;
    _ackTimer?.cancel();
    _manager._exchanges.remove(_ExchangeKey(session, id, isInitiator));
    _wake();
  }
}
