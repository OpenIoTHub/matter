/// Matter 会话：未加密会话（只用于建立安全会话）与安全会话（PASE / CASE 之后）。
///
/// 会话负责报文计数器、重放检测与加解密（Matter Core Specification §4.5–§4.8）；
/// 报文的可靠传输与交换在 `exchange.dart`。
library;

import 'dart:typed_data';

import 'transport/datagram.dart';
import 'crypto.dart';
import 'message.dart';
import 'tlv.dart';

/// 对端的 MRP 参数（§4.12.8）：它多久查看一次网络，决定我们的重传间隔。
class SessionParameters {
  const SessionParameters({
    this.idleInterval = const Duration(milliseconds: 500),
    this.activeInterval = const Duration(milliseconds: 300),
    this.activeThreshold = const Duration(milliseconds: 4000),
  });

  /// 从会话参数结构（PBKDFParamResponse / Sigma2 里的可选字段）解析；缺的取缺省值。
  factory SessionParameters.fromTlv(
    TlvElement? struct, {
    SessionParameters fallback = const SessionParameters(),
  }) {
    if (struct == null) return fallback;
    Duration? ms(int tag) {
      final v = struct[tag]?.asIntOrNull;
      return v == null || v < 0 ? null : Duration(milliseconds: v);
    }

    return SessionParameters(
      idleInterval: ms(1) ?? fallback.idleInterval,
      activeInterval: ms(2) ?? fallback.activeInterval,
      activeThreshold: ms(3) ?? fallback.activeThreshold,
    );
  }

  /// 对端空闲时的轮询间隔（SESSION_IDLE_INTERVAL）。
  final Duration idleInterval;

  /// 对端活跃时的轮询间隔（SESSION_ACTIVE_INTERVAL）。
  final Duration activeInterval;

  /// 对端在最后一次收发之后保持活跃多久（SESSION_ACTIVE_THRESHOLD）。
  final Duration activeThreshold;

  /// 编码成会话参数结构，放进我们发出的 PBKDFParamRequest / Sigma1。
  TlvElement toTlv({int? tag}) => TlvElement.struct([
    TlvElement.uint(idleInterval.inMilliseconds, tag: 1),
    TlvElement.uint(activeInterval.inMilliseconds, tag: 2),
    TlvElement.uint(activeThreshold.inMilliseconds, tag: 3),
  ], tag: tag);
}

/// 报文计数器的接收窗口（§4.6.5）：记住见过的最大值和它之前的 32 个。
class MessageCounterWindow {
  int? _max;
  int _bitmap = 0;

  static const int _size = 32;

  /// 登记一个收到的计数器；是重复的（或太旧的）返回 false。
  bool accept(int counter) {
    final max = _max;
    if (max == null) {
      _max = counter;
      _bitmap = 0;
      return true;
    }
    // 32 位回绕下的有符号差
    final delta = (counter - max).toSigned(32);
    if (delta == 0) return false;
    if (delta > 0) {
      _bitmap = delta > _size
          ? 0
          : ((_bitmap << delta) | (1 << (delta - 1))) & 0xffffffff;
      _max = counter;
      return true;
    }
    final age = -delta;
    if (age > _size) return false;
    final bit = 1 << (age - 1);
    if (_bitmap & bit != 0) return false;
    _bitmap |= bit;
    return true;
  }
}

/// 会话已经不能用了（被对端关闭、被本端丢弃）。
class MatterSessionClosedException implements Exception {
  const MatterSessionClosedException([this.message = 'session closed']);

  final String message;

  @override
  String toString() => 'MatterSessionClosedException: $message';
}

/// 一个到设备的会话。
abstract class MatterSession {
  MatterSession({
    required List<DatagramAddress> addresses,
    this.peerParameters = const SessionParameters(),
  }) : candidateAddresses = List<DatagramAddress>.unmodifiable(addresses) {
    if (addresses.isEmpty) {
      throw ArgumentError('a session needs at least one peer address');
    }
    if (addresses.length == 1) peerAddress = addresses.first;
  }

  /// 设备可能在的地址（发现时得到的全部）。还没有收到过应答时每个都发一份，
  /// 第一个应答从哪里来，之后就只用那个地址。
  final List<DatagramAddress> candidateAddresses;

  /// 已经确认的对端地址。
  DatagramAddress? peerAddress;

  /// 对端的 MRP 参数。
  SessionParameters peerParameters;

  /// 最近一次收到对端报文的时刻（判断对端是否活跃）。
  DateTime? lastReceived;

  /// 最近一次向对端发出报文的时刻。
  DateTime? lastSent;

  bool _closed = false;

  bool get isClosed => _closed;

  /// 把会话标记为不可用。
  void markClosed() => _closed = true;

  /// 对端放在报文头里、用来找到这个会话的 id（未加密会话为 0）。
  int get localSessionId;

  bool get isSecure;

  /// 当前要发往的地址。
  List<DatagramAddress> get destinations =>
      peerAddress == null ? candidateAddresses : <DatagramAddress>[peerAddress!];

