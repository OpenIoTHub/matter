/// 把 Fabric 和设备列表交给另一个控制器。
///
/// 文件里是各控制器共享的根密钥（[MatterFabric.toSharedJson]）和设备记录，
/// **不含**导出方自己的节点密钥。导入方用 [MatterFabric.joinShared] 成为
/// 同一个 Fabric 里的新控制器，设备上的管理员权限认的是共享的 CAT，所以不用重新配网。
library;

import 'dart:convert';

import 'directory.dart';
import 'fabric.dart';

/// 一份可以跨应用传递的设备与 Fabric 配置。
class MatterDeviceShare {
  const MatterDeviceShare({
    required this.fabric,
    required this.devices,
    this.preferences = const <String, String>{},
  });

  /// 共享的 Fabric（含根私钥）。
  final Map<String, dynamic> fabric;

  final List<MatterNodeRecord> devices;

  /// 导出应用自己的界面配置。别的应用可以忽略。
  final Map<String, String> preferences;

  static const String kind = 'matter-share';

  /// 导出 [directory]。[preferences] 的值必须是字符串。
  static String encode(
    MatterDirectory directory, {
    Map<String, String> preferences = const <String, String>{},
  }) {
    return const JsonEncoder.withIndent('  ').convert({
      'version': 1,
      'kind': kind,
      'fabric': directory.fabric.toSharedJson(),
      'devices': [for (final device in directory.devices) device.toJson()],
      if (preferences.isNotEmpty) 'preferences': preferences,
    });
  }

  /// 读取分享文件，或一份本机保存的完整目录（带控制器自己的密钥）。
  ///
  /// 内容损坏时抛 [FormatException]。
  factory MatterDeviceShare.decode(String content) {
    final Object? json;
    try {
      json = jsonDecode(content);
    } on FormatException catch (error) {
      throw FormatException('Matter share is not valid JSON: ${error.message}');
    }
    if (json is! Map) {
      throw const FormatException('Matter share is not a JSON object');
    }
    final fabric = json['fabric'];
    if (fabric is! Map) {
      throw const FormatException('Matter share has no fabric');
    }
    final fabricMap = Map<String, dynamic>.from(fabric);
    // 确认共享根能被另一个控制器加入。完整目录里多出来的控制器密钥会被忽略。
    MatterFabric.joinShared(fabricMap);
    final devices = json['devices'];
    if (devices != null && devices is! List) {
      throw const FormatException('Matter share devices are not a list');
    }
    final preferences = json['preferences'];
    return MatterDeviceShare(
      fabric: fabricMap,
      devices: [
        if (devices is List)
          for (final item in devices) ?MatterNodeRecord.fromJson(item),
      ],
      preferences: {
        if (preferences is Map)
          for (final entry in preferences.entries)
            if (entry.key is String && entry.value is String)
              entry.key as String: entry.value as String,
      },
    );
  }

  /// 把这份分享应用到 [current]。
  ///
  /// [nodeIds] 只采用这些节点；不传则采用文件里的全部设备。
  /// 同一个 Fabric 时合并设备，并保留 [current] 的控制器身份。
  /// 不同 Fabric 时，用共享根加入为一个新控制器，设备列表换成选中的那些。
  MatterSharePlan apply(MatterDirectory current, {Set<int>? nodeIds}) {
    final chosen = nodeIds == null
        ? devices
        : [
            for (final device in devices)
              if (nodeIds.contains(device.nodeId)) device,
          ];
    final joined = MatterFabric.joinShared(fabric);
    if (current.fabric.sharesRootWith(joined)) {
      final merged = _merge(current.devices, chosen);
      return MatterSharePlan(
        directory: MatterDirectory(
          fabric: current.fabric,
          devices: merged.devices,
        ),
        replacesFabric: false,
        added: merged.added,
        updated: merged.updated,
        preferences: preferences,
      );
    }
    return MatterSharePlan(
      directory: MatterDirectory(fabric: joined, devices: List.of(chosen)),
      replacesFabric: true,
      added: chosen.length,
      updated: 0,
      preferences: preferences,
    );
  }
}

/// [MatterDeviceShare.apply] 的结果。
class MatterSharePlan {
  const MatterSharePlan({
    required this.directory,
    required this.replacesFabric,
    required this.added,
    required this.updated,
    required this.preferences,
  });

  final MatterDirectory directory;

  /// 文件属于另一个 Fabric，采用它会换掉本机现在的控制器身份。
  final bool replacesFabric;

  final int added;
  final int updated;
  final Map<String, String> preferences;
}

class _Merged {
  const _Merged(this.devices, this.added, this.updated);

  final List<MatterNodeRecord> devices;
  final int added;
  final int updated;
}

_Merged _merge(List<MatterNodeRecord> local, List<MatterNodeRecord> incoming) {
  final byId = <int, MatterNodeRecord>{
    for (final device in local) device.nodeId: device,
  };
  var added = 0;
  var updated = 0;
  for (final item in incoming) {
    final existing = byId[item.nodeId];
    if (existing == null) {
      byId[item.nodeId] = item;
      added++;
      continue;
    }
    byId[item.nodeId] = MatterNodeRecord(
      nodeId: item.nodeId,
      name: item.name.isNotEmpty ? item.name : existing.name,
      addresses: {...existing.addresses, ...item.addresses}.toList(),
      vendorName: item.vendorName.isNotEmpty
          ? item.vendorName
          : existing.vendorName,
      productName: item.productName.isNotEmpty
          ? item.productName
          : existing.productName,
      vendorId: item.vendorId ?? existing.vendorId,
      productId: item.productId ?? existing.productId,
      serialNumber: item.serialNumber.isNotEmpty
          ? item.serialNumber
          : existing.serialNumber,
    );
    updated++;
  }
  return _Merged(byId.values.toList(), added, updated);
}
