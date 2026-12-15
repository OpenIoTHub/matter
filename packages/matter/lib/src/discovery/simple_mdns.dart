/// 一个最小的纯 Dart mDNS / DNS-SD 实现（RFC 6762 / 6763 的子集），
/// 同时实现本包的 [MdnsPublisher]（应答器）与 [MdnsBrowser]（浏览器）。
///
/// 用途：命令行网关（`bin/gateway.dart`）与桌面端在没有平台插件时也能
/// 通告 `_openiothub-gateway._tcp`、为 `mDNSFind` 浏览局域网。
/// App 里建议继续注入平台实现（bonsoir / multicast_dns）：移动平台对 5353 端口与
/// 组播有各自的权限要求，本实现不处理这些。
///
/// 范围：只用 IPv4 组播（224.0.0.251:5353）；应答 PTR / SRV / TXT / A 查询与
/// `_services._dns-sd._udp` 元查询；不做探测 / 冲突处理与已知应答抑制。
///
/// macOS / iOS 上，未经本机网络组播授权的进程对真实网卡 `send` 会返回 0
/// （内核 `EHOSTUNREACH`，常见于 `net.necp.restrict_multicast=1`）。发布因此改走
/// 系统 DNS-SD（见 `dnssd.dart`），由 mDNSResponder 在每块网卡上通告；浏览时除了自己发
/// 组播查询（在同样的限制下只到得了回环，所以本机两个实例互相发现），同时让系统 DNS-SD
/// 浏览一遍（见 `dnssd_browser.dart`，覆盖每块网卡的 IPv4 与 IPv6），两边的结果合并。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'dnssd_browser.dart';
import 'mdns.dart';
import 'udp_socket.dart';

typedef OihLogger = void Function(String message);

void noLog(String message) {}

/// 这个包只浏览 Matter 服务，不在局域网里发布记录。
class DnssdAdvertiser {
  Future<bool> register(MdnsRegistration registration) async => false;

  bool remove(MdnsRegistration registration) => false;

  void close() {}
}

const int _typeA = 1;
const int _typePtr = 12;
const int _typeTxt = 16;
const int _typeAaaa = 28;
const int _typeSrv = 33;
const int _typeAny = 255;
const int _classIn = 1;
const int _cacheFlush = 0x8000;

/// 共享记录（PTR）与主机相关记录（SRV / TXT / A）的 TTL，取 RFC 6762 的建议值。
const int _ttlShared = 4500;
const int _ttlHost = 120;

const String _metaQuery = '_services._dns-sd._udp';

/// 一条资源记录。
class _Record {
  _Record(this.name, this.type, this.ttl, this.rdata, {this.unique = false});

  /// 名字的各个标签（原始大小写）。
  final List<String> name;
  final int type;
  final int ttl;
  final Uint8List rdata;

  /// 是否带 cache-flush 位（该名字下唯一的记录集）。
  final bool unique;

  // 解析出的内容（按类型）
  List<String>? target; // PTR / SRV
  int port = 0; // SRV
  List<String>? text; // TXT
  InternetAddress? address; // A / AAAA
}

String _key(List<String> labels) => labels.join('.').toLowerCase();

Uint8List _encodeName(List<String> labels) {
  final out = BytesBuilder();
  for (final label in labels) {
    var bytes = utf8.encode(label);
    if (bytes.isEmpty) continue;
    if (bytes.length > 63) bytes = bytes.sublist(0, 63);
    out.addByte(bytes.length);
    out.add(bytes);
  }
  out.addByte(0);
  return out.takeBytes();
}

Uint8List _encodeTxt(List<String> txt) {
  final out = BytesBuilder();
  for (final entry in txt) {
    var bytes = utf8.encode(entry);
    if (bytes.length > 255) bytes = bytes.sublist(0, 255);
    out.addByte(bytes.length);
    out.add(bytes);
  }
  // 空 TXT 记录也必须有一个零长度的字符串
  if (out.isEmpty) out.addByte(0);
  return out.takeBytes();
}

