/// 本机 UDP 报文通道。
///
/// Matter 协议栈只依赖 [DatagramChannel]。这个文件是直接用本机套接字的实现，
/// 不包含经网关转发的封帧。
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// 双方都必须能处理的负载上限（字节）。
const int datagramMinPayloadLimit = 1500;

/// 本实现接受的负载上限。
const int datagramMaxPayload = 0xffff - 19;

/// 报文的对端：IP 地址（4 或 16 字节）与端口。不带 IPv6 区域。
class DatagramAddress {
  DatagramAddress(Uint8List ip, this.port) : ip = Uint8List.fromList(ip) {
    if (ip.length != 4 && ip.length != 16) {
      throw ArgumentError('IP address must be 4 or 16 bytes');
    }
    if (port < 0 || port > 0xffff) throw ArgumentError('bad port $port');
  }

  /// 由文本形式的地址构造；IPv6 的区域后缀（`%en0`）被去掉。
  factory DatagramAddress.parse(String host, int port) {
    final zone = host.indexOf('%');
    final bare = zone < 0 ? host : host.substring(0, zone);
    final parsed = InternetAddress.tryParse(bare);
    if (parsed == null) throw FormatException('not an IP address: $host');
    return DatagramAddress(parsed.rawAddress, port);
  }

  /// 同上，不是合法的 IP 地址时返回 null。
  static DatagramAddress? tryParse(String host, int port) {
    try {
      return DatagramAddress.parse(host, port);
    } catch (_) {
      return null;
    }
  }

  factory DatagramAddress.fromInternetAddress(InternetAddress address, int port) =>
      DatagramAddress(address.rawAddress, port);

  final Uint8List ip;
  final int port;

  bool get isIPv6 => ip.length == 16;

  /// `fe80::/10`。
  bool get isLinkLocal => isIPv6 && ip[0] == 0xfe && (ip[1] & 0xc0) == 0x80;

  /// 文本形式的地址（不带区域）。
  String get host => InternetAddress.fromRawAddress(ip).address;

