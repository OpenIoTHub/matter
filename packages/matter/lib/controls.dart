import 'dart:math' as math;

import 'package:matter/matter.dart';

export 'src/controls_appliances.dart';
export 'src/controls_camera.dart';
export 'src/controls_energy.dart';
export 'src/controls_media.dart';

/// Identify 簇（0x0003）：让设备闪烁、蜂鸣或提示以帮助识别。
abstract final class IdentifyControl {
  static const int attributeIdentifyTime = 0x0000;
  static const int attributeIdentifyType = 0x0001;

  static const int commandIdentify = 0x00;
  static const int commandTriggerEffect = 0x40;

  static int? identifyTime(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.identify, attributeIdentifyTime);

  static TlvElement identifyFields(int seconds) =>
      TlvElement.struct([TlvElement.uint(seconds.clamp(0, 0xffff), tag: 0)]);

  static Future<void> identify(
    MatterEndpointApi endpoint, {
    int seconds = 5,
  }) async {
    await endpoint.invoke(
      ClusterId.identify,
      commandIdentify,
      fields: identifyFields(seconds),
    );
    await _readQuiet(endpoint, ClusterId.identify, attributeIdentifyTime);
  }
}

/// Scenes Management 簇（0x0062）：场景存储与调用。
abstract final class ScenesControl {
  static const int attributeSceneTableSize = 0x0001;

  static const int commandStoreScene = 0x04;
  static const int commandRecallScene = 0x05;
  static const int commandRemoveScene = 0x02;

  static TlvElement sceneFields(
    int groupId,
    int sceneId, {
    int? transitionTimeMs,
  }) => TlvElement.struct([
    TlvElement.uint(groupId, tag: 0),
    TlvElement.uint(sceneId, tag: 1),
    if (transitionTimeMs != null) TlvElement.uint(transitionTimeMs, tag: 2),
  ]);

  static Future<void> recallScene(
    MatterEndpointApi endpoint, {
    required int groupId,
    required int sceneId,
    int? transitionTimeMs,
  }) => endpoint.invoke(
    ClusterId.scenesManagement,
    commandRecallScene,
    fields: sceneFields(groupId, sceneId, transitionTimeMs: transitionTimeMs),
  );

  static Future<void> storeScene(
    MatterEndpointApi endpoint, {
    required int groupId,
    required int sceneId,
  }) => endpoint.invoke(
    ClusterId.scenesManagement,
    commandStoreScene,
    fields: sceneFields(groupId, sceneId),
  );

  static Future<void> removeScene(
    MatterEndpointApi endpoint, {
    required int groupId,
    required int sceneId,
  }) => endpoint.invoke(
    ClusterId.scenesManagement,
    commandRemoveScene,
    fields: sceneFields(groupId, sceneId),
  );
}

/// Thermostat User Interface Configuration 簇（0x0204）：温控器单位显示与童锁。
abstract final class ThermostatUiControl {
  static const int attributeTemperatureDisplayMode = 0x0000;
  static const int attributeKeypadLockout = 0x0001;

  static const int displayCelsius = 0;
  static const int displayFahrenheit = 1;

  static const int lockoutNone = 0;
  static const int lockoutLevel1 = 1;

  static int? displayMode(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.thermostatUserInterfaceConfiguration,
    attributeTemperatureDisplayMode,
  );

  static int? keypadLockout(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(
        ClusterId.thermostatUserInterfaceConfiguration,
        attributeKeypadLockout,
      );

  static Future<void> setDisplayMode(
    MatterEndpointApi endpoint,
    int mode,
  ) async {
    await endpoint.write(
      ClusterId.thermostatUserInterfaceConfiguration,
      attributeTemperatureDisplayMode,
      TlvElement.uint(mode),
    );
    await endpoint.read(
      ClusterId.thermostatUserInterfaceConfiguration,
      attributeTemperatureDisplayMode,
    );
  }

  static Future<void> setKeypadLockout(
    MatterEndpointApi endpoint,
    int lockout,
  ) async {
    await endpoint.write(
      ClusterId.thermostatUserInterfaceConfiguration,
      attributeKeypadLockout,
      TlvElement.uint(lockout),
    );
    await endpoint.read(
      ClusterId.thermostatUserInterfaceConfiguration,
      attributeKeypadLockout,
    );
  }
}

/// Ambient Context Sensing 簇（0x0431）：环境活动与目标识别感知。
abstract final class AmbientContextReadings {
  static const int attributeHumanActivityDetected = 0x0000;
  static const int attributeObjectIdentified = 0x0001;
  static const int attributeAudioContextDetected = 0x0002;
  static const int attributeObjectCount = 0x0007;

  static bool? humanActivityDetected(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.ambientContextSensing,
        attributeHumanActivityDetected,
      );

  static bool? objectIdentified(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.ambientContextSensing,
        attributeObjectIdentified,
      );

  static bool? audioContextDetected(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.ambientContextSensing,
        attributeAudioContextDetected,
      );

  static int? objectCount(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.ambientContextSensing,
    attributeObjectCount,
  );
}

/// Power Source 簇（0x002F）：电池电量与充电状态。
abstract final class PowerSourceReadings {
  static const int attributeStatus = 0x0000;
  static const int attributeDescription = 0x0002;
  static const int attributeBatPercentRemaining = 0x000c;
  static const int attributeBatChargeLevel = 0x000e;
  static const int attributeBatChargeState = 0x001a;

  static const int chargeLevelOk = 0;
  static const int chargeLevelWarning = 1;
  static const int chargeLevelCritical = 2;

  static const int chargeStateUnknown = 0;
  static const int chargeStateCharging = 1;
  static const int chargeStateFull = 2;
  static const int chargeStateNotCharging = 3;

  /// 剩余电量（0–100%）。规范属性值范围是 0–200（0.5% 一档）。
  static int? batteryPercent(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.powerSource,
      attributeBatPercentRemaining,
    );
    if (raw == null) return null;
    return (raw / 2).round().clamp(0, 100);
  }

  static int? chargeLevel(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.powerSource, attributeBatChargeLevel);

  static int? chargeState(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.powerSource, attributeBatChargeState);
}

/// Boolean State Configuration 簇（0x0080）：灵敏度等级与报警静音。
abstract final class BooleanStateConfigurationControl {
  static const int attributeCurrentSensitivityLevel = 0x0000;
  static const int attributeSupportedSensitivityLevels = 0x0001;
  static const int attributeAlarmsActive = 0x0003;
  static const int attributeAlarmsSuppressed = 0x0004;

  static const int commandSuppressAlarm = 0x00;