Uint8List _encodeSrv(int port, List<String> target) {
  final out = BytesBuilder()
    ..add([0, 0, 0, 0, (port >> 8) & 0xff, port & 0xff])
    ..add(_encodeName(target));
  return out.takeBytes();
}

/// 编码一条 DNS 消息（不做名字压缩）。
Uint8List _encodeMessage({
  int id = 0,
  required bool response,
  List<(List<String>, int)> questions = const [],
  List<_Record> answers = const [],
  List<_Record> additionals = const [],
}) {
  final out = BytesBuilder();
  void u16(int v) => out.add([(v >> 8) & 0xff, v & 0xff]);
  void u32(int v) =>
      out.add([(v >> 24) & 0xff, (v >> 16) & 0xff, (v >> 8) & 0xff, v & 0xff]);
  u16(id);
  u16(response ? 0x8400 : 0); // QR + AA
  u16(questions.length);
  u16(answers.length);
  u16(0);
  u16(additionals.length);
  for (final (name, type) in questions) {
    out.add(_encodeName(name));
    u16(type);
    u16(_classIn);
  }
  for (final r in [...answers, ...additionals]) {
    out.add(_encodeName(r.name));
    u16(r.type);
    u16(_classIn | (r.unique ? _cacheFlush : 0));
    u32(r.ttl);
    u16(r.rdata.length);
    out.add(r.rdata);
  }
  return out.takeBytes();
}

/// 解码后的 DNS 消息。
class _Message {
  int id = 0;
  bool response = false;
  final List<(List<String>, int, bool)> questions = []; // 名字、类型、是否要求单播应答
  final List<_Record> records = []; // 应答 + 权威 + 附加
}

/// 读一个（可能带压缩指针的）名字，返回标签与读完后的偏移。
(List<String>, int)? _readName(Uint8List data, int offset) {
  final labels = <String>[];
  var pos = offset;
  var end = -1;
  var jumps = 0;
  while (true) {
    if (pos >= data.length) return null;
    final len = data[pos];
    if (len == 0) {
      pos++;
      break;
    }
    if (len & 0xc0 == 0xc0) {
      if (pos + 1 >= data.length || ++jumps > 32) return null;
      if (end < 0) end = pos + 2;
      pos = ((len & 0x3f) << 8) | data[pos + 1];
      continue;
    }
    if (len > 63 || pos + 1 + len > data.length) return null;
    labels.add(utf8.decode(Uint8List.sublistView(data, pos + 1, pos + 1 + len),
        allowMalformed: true));
    pos += 1 + len;
  }
  return (labels, end < 0 ? pos : end);
}

_Message? _decodeMessage(Uint8List data) {
  if (data.length < 12) return null;
  final bd = ByteData.sublistView(data);
  final msg = _Message()
    ..id = bd.getUint16(0)
    ..response = bd.getUint16(2) & 0x8000 != 0;
  final qd = bd.getUint16(4);
  final rr = bd.getUint16(6) + bd.getUint16(8) + bd.getUint16(10);
  var pos = 12;
  for (var i = 0; i < qd; i++) {
    final name = _readName(data, pos);
    if (name == null || name.$2 + 4 > data.length) return null;
    pos = name.$2;
    msg.questions
        .add((name.$1, bd.getUint16(pos), bd.getUint16(pos + 2) & 0x8000 != 0));
    pos += 4;
  }
  for (var i = 0; i < rr; i++) {
    final name = _readName(data, pos);
    if (name == null || name.$2 + 10 > data.length) return msg;
    pos = name.$2;
    final type = bd.getUint16(pos);
    final ttl = bd.getUint32(pos + 4);
    final len = bd.getUint16(pos + 8);
    pos += 10;
    if (pos + len > data.length) return msg;
    final record = _Record(
        name.$1, type, ttl, Uint8List.sublistView(data, pos, pos + len));
    switch (type) {
      case _typePtr:
        record.target = _readName(data, pos)?.$1;
      case _typeSrv:
        if (len >= 7) {
          record.port = bd.getUint16(pos + 4);
          record.target = _readName(data, pos + 6)?.$1;
        }
      case _typeTxt:
        final text = <String>[];
        var p = pos;
        while (p < pos + len) {
          final n = data[p];
          if (p + 1 + n > pos + len) break;
          if (n > 0) {
            text.add(utf8.decode(Uint8List.sublistView(data, p + 1, p + 1 + n),
                allowMalformed: true));
          }
          p += 1 + n;
        }
        record.text = text;
      case _typeA:
        if (len == 4) {
          record.address = InternetAddress.fromRawAddress(
              Uint8List.fromList(data.sublist(pos, pos + 4)));
        }
      case _typeAaaa:
        if (len == 16) {
          record.address = InternetAddress.fromRawAddress(
              Uint8List.fromList(data.sublist(pos, pos + 16)));
        }
    }
    msg.records.add(record);
    pos += len;
  }
  return msg;
}

