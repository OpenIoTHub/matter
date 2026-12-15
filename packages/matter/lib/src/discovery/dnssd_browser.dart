/// macOS / iOS 上通过系统 mDNS 守护进程浏览服务（DNS-SD：`DNSServiceBrowse` /
/// `DNSServiceResolve` / `DNSServiceGetAddrInfo`）。
///
/// 这些系统上，未经本机网络组播授权的进程在真实网卡上发不出组播（见 `dnssd.dart`），
/// 自己发 mDNS 查询只在回环上有效。交给 `mDNSResponder` 之后，浏览覆盖每一块网卡，
/// IPv4 与 IPv6 都有。其他平台 [DnssdBrowser.isReady] 为 false。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'mdns.dart';

final class _PollFd extends Struct {
  @Int32()
  external int fd;

  @Int16()
  external int events;

  @Int16()
  external int revents;
}

// DNSServiceBrowse(ref*, flags, ifIndex, regtype, domain, callback, context)
typedef _BrowseC = Int32 Function(Pointer<Pointer<Void>>, Uint32, Uint32,
    Pointer<Uint8>, Pointer<Uint8>, Pointer<Void>, Pointer<Void>);
typedef _BrowseD = int Function(Pointer<Pointer<Void>>, int, int,
    Pointer<Uint8>, Pointer<Uint8>, Pointer<Void>, Pointer<Void>);
// 回调 (ref, flags, ifIndex, error, serviceName, regtype, replyDomain, context)
typedef _BrowseReplyC = Void Function(Pointer<Void>, Uint32, Uint32, Int32,
    Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>, Pointer<Void>);

// DNSServiceResolve(ref*, flags, ifIndex, name, regtype, domain, callback, context)
typedef _ResolveC = Int32 Function(Pointer<Pointer<Void>>, Uint32, Uint32,
    Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>, Pointer<Void>, Pointer<Void>);
typedef _ResolveD = int Function(Pointer<Pointer<Void>>, int, int,
    Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>, Pointer<Void>, Pointer<Void>);
// 回调 (ref, flags, ifIndex, error, fullname, hosttarget, port（网络字节序）, txtLen, txt, context)
typedef _ResolveReplyC = Void Function(Pointer<Void>, Uint32, Uint32, Int32,
    Pointer<Uint8>, Pointer<Uint8>, Uint16, Uint16, Pointer<Uint8>, Pointer<Void>);

// DNSServiceGetAddrInfo(ref*, flags, ifIndex, protocol, hostname, callback, context)
typedef _AddrC = Int32 Function(Pointer<Pointer<Void>>, Uint32, Uint32, Uint32,
    Pointer<Uint8>, Pointer<Void>, Pointer<Void>);
typedef _AddrD = int Function(Pointer<Pointer<Void>>, int, int, int,
    Pointer<Uint8>, Pointer<Void>, Pointer<Void>);
// 回调 (ref, flags, ifIndex, error, hostname, sockaddr, ttl, context)
typedef _AddrReplyC = Void Function(Pointer<Void>, Uint32, Uint32, Int32,
    Pointer<Uint8>, Pointer<Uint8>, Uint32, Pointer<Void>);

typedef _RefC = Int32 Function(Pointer<Void>);
typedef _RefD = int Function(Pointer<Void>);
typedef _VoidRefC = Void Function(Pointer<Void>);
typedef _VoidRefD = void Function(Pointer<Void>);
typedef _PollC = Int32 Function(Pointer<_PollFd>, Uint32, Int32);
typedef _PollD = int Function(Pointer<_PollFd>, int, int);
typedef _MallocC = Pointer<Void> Function(IntPtr);
typedef _MallocD = Pointer<Void> Function(int);
typedef _FreeC = Void Function(Pointer<Void>);
typedef _FreeD = void Function(Pointer<Void>);

const int _pollIn = 1;
const int _flagAdd = 0x2;
const int _afInet = 2;
const int _afInet6 = 30;

/// 一次浏览里同时解析的实例数上限（每个实例占用到守护进程的一两条连接）。
const int _maxInstances = 64;

const String _metaQuery = '_services._dns-sd._udp';