  static int? sensitivityLevel(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(
        ClusterId.booleanStateConfiguration,
        attributeCurrentSensitivityLevel,
      );

  static int? supportedSensitivityLevels(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(
        ClusterId.booleanStateConfiguration,
        attributeSupportedSensitivityLevels,
      );

  static int? alarmsActive(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.booleanStateConfiguration,
    attributeAlarmsActive,
  );

  static Future<void> setSensitivityLevel(
    MatterEndpointApi endpoint,
    int level,
  ) async {
    await endpoint.write(
      ClusterId.booleanStateConfiguration,
      attributeCurrentSensitivityLevel,
      TlvElement.uint(level),
    );
    await endpoint.read(
      ClusterId.booleanStateConfiguration,
      attributeCurrentSensitivityLevel,
    );
  }

  static Future<void> suppressAlarm(
    MatterEndpointApi endpoint,
    int alarmMask,
  ) async {
    await endpoint.invoke(
      ClusterId.booleanStateConfiguration,
      commandSuppressAlarm,
      fields: TlvElement.struct([TlvElement.uint(alarmMask, tag: 0)]),
    );
    await _readQuiet(
      endpoint,
      ClusterId.booleanStateConfiguration,
      attributeAlarmsSuppressed,
    );
  }
}

/// 内置 Matter 插件用到的簇操作：命令编号、命令参数的编码与属性的换算
/// （Matter Application Cluster Specification）。不含界面。

/// On/Off 簇（0x0006）。
abstract final class OnOffControl {
  static const int attributeOnOff = 0x0000;

  static const int commandOff = 0x00;
  static const int commandOn = 0x01;
  static const int commandToggle = 0x02;

  /// 当前是否开着；还没有读到时为 null。
  static bool? isOn(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(ClusterId.onOff, attributeOnOff);

  /// 开或关，然后把属性读回来（不等订阅上报，界面马上就对）。
  static Future<void> set(MatterEndpointApi endpoint, bool on) async {
    await endpoint.invoke(ClusterId.onOff, on ? commandOn : commandOff);
    await endpoint.read(ClusterId.onOff, attributeOnOff);
    await readCoupled(endpoint);
  }

  static Future<void> toggle(MatterEndpointApi endpoint) async {
    await endpoint.invoke(ClusterId.onOff, commandToggle);
    await endpoint.read(ClusterId.onOff, attributeOnOff);
    await readCoupled(endpoint);
  }

  /// 总开关会连带改同端点上的亮度、色温、风速、模式和目标温度。
  /// 只回读 OnOff 时，旁边的调节项还看着旧的空值，滑杆就一直是灰的。
  /// 某一项读失败不影响开关本身（设备可能没实现那个属性）。
  static Future<void> readCoupled(MatterEndpointApi endpoint) async {
    await _readQuiet(
      endpoint,
      ClusterId.levelControl,
      LevelControl.attributeCurrentLevel,
    );
    await _readQuiet(
      endpoint,
      ClusterId.colorControl,
      ColorTemperatureControl.attributeColorTemperatureMireds,
    );
    await _readQuiet(
      endpoint,
      ClusterId.colorControl,
      ColorHueSaturationControl.attributeCurrentHue,
    );
    await _readQuiet(
      endpoint,
      ClusterId.colorControl,
      ColorHueSaturationControl.attributeCurrentSaturation,
    );
    await _readQuiet(
      endpoint,
      ClusterId.fanControl,
      FanSpeedControl.attributeFanMode,
    );
    await _readQuiet(
      endpoint,
      ClusterId.fanControl,
      FanSpeedControl.attributePercentSetting,
    );
    await _readQuiet(
      endpoint,
      ClusterId.thermostat,
      ThermostatControl.attributeSystemMode,
    );
    await _readQuiet(
      endpoint,
      ClusterId.thermostat,
      ThermostatControl.attributeOccupiedHeatingSetpoint,
    );
    await _readQuiet(
      endpoint,
      ClusterId.thermostat,
      ThermostatControl.attributeOccupiedCoolingSetpoint,
    );
    await _readQuiet(
      endpoint,
      ClusterId.temperatureControl,
      CabinetControl.attributeTemperatureSetpoint,
    );
    await _readQuiet(
      endpoint,
      ClusterId.pumpConfigurationAndControl,
      PumpControl.attributeOperationMode,
    );
  }
}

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

/// 和总开关连在一起的调节项能不能用。
///
/// 设备在线，并且满足其一：当前值已经知道、[active] 为真（例如风扇挡位不是关、
/// 水阀已经打开）、或者端点上的 On/Off 是开的。
/// 灯开着时 CurrentLevel 仍可能是空（刚打开还没读回来，或设备把亮度留空）。
/// 这时亮度也必须能拖，否则开关开了旁边的调节是灰的。
bool matterAdjustable(
  MatterEndpointApi endpoint, {
  required bool valueKnown,
  bool busy = false,
  bool active = false,
}) {
  if (!endpoint.online || busy) return false;
  if (valueKnown || active) return true;
  if (!endpoint.hasCluster(ClusterId.onOff)) return false;
  return OnOffControl.isOn(endpoint) == true;
}

/// 一组互斥选项能不能点。当前值未知时：没有总开关就可以选；有总开关则要开着。
/// 当前值已经知道时，关着也能预先选好（下次打开用这个）。
bool matterChoicesEnabled(
  MatterEndpointApi endpoint, {
  required bool currentKnown,
  bool busy = false,
}) {
  if (!endpoint.online || busy) return false;
  if (currentKnown) return true;
  if (!endpoint.hasCluster(ClusterId.onOff)) return true;
  return OnOffControl.isOn(endpoint) == true;
}

/// Level Control 簇（0x0008）。
abstract final class LevelControl {
  static const int attributeCurrentLevel = 0x0000;
  static const int attributeMinLevel = 0x0002;
  static const int attributeMaxLevel = 0x0003;

  /// 开灯时要恢复到的亮度。空表示用上一次不是空的亮度。
  static const int attributeOnLevel = 0x0011;

  static const int commandMoveToLevel = 0x00;
  static const int commandMoveToLevelWithOnOff = 0x04;

  /// 设备没有给出范围时的取值范围（规范规定照明设备的亮度是 1–254）。
  static const int defaultMinLevel = 1;
  static const int defaultMaxLevel = 254;

  /// 亮度的取值范围 `(最小, 最大)`。
  static (int, int) range(MatterEndpointApi endpoint) {
    final min =
        endpoint.intAttribute(ClusterId.levelControl, attributeMinLevel) ??
        defaultMinLevel;
    final max =
        endpoint.intAttribute(ClusterId.levelControl, attributeMaxLevel) ??
        defaultMaxLevel;
    return max > min ? (min, max) : (defaultMinLevel, defaultMaxLevel);
  }

  /// 当前亮度；还没有读到、或设备报告"未知"（null）时为 null。
  static int? level(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.levelControl, attributeCurrentLevel);

  /// 亮度换算成百分比（1–100）。
  static int percent(int level, (int, int) range) {
    final (min, max) = range;
    final clamped = level.clamp(min, max);
    final value = ((clamped - min) * 99 / (max - min)).round() + 1;
    return value.clamp(1, 100);
  }

  /// `MoveToLevelWithOnOff` 的参数：亮度、过渡时间（十分之一秒）、选项掩码与覆盖值。
  static TlvElement moveToLevelFields(int level, {int transitionTime = 0}) =>
      TlvElement.struct([
        TlvElement.uint(level, tag: 0),
        TlvElement.uint(transitionTime, tag: 1),
        const TlvElement.uint(0, tag: 2),
        const TlvElement.uint(0, tag: 3),
      ]);

  /// 调到指定亮度，不改开关状态（音箱的音量用这个）。
  static Future<void> moveToLevel(MatterEndpointApi endpoint, int level) async {
    final (min, max) = range(endpoint);
    await endpoint.invoke(
      ClusterId.levelControl,
      commandMoveToLevel,
      fields: moveToLevelFields(level.clamp(min, max)),
    );
    await endpoint.read(ClusterId.levelControl, attributeCurrentLevel);
  }

  /// 调到指定亮度（亮度为最小值以上时设备同时打开），然后把属性读回来。
  /// 设备可以过一会儿才到位（过渡）：那之后的值经订阅上报进入缓存。
  static Future<void> moveTo(MatterEndpointApi endpoint, int level) async {
    final (min, max) = range(endpoint);
    await endpoint.invoke(
      ClusterId.levelControl,
      commandMoveToLevelWithOnOff,
      fields: moveToLevelFields(level.clamp(min, max)),
    );
    await endpoint.read(ClusterId.levelControl, attributeCurrentLevel);
    if (endpoint.hasCluster(ClusterId.onOff)) {
      await endpoint.read(ClusterId.onOff, OnOffControl.attributeOnOff);
    }
  }
}

/// Color Control 簇（0x0300）里的色温部分。
abstract final class ColorTemperatureControl {
  static const int attributeColorTemperatureMireds = 0x0007;
  static const int attributePhysicalMinMireds = 0x400b;
  static const int attributePhysicalMaxMireds = 0x400c;

  static const int commandMoveToColorTemperature = 0x0a;

  /// FeatureMap 里"支持色温"的那一位。
  static const int featureColorTemperature = 0x10;

  /// 这个端点能不能调色温。
  static bool supported(MatterEndpointApi endpoint) {
    if (!endpoint.hasCluster(ClusterId.colorControl)) return false;
    final features = endpoint.intAttribute(
      ClusterId.colorControl,
      GlobalAttribute.featureMap,
    );
    return features != null && features & featureColorTemperature != 0;
  }

  /// 色温的取值范围 `(最小, 最大)`，单位 mired；设备没有给出时为 null。
  static (int, int)? range(MatterEndpointApi endpoint) {
    final min = endpoint.intAttribute(
      ClusterId.colorControl,
      attributePhysicalMinMireds,
    );
    final max = endpoint.intAttribute(
      ClusterId.colorControl,
      attributePhysicalMaxMireds,
    );
    if (min == null || max == null || min <= 0 || max <= min) return null;
    return (min, max);
  }

  /// 当前色温（mired）。
  static int? mireds(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.colorControl,
    attributeColorTemperatureMireds,
  );

  /// mired 换算成开尔文。
  static int kelvin(int mireds) => (1000000 / mireds).round();

  /// Options 里的"关着的时候也执行"。
  static const int optionExecuteIfOff = 0x01;

  /// `MoveToColorTemperature` 的参数：色温、过渡时间（十分之一秒）、选项掩码与覆盖值。
  ///
  /// 灯关着的时候设备缺省**不执行**颜色命令（应答成功，但什么都不变）。
  /// [executeIfOff] 用选项覆盖让它照样执行：关着灯调好色温，下次开灯就是这个色温。
  static TlvElement moveToFields(
    int mireds, {
    int transitionTime = 0,
    bool executeIfOff = true,
  }) {
    final options = executeIfOff ? optionExecuteIfOff : 0;
    return TlvElement.struct([
      TlvElement.uint(mireds, tag: 0),
      TlvElement.uint(transitionTime, tag: 1),
      TlvElement.uint(options, tag: 2),
      TlvElement.uint(options, tag: 3),
    ]);
  }

  static Future<void> moveTo(MatterEndpointApi endpoint, int mireds) async {
    await endpoint.invoke(
      ClusterId.colorControl,
      commandMoveToColorTemperature,
      fields: moveToFields(mireds),
    );
    await endpoint.read(
      ClusterId.colorControl,
      attributeColorTemperatureMireds,
    );
  }
}

/// Color Control 簇（0x0300）里的彩色（色相 / 饱和度与 XY 色度）部分。
abstract final class ColorHueSaturationControl {
  static const int attributeCurrentHue = 0x0000;
  static const int attributeCurrentSaturation = 0x0001;
  static const int attributeCurrentX = 0x0003;
  static const int attributeCurrentY = 0x0004;
  static const int attributeColorMode = 0x0008;

  static const int commandMoveToHue = 0x00;
  static const int commandMoveToSaturation = 0x03;
  static const int commandMoveToHueAndSaturation = 0x06;
  static const int commandMoveToColor = 0x07;

  static const int featureHueSaturation = 0x01;
  static const int featureEnhancedHue = 0x02;
  static const int featureXy = 0x08;

  /// 设备是否支持色相 / 饱和度控制。
  static bool supported(MatterEndpointApi endpoint) {
    if (!endpoint.hasCluster(ClusterId.colorControl)) return false;
    final features = endpoint.intAttribute(
      ClusterId.colorControl,
      GlobalAttribute.featureMap,
    );
    return features != null &&
        (features & (featureHueSaturation | featureEnhancedHue)) != 0;
  }

  /// 设备是否支持 CIE XY 色彩控制。
  static bool xySupported(MatterEndpointApi endpoint) {
    if (!endpoint.hasCluster(ClusterId.colorControl)) return false;
    final features = endpoint.intAttribute(
      ClusterId.colorControl,
      GlobalAttribute.featureMap,
    );
    return features != null && (features & featureXy) != 0;
  }

  /// 当前色相（0–254，对应 0°–360°）。
  static int? hue(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.colorControl, attributeCurrentHue);

  /// 当前饱和度（0–254，对应 0%–100%）。
  static int? saturation(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.colorControl, attributeCurrentSaturation);

  static int? colorMode(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.colorControl, attributeColorMode);

  static int hueDegrees(int hue) => (hue.clamp(0, 254) * 360 / 254).round();

  static int saturationPercent(int saturation) =>
      (saturation.clamp(0, 254) * 100 / 254).round();

  static TlvElement moveToHueAndSaturationFields(
    int hue,
    int saturation, {
    int transitionTime = 0,
    bool executeIfOff = true,
  }) {
    final options = executeIfOff
        ? ColorTemperatureControl.optionExecuteIfOff
        : 0;
    return TlvElement.struct([
      TlvElement.uint(hue.clamp(0, 254), tag: 0),
      TlvElement.uint(saturation.clamp(0, 254), tag: 1),
      TlvElement.uint(transitionTime, tag: 2),
      TlvElement.uint(options, tag: 3),
      TlvElement.uint(options, tag: 4),
    ]);
  }

  static Future<void> moveToHueAndSaturation(
    MatterEndpointApi endpoint, {
    required int hue,
    required int saturation,
  }) async {
    await endpoint.invoke(
      ClusterId.colorControl,
      commandMoveToHueAndSaturation,
      fields: moveToHueAndSaturationFields(hue, saturation),
    );
    await _readQuiet(endpoint, ClusterId.colorControl, attributeCurrentHue);
    await _readQuiet(
      endpoint,
      ClusterId.colorControl,
      attributeCurrentSaturation,
    );
  }

  static TlvElement moveToColorFields(
    int x,
    int y, {
    int transitionTime = 0,
    bool executeIfOff = true,
  }) {
    final options = executeIfOff
        ? ColorTemperatureControl.optionExecuteIfOff
        : 0;
    return TlvElement.struct([
      TlvElement.uint(x.clamp(0, 65279), tag: 0),
      TlvElement.uint(y.clamp(0, 65279), tag: 1),
      TlvElement.uint(transitionTime, tag: 2),
      TlvElement.uint(options, tag: 3),
      TlvElement.uint(options, tag: 4),
    ]);
  }

  static Future<void> moveToColor(
    MatterEndpointApi endpoint, {
    required int x,
    required int y,
  }) async {
    await endpoint.invoke(
      ClusterId.colorControl,
      commandMoveToColor,
      fields: moveToColorFields(x, y),
    );
    await _readQuiet(endpoint, ClusterId.colorControl, attributeCurrentX);
    await _readQuiet(endpoint, ClusterId.colorControl, attributeCurrentY);
  }
}

/// 测量类簇的读数换算。各簇的 `MeasuredValue` 都是属性 0。
abstract final class MatterMeasurements {
  static const int attributeMeasuredValue = 0x0000;

  /// 温度（℃）：属性值的单位是 0.01 ℃。
  static double? temperature(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.temperatureMeasurement,
      attributeMeasuredValue,
    );
    return raw == null ? null : raw / 100;
  }

  /// 相对湿度（%）：属性值的单位是 0.01 %。
  static double? humidity(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.relativeHumidityMeasurement,
      attributeMeasuredValue,
    );
    return raw == null ? null : raw / 100;
  }

  /// 照度（lx）：属性值是 `10000 × log10(lx) + 1`，0 表示低于量程。
  static double? illuminance(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.illuminanceMeasurement,
      attributeMeasuredValue,
    );
    if (raw == null) return null;
    if (raw == 0) return 0;
    return math.pow(10, (raw - 1) / 10000).toDouble();
  }

