/// 把 DNS-SD 浏览结果整理成 Matter 设备。
library;

import 'matter_discovery.dart';
import 'mdns.dart';

/// 在本机局域网里浏览 Matter 设备：每一类对应一种 DNS-SD 服务类型，同时浏览。
Future<List<MatterDiscoveredDevice>> browseMatterDevices(
  MdnsBrowser browser, {
  List<String> kinds = MatterDeviceKinds.all,
  Duration timeout = const Duration(milliseconds: matterDiscoverDefaultTimeoutMs),
}) async {
  Future<List<MatterDiscoveredDevice>> one(String kind) async {
    final type = MatterDeviceKinds.serviceType(kind);
    if (type == null) return const <MatterDiscoveredDevice>[];
    final results = await browser.browse(type, timeout);
    return [
      for (final result in results)
        ?matterDeviceFromDnsSd(
          kind: kind,
          instance: result.instance,
          host: result.hostName,
          port: result.port,
          text: result.text,
          addresses: [...result.addrIPv4, ...result.addrIPv6],
        ),
    ];
  }

  final found = await Future.wait([for (final kind in kinds) one(kind)]);
  return mergeMatterDevices(found.expand((list) => list));
}