/// 一个实例的解析进度。
class _Instance {
  _Instance(this.name);

  final String name;
  String? host;
  int port = 0;
  List<String> text = const <String>[];
}

/// 一次进行中的浏览。
class _Browse {
  _Browse(this.type);

  final String type;
  final List<Pointer<Void>> refs = <Pointer<Void>>[];
  final Map<String, _Instance> instances = <String, _Instance>{};
  final Map<String, Set<String>> v4 = <String, Set<String>>{};
  final Map<String, Set<String>> v6 = <String, Set<String>>{};
  final List<String> types = <String>[];
}

/// 用系统 DNS-SD 实现的 [MdnsBrowser]。
class DnssdBrowser implements MdnsBrowser {
  DnssdBrowser() {
    if (!Platform.isMacOS && !Platform.isIOS) return;
    try {
      final lib = _openLib();
      _malloc = lib.lookupFunction<_MallocC, _MallocD>('malloc');
      _free = lib.lookupFunction<_FreeC, _FreeD>('free');
      _browse = lib.lookupFunction<_BrowseC, _BrowseD>('DNSServiceBrowse');
      _resolve = lib.lookupFunction<_ResolveC, _ResolveD>('DNSServiceResolve');
      _getAddrInfo =
          lib.lookupFunction<_AddrC, _AddrD>('DNSServiceGetAddrInfo');
      _process = lib.lookupFunction<_RefC, _RefD>('DNSServiceProcessResult');
      _sockFd = lib.lookupFunction<_RefC, _RefD>('DNSServiceRefSockFD');
      _deallocate =
          lib.lookupFunction<_VoidRefC, _VoidRefD>('DNSServiceRefDeallocate');
      _poll = lib.lookupFunction<_PollC, _PollD>('poll');
      // 回调只会在本隔离区调用 DNSServiceProcessResult 的时候被同步调用
      _onBrowse = NativeCallable<_BrowseReplyC>.isolateLocal(_browseReply)
        ..keepIsolateAlive = false;
      _onResolve = NativeCallable<_ResolveReplyC>.isolateLocal(_resolveReply)
        ..keepIsolateAlive = false;
      _onAddr = NativeCallable<_AddrReplyC>.isolateLocal(_addrReply)
        ..keepIsolateAlive = false;
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  bool _ready = false;
  bool _closed = false;
  Timer? _timer;
  int _nextId = 1;

  /// 进行中的浏览：回调里的 context 就是这里的键。
  final Map<int, _Browse> _active = <int, _Browse>{};

  late final _MallocD _malloc;
  late final _FreeD _free;
  late final _BrowseD _browse;
  late final _ResolveD _resolve;
  late final _AddrD _getAddrInfo;
  late final _RefD _process;
  late final _RefD _sockFd;
  late final _VoidRefD _deallocate;
  late final _PollD _poll;
  late final NativeCallable<_BrowseReplyC> _onBrowse;
  late final NativeCallable<_ResolveReplyC> _onResolve;
  late final NativeCallable<_AddrReplyC> _onAddr;

  /// 是否能使用系统 DNS-SD。
  bool get isReady => _ready && !_closed;

  @override
  Future<List<MdnsResult>> browse(String type, Duration timeout) async {
    if (!isReady || timeout <= Duration.zero) return <MdnsResult>[];
    final service =
        type.split('.').where((label) => label.isNotEmpty).join('.');
    final id = _nextId++;
    final browse = _Browse(service);
    _active[id] = browse;
    try {
      final started = _start(
        browse,
        (slot, regtype, domain) => _browse(slot, 0, 0, regtype, domain,
            _onBrowse.nativeFunction.cast<Void>(), Pointer.fromAddress(id)),
        service,
        'local.',
      );
      if (!started) return <MdnsResult>[];
      _timer ??=
          Timer.periodic(const Duration(milliseconds: 50), (_) => _pump());
      await Future<void>.delayed(timeout);
    } finally {
      _active.remove(id);
      for (final ref in browse.refs) {
        _deallocate(ref);
      }
      browse.refs.clear();
      if (_active.isEmpty) {
        _timer?.cancel();
        _timer = null;
      }
    }
    if (service == _metaQuery) {
      return [
        for (final t in browse.types)
          MdnsResult(instance: t, service: _metaQuery, domain: 'local'),
      ];
    }
    final results = <MdnsResult>[];
    for (final instance in browse.instances.values) {
      final host = instance.host;
      if (host == null) continue;
      final key = host.toLowerCase();
      results.add(MdnsResult(
        instance: instance.name,
        service: service,
        domain: 'local',
        hostName: host.endsWith('.') ? host : '$host.',
        port: instance.port,
        text: instance.text,
        ttl: 120,
        addrIPv4: (browse.v4[key] ?? const <String>{}).toList()..sort(),
        addrIPv6: (browse.v6[key] ?? const <String>{}).toList()..sort(),
      ));
    }
    return results;
  }

  /// 不再使用（进行中的浏览到时间后照常结束）。
  void close() {
    _closed = true;
  }

  /// 发起一个 DNS-SD 操作，成功时把它的引用记到 [browse] 上。
  bool _start(
    _Browse browse,
    int Function(Pointer<Pointer<Void>> slot, Pointer<Uint8> a, Pointer<Uint8> b)
        call,
    String a,
    String b,
  ) {
    final first = _cString(a);
    final second = _cString(b);
    final slot = _malloc(sizeOf<IntPtr>()).cast<Pointer<Void>>();
    slot.value = nullptr;
    try {
      final error = call(slot, first, second);
      final ref = slot.value;
      if (error != 0 || ref == nullptr) {
        if (ref != nullptr) _deallocate(ref);
        return false;
      }
      browse.refs.add(ref);
      return true;
    } finally {
      _free(first.cast<Void>());
      _free(second.cast<Void>());
      _free(slot.cast<Void>());
    }
  }

  void _pump() {
    final pfd = _malloc(sizeOf<_PollFd>()).cast<_PollFd>();
    try {
      for (final browse in _active.values.toList()) {
        // 回调里会往 refs 里加新的操作：遍历一份拷贝
        for (final ref in browse.refs.toList()) {
          if (!browse.refs.contains(ref)) continue;
          final fd = _sockFd(ref);
          if (fd < 0) continue;
          pfd.ref.fd = fd;
          pfd.ref.events = _pollIn;
          pfd.ref.revents = 0;
          final n = _poll(pfd, 1, 0);
          if (n > 0 && (pfd.ref.revents & _pollIn) != 0) _process(ref);
        }
      }
    } finally {
      _free(pfd.cast<Void>());
    }
  }

  void _browseReply(
    Pointer<Void> ref,
    int flags,
    int interfaceIndex,
    int error,
    Pointer<Uint8> serviceName,
    Pointer<Uint8> regtype,
    Pointer<Uint8> replyDomain,
    Pointer<Void> context,
  ) {
    final browse = _active[context.address];
    if (browse == null || error != 0 || flags & _flagAdd == 0) return;
    final name = _string(serviceName);
    if (browse.type == _metaQuery) {
      // 元查询：serviceName 是 `_http`，regtype 是 `_tcp.local.`
      final type = '$name.${_trimDot(_string(regtype))}';
      if (!browse.types.contains(type)) browse.types.add(type);
      return;
    }
    if (browse.instances.containsKey(name) ||
        browse.instances.length >= _maxInstances) {
      return;
    }
    browse.instances[name] = _Instance(name);
    final id = context.address;
    final instance = _cString(name);
    try {
      _start(
        browse,
        (slot, type, domain) => _resolve(slot, 0, 0, instance, type, domain,
            _onResolve.nativeFunction.cast<Void>(), Pointer.fromAddress(id)),
        browse.type,
        'local.',
      );
    } finally {
      _free(instance.cast<Void>());
    }
  }

  void _resolveReply(
    Pointer<Void> ref,
    int flags,
    int interfaceIndex,
    int error,
    Pointer<Uint8> fullName,
    Pointer<Uint8> hostTarget,
    int port,
    int txtLength,
    Pointer<Uint8> txt,
    Pointer<Void> context,
  ) {
    final browse = _active[context.address];
    if (browse == null || error != 0) return;
    // fullName 形如 `实例名._type._proto.local.`，实例名里的点和特殊字符是转义过的
    final name = _firstLabel(_string(fullName));
    final instance = browse.instances[name];
    if (instance == null) return;
    final host = _string(hostTarget);
    final known = instance.host != null;
    instance
      ..host = host
      ..port = ((port & 0xff) << 8) | ((port >> 8) & 0xff)
      ..text = _txtEntries(txt, txtLength);
    if (known) return;
    final key = host.toLowerCase();
    if (browse.v4.containsKey(key)) return;
    browse.v4[key] = <String>{};
    browse.v6[key] = <String>{};
    final id = context.address;
    _start(
      browse,
      (slot, hostname, _) => _getAddrInfo(slot, 0, 0, 0, hostname,
          _onAddr.nativeFunction.cast<Void>(), Pointer.fromAddress(id)),
      host,
      '',
    );
  }

  void _addrReply(
    Pointer<Void> ref,
    int flags,
    int interfaceIndex,
    int error,
    Pointer<Uint8> hostName,
    Pointer<Uint8> address,
    int ttl,
    Pointer<Void> context,
  ) {
    final browse = _active[context.address];
    if (browse == null || error != 0 || address == nullptr) return;
    if (flags & _flagAdd == 0) return;
    final key = _string(hostName).toLowerCase();
    // BSD 的 sockaddr：sa_len、sa_family，随后是各地址族自己的内容
    final family = address[1];
    if (family == _afInet) {
      final raw = Uint8List.fromList([for (var i = 4; i < 8; i++) address[i]]);
      (browse.v4[key] ??= <String>{})
          .add(InternetAddress.fromRawAddress(raw).address);
    } else if (family == _afInet6) {
      final raw =
          Uint8List.fromList([for (var i = 8; i < 24; i++) address[i]]);
      (browse.v6[key] ??= <String>{})
          .add(InternetAddress.fromRawAddress(raw).address);
    }
  }

  static String _trimDot(String name) =>
      name.endsWith('.') ? name.substring(0, name.length - 1) : name;

  /// 转义过的域名的第一个标签（还原转义：`\.`、`\\`、`\DDD`）。
  static String _firstLabel(String escaped) {
    final bytes = <int>[];
    final units = utf8.encode(escaped);
    for (var i = 0; i < units.length; i++) {
      final c = units[i];
      if (c == 0x2e) break;
      if (c != 0x5c || i + 1 >= units.length) {
        bytes.add(c);
        continue;
      }
      final next = units[i + 1];
      if (next >= 0x30 && next <= 0x39 && i + 3 < units.length) {
        bytes.add(((next - 0x30) * 100 +
                (units[i + 2] - 0x30) * 10 +
                (units[i + 3] - 0x30)) &
            0xff);
        i += 3;
      } else {
        bytes.add(next);
        i += 1;
      }
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  static List<String> _txtEntries(Pointer<Uint8> txt, int length) {
    final entries = <String>[];
    if (txt == nullptr) return entries;
    var p = 0;
    while (p < length) {
      final n = txt[p];
      if (p + 1 + n > length) break;
      if (n > 0) {
        entries.add(utf8.decode(
            [for (var i = p + 1; i < p + 1 + n; i++) txt[i]],
            allowMalformed: true));
      }
      p += 1 + n;
    }
    return entries;
  }

  static String _string(Pointer<Uint8> text) {
    if (text == nullptr) return '';
    final bytes = <int>[];
    for (var i = 0; text[i] != 0; i++) {
      bytes.add(text[i]);
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  Pointer<Uint8> _cString(String text) {
    final bytes = utf8.encode(text);
    final p = _malloc(bytes.length + 1).cast<Uint8>();
    for (var i = 0; i < bytes.length; i++) {
      p[i] = bytes[i];
    }
    p[bytes.length] = 0;
    return p;
  }

  static DynamicLibrary _openLib() {
    try {
      return DynamicLibrary.open('/usr/lib/libSystem.B.dylib');
    } catch (_) {
      return DynamicLibrary.process();
    }
  }
}