  /// 气压（hPa）：属性值的单位是 0.1 kPa，也就是 1 hPa。
  static double? pressure(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.pressureMeasurement,
      attributeMeasuredValue,
    );
    return raw?.toDouble();
  }

  /// 门磁等布尔状态（Boolean State 簇的 StateValue）：true 表示闭合 / 接触。
  static bool? contact(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(ClusterId.booleanState, 0x0000);

  /// 有没有人（Occupancy Sensing 簇的 Occupancy，位 0）。
  static bool? occupied(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(ClusterId.occupancySensing, 0x0000);
    return raw == null ? null : raw & 0x01 != 0;
  }

  /// 流量（m³/h）。MeasuredValue 的单位是 10 m³/h（Flow Measurement 簇）。
  static double? flow(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.flowMeasurement,
      attributeMeasuredValue,
    );
    return raw == null ? null : raw * 10;
  }

  /// 空气质量指数（Air Quality 簇的 AirQuality）：0 未知，1 优 … 6 极差。
  static int? airQuality(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.airQuality, 0x0000);

  /// 浓度测量簇的 MeasuredValue（单精度浮点）。还没有读到、或设备报告未知时为 null。
  static double? concentration(MatterEndpointApi endpoint, int cluster) {
    final element = endpoint.attribute(cluster, attributeMeasuredValue);
    if (element == null || element.type == TlvType.nil) return null;
    if (element.type == TlvType.float32 || element.type == TlvType.float64) {
      return element.asDouble;
    }
    return element.asIntOrNull?.toDouble();
  }

  /// 浓度的单位（MeasurementUnit，属性 8）。不认识时返回 null，调用方用这类测量的缺省单位。
  static String? concentrationUnit(MatterEndpointApi endpoint, int cluster) {
    final raw = endpoint.intAttribute(cluster, 0x0008);
    return const <int, String>{
      0: 'ppm',
      1: 'ppb',
      2: 'ppt',
      3: 'mg/m³',
      4: 'µg/m³',
      5: 'ng/m³',
      6: '/m³',
      7: 'Bq/m³',
    }[raw];
  }

  /// 浓度等级（LevelValue，属性 0x000A）：0 未知，1 低，2 中，3 高，4 严重。
  static int? concentrationLevel(MatterEndpointApi endpoint, int cluster) =>
      endpoint.intAttribute(cluster, 0x000a);

  /// 规范里的 10 种浓度测量簇及其标签与缺省单位。
  static const List<({int cluster, String label, String defaultUnit})>
  concentrationClusters = [
    (
      cluster: ClusterId.carbonDioxideConcentration,
      label: 'CO₂',
      defaultUnit: 'ppm',
    ),
    (
      cluster: ClusterId.pm25Concentration,
      label: 'PM2.5',
      defaultUnit: 'µg/m³',
    ),
    (cluster: ClusterId.pm1Concentration, label: 'PM1', defaultUnit: 'µg/m³'),
    (cluster: ClusterId.pm10Concentration, label: 'PM10', defaultUnit: 'µg/m³'),
    (
      cluster: ClusterId.totalVolatileOrganicCompoundsConcentration,
      label: 'TVOC',
      defaultUnit: 'ppb',
    ),
    (
      cluster: ClusterId.carbonMonoxideConcentration,
      label: 'CO',
      defaultUnit: 'ppm',
    ),
    (
      cluster: ClusterId.nitrogenDioxideConcentration,
      label: 'NO₂',
      defaultUnit: 'ppb',
    ),
    (cluster: ClusterId.ozoneConcentration, label: 'O₃', defaultUnit: 'ppb'),
    (
      cluster: ClusterId.formaldehydeConcentration,
      label: 'HCHO',
      defaultUnit: 'µg/m³',
    ),
    (
      cluster: ClusterId.radonConcentration,
      label: 'Radon',
      defaultUnit: 'Bq/m³',
    ),
  ];

  /// 土壤含水量（%）。Soil Measurement 簇的 SoilMoistureMeasuredValue。
  static int? soilMoisture(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.soilMeasurement, 0x0001);
}

/// Door Lock 簇（0x0101）。LockDoor / UnlockDoor / UnboltDoor 规范要求限时交互。
abstract final class DoorLockControl {
  static const int attributeLockState = 0x0000;
  static const int attributeActuatorEnabled = 0x0002;
  static const int attributeDoorState = 0x0003;

  static const int commandLock = 0x00;
  static const int commandUnlock = 0x01;
  static const int commandUnbolt = 0x27;

  static const int featureUnbolting = 0x1000;

