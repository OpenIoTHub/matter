/// 网关发现的 Matter 设备（PROTOCOL.md §6.5 扩展能力 `matter`）。
///
/// 访问端（解析网关的应答）和内嵌网关（生成应答）共用这一份，JSON 字段名是线协议的一部分。
/// 网关只转述 DNS-SD 记录，TXT 的含义由访问端的 Matter 协议栈解释。
library;

/// `kind` 的取值与对应的 DNS-SD 服务类型。
abstract final class MatterDeviceKinds {
  /// 等待配网的设备。
  static const String commissionable = 'commissionable';

  /// 已经配好网的节点。
  static const String operational = 'operational';

  static const List<String> all = [commissionable, operational];

  /// 对应的 DNS-SD 服务类型；不认识的 kind 返回 null。
  static String? serviceType(String kind) => switch (kind) {
        commissionable => '_matterc._udp',
        operational => '_matter._tcp',
        _ => null,
      };
}

/// 浏览时长的缺省值与上下限（毫秒）。
const int matterDiscoverDefaultTimeoutMs = 3000;
const int matterDiscoverMinTimeoutMs = 500;
const int matterDiscoverMaxTimeoutMs = 10000;

/// 把请求里的 `timeout` 规整到允许的范围内。
int clampMatterDiscoverTimeout(Object? value) {
  final ms = value is num ? value.toInt() : matterDiscoverDefaultTimeoutMs;
  if (ms < matterDiscoverMinTimeoutMs) return matterDiscoverMinTimeoutMs;
  if (ms > matterDiscoverMaxTimeoutMs) return matterDiscoverMaxTimeoutMs;
  return ms;
}

/// 请求里的 `kinds`：缺省、空数组或不是数组都表示全部；不认识的取值被忽略。
List<String> parseMatterDiscoverKinds(Object? value) {
  if (value is! List || value.isEmpty) return MatterDeviceKinds.all;
  return [
    for (final kind in MatterDeviceKinds.all)
      if (value.contains(kind)) kind,
  ];
}

/// 一台被发现的设备（一条 DNS-SD 服务实例）。
class MatterDiscoveredDevice {
  const MatterDiscoveredDevice({
    required this.kind,
    required this.instance,
    this.host = '',
    this.port = 0,
    this.addresses = const <String>[],
    this.txt = const <String, String>{},
  });

  /// 解析应答里的一项；缺 `kind` 或 `instance` 时返回 null。不认识的字段忽略。
  static MatterDiscoveredDevice? fromJson(Object? json) {
    if (json is! Map) return null;
    final kind = json['kind'];
    final instance = json['instance'];
    if (kind is! String || kind.isEmpty) return null;
    if (instance is! String || instance.isEmpty) return null;
    final host = json['host'];
    final port = json['port'];
    final addresses = json['addresses'];
    final txt = json['txt'];
    return MatterDiscoveredDevice(
      kind: kind,
      instance: instance,
      host: host is String ? host : '',
      port: port is num ? port.toInt() : 0,
      addresses: [
        if (addresses is List)
          for (final a in addresses)
            if (a is String && a.isNotEmpty) a,
      ],
      txt: {
        if (txt is Map)
          for (final entry in txt.entries)
            if (entry.key is String && entry.value is String)
              entry.key as String: entry.value as String,
      },
    );
  }

  /// `commissionable`、`operational`，或本实现还不认识的取值（原样保留）。
  final String kind;

  /// DNS-SD 实例名。
  final String instance;

  /// SRV 记录的目标主机名（不带末尾的点）。
  final String host;
  final int port;

  /// IPv4 / IPv6 地址的文本形式，IPv6 不带区域。
  final List<String> addresses;

  /// TXT 记录。
  final Map<String, String> txt;

  bool get isCommissionable => kind == MatterDeviceKinds.commissionable;
  bool get isOperational => kind == MatterDeviceKinds.operational;

  /// TXT 里的某个键（不区分大小写）；没有时返回 null。
  String? txtValue(String key) {
    final direct = txt[key];
    if (direct != null) return direct;
    final lower = key.toLowerCase();
    for (final entry in txt.entries) {
      if (entry.key.toLowerCase() == lower) return entry.value;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'instance': instance,
        'host': host,
        'port': port,
        'addresses': addresses,
        'txt': txt,
      };

  @override
  String toString() =>
      'MatterDiscoveredDevice($kind $instance $host:$port $addresses $txt)';
}

/// 解析 `matter discover` 应答的 `Result`（已解码的 JSON）。
List<MatterDiscoveredDevice> matterDevicesFromJson(Object? result) {
  if (result is! Map) return const <MatterDiscoveredDevice>[];
  final devices = result['devices'];
  if (devices is! List) return const <MatterDiscoveredDevice>[];
  return [
    for (final item in devices) ?MatterDiscoveredDevice.fromJson(item),
  ];
}

/// 把一条 DNS-SD 浏览结果变成设备条目：TXT 的 `key=value` 拆成映射（同名取第一个，
/// 没有 `=` 的值为空串），主机名去掉末尾的点，地址去掉区域并去重。
/// 没有端口（SRV 没解析出来）时返回 null。
MatterDiscoveredDevice? matterDeviceFromDnsSd({
  required String kind,
  required String instance,
  required String host,
  required int port,
  required Iterable<String> text,
  required Iterable<String> addresses,
}) {
  if (instance.isEmpty || port <= 0 || port > 0xffff) return null;
  var hostName = host;
  while (hostName.endsWith('.')) {
    hostName = hostName.substring(0, hostName.length - 1);
  }
  final txt = <String, String>{};
  for (final item in text) {
    if (item.isEmpty) continue;
    final eq = item.indexOf('=');
    final key = eq < 0 ? item : item.substring(0, eq);
    if (key.isEmpty) continue;
    txt.putIfAbsent(key, () => eq < 0 ? '' : item.substring(eq + 1));
  }
  final seen = <String>{};
  final unique = <String>[];
  for (final address in addresses) {
    final zone = address.indexOf('%');
    final bare = zone < 0 ? address : address.substring(0, zone);
    if (bare.isNotEmpty && seen.add(bare)) unique.add(bare);
  }
  return MatterDiscoveredDevice(
    kind: kind,
    instance: instance,
    host: hostName,
    port: port,
    addresses: unique,
    txt: txt,
  );
}

/// 合并同一个实例的多条结果（多块网卡上各发现一次）：地址取并集，其余取先出现的。
List<MatterDiscoveredDevice> mergeMatterDevices(
    Iterable<MatterDiscoveredDevice> devices) {
  final byKey = <String, MatterDiscoveredDevice>{};
  for (final device in devices) {
    final key = '${device.kind}\u0000${device.instance.toLowerCase()}';
    final previous = byKey[key];
    if (previous == null) {
      byKey[key] = device;
      continue;
    }
    byKey[key] = MatterDiscoveredDevice(
      kind: previous.kind,
      instance: previous.instance,
      host: previous.host.isNotEmpty ? previous.host : device.host,
      port: previous.port,
      addresses: {...previous.addresses, ...device.addresses}.toList(),
      txt: previous.txt.isNotEmpty ? previous.txt : device.txt,
    );
  }
  return byKey.values.toList();
}