  /// 对端此刻是否处于活跃期。
  bool get peerIsActive {
    final last = lastReceived;
    if (last == null) return false;
    return DateTime.now().difference(last) < peerParameters.activeThreshold;
  }

  /// 下一个发送计数器。
  int nextCounter();

  /// 把一条协议消息封装成报文（[counter] 来自 [nextCounter]）。
  Uint8List encode(ProtocolMessage message, int counter);

  /// 解开一个收到的报文的负载（[header] 已解析，[packet] 是整个报文，
  /// [headerLength] 是报文头的长度）。认证失败抛 [MatterCryptoException]。
  ProtocolMessage decode(MessageHeader header, Uint8List packet, int headerLength);

  /// 登记收到的计数器；重复的返回 false。
  bool acceptCounter(int counter);
}

/// 未加密会话：只用来跑 PASE / CASE。本端是发起方，用一个随机的临时节点 id 标识自己。
class UnsecuredSession extends MatterSession {
  UnsecuredSession({
    required super.addresses,
    required this.ephemeralNodeId,
    required int Function() counter,
    super.peerParameters,
  }) : _counter = counter;

  /// 临时节点 id：放在我们发出的报文的源节点 id 里，设备的应答以它为目标。
  final int ephemeralNodeId;

  final int Function() _counter;
  final MessageCounterWindow _window = MessageCounterWindow();

  @override
  int get localSessionId => 0;

  @override
  bool get isSecure => false;

  @override
  int nextCounter() => _counter();

  @override
  Uint8List encode(ProtocolMessage message, int counter) {
    final header = MessageHeader(
      sessionId: 0,
      messageCounter: counter,
      sourceNodeId: ephemeralNodeId,
    ).encode();
    final body = message.encode();
    return Uint8List(header.length + body.length)
      ..setRange(0, header.length, header)
      ..setRange(header.length, header.length + body.length, body);
  }

  @override
  ProtocolMessage decode(
    MessageHeader header,
    Uint8List packet,
    int headerLength,
  ) => ProtocolMessage.decode(Uint8List.sublistView(packet, headerLength));

  @override
  bool acceptCounter(int counter) => _window.accept(counter);
}

/// 安全会话（PASE 或 CASE 建立之后）。
class SecureSession extends MatterSession {
  SecureSession({
    required super.addresses,
    required this.localSessionId,
    required this.peerSessionId,
    required Uint8List encryptKey,
    required Uint8List decryptKey,
    required this.attestationChallenge,
    this.localNodeId = 0,
    this.peerNodeId = 0,
    this.isPase = false,
    super.peerParameters,
  }) : _encryptKey = encryptKey,
       _decryptKey = decryptKey,
       _counter = (randomUint32() & 0x0fffffff) + 1;

  @override
  final int localSessionId;

  /// 设备为这个会话分配的 id：我们发出的报文头里放它。
  final int peerSessionId;

  final Uint8List _encryptKey;
  final Uint8List _decryptKey;

  /// 会话密钥派生时一并得到的 16 字节：设备证明（attestation）的签名里要用。
  final Uint8List attestationChallenge;

  /// 本端与对端的节点 id，参与 nonce（PASE 会话两者都是 0）。
  final int localNodeId;
  final int peerNodeId;

  final bool isPase;

  int _counter;
  final MessageCounterWindow _window = MessageCounterWindow();

  @override
  bool get isSecure => true;

  @override
  int nextCounter() {
    final value = _counter;
    _counter = (_counter + 1) & 0xffffffff;
    return value;
  }

  static Uint8List _nonce(int securityFlags, int counter, int nodeId) {
    final nonce = ByteData(13);
    nonce.setUint8(0, securityFlags);
    nonce.setUint32(1, counter, Endian.little);
    nonce.setUint64(5, nodeId, Endian.little);
    return nonce.buffer.asUint8List();
  }

  @override
  Uint8List encode(ProtocolMessage message, int counter) {
    final header = MessageHeader(
      sessionId: peerSessionId,
      messageCounter: counter,
    ).encode();
    final encrypted = aesCcmEncrypt(
      _encryptKey,
      _nonce(0, counter, localNodeId),
      message.encode(),
      aad: header,
    );
    return Uint8List(header.length + encrypted.length)
      ..setRange(0, header.length, header)
      ..setRange(header.length, header.length + encrypted.length, encrypted);
  }

  @override
  ProtocolMessage decode(
    MessageHeader header,
    Uint8List packet,
    int headerLength,
  ) {
    final plain = aesCcmDecrypt(
      _decryptKey,
      _nonce(header.securityFlags, header.messageCounter, peerNodeId),
      Uint8List.sublistView(packet, headerLength),
      aad: Uint8List.sublistView(packet, 0, headerLength),
    );
    return ProtocolMessage.decode(plain);
  }

  @override
  bool acceptCounter(int counter) => _window.accept(counter);
}
