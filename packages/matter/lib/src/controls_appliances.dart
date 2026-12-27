import 'package:matter/matter.dart';

/// 读一个可能不存在的属性。没有这个簇、或设备拒绝时安静返回。
Future<void> _readQuiet(
  MatterEndpointApi endpoint,
  int cluster,
  int attribute,
) async {
  if (!endpoint.hasCluster(cluster)) return;
  try {
    await endpoint.read(cluster, attribute);
  } catch (_) {}
}

/// ModeBase 派生簇的统一操作：
/// RvcRunMode / RvcCleanMode / DishwasherMode / LaundryWasherMode /
/// MicrowaveOvenMode / RefrigeratorAndTemperatureControlledCabinetMode /
/// OvenMode / EnergyEvseMode / WaterHeaterMode / DeviceEnergyManagementMode。
///
/// 规范里这些簇共用相同的属性和命令编号：
/// 0x0000 SupportedModes，0x0001 CurrentMode，命令 0x00 ChangeToMode。
abstract final class ModeBaseControl {
  static const int attributeSupportedModes = 0x0000;
  static const int attributeCurrentMode = 0x0001;
  static const int commandChangeToMode = 0x00;

  static int? current(MatterEndpointApi endpoint, int cluster) =>
      endpoint.intAttribute(cluster, attributeCurrentMode);

  /// 设备支持的模式列表：`(模式号, 标签)`。
  static List<(int, String)> modes(MatterEndpointApi endpoint, int cluster) {
    final element = endpoint.attribute(cluster, attributeSupportedModes);
    if (element == null) return const [];
    if (element.type != TlvType.array && element.type != TlvType.list) {
      return const [];
    }
    final result = <(int, String)>[];
    for (final item in element.children) {
      if (item.type != TlvType.struct) continue;
      String? label;
      int? mode;
      for (final field in item.children) {
        if (field.tag == 0 && field.value is String) {
          label = field.value as String;
        }
        if (field.tag == 1) mode = field.asIntOrNull;
      }
      if (mode != null) {
        result.add((mode, (label == null || label.isEmpty) ? '$mode' : label));
      }
    }
    return result;
  }

  static TlvElement changeFields(int mode) =>
      TlvElement.struct([TlvElement.uint(mode, tag: 0)]);

  static Future<void> changeTo(
    MatterEndpointApi endpoint,
    int cluster,
    int mode,
  ) async {
    await endpoint.invoke(
      cluster,
      commandChangeToMode,
      fields: changeFields(mode),
    );
    await endpoint.read(cluster, attributeCurrentMode);
  }
}

/// Resource Monitoring 派生簇的统一操作：
/// HEPA 滤网（0x0071）、活性炭滤网（0x0072）、水箱水位（0x0079）。
abstract final class ResourceMonitoringControl {
  static const int attributeCondition = 0x0000;
  static const int attributeDegradationDirection = 0x0001;
  static const int attributeChangeIndication = 0x0002;
  static const int attributeInPlaceIndicator = 0x0003;

  static const int commandResetCondition = 0x00;

  static const int indicationOk = 0;
  static const int indicationWarning = 1;
  static const int indicationCritical = 2;

  /// 剩余寿命或状态百分比（0–100）。
  static int? condition(MatterEndpointApi endpoint, int cluster) =>
      endpoint.intAttribute(cluster, attributeCondition);

  /// 更换提醒等级：0 正常，1 预警，2 严重。
  static int? changeIndication(MatterEndpointApi endpoint, int cluster) =>
      endpoint.intAttribute(cluster, attributeChangeIndication);

  static bool? inPlace(MatterEndpointApi endpoint, int cluster) =>
      endpoint.boolAttribute(cluster, attributeInPlaceIndicator);

  static Future<void> resetCondition(
    MatterEndpointApi endpoint,
    int cluster,
  ) async {
    await endpoint.invoke(cluster, commandResetCondition);
    await _readQuiet(endpoint, cluster, attributeCondition);
    await _readQuiet(endpoint, cluster, attributeChangeIndication);
  }
}

/// AlarmBase 派生簇的统一读取与复位：
/// DishwasherAlarm（0x005D）、RefrigeratorAlarm（0x0057）、TemperatureAlarm（0x0064）。
abstract final class AlarmControl {
  static const int attributeMask = 0x0000;
  static const int attributeLatch = 0x0001;
  static const int attributeState = 0x0002;
  static const int attributeSupported = 0x0003;

  static const int commandReset = 0x00;

