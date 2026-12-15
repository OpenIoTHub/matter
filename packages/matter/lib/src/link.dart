/// 控制器到设备所在局域网的链路：发现设备 + 收发报文。
///
/// 协议栈只依赖 [MatterLink]。控制器和设备在同一个局域网时用 [LocalMatterLink]
/// （本机 mDNS 与 UDP）。经网关远程访问时，由调用方实现同一个接口。
library;

import 'dart:async';

import 'discovery/browse.dart';
import 'discovery/matter_discovery.dart';
import 'discovery/mdns.dart';
import 'discovery/simple_mdns.dart';
import 'exchange.dart';
import 'session.dart';
import 'transport/datagram.dart';

export 'discovery/matter_discovery.dart';
export 'transport/datagram.dart'
    show DatagramAddress, DatagramChannel, DatagramPacket;

/// 到设备所在局域网的链路。
abstract interface class MatterLink {
  /// 浏览局域网里的 Matter 设备。[kinds] 取 [MatterDeviceKinds] 里的值。
  Future<List<MatterDiscoveredDevice>> discover({
    List<String> kinds,
    Duration timeout,
  });

  /// 打开一个报文通道。通道断了（[DatagramChannel.done]）之后再调用一次得到新的。
  Future<DatagramChannel> openDatagram();

  /// 这条链路的时间特性（MRP 重传与应答时限要留多少余量）。
  MatterTransportProfile get profile;
}

/// 本机局域网里的链路：自己浏览 mDNS、自己开 UDP 套接字。
class LocalMatterLink implements MatterLink {
  LocalMatterLink(
    this.browser, {
    this.profile = MatterTransportProfile.direct,
    SimpleMdns? owned,
  }) : _owned = owned;

  /// 启动本机 mDNS 浏览器并接上 UDP。用完调用 [close]。
  static Future<LocalMatterLink> open({
    MatterTransportProfile profile = MatterTransportProfile.direct,
  }) async {
    final mdns = await SimpleMdns.start();
    return LocalMatterLink(mdns, profile: profile, owned: mdns);
  }

  final MdnsBrowser browser;

  @override
  final MatterTransportProfile profile;

  final SimpleMdns? _owned;

  @override
  Future<List<MatterDiscoveredDevice>> discover({
    List<String> kinds = MatterDeviceKinds.all,
    Duration timeout = const Duration(
      milliseconds: matterDiscoverDefaultTimeoutMs,
    ),
  }) => browseMatterDevices(browser, kinds: kinds, timeout: timeout);

  @override
  Future<DatagramChannel> openDatagram() => UdpDatagramChannel.open();

  /// 关掉 [open] 启动的浏览器。外部传入的 [browser] 不会被关掉。
  Future<void> close() => _owned?.close() ?? Future<void>.value();
}

/// 去掉指向同一个地方（同一个主机名与端口）的重复的**配网**条目，保留先出现的。
///
/// 设备每次进入配网模式都换一个实例名，而 mDNS 的缓存可能还留着上一个实例名的记录：
/// 发现结果里同一台设备就会出现两次。运营条目不动。
List<MatterDiscoveredDevice> uniqueMatterEndpoints(
  Iterable<MatterDiscoveredDevice> devices,
) {
  final seen = <String>{};
  return [
    for (final device in devices)
      if (!device.isCommissionable ||
          device.host.isEmpty ||
          seen.add('${device.host.toLowerCase()}\u0000${device.port}'))
        device,
  ];
}

/// 从发现结果里读出 Matter 自己的含义（Matter Core Specification §4.3）。
extension MatterDiscoveredDeviceInfo on MatterDiscoveredDevice {
  int? _txtInt(String key) => int.tryParse(txtValue(key) ?? '');

  /// 12 位的判别码（TXT `D`）。
  int? get discriminator => _txtInt('D');

  /// 配网模式（TXT `CM`）：0 不在配网模式、1 出厂的配网窗口、2 另一个管理员打开的配网窗口。
  int get commissioningMode => _txtInt('CM') ?? 0;

  /// 厂商 id 与产品 id（TXT `VP`，形如 `65521+32768`）。
  int? get vendorId => int.tryParse((txtValue('VP') ?? '').split('+').first);

  int? get productId {
    final parts = (txtValue('VP') ?? '').split('+');
    return parts.length > 1 ? int.tryParse(parts[1]) : null;
  }

  /// 设备类型（TXT `DT`）。
  int? get deviceType => _txtInt('DT');

  /// 设备名（TXT `DN`）。
  String get deviceName => txtValue('DN') ?? '';

  /// 设备广播的 MRP 参数（TXT `SII` / `SAI` / `SAT`，毫秒）。
  SessionParameters get sessionParameters {
    const defaults = SessionParameters();
    Duration? ms(String key) {
      final value = _txtInt(key);
      return value == null || value <= 0 || value > 3600000
          ? null
          : Duration(milliseconds: value);
    }

    return SessionParameters(
      idleInterval: ms('SII') ?? defaults.idleInterval,
      activeInterval: ms('SAI') ?? defaults.activeInterval,
      activeThreshold: ms('SAT') ?? defaults.activeThreshold,
    );
  }

  /// 可以用来和设备通信的地址（最多 [limit] 个）。握手的第一个报文会发往其中每一个，
  /// 哪个先应答就用哪个。全局 / ULA 的 IPv6 在前，其次 IPv4，链路本地地址最后。
  List<DatagramAddress> datagramAddresses({int limit = 8}) {
    final routable = <DatagramAddress>[];
    final v4 = <DatagramAddress>[];
    final linkLocal = <DatagramAddress>[];
    for (final text in addresses) {
      final address = DatagramAddress.tryParse(text, port);
      if (address == null) continue;
      if (!address.isIPv6) {
        v4.add(address);
      } else if (address.isLinkLocal) {
        linkLocal.add(address);
      } else {
        routable.add(address);
      }
    }
    final all = <DatagramAddress>[...routable, ...v4, ...linkLocal];
    if (all.length <= limit || limit <= 0) return all;
    final keepV4 = limit >= 2 && v4.isNotEmpty;
    final keepLink = limit >= 3 && linkLocal.isNotEmpty;
    var budget = limit;
    if (keepV4) budget--;
    if (keepLink) budget--;
    final kept = <DatagramAddress>[...routable.take(budget < 0 ? 0 : budget)];
    if (keepV4) kept.add(v4.first);
    if (keepLink) kept.add(linkLocal.first);
    return kept;
  }
}