/// 一次浏览期间收集到的记录。
class _Collector {
  final Map<String, Map<String, List<String>>> ptr = {}; // 名字 → {目标键 → 目标标签}
  final Map<String, _Record> srv = {};
  final Map<String, _Record> txt = {};
  final Map<String, Set<String>> a = {};
  final Map<String, Set<String>> aaaa = {};

  void add(_Record r) {
    final key = _key(r.name);
    switch (r.type) {
      case _typePtr:
        final t = r.target;
        if (t == null || t.isEmpty) return;
        if (r.ttl == 0) {
          ptr[key]?.remove(_key(t));
        } else {
          (ptr[key] ??= {})[_key(t)] = t;
        }
      case _typeSrv:
        if (r.target != null) srv[key] = r;
      case _typeTxt:
        txt[key] = r;
      case _typeA:
        final addr = r.address;
        if (addr != null) (a[key] ??= {}).add(addr.address);
      case _typeAaaa:
        final addr = r.address;
        if (addr != null) (aaaa[key] ??= {}).add(addr.address);
    }
  }
}

class _Published {
  _Published(this.registration, this.typeLabels, this.instanceLabels);

  final MdnsRegistration registration;

  /// `_http._tcp.local`
  final List<String> typeLabels;

  /// `实例名._http._tcp.local`
  final List<String> instanceLabels;
}

/// 最小的 mDNS 应答器 + 浏览器。
class SimpleMdns implements MdnsPublisher, MdnsBrowser {
  SimpleMdns._(this._rx, this._hostLabel, this.log) {
    _rx.onDatagram = _onDatagram;
  }

  /// 绑定 5353 端口并加入 mDNS 组播组。端口无法绑定（平台不允许共用端口等）时抛异常。
  ///
  /// [hostName] 是 A 记录用的主机名（不带 `.local`），默认取本机主机名。
  static Future<SimpleMdns> start(
      {String? hostName, OihLogger log = noLog}) async {
    final socket =
        await UdpSocket.bindShared(InternetAddress.anyIPv4, mdnsPort);
    var host = (hostName ?? Platform.localHostname).split('.').first;
    host = host.replaceAll(RegExp(r'[^A-Za-z0-9\-]'), '-');
    if (host.isEmpty) host = 'openiothub';
    final mdns = SimpleMdns._(socket, host, log);
    await mdns._refreshInterfaces();
    return mdns;
  }

  /// mDNS 端口。
  static const int mdnsPort = 5353;
  static final InternetAddress _group = InternetAddress('224.0.0.251');

  /// 某块网卡连续发送失败这么多次后不再使用它。
  static const int _maxSendFailures = 3;

  /// 接收用的套接字：加入了各网卡的组播组，**从不用它发送**——`dart:io` 的 UDP 套接字
  /// 只要有一次发送失败（例如某块网卡没有路由、或被系统的本地网络权限拦下）就会被整个关闭。
  final UdpSocket _rx;

  /// 每块网卡一个发送套接字（键为网卡名；空串是单播应答用的），同样绑定 5353：
  /// mDNS 应答的源端口必须是 5353。坏掉的套接字在下次刷新网卡时重建。
  final Map<String, UdpSocket> _tx = <String, UdpSocket>{};
  final Map<String, int> _txFailures = <String, int>{};
  final String _hostLabel;