  static const int stateNotFullyLocked = 0;
  static const int stateLocked = 1;
  static const int stateUnlocked = 2;
  static const int stateUnlatched = 3;

  static const int doorOpen = 0;
  static const int doorClosed = 1;
  static const int doorJammed = 2;
  static const int doorForcedOpen = 3;
  static const int doorUnspecifiedError = 4;
  static const int doorAjar = 5;

  /// 规范要求的限时窗口。太短时设备还没执行完交互就过期。
  static const Duration timedWindow = Duration(seconds: 5);

  static int? lockState(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.doorLock, attributeLockState);

  static int? doorState(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.doorLock, attributeDoorState);

  /// 执行器被禁用（例如门开着、不允许远程上锁）时为 false；还没读到时按可用处理。
  static bool actuatorEnabled(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(ClusterId.doorLock, attributeActuatorEnabled) ??
      true;

  static bool unboltSupported(MatterEndpointApi endpoint) {
    final features = endpoint.intAttribute(
      ClusterId.doorLock,
      GlobalAttribute.featureMap,
    );
    return features != null && features & featureUnbolting != 0;
  }

  static Future<void> setLocked(MatterEndpointApi endpoint, bool locked) async {
    await endpoint.invoke(
      ClusterId.doorLock,
      locked ? commandLock : commandUnlock,
      timed: timedWindow,
    );
    await endpoint.read(ClusterId.doorLock, attributeLockState);
  }

  static Future<void> unbolt(MatterEndpointApi endpoint) async {
    await endpoint.invoke(
      ClusterId.doorLock,
      commandUnbolt,
      timed: timedWindow,
    );
    await endpoint.read(ClusterId.doorLock, attributeLockState);
  }
}

/// Window Covering 簇（0x0102）的升降与翻转部分。位置 0 是全开，10000（百分之一）是全关。
abstract final class WindowCoveringControl {
  static const int attributeCurrentPositionLiftPercentage = 0x0008;
  static const int attributeCurrentPositionTiltPercentage = 0x0009;
  static const int attributeCurrentPositionLiftPercent100ths = 0x000e;
  static const int attributeCurrentPositionTiltPercent100ths = 0x000f;

  static const int commandUpOrOpen = 0x00;
  static const int commandDownOrClose = 0x01;
  static const int commandStop = 0x02;
  static const int commandGoToLiftPercentage = 0x05;
  static const int commandGoToTiltPercentage = 0x08;

  static const int featureLift = 0x01;
  static const int featureTilt = 0x02;
  static const int featurePositionAwareLift = 0x04;
  static const int featurePositionAwareTilt = 0x10;

  static bool liftSupported(MatterEndpointApi endpoint) {
    final features = endpoint.intAttribute(
      ClusterId.windowCovering,
      GlobalAttribute.featureMap,
    );
    return features == null || features & featureLift != 0;
  }

  static bool tiltSupported(MatterEndpointApi endpoint) {
    final features = endpoint.intAttribute(
      ClusterId.windowCovering,
      GlobalAttribute.featureMap,
    );
    return features != null && features & featureTilt != 0;
  }

  /// 打开的程度（0 全关，100 全开）。两种精度的属性取得到的那一个。
  static int? openPercent(MatterEndpointApi endpoint) {
    final fine = endpoint.intAttribute(
      ClusterId.windowCovering,
      attributeCurrentPositionLiftPercent100ths,
    );
    if (fine != null) return (100 - (fine / 100).round()).clamp(0, 100);
    final coarse = endpoint.intAttribute(
      ClusterId.windowCovering,
      attributeCurrentPositionLiftPercentage,
    );
    if (coarse == null) return null;
    return (100 - coarse).clamp(0, 100);
  }

  /// 翻转打开的程度（0 全关，100 全开）。
  static int? tiltOpenPercent(MatterEndpointApi endpoint) {
    final fine = endpoint.intAttribute(
      ClusterId.windowCovering,
      attributeCurrentPositionTiltPercent100ths,
    );
    if (fine != null) return (100 - (fine / 100).round()).clamp(0, 100);
    final coarse = endpoint.intAttribute(
      ClusterId.windowCovering,
      attributeCurrentPositionTiltPercentage,
    );
    if (coarse == null) return null;
    return (100 - coarse).clamp(0, 100);
  }

  static TlvElement goToLiftFields(int openPercent) {
    final closed = (100 - openPercent.clamp(0, 100)) * 100;
    return TlvElement.struct([TlvElement.uint(closed, tag: 0)]);
  }

  static TlvElement goToTiltFields(int openPercent) {
    final closed = (100 - openPercent.clamp(0, 100)) * 100;
    return TlvElement.struct([TlvElement.uint(closed, tag: 0)]);
  }

  static Future<void> invoke(
    MatterEndpointApi endpoint,
    int command, {
    TlvElement? fields,
  }) async {
    await endpoint.invoke(ClusterId.windowCovering, command, fields: fields);
    if (liftSupported(endpoint)) {
      await _readQuiet(
        endpoint,
        ClusterId.windowCovering,
        attributeCurrentPositionLiftPercent100ths,
      );
    }
    if (tiltSupported(endpoint)) {
      await _readQuiet(
        endpoint,
        ClusterId.windowCovering,
        attributeCurrentPositionTiltPercent100ths,
      );
    }
  }

  static Future<void> open(MatterEndpointApi endpoint) =>
      invoke(endpoint, commandUpOrOpen);

  static Future<void> close(MatterEndpointApi endpoint) =>
      invoke(endpoint, commandDownOrClose);

  static Future<void> stop(MatterEndpointApi endpoint) =>
      invoke(endpoint, commandStop);

  static Future<void> moveTo(MatterEndpointApi endpoint, int openPercent) =>
      invoke(
        endpoint,
        commandGoToLiftPercentage,
        fields: goToLiftFields(openPercent),
      );

  static Future<void> moveTiltTo(MatterEndpointApi endpoint, int openPercent) =>
      invoke(
        endpoint,
        commandGoToTiltPercentage,
        fields: goToTiltFields(openPercent),
      );
}

/// Thermostat 簇（0x0201）。温度的单位都是 0.01 ℃。
abstract final class ThermostatControl {
  static const int attributeLocalTemperature = 0x0000;
  static const int attributeOutdoorTemperature = 0x0001;
  static const int attributeOccupiedCoolingSetpoint = 0x0011;
  static const int attributeOccupiedHeatingSetpoint = 0x0012;
  static const int attributeMinHeatSetpointLimit = 0x0015;
  static const int attributeMaxHeatSetpointLimit = 0x0016;
  static const int attributeMinCoolSetpointLimit = 0x0017;
  static const int attributeMaxCoolSetpointLimit = 0x0018;
  static const int attributeSystemMode = 0x001c;
  static const int attributeRunningMode = 0x001e;

  static const int featureHeating = 0x01;
  static const int featureCooling = 0x02;
  static const int featureAuto = 0x20;

  static const int modeOff = 0;
  static const int modeAuto = 1;
  static const int modeCool = 3;
  static const int modeHeat = 4;
  static const int modeEmergencyHeat = 5;
  static const int modePrecooling = 6;
  static const int modeFanOnly = 7;
  static const int modeDry = 8;
  static const int modeSleep = 9;

  /// 设备没有给出范围时的取值范围：7–30 ℃。
  static const int defaultMin = 700;
  static const int defaultMax = 3000;

  static int? _features(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.thermostat, GlobalAttribute.featureMap);

  /// 设备声明了这项能力。FeatureMap 还没读到时，制热和制冷按有处理
  /// （绝大多数恒温器至少有其中一项），自动模式按没有处理。
  static bool supports(MatterEndpointApi endpoint, int feature) {
    final features = _features(endpoint);
    if (features == null) return feature != featureAuto;
    return features & feature != 0;
  }

  static double? localTemperature(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.thermostat,
      attributeLocalTemperature,
    );
    return raw == null ? null : raw / 100;
  }

  static double? outdoorTemperature(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.thermostat,
      attributeOutdoorTemperature,
    );
    return raw == null ? null : raw / 100;
  }

  static int? systemMode(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.thermostat, attributeSystemMode);

  static int? runningMode(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.thermostat, attributeRunningMode);

  static int? heatingSetpoint(MatterEndpointApi endpoint) => endpoint
      .intAttribute(ClusterId.thermostat, attributeOccupiedHeatingSetpoint);

  static int? coolingSetpoint(MatterEndpointApi endpoint) => endpoint
      .intAttribute(ClusterId.thermostat, attributeOccupiedCoolingSetpoint);

  /// 设定温度的取值范围。设备给的范围不合理时用缺省范围。
  static (int, int) range(MatterEndpointApi endpoint, {required bool heating}) {
    final min = endpoint.intAttribute(
      ClusterId.thermostat,
      heating ? attributeMinHeatSetpointLimit : attributeMinCoolSetpointLimit,
    );
    final max = endpoint.intAttribute(
      ClusterId.thermostat,
      heating ? attributeMaxHeatSetpointLimit : attributeMaxCoolSetpointLimit,
    );
    if (min == null || max == null || max <= min) {
      return (defaultMin, defaultMax);
    }
    return (min, max);
  }

  static String format(int raw) {
    final text = (raw / 100).toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  static Future<void> _write(
    MatterEndpointApi endpoint,
    int attribute,
    TlvElement value,
  ) async {
    await endpoint.write(ClusterId.thermostat, attribute, value);
    await endpoint.read(ClusterId.thermostat, attribute);
  }

  static Future<void> setMode(MatterEndpointApi endpoint, int mode) async {
    await _write(endpoint, attributeSystemMode, TlvElement.uint(mode));
    // 离开“关”之后设备可能才填上目标温度。不读回来，温度条还是空的。
    await _readQuiet(
      endpoint,
      ClusterId.thermostat,
      attributeOccupiedHeatingSetpoint,
    );
    await _readQuiet(
      endpoint,
      ClusterId.thermostat,
      attributeOccupiedCoolingSetpoint,
    );
  }

  static Future<void> setHeating(MatterEndpointApi endpoint, int raw) {
    final (min, max) = range(endpoint, heating: true);
    return _write(
      endpoint,
      attributeOccupiedHeatingSetpoint,
      TlvElement.sint(raw.clamp(min, max)),
    );
  }

  static Future<void> setCooling(MatterEndpointApi endpoint, int raw) {
    final (min, max) = range(endpoint, heating: false);
    return _write(
      endpoint,
      attributeOccupiedCoolingSetpoint,
      TlvElement.sint(raw.clamp(min, max)),
    );
  }
}