  static const int featureReset = 0x01;

  static int? state(MatterEndpointApi endpoint, int cluster) =>
      endpoint.intAttribute(cluster, attributeState);

  static int? supported(MatterEndpointApi endpoint, int cluster) =>
      endpoint.intAttribute(cluster, attributeSupported);

  static bool hasActiveAlarms(MatterEndpointApi endpoint, int cluster) =>
      (state(endpoint, cluster) ?? 0) != 0;

  static bool resetSupported(MatterEndpointApi endpoint, int cluster) {
    final features = endpoint.intAttribute(cluster, GlobalAttribute.featureMap);
    return features != null && features & featureReset != 0;
  }

  static TlvElement resetFields(int mask) =>
      TlvElement.struct([TlvElement.uint(mask, tag: 0)]);

  static Future<void> reset(
    MatterEndpointApi endpoint,
    int cluster,
    int mask,
  ) async {
    await endpoint.invoke(cluster, commandReset, fields: resetFields(mask));
    await _readQuiet(endpoint, cluster, attributeState);
  }
}

/// Laundry Washer Controls 簇（0x0053）：脱水转速与漂洗次数。
abstract final class LaundryWasherControlsControl {
  static const int attributeSpinSpeeds = 0x0000;
  static const int attributeSpinSpeedCurrent = 0x0001;
  static const int attributeNumberOfRinses = 0x0002;
  static const int attributeSupportedRinses = 0x0003;

  static const int rinseNone = 0;
  static const int rinseNormal = 1;
  static const int rinseExtra = 2;
  static const int rinseMax = 3;

  static List<String> spinSpeeds(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.laundryWasherControls,
      attributeSpinSpeeds,
    );
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    return [
      for (final item in element.children)
        if (item.value is String) item.value as String,
    ];
  }

  static int? spinSpeedCurrent(MatterEndpointApi endpoint) => endpoint
      .intAttribute(ClusterId.laundryWasherControls, attributeSpinSpeedCurrent);

  static Future<void> setSpinSpeed(
    MatterEndpointApi endpoint,
    int index,
  ) async {
    await endpoint.write(
      ClusterId.laundryWasherControls,
      attributeSpinSpeedCurrent,
      TlvElement.uint(index),
    );
    await endpoint.read(
      ClusterId.laundryWasherControls,
      attributeSpinSpeedCurrent,
    );
  }

  static int? numberOfRinses(MatterEndpointApi endpoint) => endpoint
      .intAttribute(ClusterId.laundryWasherControls, attributeNumberOfRinses);

  static List<int> supportedRinses(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.laundryWasherControls,
      attributeSupportedRinses,
    );
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    return [for (final item in element.children) ?item.asIntOrNull];
  }

  static Future<void> setNumberOfRinses(
    MatterEndpointApi endpoint,
    int rinse,
  ) async {
    await endpoint.write(
      ClusterId.laundryWasherControls,
      attributeNumberOfRinses,
      TlvElement.uint(rinse),
    );
    await endpoint.read(
      ClusterId.laundryWasherControls,
      attributeNumberOfRinses,
    );
  }
}

/// Laundry Dryer Controls 簇（0x004A）：烘干程度。
abstract final class LaundryDryerControlsControl {
  static const int attributeSupportedDrynessLevels = 0x0000;
  static const int attributeSelectedDrynessLevel = 0x0001;

  static const int levelLow = 0;
  static const int levelNormal = 1;
  static const int levelExtra = 2;
  static const int levelMax = 3;

  static List<int> supportedLevels(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.laundryDryerControls,
      attributeSupportedDrynessLevels,
    );
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    return [for (final item in element.children) ?item.asIntOrNull];
  }

  static int? selectedLevel(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(
        ClusterId.laundryDryerControls,
        attributeSelectedDrynessLevel,
      );

  static Future<void> setDrynessLevel(
    MatterEndpointApi endpoint,
    int level,
  ) async {
    await endpoint.write(
      ClusterId.laundryDryerControls,
      attributeSelectedDrynessLevel,
      TlvElement.uint(level),
    );
    await endpoint.read(
      ClusterId.laundryDryerControls,
      attributeSelectedDrynessLevel,
    );
  }
}

/// Oven Cavity Operational State 簇（0x0048）：烤箱腔体运行状态。
abstract final class OvenCavityControl {
  static const int attributeOperationalState = 0x0004;

  static const int commandPause = 0x00;
  static const int commandStop = 0x01;
  static const int commandStart = 0x02;
  static const int commandResume = 0x03;