  /// 日志回调。
  final OihLogger log;

  final List<_Published> _services = <_Published>[];
  final DnssdAdvertiser _system = DnssdAdvertiser();
  final DnssdBrowser _systemBrowser = DnssdBrowser();
  final Set<String> _loggedSendFailure = <String>{};
  final Set<_Collector> _collectors = <_Collector>{};
  final Set<Timer> _timers = <Timer>{};
  final Set<String> _joined = <String>{};
  List<NetworkInterface> _interfaces = const <NetworkInterface>[];
  bool _closed = false;

  List<String> get _hostLabels => [_hostLabel, 'local'];

  // ---------------------------------------------------------------- 网卡

  Future<void> _refreshInterfaces() async {
    try {
      _interfaces = await NetworkInterface.list(
          includeLoopback: true, type: InternetAddressType.IPv4);
    } catch (_) {
      _interfaces = const <NetworkInterface>[];
    }
    if (_closed) return;
    for (final nic in _interfaces) {
      if (!_joined.add(nic.name)) continue;
      try {
        _rx.raw.joinMulticast(_group, nic);
      } catch (_) {
        // 该网卡不支持组播
      }
    }
    // 发送套接字：新网卡补建，坏掉的重建，消失的网卡回收
    final wanted = <String, NetworkInterface?>{
      '': null,
      for (final nic in _interfaces)
        if (nic.addresses.isNotEmpty) nic.name: nic,
    };
    for (final name in _tx.keys.toList()) {
      if (!wanted.containsKey(name)) _tx.remove(name)?.close();
    }
    for (final entry in wanted.entries) {
      final existing = _tx[entry.key];
      if (existing != null && !existing.isClosed) continue;
      if ((_txFailures[entry.key] ?? 0) >= _maxSendFailures) continue;
      UdpSocket? socket;
      try {
        socket = await UdpSocket.bindShared(InternetAddress.anyIPv4, mdnsPort);
        socket.raw.multicastLoopback = true;
        final nic = entry.value;
        // 与 Go `ipv4.PacketConn.SetMulticastInterface` 相同：按接口索引设置
        // IP_MULTICAST_IF（12 字节 ip_mreqn，只填 ifindex）。内核不接受这个长度时
        // 再退回 4 字节的接口地址。
        if (nic != null && !_selectMulticastInterface(socket.raw, nic)) {
          socket.close();
          _txFailures[entry.key] = (_txFailures[entry.key] ?? 0) + 1;
          continue;
        }
      } catch (_) {
        socket?.close();
        _txFailures[entry.key] = (_txFailures[entry.key] ?? 0) + 1;
        continue;
      }
      if (_closed) {
        socket.close();
        return;
      }
      _tx[entry.key] = socket;
    }
  }

  /// 经 [key] 对应的发送套接字发一个报文；失败时丢弃该套接字（下次刷新时重建）。
  bool _sendVia(
      String key, Uint8List packet, InternetAddress address, int port) {
    final socket = _tx[key];
    if (socket == null || socket.isClosed) return false;
    if (socket.send(packet, address, port) > 0) {
      _txFailures.remove(key);
      return true;
    }
    // send 返回 0：要么是 EAGAIN，要么是内核拒绝（macOS 上真实网卡常见
    // EHOSTUNREACH），`dart:io` 会异步关掉这个套接字。
    if (key.isNotEmpty && _loggedSendFailure.add(key)) {
      log('mDNS: multicast send on $key returned 0');
    }
    _txFailures[key] = (_txFailures[key] ?? 0) + 1;
    _tx.remove(key)?.close();
    return false;
  }

  static bool _isLoopback(NetworkInterface nic) =>
      nic.addresses.every((a) => a.isLoopback);