/// Fan Control 簇（0x0202）。
abstract final class FanSpeedControl {
  static const int attributeFanMode = 0x0000;
  static const int attributeFanModeSequence = 0x0001;
  static const int attributePercentSetting = 0x0002;
  static const int attributePercentCurrent = 0x0003;
  static const int attributeSpeedMax = 0x0004;
  static const int attributeSpeedSetting = 0x0005;
  static const int attributeRockSupport = 0x0007;
  static const int attributeRockSetting = 0x0008;
  static const int attributeWindSupport = 0x0009;
  static const int attributeWindSetting = 0x000a;
  static const int attributeAirflowDirection = 0x000b;

  static const int featureMultiSpeed = 0x01;
  static const int featureAuto = 0x02;
  static const int featureRocking = 0x04;
  static const int featureWind = 0x08;
  static const int featureStep = 0x10;
  static const int featureAirflowDirection = 0x20;

  static const int directionForward = 0;
  static const int directionReverse = 1;

  static const int modeOff = 0;
  static const int modeLow = 1;
  static const int modeMedium = 2;
  static const int modeHigh = 3;
  static const int modeOn = 4;
  static const int modeAuto = 5;

  static bool supports(MatterEndpointApi endpoint, int feature) {
    final features = endpoint.intAttribute(
      ClusterId.fanControl,
      GlobalAttribute.featureMap,
    );
    return features != null && features & feature != 0;
  }

  static int? airflowDirection(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.fanControl, attributeAirflowDirection);

  static Future<void> setAirflowDirection(
    MatterEndpointApi endpoint,
    int direction,
  ) => _write(endpoint, attributeAirflowDirection, TlvElement.uint(direction));

  static int? rockSetting(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.fanControl, attributeRockSetting);

  static int? rockSupport(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.fanControl, attributeRockSupport);

  static Future<void> setRockSetting(MatterEndpointApi endpoint, int mask) =>
      _write(endpoint, attributeRockSetting, TlvElement.uint(mask));

  static int? windSetting(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.fanControl, attributeWindSetting);

  static int? windSupport(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.fanControl, attributeWindSupport);

  static Future<void> setWindSetting(MatterEndpointApi endpoint, int mask) =>
      _write(endpoint, attributeWindSetting, TlvElement.uint(mask));

  /// FanModeSequence 决定这台风扇提供哪些挡位（规范里的六种序列）。
  static List<int> modes(MatterEndpointApi endpoint) {
    final sequence = endpoint.intAttribute(
      ClusterId.fanControl,
      attributeFanModeSequence,
    );
    return switch (sequence) {
      1 => const [modeOff, modeLow, modeHigh],
      2 => const [modeOff, modeLow, modeMedium, modeHigh, modeAuto],
      3 => const [modeOff, modeLow, modeHigh, modeAuto],
      4 => const [modeOff, modeOn, modeAuto],
      5 => const [modeOff, modeOn],
      _ => const [modeOff, modeLow, modeMedium, modeHigh],
    };
  }

  static int? mode(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.fanControl, attributeFanMode);

  static int? percent(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.fanControl, attributePercentSetting);

  static Future<void> _write(
    MatterEndpointApi endpoint,
    int attribute,
    TlvElement value,
  ) async {
    await endpoint.write(ClusterId.fanControl, attribute, value);
    await endpoint.read(ClusterId.fanControl, attribute);
  }

  static Future<void> setMode(MatterEndpointApi endpoint, int mode) async {
    await _write(endpoint, attributeFanMode, TlvElement.uint(mode));
    // 挡位会改百分比。不读回来的话，风速条还停在空值上。
    await _readQuiet(endpoint, ClusterId.fanControl, attributePercentSetting);
  }

  static Future<void> setPercent(MatterEndpointApi endpoint, int percent) =>
      _write(
        endpoint,
        attributePercentSetting,
        TlvElement.uint(percent.clamp(0, 100)),
      );
}

/// Smoke CO Alarm 簇（0x005C）。
abstract final class SmokeAlarmControl {
  static const int attributeExpressedState = 0x0000;
  static const int attributeSmokeState = 0x0001;
  static const int attributeCoState = 0x0002;
  static const int attributeBatteryAlert = 0x0003;

  static const int commandSelfTest = 0x00;

  static const int expressedNormal = 0;
  static const int expressedSmoke = 1;
  static const int expressedCo = 2;
  static const int expressedBattery = 3;
  static const int expressedTesting = 4;
  static const int expressedFault = 5;
  static const int expressedEndOfService = 6;

  /// 报警等级：0 正常，1 预警，2 严重。
  static const int levelNormal = 0;
  static const int levelWarning = 1;
  static const int levelCritical = 2;

  static int? expressedState(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.smokeCoAlarm, attributeExpressedState);

  static int? smokeState(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.smokeCoAlarm, attributeSmokeState);

  static int? coState(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.smokeCoAlarm, attributeCoState);

  static int? batteryAlert(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.smokeCoAlarm, attributeBatteryAlert);

  static Future<void> selfTest(MatterEndpointApi endpoint) async {
    await endpoint.invoke(ClusterId.smokeCoAlarm, commandSelfTest);
    await endpoint.read(ClusterId.smokeCoAlarm, attributeExpressedState);
  }
}

/// Switch 簇（0x003B）：按键的当前位置，只读。
abstract final class SwitchPosition {
  static const int attributeNumberOfPositions = 0x0000;
  static const int attributeCurrentPosition = 0x0001;

  static int? positions(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.switchCluster,
    attributeNumberOfPositions,
  );

  /// 从 1 起计的当前位置；还没有读到时为 null。
  static int? current(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.switchCluster,
      attributeCurrentPosition,
    );
    return raw == null ? null : raw + 1;
  }
}

/// RVC Operational State 簇（0x0061）：扫地机器人的运行状态与暂停、继续、回充。
abstract final class VacuumControl {
  static const int attributeOperationalState = 0x0004;

  static const int commandPause = 0x00;
  static const int commandResume = 0x03;
  static const int commandGoHome = 0x80;

  static const int stateStopped = 0;
  static const int stateRunning = 1;
  static const int statePaused = 2;
  static const int stateError = 3;
  static const int stateSeekingCharger = 64;
  static const int stateCharging = 65;
  static const int stateDocked = 66;

  static int? state(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.rvcOperationalState,
    attributeOperationalState,
  );

  static Future<void> invoke(MatterEndpointApi endpoint, int command) async {
    await endpoint.invoke(ClusterId.rvcOperationalState, command);
    await endpoint.read(
      ClusterId.rvcOperationalState,
      attributeOperationalState,
    );
  }
}

/// Valve Configuration and Control 簇（0x0081）。
abstract final class ValveControl {
  static const int attributeCurrentState = 0x0004;
  static const int attributeCurrentLevel = 0x0006;

  static const int commandOpen = 0x00;
  static const int commandClose = 0x01;

  static const int stateClosed = 0;
  static const int stateOpen = 1;
  static const int stateTransitioning = 2;

  /// FeatureMap 里“可以按百分比开”的那一位。
  static const int featureLevel = 0x02;

  static int? state(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.valveConfigurationAndControl,
    attributeCurrentState,
  );

  static int? level(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.valveConfigurationAndControl,
    attributeCurrentLevel,
  );

  static bool levelSupported(MatterEndpointApi endpoint) {
    final features = endpoint.intAttribute(
      ClusterId.valveConfigurationAndControl,
      GlobalAttribute.featureMap,
    );
    return features != null && features & featureLevel != 0;
  }

  static Future<void> _invoke(
    MatterEndpointApi endpoint,
    int command, {
    TlvElement? fields,
  }) async {
    await endpoint.invoke(
      ClusterId.valveConfigurationAndControl,
      command,
      fields: fields,
    );
    await endpoint.read(
      ClusterId.valveConfigurationAndControl,
      attributeCurrentState,
    );
    if (levelSupported(endpoint)) {
      await _readQuiet(
        endpoint,
        ClusterId.valveConfigurationAndControl,
        attributeCurrentLevel,
      );
    }
  }

