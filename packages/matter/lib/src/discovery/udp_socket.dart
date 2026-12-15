/// 可与其他进程共用端口的 UDP 套接字，供 mDNS 使用。
library;

import 'dart:async';
import 'dart:io';

class UdpSocket {
  UdpSocket._(this._socket) {
    _sub = _socket.listen(_onEvent, onError: (Object _) {}, onDone: () {
      if (_closed) return;
      _closed = true;
      final cb = onClosed;
      onClosed = null;
      cb?.call();
    });
  }

  /// 绑定本地地址；[port] 为 0 时由系统分配。端口已被别的套接字占用时失败。
  ///
  /// dart:io 缺省给 UDP 套接字打开 SO_REUSEADDR；Linux 上两个都开着它的 UDP 套接字可以
  /// 绑在同一个端口上，报文只到其中一个。这里要的是独占，所以关掉。
  static Future<UdpSocket> bind(InternetAddress address, int port) async {
    final socket =
        await RawDatagramSocket.bind(address, port, reuseAddress: false);
    return UdpSocket._(socket);
  }

  /// 绑定 [address]:[port]，允许与其他进程共用该端口（SO_REUSEADDR / SO_REUSEPORT）。
  static Future<UdpSocket> bindShared(InternetAddress address, int port) async {
    RawDatagramSocket socket;
    try {
      socket = await RawDatagramSocket.bind(address, port,
          reuseAddress: true, reusePort: true);
    } catch (_) {
      // 平台不支持 SO_REUSEPORT（如 Windows）
      socket = await RawDatagramSocket.bind(address, port, reuseAddress: true);
    }
    return UdpSocket._(socket);
  }

  /// 底层套接字（设置组播选项等）。
  RawDatagramSocket get raw => _socket;

  final RawDatagramSocket _socket;
  StreamSubscription<RawSocketEvent>? _sub;
  bool _closed = false;

  /// 收到报文时的处理函数。
  void Function(Datagram datagram)? onDatagram;

  /// 套接字不是被 [close] 关掉、而是自己关闭时调用一次。
  ///
  /// dart:io 的 UDP 套接字在一次发送出错后（目标不可达、网络切换、发送缓冲耗尽等）
  /// 会整个关闭，之后既收不到也发不出；需要长期监听的一方要靠它重新绑定。
  void Function()? onClosed;

  /// 本地地址。
  InternetAddress get address => _socket.address;

  /// 本地端口。
  int get port => _socket.port;

  /// 是否已关闭。
  bool get isClosed => _closed;

  void _onEvent(RawSocketEvent event) {
    if (event != RawSocketEvent.read) return;
    while (!_closed) {
      Datagram? dg;
      try {
        dg = _socket.receive();
      } catch (_) {
        dg = null;
      }
      if (dg == null) break;
      onDatagram?.call(dg);
    }
  }

  /// 发送一个报文；返回写出的字节数（发送缓冲满时为 0，报文被丢弃）。
  int send(List<int> data, InternetAddress address, int port) {
    if (_closed) return 0;
    try {
      return _socket.send(data, address, port);
    } catch (_) {
      return 0;
    }
  }

  /// 关闭套接字。
  void close() {
    if (_closed) return;
    _closed = true;
    onDatagram = null;
    onClosed = null;
    final sub = _sub;
    _sub = null;
    if (sub != null) unawaited(sub.cancel().catchError((Object _) {}));
    try {
      _socket.close();
    } catch (_) {}
  }
}