  @override
  bool operator ==(Object other) {
    if (other is! DatagramAddress || other.port != port) return false;
    if (other.ip.length != ip.length) return false;
    for (var i = 0; i < ip.length; i++) {
      if (other.ip[i] != ip[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(port, Object.hashAll(ip));

  @override
  String toString() => isIPv6 ? '[$host]:$port' : '$host:$port';
}

/// 一个报文：对端地址与内容。
class DatagramPacket {
  const DatagramPacket(this.address, this.data);

  /// 发送时是目标，收到时是来源。
  final DatagramAddress address;
  final Uint8List data;
}

/// 能和多个对端互发完整报文的通道。
abstract interface class DatagramChannel {
  /// 收到的报文。单订阅；没人听的时候报文被丢弃（UDP 的语义）。
  Stream<DatagramPacket> get incoming;

  /// 发一个报文。发不出去（没有路由、通道已关闭）时悄悄丢弃，不抛异常。
  void send(DatagramAddress to, Uint8List data);

  bool get isClosed;

  /// 通道关闭（本端关闭或下层断开）时完成。
  Future<void> get done;

  Future<void> close();
}

/// 一个地址族的 UDP 套接字，绑定通配地址和一个固定的本机端口。
///
/// `dart:io` 的 UDP 套接字在一次发送失败（目标没有路由）之后会被运行时整个关掉。
/// UDP 的语义是"发不出去就丢"，套接字本身应当继续可用，所以这里在它被关掉之后
/// **用同一个端口**重新绑定：对端的应答仍然回到原来的端口上。发送失败的目标记下来，
/// 一段时间内不再往那里发。
class _FamilySocket {
  _FamilySocket._(this._any, this._socket, this.port, this._onPacket,
      this._onLost, this._broadcast) {
    _attach(_socket!);
  }

  /// [port] 为 0 时用系统分配的端口；否则绑定这个端口，不开 `SO_REUSEADDR` /
  /// `SO_REUSEPORT`（与别的套接字共用端口时单播报文会被系统随便分给其中一个）。
  static Future<_FamilySocket> bind(
    InternetAddress any,
    void Function(InternetAddress source, int port, Uint8List data) onPacket,
    void Function() onLost, {
    bool broadcast = false,
    int port = 0,
  }) async {
    final socket = port == 0
        ? await RawDatagramSocket.bind(any, 0)
        : await RawDatagramSocket.bind(any, port,
            reuseAddress: false, reusePort: false);
    return _FamilySocket._(
        any, socket, socket.port, onPacket, onLost, broadcast);
  }

  /// IPv4 套接字允许发往广播地址（`SO_BROADCAST`）。组播发送不需要选项。
  final bool _broadcast;

  /// 一个目标发送失败之后，隔这么久才再试。
  static const Duration _unreachableFor = Duration(seconds: 30);

  final InternetAddress _any;
  final void Function(InternetAddress source, int port, Uint8List data)
      _onPacket;

  /// 套接字没了而且原来的端口绑不回来。
  final void Function() _onLost;

  /// 本机端口：整个生命期内不变。
  final int port;

  RawDatagramSocket? _socket;
  StreamSubscription<RawSocketEvent>? _events;
  bool _closed = false;

  /// 本轮事件循环里发送返回 0 的目标（要么缓冲区满，要么马上会报错）。
  final List<String> _suspects = <String>[];
  bool _suspectsScheduled = false;

  /// 目标（带区域的地址文本与端口）→ 在此之前不再发送。
  final Map<String, DateTime> _unreachable = <String, DateTime>{};

  void _attach(RawDatagramSocket socket) {
    if (_broadcast && _any.type == InternetAddressType.IPv4) {
      socket.broadcastEnabled = true;
    }
    _events = socket.listen(
      (event) {
        if (event != RawSocketEvent.read) return;
        while (true) {
          final d = socket.receive();
          if (d == null) break;
          _onPacket(d.address, d.port, d.data);
        }
      },
      onError: (Object _) {
        // 发送失败：刚才返回 0 的那些目标就是原因。运行时随后关掉套接字（onDone）
        final until = DateTime.now().add(_unreachableFor);
        if (_unreachable.length > 1024) _unreachable.clear();
        for (final target in _suspects) {
          _unreachable[target] = until;
        }
        _suspects.clear();
      },
      onDone: () {
        if (identical(_socket, socket)) {
          _socket = null;
          _events = null;
          if (!_closed) unawaited(_rebind());
        }
      },
    );
  }

  Future<void> _rebind() async {
    final RawDatagramSocket socket;
    try {
      // 不开 SO_REUSEADDR：Linux 上它会让这里绑到别人正占着的端口上
      socket = await RawDatagramSocket.bind(_any, port, reuseAddress: false);
    } on SocketException {
      // 端口被别人占了：这个通道的"应答回到同一个端口"已经保证不了
      if (!_closed) _onLost();
      return;
    }
    if (_closed) {
      socket.close();
      return;
    }
    _socket = socket;
    _attach(socket);
  }

  /// "下一个单播报文从编号为 [interfaceIndex] 的网卡发出"的套接字选项；0 表示恢复由路由决定。
  ///
  /// `dart:io` 发送 UDP 报文时不带 IPv6 的区域，链路本地目标只能靠这个选项指定网卡。
  /// 各平台的选项名与取值的字节序不同；没有对应选项的平台返回 null。
  static RawSocketOption? _outgoingInterface(int interfaceIndex) {
    final value = Uint8List(4);
    final view = ByteData.sublistView(value);
    if (Platform.isMacOS || Platform.isIOS) {
      // IPV6_BOUND_IF
      view.setUint32(0, interfaceIndex, Endian.host);
      return RawSocketOption(RawSocketOption.levelIPv6, 125, value);
    }
    if (Platform.isLinux || Platform.isAndroid) {
      // IPV6_UNICAST_IF：网络字节序
      view.setUint32(0, interfaceIndex, Endian.big);
      return RawSocketOption(RawSocketOption.levelIPv6, 76, value);
    }
    if (Platform.isWindows) {
      // IPV6_UNICAST_IF：主机字节序
      view.setUint32(0, interfaceIndex, Endian.host);
      return RawSocketOption(RawSocketOption.levelIPv6, 31, value);
    }
    return null;
  }

  /// 发一个报文；发不出去就丢。[interfaceIndex] 不为 0 时从那块网卡发出（IPv6 链路本地目标）。
  void send(InternetAddress to, int toPort, Uint8List data,
      {int interfaceIndex = 0}) {
    final socket = _socket;
    if (socket == null || _closed) return;
    final target = '${to.address} $toPort $interfaceIndex';
    final blockedUntil = _unreachable[target];
    if (blockedUntil != null) {
      if (DateTime.now().isBefore(blockedUntil)) return;
      _unreachable.remove(target);
    }
    final int sent;
    if (interfaceIndex == 0) {
      sent = socket.send(data, to, toPort);
    } else {
      final via = _outgoingInterface(interfaceIndex);
      if (via == null) return;
      try {
        socket.setRawOption(via);
      } on SocketException {
        // 这块网卡已经不在了
        _unreachable[target] = DateTime.now().add(_unreachableFor);
        return;
      }
      sent = socket.send(data, to, toPort);
      socket.setRawOption(_outgoingInterface(0)!);
    }
    if (sent == 0 && data.isNotEmpty) {
      _suspects.add(target);
      if (!_suspectsScheduled) {
        _suspectsScheduled = true;
        // 发送失败的错误在微任务里报告；过了这一轮还没报错的只是缓冲区满
        Timer.run(() {
          _suspectsScheduled = false;
          _suspects.clear();
        });
      }
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    unawaited(_events?.cancel());
    _socket?.close();
    _socket = null;
  }
}

/// 直接用本机 UDP 套接字的报文通道：每个地址族一个套接字，绑定通配地址和系统分配的端口
/// （或 [open] 指定的端口）。
///
/// IPv6 链路本地目标不带区域：收到过该地址来的报文就用那块网卡，否则在每块有链路本地地址的
/// 网卡上各发一份（PROTOCOL.md §6.4）。
class UdpDatagramChannel implements DatagramChannel {
  UdpDatagramChannel._(this._linkLocalInterfaces)
      : _interfacesReadAt = DateTime.now() {
    _controller = StreamController<DatagramPacket>(onCancel: close);
  }

  /// 打开通道。某个地址族在本机不可用时只是少一个套接字；两个都打不开时抛 [SocketException]。
  ///
  /// [broadcast] 为 true 时可以发往 IPv4 的广播地址（PROTOCOL.md §6.4 的参数 `broadcast`）。
  /// 发往 IPv4 组播地址总是可以，从系统默认的组播网卡发出。
  ///
  /// [port] 不为 0 时两个套接字都绑定这个端口（§6.4 的参数 `bind`）：IPv4 绑不上时抛
  /// [SocketException]，IPv6 绑不上只是没有 IPv6。`dart:io` 的 UDP 套接字设不了
  /// `IPV6_V6ONLY`，IPv6 套接字是否双栈取决于系统：双栈时（Linux、Android 的缺省）IPv4
  /// 已经占着这个端口，IPv6 就绑不上，所以先绑 IPv4。
  static Future<UdpDatagramChannel> open(
      {bool broadcast = true, int port = 0}) async {
    if (port < 0 || port > 0xffff) {
      throw ArgumentError.value(port, 'port', 'must be 0-65535');
    }
    final channel = UdpDatagramChannel._(await linkLocalInterfaces());
    SocketException? failure;
    try {
      channel._v4 = await _FamilySocket.bind(
          InternetAddress.anyIPv4, channel._received, channel.close,
          broadcast: broadcast, port: port);
    } on SocketException catch (e) {
      if (port != 0) {
        await channel.close();
        rethrow;
      }
      failure = e;
    }
    try {
      channel._v6 = await _FamilySocket.bind(
          InternetAddress.anyIPv6, channel._received, channel.close,
          port: port);
    } on SocketException catch (e) {
      failure ??= e;
    }
    if (channel._v4 == null && channel._v6 == null) throw failure!;
    return channel;
  }

  /// 本机有 IPv6 链路本地地址的网卡（不含回环）：网卡名 → 网卡编号。
  static Future<Map<String, int>> linkLocalInterfaces() async {
    final interfaces = <String, int>{};
    final nics = await NetworkInterface.list(
      includeLinkLocal: true,
      type: InternetAddressType.IPv6,
    );
    for (final nic in nics) {
      if (nic.addresses.any((a) => a.isLinkLocal && !a.isLoopback)) {
        interfaces[nic.name] = nic.index;
      }
    }
    return interfaces;
  }

  /// 网卡会变（Wi-Fi 重连、插拔网线）：隔这么久重新读一次。
  static const Duration _interfacesMaxAge = Duration(seconds: 30);

  _FamilySocket? _v4;
  _FamilySocket? _v6;
  Map<String, int> _linkLocalInterfaces;
  DateTime _interfacesReadAt;
  bool _readingInterfaces = false;

  /// 链路本地地址 → 上次收到它的报文时的区域（网卡名）。
  final Map<String, String> _learnedZones = <String, String>{};

  void _refreshInterfaces() {
    if (_readingInterfaces) return;
    _readingInterfaces = true;
    unawaited(() async {
      try {
        _linkLocalInterfaces = await linkLocalInterfaces();
        _interfacesReadAt = DateTime.now();
      } finally {
        _readingInterfaces = false;
      }
    }());
  }

  late final StreamController<DatagramPacket> _controller;
  final Completer<void> _done = Completer<void>();
  bool _closed = false;

  @override
  Stream<DatagramPacket> get incoming => _controller.stream;

  @override
  bool get isClosed => _closed;

  @override
  Future<void> get done => _done.future;

  /// 两个套接字的本机端口（没有该地址族时为 0）。
  int get portV4 => _v4?.port ?? 0;
  int get portV6 => _v6?.port ?? 0;

  void _received(InternetAddress source, int port, Uint8List data) {
    if (data.length > datagramMaxPayload) return;
    var raw = source.rawAddress;
    // 双栈套接字上收到的 IPv4 报文：还原成 IPv4 地址
    if (raw.length == 16 && _isV4Mapped(raw)) {
      raw = Uint8List.sublistView(raw, 12);
    }
    final address = DatagramAddress(raw, port);
    if (address.isLinkLocal) {
      final text = source.address;
      final zone = text.indexOf('%');
      if (zone > 0) {
        if (_learnedZones.length > 1024) _learnedZones.clear();
        _learnedZones[address.host] = text.substring(zone + 1);
      }
    }
    if (_controller.hasListener && !_controller.isPaused) {
      _controller.add(DatagramPacket(address, data));
    }
  }

  static bool _isV4Mapped(Uint8List raw) {
    for (var i = 0; i < 10; i++) {
      if (raw[i] != 0) return false;
    }
    return raw[10] == 0xff && raw[11] == 0xff;
  }

  @override
  void send(DatagramAddress to, Uint8List data) {
    if (_closed) return;
    final socket = to.isIPv6 ? _v6 : _v4;
    if (socket == null) return;
    if (!to.isLinkLocal) {
      socket.send(InternetAddress.fromRawAddress(to.ip), to.port, data);
      return;
    }
    if (DateTime.now().difference(_interfacesReadAt) > _interfacesMaxAge) {
      _refreshInterfaces();
    }
    final address = InternetAddress.fromRawAddress(to.ip);
    final learned = _linkLocalInterfaces[_learnedZones[to.host]];
    if (learned != null) {
      socket.send(address, to.port, data, interfaceIndex: learned);
      return;
    }
    for (final index in _linkLocalInterfaces.values) {
      socket.send(address, to.port, data, interfaceIndex: index);
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _v4?.close();
    _v6?.close();
    if (!_controller.isClosed) unawaited(_controller.close());
    if (!_done.isCompleted) _done.complete();
  }
}