  static Future<void> open(MatterEndpointApi endpoint) =>
      _invoke(endpoint, commandOpen);

  static Future<void> close(MatterEndpointApi endpoint) =>
      _invoke(endpoint, commandClose);

  /// Open 命令的 TargetLevel（0–100）。不带打开时长。
  static TlvElement openLevelFields(int level) =>
      TlvElement.struct([TlvElement.uint(level.clamp(0, 100), tag: 1)]);

  static Future<void> openTo(MatterEndpointApi endpoint, int level) =>
      _invoke(endpoint, commandOpen, fields: openLevelFields(level));
}

/// Pump Configuration and Control 簇（0x0200）。开停走 On/Off，挡位写 OperationMode。
abstract final class PumpControl {
  static const int attributeSpeed = 0x0014;
  static const int attributeOperationMode = 0x0020;

  static const int modeNormal = 0;
  static const int modeMinimum = 1;
  static const int modeMaximum = 2;
  static const int modeLocal = 3;

  static int? mode(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.pumpConfigurationAndControl,
    attributeOperationMode,
  );

  static int? speed(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.pumpConfigurationAndControl,
    attributeSpeed,
  );

  static Future<void> setMode(MatterEndpointApi endpoint, int mode) async {
    await endpoint.write(
      ClusterId.pumpConfigurationAndControl,
      attributeOperationMode,
      TlvElement.uint(mode),
    );
    await endpoint.read(
      ClusterId.pumpConfigurationAndControl,
      attributeOperationMode,
    );
  }
}

/// Temperature Control 簇（0x0056）：冰箱、酒柜、烤箱等温控设备的目标温度或温度档位。
abstract final class CabinetControl {
  static const int attributeTemperatureSetpoint = 0x0000;
  static const int attributeMinTemperature = 0x0001;
  static const int attributeMaxTemperature = 0x0002;
  static const int attributeStep = 0x0003;
  static const int attributeSelectedTemperatureLevel = 0x0004;
  static const int attributeSupportedTemperatureLevels = 0x0005;

  static const int commandSetTemperature = 0x00;

  static const int featureTemperatureNumber = 0x01;
  static const int featureTemperatureLevel = 0x02;

  static const int defaultMin = 0;
  static const int defaultMax = 3000;

  static bool supportsNumber(MatterEndpointApi endpoint) {
    final features = endpoint.intAttribute(
      ClusterId.temperatureControl,
      GlobalAttribute.featureMap,
    );
    return features == null || features & featureTemperatureNumber != 0;
  }

  static bool supportsLevel(MatterEndpointApi endpoint) {
    final features = endpoint.intAttribute(
      ClusterId.temperatureControl,
      GlobalAttribute.featureMap,
    );
    return features != null && features & featureTemperatureLevel != 0;
  }

  static int? setpoint(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.temperatureControl,
    attributeTemperatureSetpoint,
  );

  static int? selectedLevel(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(
        ClusterId.temperatureControl,
        attributeSelectedTemperatureLevel,
      );

  static List<String> supportedLevels(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.temperatureControl,
      attributeSupportedTemperatureLevels,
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

  static (int, int) range(MatterEndpointApi endpoint) {
    final min = endpoint.intAttribute(
      ClusterId.temperatureControl,
      attributeMinTemperature,
    );
    final max = endpoint.intAttribute(
      ClusterId.temperatureControl,
      attributeMaxTemperature,
    );
    if (min == null || max == null || max <= min) {
      return (defaultMin, defaultMax);
    }
    return (min, max);
  }

  static TlvElement setTemperatureFields(int raw) =>
      TlvElement.struct([TlvElement.sint(raw, tag: 0)]);

  static TlvElement setTemperatureLevelFields(int levelIndex) =>
      TlvElement.struct([TlvElement.uint(levelIndex, tag: 1)]);

  static Future<void> setTemperature(
    MatterEndpointApi endpoint,
    int raw,
  ) async {
    final (min, max) = range(endpoint);
    await endpoint.invoke(
      ClusterId.temperatureControl,
      commandSetTemperature,
      fields: setTemperatureFields(raw.clamp(min, max)),
    );
    await endpoint.read(
      ClusterId.temperatureControl,
      attributeTemperatureSetpoint,
    );
  }

  static Future<void> setTemperatureLevel(
    MatterEndpointApi endpoint,
    int levelIndex,
  ) async {
    await endpoint.invoke(
      ClusterId.temperatureControl,
      commandSetTemperature,
      fields: setTemperatureLevelFields(levelIndex),
    );
    await endpoint.read(
      ClusterId.temperatureControl,
      attributeSelectedTemperatureLevel,
    );
  }
}

/// Operational State 簇（0x0060）：洗碗机、洗衣机、烘干机的运行状态。
abstract final class ApplianceControl {
  static const int attributeOperationalState = 0x0004;

  static const int commandPause = 0x00;
  static const int commandStop = 0x01;
  static const int commandStart = 0x02;
  static const int commandResume = 0x03;

  static const int stateStopped = 0;
  static const int stateRunning = 1;
  static const int statePaused = 2;
  static const int stateError = 3;

  static int? state(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.operationalState,
    attributeOperationalState,
  );

  static Future<void> invoke(MatterEndpointApi endpoint, int command) async {
    await endpoint.invoke(ClusterId.operationalState, command);
    await endpoint.read(ClusterId.operationalState, attributeOperationalState);
  }
}

/// Microwave Oven Control 簇（0x005F）。
abstract final class MicrowaveControl {
  static const int attributeCookTime = 0x0000;
  static const int attributeMaxCookTime = 0x0001;
  static const int attributePowerSetting = 0x0002;
  static const int attributeMinPower = 0x0003;
  static const int attributeMaxPower = 0x0004;
  static const int attributePowerStep = 0x0005;
  static const int attributeSupportedWatts = 0x0006;
  static const int attributeSelectedWattIndex = 0x0007;

  static const int commandSetCookingParameters = 0x00;
  static const int commandAddMoreTime = 0x01;

  static int? cookTime(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.microwaveOvenControl, attributeCookTime);

  static int maxCookTime(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.microwaveOvenControl,
      attributeMaxCookTime,
    );
    return raw != null && raw > 0 ? raw : 600;
  }

  static int? power(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.microwaveOvenControl,
    attributePowerSetting,
  );

  static (int, int) powerRange(MatterEndpointApi endpoint) {
    final min =
        endpoint.intAttribute(
          ClusterId.microwaveOvenControl,
          attributeMinPower,
        ) ??
        1;
    final max =
        endpoint.intAttribute(
          ClusterId.microwaveOvenControl,
          attributeMaxPower,
        ) ??
        10;
    return max > min ? (min, max) : (1, 10);
  }

  static List<int> supportedWatts(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.microwaveOvenControl,
      attributeSupportedWatts,
    );
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    return [for (final item in element.children) ?item.asIntOrNull];
  }

  static int? selectedWattIndex(MatterEndpointApi endpoint) => endpoint
      .intAttribute(ClusterId.microwaveOvenControl, attributeSelectedWattIndex);

  /// `SetCookingParameters`：时间（秒，标签 1）、功率（标签 2）、设完就启动（标签 4）。
  static TlvElement startFields(int seconds, int power) => TlvElement.struct([
    TlvElement.uint(seconds.clamp(0, 0xffffffff), tag: 1),
    TlvElement.uint(power.clamp(0, 100), tag: 2),
    const TlvElement.boolean(true, tag: 4),
  ]);

  /// `SetCookingParameters`（瓦数模式）：时间（标签 1）、瓦数下标（标签 3）、设完就启动（标签 4）。
  static TlvElement startWattFields(int seconds, int wattIndex) =>
      TlvElement.struct([
        TlvElement.uint(seconds.clamp(0, 0xffffffff), tag: 1),
        TlvElement.uint(wattIndex.clamp(0, 255), tag: 3),
        const TlvElement.boolean(true, tag: 4),
      ]);

  static TlvElement addMoreTimeFields(int seconds) => TlvElement.struct([
    TlvElement.uint(seconds.clamp(1, 0xffffffff), tag: 0),
  ]);

  static Future<void> start(
    MatterEndpointApi endpoint, {
    required int seconds,
    required int power,
  }) async {
    await endpoint.invoke(
      ClusterId.microwaveOvenControl,
      commandSetCookingParameters,
      fields: startFields(seconds, power),
    );
    await endpoint.read(ClusterId.microwaveOvenControl, attributeCookTime);
    await _readQuiet(
      endpoint,
      ClusterId.microwaveOvenControl,
      attributePowerSetting,
    );
    await _readQuiet(
      endpoint,
      ClusterId.operationalState,
      ApplianceControl.attributeOperationalState,
    );
  }

  static Future<void> startWithWattIndex(
    MatterEndpointApi endpoint, {
    required int seconds,
    required int wattIndex,
  }) async {
    await endpoint.invoke(
      ClusterId.microwaveOvenControl,
      commandSetCookingParameters,
      fields: startWattFields(seconds, wattIndex),
    );
    await endpoint.read(ClusterId.microwaveOvenControl, attributeCookTime);
    await _readQuiet(
      endpoint,
      ClusterId.microwaveOvenControl,
      attributeSelectedWattIndex,
    );
    await _readQuiet(
      endpoint,
      ClusterId.operationalState,
      ApplianceControl.attributeOperationalState,
    );
  }

