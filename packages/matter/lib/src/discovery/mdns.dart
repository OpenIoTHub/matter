/// DNS-SD 浏览用到的记录。Matter 发现只依赖 [MdnsBrowser]。
library;

/// 一条要发布的服务记录。本包的浏览器不发布服务，类型留着让组播实现保持完整。
class MdnsRegistration {
  const MdnsRegistration({
    required this.instance,
    required this.type,
    this.domain = 'local',
    required this.port,
    this.txt = const <String>[],
  });

  final String instance;
  final String type;
  final String domain;
  final int port;
  final List<String> txt;

  @override
  String toString() => 'MdnsRegistration($instance.$type.$domain:$port)';
}

/// 本机 mDNS 发布接口。
abstract class MdnsPublisher {
  Future<void> publish(MdnsRegistration registration);

  Future<void> unpublish(MdnsRegistration registration);
}

/// 本机 mDNS 浏览接口。
abstract class MdnsBrowser {
  /// 浏览 [type]（如 `_matterc._udp`），持续 [timeout]。
  Future<List<MdnsResult>> browse(String type, Duration timeout);
}

/// 一次浏览得到的服务实例。
class MdnsResult {
  MdnsResult({
    this.instance = '',
    this.service = '',
    this.domain = '',
    this.hostName = '',
    this.port = 0,
    List<String>? text,
    this.ttl = 0,
    List<String>? addrIPv4,
    List<String>? addrIPv6,
  }) : text = text ?? <String>[],
       addrIPv4 = addrIPv4 ?? <String>[],
       addrIPv6 = addrIPv6 ?? <String>[];

  final String instance;
  final String service;
  final String domain;
  final String hostName;
  final int port;
  final List<String> text;
  final int ttl;
  final List<String> addrIPv4;
  final List<String> addrIPv6;
}