  static int? state(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.ovenCavityOperationalState,
    attributeOperationalState,
  );

  static Future<void> invoke(MatterEndpointApi endpoint, int command) async {
    await endpoint.invoke(ClusterId.ovenCavityOperationalState, command);
    await endpoint.read(
      ClusterId.ovenCavityOperationalState,
      attributeOperationalState,
    );
  }
}

/// Service Area 簇（0x0150）：扫地机等设备的清扫区域选择。
abstract final class ServiceAreaControl {
  static const int attributeSupportedAreas = 0x0000;
  static const int attributeSelectedAreas = 0x0002;
  static const int attributeCurrentArea = 0x0003;

  static const int commandSelectAreas = 0x00;
  static const int commandSkipArea = 0x02;

  /// 设备支持的区域列表：`(区域 id, 名称)`。
  static List<(int, String)> supportedAreas(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.serviceArea,
      attributeSupportedAreas,
    );
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    final result = <(int, String)>[];
    for (final item in element.children) {
      if (item.type != TlvType.struct) continue;
      final id = item[0]?.asIntOrNull;
      if (id == null) continue;
      final areaInfo = item[2];
      final locationInfo = areaInfo?[0];
      final locationName = locationInfo?[0]?.value;
      final name = locationName is String && locationName.isNotEmpty
          ? locationName
          : '#$id';
      result.add((id, name));
    }
    return result;
  }

  static List<int> selectedAreas(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.serviceArea,
      attributeSelectedAreas,
    );
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    return [for (final item in element.children) ?item.asIntOrNull];
  }

  static int? currentArea(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.serviceArea, attributeCurrentArea);

  static TlvElement selectAreasFields(List<int> areaIds) => TlvElement.struct([
    TlvElement.array([for (final id in areaIds) TlvElement.uint(id)], tag: 0),
  ]);

  static Future<void> selectAreas(
    MatterEndpointApi endpoint,
    List<int> areaIds,
  ) async {
    await endpoint.invoke(
      ClusterId.serviceArea,
      commandSelectAreas,
      fields: selectAreasFields(areaIds),
    );
    await _readQuiet(endpoint, ClusterId.serviceArea, attributeSelectedAreas);
  }

  static TlvElement skipAreaFields(int areaId) =>
      TlvElement.struct([TlvElement.uint(areaId, tag: 0)]);

  static Future<void> skipArea(MatterEndpointApi endpoint, int areaId) async {
    await endpoint.invoke(
      ClusterId.serviceArea,
      commandSkipArea,
      fields: skipAreaFields(areaId),
    );
    await _readQuiet(endpoint, ClusterId.serviceArea, attributeCurrentArea);
  }
}

/// Actions 簇（0x0025）：场景与快捷动作。
abstract final class ActionsControl {
  static const int attributeActionList = 0x0000;

  static const int commandInstantAction = 0x00;
  static const int commandStartAction = 0x02;
  static const int commandStopAction = 0x04;
  static const int commandPauseAction = 0x05;
  static const int commandResumeAction = 0x07;

  static List<({int id, String name, int state})> actions(
    MatterEndpointApi endpoint,
  ) {
    final element = endpoint.attribute(ClusterId.actions, attributeActionList);
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    final result = <({int id, String name, int state})>[];
    for (final item in element.children) {
      if (item.type != TlvType.struct) continue;
      final id = item[0]?.asIntOrNull;
      if (id == null) continue;
      final rawName = item[1]?.value;
      final name = rawName is String && rawName.isNotEmpty ? rawName : '#$id';
      final state = item[5]?.asIntOrNull ?? 0;
      result.add((id: id, name: name, state: state));
    }
    return result;
  }

  static TlvElement actionFields(int actionId) =>
      TlvElement.struct([TlvElement.uint(actionId, tag: 0)]);

  static Future<void> instantAction(
    MatterEndpointApi endpoint,
    int actionId,
  ) async {
    await endpoint.invoke(
      ClusterId.actions,
      commandInstantAction,
      fields: actionFields(actionId),
    );
    await _readQuiet(endpoint, ClusterId.actions, attributeActionList);
  }

  static Future<void> invoke(
    MatterEndpointApi endpoint,
    int command,
    int actionId,
  ) async {
    await endpoint.invoke(
      ClusterId.actions,
      command,
      fields: actionFields(actionId),
    );
    await _readQuiet(endpoint, ClusterId.actions, attributeActionList);
  }
}