  /// 设置发出组播的网卡。成功返回 true。
  static bool _selectMulticastInterface(
      RawDatagramSocket raw, NetworkInterface nic) {
    if (nic.index > 0) {
      try {
        final req = Uint8List(12);
        ByteData.sublistView(req).setInt32(8, nic.index, Endian.host);
        raw.setRawOption(RawSocketOption(RawSocketOption.levelIPv4,
            RawSocketOption.IPv4MulticastInterface, req));
        return true;
      } catch (_) {
        // 这个平台的 IP_MULTICAST_IF 不接受 ip_mreqn。
      }
    }
    final addr = nic.addresses
        .where((a) => a.type == InternetAddressType.IPv4)
        .firstOrNull;
    if (addr == null) return false;
    try {
      raw.setRawOption(RawSocketOption(RawSocketOption.levelIPv4,
          RawSocketOption.IPv4MulticastInterface, addr.rawAddress));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 从 [nic] 发出的应答里应当携带的 IPv4 地址。
  List<InternetAddress> _addressesOn(NetworkInterface? nic) {
    if (nic != null) return nic.addresses;
    final all = [
      for (final n in _interfaces)
        if (!_isLoopback(n)) ...n.addresses,
    ];
    return all.isNotEmpty ? all : [InternetAddress.loopbackIPv4];
  }

  /// 在每块网卡上各组播一次；[build] 按网卡生成报文（null 表示不发）。
  void _multicast(Uint8List? Function(NetworkInterface nic) build) {
    if (_closed) return;
    for (final nic in _interfaces) {
      if (!_tx.containsKey(nic.name)) continue;
      final packet = build(nic);
      if (packet == null) continue;
      _sendVia(nic.name, packet, _group, mdnsPort);
    }
  }

  // ---------------------------------------------------------------- 记录

  List<_Record> _hostRecords(NetworkInterface? nic, {int ttl = _ttlHost}) => [
        for (final a in _addressesOn(nic))
          _Record(_hostLabels, _typeA, ttl, a.rawAddress, unique: true),
      ];

  _Record _ptr(_Published s, {int ttl = _ttlShared}) =>
      _Record(s.typeLabels, _typePtr, ttl, _encodeName(s.instanceLabels));

  _Record _srv(_Published s, {int ttl = _ttlHost}) => _Record(s.instanceLabels,
      _typeSrv, ttl, _encodeSrv(s.registration.port, _hostLabels),
      unique: true);

  _Record _txt(_Published s, {int ttl = _ttlShared}) =>
      _Record(s.instanceLabels, _typeTxt, ttl, _encodeTxt(s.registration.txt),
          unique: true);

  _Record _metaPtr(_Published s) => _Record([..._metaQuery.split('.'), 'local'],
      _typePtr, _ttlShared, _encodeName(s.typeLabels));

  /// 完整通告一个服务（[ttl] 为 0 即告别）。
  Uint8List _announcement(_Published s, NetworkInterface nic, {int? ttl}) =>
      _encodeMessage(
        response: true,
        answers: [
          _ptr(s, ttl: ttl ?? _ttlShared),
          _srv(s, ttl: ttl ?? _ttlHost),
          _txt(s, ttl: ttl ?? _ttlShared),
          ..._hostRecords(nic, ttl: ttl ?? _ttlHost),
        ],
      );

  // ---------------------------------------------------------------- 发布

  static List<String> _labels(String dotted) =>
      dotted.split('.').where((l) => l.isNotEmpty).toList();

  @override
  Future<void> publish(MdnsRegistration registration) async {
    if (_closed) return;
    // 系统 DNS-SD 能在真实网卡上通告时，不再自己组播同一条记录，
    // 避免和 mDNSResponder 各报一个主机名。
    if (await _system.register(registration)) return;
    await _refreshInterfaces();
    final domain =
        _labels(registration.domain.isEmpty ? 'local' : registration.domain);
    final type = [..._labels(registration.type), ...domain];
    final published =
        _Published(registration, type, [registration.instance, ...type]);
    _services.removeWhere(
        (s) => _key(s.instanceLabels) == _key(published.instanceLabels));
    _services.add(published);
    // 启动通告：立即一次，1 秒后再一次
    void announce() {
      if (_closed || !_services.contains(published)) return;
      _multicast((nic) => _announcement(published, nic));
    }

    announce();
    late final Timer timer;
    timer = Timer(const Duration(seconds: 1), () {
      _timers.remove(timer);
      announce();
    });
    _timers.add(timer);
  }

  @override
  Future<void> unpublish(MdnsRegistration registration) async {
    if (_system.remove(registration)) return;
    final index = _services.indexWhere((s) =>
        identical(s.registration, registration) ||
        (s.registration.instance == registration.instance &&
            s.registration.type == registration.type &&
            s.registration.port == registration.port));
    if (index < 0) return;
    final s = _services.removeAt(index);
    // 告别包：TTL 为 0
    _multicast((nic) => _announcement(s, nic, ttl: 0));
  }

  // ---------------------------------------------------------------- 应答

  void _onDatagram(Datagram dg) {
    if (_closed) return;
    final msg = _decodeMessage(dg.data);
    if (msg == null) return;
    if (msg.response) {
      for (final c in _collectors) {
        msg.records.forEach(c.add);
      }
      return;
    }
    if (_services.isEmpty || msg.questions.isEmpty) return;
    final legacy = dg.port != mdnsPort; // 传统单播查询：直接回给来源
    final wantUnicast = legacy || msg.questions.any((q) => q.$3);

    Uint8List? build(NetworkInterface? nic) {
      final answers = <_Record>[];
      final additionals = <_Record>[];
      var needHost = false;
      final metaKey = '$_metaQuery.local';
      final hostKey = _key(_hostLabels);
      for (final (name, type, _) in msg.questions) {
        final key = _key(name);
        bool wants(int t) => type == t || type == _typeAny;
        if (key == metaKey && wants(_typePtr)) {
          final seen = <String>{};
          for (final s in _services) {
            if (seen.add(_key(s.typeLabels))) answers.add(_metaPtr(s));
          }
        }
        if (key == hostKey && wants(_typeA)) {
          answers.addAll(_hostRecords(nic));
        }
        for (final s in _services) {
          if (key == _key(s.typeLabels) && wants(_typePtr)) {
            answers.add(_ptr(s));
            additionals
              ..add(_srv(s))
              ..add(_txt(s));
            needHost = true;
          } else if (key == _key(s.instanceLabels)) {
            if (wants(_typeSrv)) {
              answers.add(_srv(s));
              needHost = true;
            }
            if (wants(_typeTxt)) answers.add(_txt(s));
          }
        }
      }
      if (answers.isEmpty) return null;
      if (needHost) additionals.addAll(_hostRecords(nic));
      return _encodeMessage(
        id: legacy ? msg.id : 0,
        response: true,
        questions: legacy
            ? [for (final (name, type, _) in msg.questions) (name, type)]
            : const [],
        answers: answers,
        additionals: additionals,
      );
    }

    if (wantUnicast) {
      final packet = build(dg.address.isLoopback
          ? _interfaces.where(_isLoopback).firstOrNull
          : null);
      if (packet != null) _sendVia('', packet, dg.address, dg.port);
      if (legacy) return;
    }
    _multicast(build);
  }

  // ---------------------------------------------------------------- 浏览

  void _query(List<(List<String>, int)> questions) {
    if (questions.isEmpty) return;
    final packet = _encodeMessage(response: false, questions: questions);
    _multicast((_) => packet);
  }

  @override
  Future<List<MdnsResult>> browse(String type, Duration timeout) async {
    if (_closed || timeout <= Duration.zero) return <MdnsResult>[];
    if (!_systemBrowser.isReady) return _browseMulticast(type, timeout);
    final found = await Future.wait([
      _systemBrowser.browse(type, timeout),
      _browseMulticast(type, timeout),
    ]);
    return _mergeResults(found[0], found[1]);
  }

  /// 合并两路浏览的结果：同一个实例只留一条，地址取并集，其余以 [primary] 为准。
  static List<MdnsResult> _mergeResults(
      List<MdnsResult> primary, List<MdnsResult> secondary) {
    final merged = <String, MdnsResult>{
      for (final r in primary) r.instance.toLowerCase(): r,
    };
    for (final r in secondary) {
      final key = r.instance.toLowerCase();
      final existing = merged[key];
      if (existing == null) {
        merged[key] = r;
        continue;
      }
      merged[key] = MdnsResult(
        instance: existing.instance,
        service: existing.service,
        domain: existing.domain,
        hostName: existing.hostName,
        port: existing.port,
        text: existing.text.isNotEmpty ? existing.text : r.text,
        ttl: existing.ttl,
        addrIPv4: {...existing.addrIPv4, ...r.addrIPv4}.toList()..sort(),
        addrIPv6: {...existing.addrIPv6, ...r.addrIPv6}.toList()..sort(),
      );
    }
    return merged.values.toList();
  }

  /// 自己发组播查询的浏览。
  Future<List<MdnsResult>> _browseMulticast(String type, Duration timeout) async {
    await _refreshInterfaces();
    final service = _labels(type).join('.');
    final typeLabels = [..._labels(type), 'local'];
    final typeKey = _key(typeLabels);
    final collector = _Collector();
    _collectors.add(collector);
    final asked = <String>{};
    try {
      _query([(typeLabels, _typePtr)]);
      final clock = Stopwatch()..start();
      var requeried = false;
      while (!_closed && clock.elapsed < timeout) {
        final remaining = timeout - clock.elapsed;
        const step = Duration(milliseconds: 100);
        await Future<void>.delayed(remaining < step ? remaining : step);
        if (service == _metaQuery) continue;
        // 应答里没带全的记录（SRV / TXT / A）再单独问一次
        final follow = <(List<String>, int)>[];
        for (final inst
            in collector.ptr[typeKey]?.values ?? const <List<String>>[]) {
          final key = _key(inst);
          final srv = collector.srv[key];
          if (srv == null) {
            if (asked.add('srv:$key')) {
              follow
                ..add((inst, _typeSrv))
                ..add((inst, _typeTxt));
            }
          } else if (!collector.a.containsKey(_key(srv.target!)) &&
              asked.add('a:${_key(srv.target!)}')) {
            follow.add((srv.target!, _typeA));
          }
        }
        _query(follow);
        // 浏览时间较长时中途再问一次，照顾丢包
        if (!requeried && clock.elapsed > const Duration(seconds: 1)) {
          requeried = true;
          _query([(typeLabels, _typePtr)]);
        }
      }
    } finally {
      _collectors.remove(collector);
    }

    final results = <MdnsResult>[];
    for (final inst
        in collector.ptr[typeKey]?.values ?? const <List<String>>[]) {
      if (service == _metaQuery) {
        // 元查询的"实例"就是服务类型，例如 `_http._tcp.local`
        results.add(MdnsResult(
            instance: inst.join('.'), service: _metaQuery, domain: 'local'));
        continue;
      }
      final key = _key(inst);
      final srv = collector.srv[key];
      if (srv == null) continue;
      final hostKey = _key(srv.target!);
      results.add(MdnsResult(
        instance: inst.first,
        service: service,
        domain: 'local',
        hostName: '${srv.target!.join('.')}.',
        port: srv.port,
        text: collector.txt[key]?.text ?? <String>[],
        ttl: srv.ttl,
        addrIPv4: (collector.a[hostKey] ?? const <String>{}).toList()..sort(),
        addrIPv6: (collector.aaaa[hostKey] ?? const <String>{}).toList()
          ..sort(),
      ));
    }
    return results;
  }

  // ---------------------------------------------------------------- 关闭

  /// 撤销全部通告并关闭套接字。
  Future<void> close() async {
    if (_closed) return;
    _system.close();
    for (final s in _services.toList()) {
      _multicast((nic) => _announcement(s, nic, ttl: 0));
    }
    _services.clear();
    _closed = true;
    _systemBrowser.close();
    for (final t in _timers.toList()) {
      t.cancel();
    }
    _timers.clear();
    _rx.close();
    for (final socket in _tx.values.toList()) {
      socket.close();
    }
    _tx.clear();
  }
}