  static Future<void> addMoreTime(
    MatterEndpointApi endpoint,
    int seconds,
  ) async {
    await endpoint.invoke(
      ClusterId.microwaveOvenControl,
      commandAddMoreTime,
      fields: addMoreTimeFields(seconds),
    );
    await _readQuiet(
      endpoint,
      ClusterId.microwaveOvenControl,
      attributeCookTime,
    );
  }
}

/// Chime 簇（0x0556）。
abstract final class ChimeControl {
  static const int attributeInstalledChimeSounds = 0x0000;
  static const int attributeSelectedChime = 0x0001;
  static const int attributeEnabled = 0x0002;

  static const int commandPlay = 0x00;

  static int? selected(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.chime, attributeSelectedChime);

  static bool? enabled(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(ClusterId.chime, attributeEnabled);

  /// 已安装的铃声列表：`(铃声 id, 名称)`。
  static List<(int, String)> sounds(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.chime,
      attributeInstalledChimeSounds,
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
      final rawName = item[1]?.value;
      final name = rawName is String && rawName.isNotEmpty ? rawName : '#$id';
      result.add((id, name));
    }
    return result;
  }

  static Future<void> setEnabled(
    MatterEndpointApi endpoint,
    bool enabled,
  ) async {
    await endpoint.write(
      ClusterId.chime,
      attributeEnabled,
      TlvElement.boolean(enabled),
    );
    await endpoint.read(ClusterId.chime, attributeEnabled);
  }

  static Future<void> select(MatterEndpointApi endpoint, int chimeId) async {
    await endpoint.write(
      ClusterId.chime,
      attributeSelectedChime,
      TlvElement.uint(chimeId),
    );
    await endpoint.read(ClusterId.chime, attributeSelectedChime);
  }

  static TlvElement playFields(int chimeId) =>
      TlvElement.struct([TlvElement.uint(chimeId, tag: 0)]);

  static Future<void> play(MatterEndpointApi endpoint, {int? chimeId}) async {
    final id = chimeId ?? selected(endpoint) ?? 0;
    await endpoint.invoke(ClusterId.chime, commandPlay, fields: playFields(id));
    await _readQuiet(endpoint, ClusterId.chime, attributeSelectedChime);
  }
}

/// Mode Select 簇（0x0050）。supportedModes 是一组 `{0: 名字, 1: 模式号}`。
abstract final class ModeSelectControl {
  static const int attributeSupportedModes = 0x0002;
  static const int attributeCurrentMode = 0x0003;
  static const int commandChangeToMode = 0x00;

  static int? current(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.modeSelect, attributeCurrentMode);

  /// 设备提供的模式：`(模式号, 名字)`。解析不了的项跳过。
  static List<(int, String)> modes(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.modeSelect,
      attributeSupportedModes,
    );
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

  static Future<void> changeTo(MatterEndpointApi endpoint, int mode) async {
    await endpoint.invoke(
      ClusterId.modeSelect,
      commandChangeToMode,
      fields: changeFields(mode),
    );
    await endpoint.read(ClusterId.modeSelect, attributeCurrentMode);
  }
}

/// Electrical Power / Energy Measurement：只读。功率是 mW，电压是 mV，电流是 mA，频率是 mHz，电量是 mWh。
abstract final class MeterReadings {
  static const int attributeVoltage = 0x0004;
  static const int attributeActiveCurrent = 0x0005;
  static const int attributeActivePower = 0x0008;
  static const int attributeApparentPower = 0x000a;
  static const int attributeFrequency = 0x000e;
  static const int attributePowerFactor = 0x0011;
  static const int attributeCumulativeEnergyImported = 0x0001;
  static const int attributeCumulativeEnergyExported = 0x0002;

  static double? _scaled(int? raw, double divisor) =>
      raw == null ? null : raw / divisor;

  /// 有功功率（W）。
  static double? watts(MatterEndpointApi endpoint) => _scaled(
    endpoint.intAttribute(
      ClusterId.electricalPowerMeasurement,
      attributeActivePower,
    ),
    1000,
  );

  /// 电压（V）。
  static double? volts(MatterEndpointApi endpoint) => _scaled(
    endpoint.intAttribute(
      ClusterId.electricalPowerMeasurement,
      attributeVoltage,
    ),
    1000,
  );

  /// 电流（A）。
  static double? amps(MatterEndpointApi endpoint) => _scaled(
    endpoint.intAttribute(
      ClusterId.electricalPowerMeasurement,
      attributeActiveCurrent,
    ),
    1000,
  );

  /// 视在功率（VA）。
  static double? apparentVoltAmps(MatterEndpointApi endpoint) => _scaled(
    endpoint.intAttribute(
      ClusterId.electricalPowerMeasurement,
      attributeApparentPower,
    ),
    1000,
  );

  /// 频率（Hz）。
  static double? hertz(MatterEndpointApi endpoint) => _scaled(
    endpoint.intAttribute(
      ClusterId.electricalPowerMeasurement,
      attributeFrequency,
    ),
    1000,
  );

  /// 功率因数（%）。属性单位是 0.01%。
  static double? powerFactorPercent(MatterEndpointApi endpoint) => _scaled(
    endpoint.intAttribute(
      ClusterId.electricalPowerMeasurement,
      attributePowerFactor,
    ),
    100,
  );

  static double? _energyStructWattHours(
    MatterEndpointApi endpoint,
    int attribute,
  ) {
    final element = endpoint.attribute(
      ClusterId.electricalEnergyMeasurement,
      attribute,
    );
    if (element == null || element.type != TlvType.struct) return null;
    int? raw;
    for (final field in element.children) {
      if (field.tag == 0) raw = field.asIntOrNull;
    }
    return _scaled(raw, 1000);
  }

  /// 累计输入电量（Wh）。结构里标签 0 是以 mWh 计的能量。
  static double? importedWattHours(MatterEndpointApi endpoint) =>
      _energyStructWattHours(endpoint, attributeCumulativeEnergyImported);

  /// 累计输出电量（Wh）。
  static double? exportedWattHours(MatterEndpointApi endpoint) =>
      _energyStructWattHours(endpoint, attributeCumulativeEnergyExported);
}

/// Energy EVSE 簇（0x0099）：电动车充电桩。
abstract final class EvseControl {
  static const int attributeState = 0x0000;
  static const int attributeSupplyState = 0x0001;
  static const int attributeFaultState = 0x0002;
  static const int attributeCircuitCapacity = 0x0005;
  static const int attributeMinimumChargeCurrent = 0x0006;
  static const int attributeMaximumChargeCurrent = 0x0007;
  static const int attributeUserMaximumChargeCurrent = 0x0008;
  static const int attributeSessionDuration = 0x0041;
  static const int attributeSessionEnergyCharged = 0x0042;

  static const int commandDisable = 0x01;
  static const int commandEnableCharging = 0x02;

  /// 规范要求这两条命令走限时交互。
  static const Duration timedWindow = Duration(seconds: 5);

  static const int stateNotPluggedIn = 0;
  static const int stateNoDemand = 1;
  static const int stateDemand = 2;
  static const int stateCharging = 3;
  static const int stateDischarging = 4;
  static const int stateEnding = 5;
  static const int stateFault = 6;

  static const int supplyDisabled = 0;
  static const int supplyCharging = 1;
  static const int supplyDischarging = 2;

  static int? state(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.energyEvse, attributeState);

  static int? supplyState(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.energyEvse, attributeSupplyState);

  static int? faultState(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.energyEvse, attributeFaultState);

  static int? userMaxCurrentMilliAmps(MatterEndpointApi endpoint) => endpoint
      .intAttribute(ClusterId.energyEvse, attributeUserMaximumChargeCurrent);

  static int? sessionDurationSeconds(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.energyEvse, attributeSessionDuration);

  /// 本次已充电量（Wh）。属性单位是 mWh。
  static double? sessionWattHours(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.energyEvse,
      attributeSessionEnergyCharged,
    );
    return raw == null ? null : raw / 1000;
  }

  /// 电流单位是 mA。没读到范围时用 6 A 到 32 A。
  static (int, int) currentRange(MatterEndpointApi endpoint) {
    final min =
        endpoint.intAttribute(
          ClusterId.energyEvse,
          attributeMinimumChargeCurrent,
        ) ??
        6000;
    final max =
        endpoint.intAttribute(
          ClusterId.energyEvse,
          attributeMaximumChargeCurrent,
        ) ??
        32000;
    return max > min ? (min, max) : (6000, 32000);
  }

  /// EnableCharging：结束时间（标签 0，空表示不限期）、最小电流（标签 1）、最大电流（标签 2）。
  /// 电流是有符号的毫安（amperage-mA）。
  static TlvElement enableFields(int minMilliAmps, int maxMilliAmps) =>
      TlvElement.struct([
        const TlvElement.nil(tag: 0),
        TlvElement.sint(minMilliAmps, tag: 1),
        TlvElement.sint(maxMilliAmps, tag: 2),
      ]);

  static Future<void> enable(
    MatterEndpointApi endpoint, {
    int? maxMilliAmps,
  }) async {
    final (min, max) = currentRange(endpoint);
    final chosenMax = maxMilliAmps == null ? max : maxMilliAmps.clamp(min, max);
    await endpoint.invoke(
      ClusterId.energyEvse,
      commandEnableCharging,
      fields: enableFields(min, chosenMax),
      timed: timedWindow,
    );
    await endpoint.read(ClusterId.energyEvse, attributeSupplyState);
  }

  static Future<void> setUserMaxCurrent(
    MatterEndpointApi endpoint,
    int milliAmps,
  ) async {
    final (min, max) = currentRange(endpoint);
    await endpoint.write(
      ClusterId.energyEvse,
      attributeUserMaximumChargeCurrent,
      TlvElement.sint(milliAmps.clamp(min, max)),
    );
    await endpoint.read(
      ClusterId.energyEvse,
      attributeUserMaximumChargeCurrent,
    );
  }

  static Future<void> disable(MatterEndpointApi endpoint) async {
    await endpoint.invoke(
      ClusterId.energyEvse,
      commandDisable,
      timed: timedWindow,
    );
    await endpoint.read(ClusterId.energyEvse, attributeSupplyState);
  }
}

/// Closure Control 簇（0x0104）：大门、卷帘这类闭合器。
abstract final class ClosureMotion {
  static const int attributeMainState = 0x0001;
  static const int attributeOverallCurrentState = 0x0003;

  static const int commandStop = 0x00;
  static const int commandMoveTo = 0x01;

  /// MoveTo 规范要求限时交互。Stop 不要求。
  static const Duration timedWindow = Duration(seconds: 5);

  static const int stateStopped = 0;
  static const int stateMoving = 1;
  static const int stateWaiting = 2;
  static const int stateError = 3;

  static const int positionClosed = 0;
  static const int positionOpen = 1;

  static int? state(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.closureControl, attributeMainState);

  /// 当前位置（OverallCurrentState 里标签 0）。0 全关，1 全开。
  static int? position(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.closureControl,
      attributeOverallCurrentState,
    );
    if (element == null || element.type != TlvType.struct) return null;
    for (final field in element.children) {
      if (field.tag == 0) return field.asIntOrNull;
    }
    return null;
  }

  /// MoveTo 的 Position（标签 0）：0 全关，1 全开。
  static TlvElement moveToFields(int position) =>
      TlvElement.struct([TlvElement.uint(position, tag: 0)]);

  static Future<void> _invoke(
    MatterEndpointApi endpoint,
    int command, {
    TlvElement? fields,
    bool timed = false,
  }) async {
    await endpoint.invoke(
      ClusterId.closureControl,
      command,
      fields: fields,
      timed: timed ? timedWindow : null,
    );
    await endpoint.read(ClusterId.closureControl, attributeMainState);
    await _readQuiet(
      endpoint,
      ClusterId.closureControl,
      attributeOverallCurrentState,
    );
  }

  static Future<void> open(MatterEndpointApi endpoint) => _invoke(
    endpoint,
    commandMoveTo,
    fields: moveToFields(positionOpen),
    timed: true,
  );

  static Future<void> close(MatterEndpointApi endpoint) => _invoke(
    endpoint,
    commandMoveTo,
    fields: moveToFields(positionClosed),
    timed: true,
  );

  static Future<void> stop(MatterEndpointApi endpoint) =>
      _invoke(endpoint, commandStop);
}

/// Closure Dimension 簇（0x0105）：一扇帘或一片板的开合百分比，0 是全关，10000 是 100.00%。
abstract final class ClosureDimensionControl {
  static const int attributeCurrentState = 0x0000;
  static const int attributeStepValue = 0x0003;
  static const int attributeUnit = 0x0004;
  static const int attributeUnitRange = 0x0005;

  static const int commandSetTarget = 0x00;
  static const int commandStep = 0x01;

  /// SetTarget 和 Step 规范都要求限时交互。
  static const Duration timedWindow = Duration(seconds: 5);

  static const int stepDecrease = 0;
  static const int stepIncrease = 1;

  static const int unitMillimeter = 0;
  static const int unitDegree = 1;

  /// FeatureMap 里“可以设定位置”的那一位。
  static const int featurePositioning = 0x01;

  static bool positioning(MatterEndpointApi endpoint) {
    final features = endpoint.intAttribute(
      ClusterId.closureDimension,
      GlobalAttribute.featureMap,
    );
    return features == null || features & featurePositioning != 0;
  }

  /// 当前位置，0–10000。结构里标签 0 是百分之一的百分比。
  static int? position(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.closureDimension,
      attributeCurrentState,
    );
    if (element == null || element.type != TlvType.struct) return null;
    for (final field in element.children) {
      if (field.tag == 0) return field.asIntOrNull;
    }
    return null;
  }

  static int? unit(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.closureDimension, attributeUnit);

  static String percentText(int raw) {
    var text = (raw / 100).toStringAsFixed(2);
    while (text.contains('.') && (text.endsWith('0') || text.endsWith('.'))) {
      text = text.substring(0, text.length - 1);
    }
    return text;
  }

  static TlvElement setTargetFields(int percent100ths) => TlvElement.struct([
    TlvElement.uint(percent100ths.clamp(0, 10000), tag: 0),
  ]);

  static TlvElement stepFields(int direction, {int steps = 1}) =>
      TlvElement.struct([
        TlvElement.uint(direction, tag: 0),
        TlvElement.uint(steps, tag: 1),
      ]);

  static Future<void> _invoke(
    MatterEndpointApi endpoint,
    int command, {
    TlvElement? fields,
  }) async {
    await endpoint.invoke(
      ClusterId.closureDimension,
      command,
      fields: fields,
      timed: timedWindow,
    );
    await endpoint.read(ClusterId.closureDimension, attributeCurrentState);
  }

  static Future<void> moveTo(MatterEndpointApi endpoint, int percent100ths) =>
      _invoke(
        endpoint,
        commandSetTarget,
        fields: setTargetFields(percent100ths),
      );

  static Future<void> step(MatterEndpointApi endpoint, int direction) =>
      _invoke(endpoint, commandStep, fields: stepFields(direction));
}

/// Commodity Price 簇（0x0095）。价格是整数，小数位在 Currency 里。
abstract final class CommodityPriceReading {
  static const int attributeTariffUnit = 0x0000;
  static const int attributeCurrency = 0x0001;
  static const int attributeCurrentPrice = 0x0002;

  static const int unitKilowattHour = 0;
  static const int unitKilovoltAmpHour = 1;

  static int? tariffUnit(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.commodityPrice, attributeTariffUnit);

  static ({int code, int decimals})? currency(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.commodityPrice,
      attributeCurrency,
    );
    if (element == null || element.type != TlvType.struct) return null;
    int? code;
    int? decimals;
    for (final field in element.children) {
      if (field.tag == 0) code = field.asIntOrNull;
      if (field.tag == 1) decimals = field.asIntOrNull;
    }
    if (code == null || decimals == null) return null;
    return (code: code, decimals: decimals);
  }

  /// 当前单价的原始整数；还没有价格时为 null。
  static int? rawPrice(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.commodityPrice,
      attributeCurrentPrice,
    );
    if (element == null || element.type != TlvType.struct) return null;
    for (final field in element.children) {
      if (field.tag == 2) return field.asIntOrNull;
    }
    return null;
  }

  static String? description(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.commodityPrice,
      attributeCurrentPrice,
    );
    if (element == null || element.type != TlvType.struct) return null;
    for (final field in element.children) {
      if (field.tag == 4 && field.value is String) return field.value as String;
    }
    return null;
  }

  static String? unitLabel(int? unit) => switch (unit) {
    unitKilowattHour => 'kWh',
    unitKilovoltAmpHour => 'kVAh',
    _ => null,
  };

  /// ISO 4217 数字代码里常见的几种。其余直接显示代码。
  static String format(int raw, int code, int decimals) {
    final scale = _pow10(decimals.clamp(0, 6));
    final whole = raw ~/ scale;
    final fraction = (raw.abs() % scale).toString().padLeft(
      decimals.clamp(0, 6),
      '0',
    );
    final amount = decimals <= 0 ? '$whole' : '$whole.$fraction';
    final symbol = switch (code) {
      156 => 'CNY',
      840 => 'USD',
      978 => 'EUR',
      826 => 'GBP',
      392 => 'JPY',
      _ => '$code',
    };
    return '$symbol $amount';
  }

  static int _pow10(int n) {
    var value = 1;
    for (var i = 0; i < n; i++) {
      value *= 10;
    }
    return value;
  }
}

/// Meter Identification 簇（0x0B06）。
abstract final class MeterIdentity {
  static const int attributeMeterType = 0x0000;
  static const int attributePointOfDelivery = 0x0001;
  static const int attributeSerialNumber = 0x0002;
  static const int attributeProtocolVersion = 0x0003;

  static const int typeUtility = 0;
  static const int typePrivate = 1;
  static const int typeGeneric = 2;

  static int? meterType(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.meterIdentification, attributeMeterType);

  static String? pointOfDelivery(MatterEndpointApi endpoint) => endpoint
      .stringAttribute(ClusterId.meterIdentification, attributePointOfDelivery);

  static String? serialNumber(MatterEndpointApi endpoint) => endpoint
      .stringAttribute(ClusterId.meterIdentification, attributeSerialNumber);

  static String? protocolVersion(MatterEndpointApi endpoint) => endpoint
      .stringAttribute(ClusterId.meterIdentification, attributeProtocolVersion);
}
