import 'package:matter/matter.dart';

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

/// Water Heater Management 簇（0x0094）：热水器储水比例与速热 Boost。
abstract final class WaterHeaterControl {
  static const int attributeHeaterTypes = 0x0000;
  static const int attributeHeatDemand = 0x0001;
  static const int attributeTankVolume = 0x0002;
  static const int attributeEstimatedHeatRequired = 0x0003;
  static const int attributeTankPercentage = 0x0004;
  static const int attributeBoostState = 0x0005;

  static const int commandBoost = 0x00;
  static const int commandCancelBoost = 0x01;

  static const int boostInactive = 0;
  static const int boostActive = 1;

  static int? tankPercentage(MatterEndpointApi endpoint) => endpoint
      .intAttribute(ClusterId.waterHeaterManagement, attributeTankPercentage);

  static int? tankVolumeLiters(MatterEndpointApi endpoint) => endpoint
      .intAttribute(ClusterId.waterHeaterManagement, attributeTankVolume);

  static int? boostState(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.waterHeaterManagement,
    attributeBoostState,
  );

  static bool getIsHeating(MatterEndpointApi endpoint) =>
      (endpoint.intAttribute(
            ClusterId.waterHeaterManagement,
            attributeHeatDemand,
          ) ??
          0) !=
      0;

  static TlvElement boostFields({
    int durationSeconds = 1800,
    bool? oneShot,
    bool? emergencyBoost,
    int? temporarySetpoint,
    int? targetPercentage,
    int? targetReheat,
  }) => TlvElement.struct([
    TlvElement.struct([
      TlvElement.uint(durationSeconds.clamp(1, 0xffffffff), tag: 0),
      if (oneShot != null) TlvElement.boolean(oneShot, tag: 1),
      if (emergencyBoost != null) TlvElement.boolean(emergencyBoost, tag: 2),
      if (temporarySetpoint != null) TlvElement.sint(temporarySetpoint, tag: 3),
      if (targetPercentage != null)
        TlvElement.uint(targetPercentage.clamp(0, 100), tag: 4),
      if (targetReheat != null)
        TlvElement.uint(targetReheat.clamp(0, 100), tag: 5),
    ], tag: 0),
  ]);

  static Future<void> boost(
    MatterEndpointApi endpoint, {
    int durationSeconds = 1800,
    bool oneShot = true,
  }) async {
    await endpoint.invoke(
      ClusterId.waterHeaterManagement,
      commandBoost,
      fields: boostFields(durationSeconds: durationSeconds, oneShot: oneShot),
    );
    await _readQuiet(
      endpoint,
      ClusterId.waterHeaterManagement,
      attributeBoostState,
    );
  }

  static Future<void> cancelBoost(MatterEndpointApi endpoint) async {
    await endpoint.invoke(ClusterId.waterHeaterManagement, commandCancelBoost);
    await _readQuiet(
      endpoint,
      ClusterId.waterHeaterManagement,
      attributeBoostState,
    );
  }
}

/// Device Energy Management 簇（0x0098）：光伏、储能、热泵等设备的能源调度。
abstract final class DeviceEnergyManagementControl {
  static const int attributeEsaType = 0x0000;
  static const int attributeEsaCanGenerate = 0x0001;
  static const int attributeEsaState = 0x0002;
  static const int attributeAbsMinPower = 0x0003;
  static const int attributeAbsMaxPower = 0x0004;
  static const int attributeOptOutState = 0x0007;

  static const int commandPowerAdjustRequest = 0x00;
  static const int commandCancelPowerAdjustRequest = 0x01;
  static const int commandPauseRequest = 0x03;
  static const int commandResumeRequest = 0x04;
  static const int commandCancelRequest = 0x07;

  static const int stateOffline = 0;
  static const int stateOnline = 1;
  static const int stateFault = 2;
  static const int statePowerAdjustActive = 3;
  static const int statePaused = 4;

  static const int featurePowerAdjustment = 0x01;
  static const int featurePausable = 0x10;

  static int? esaType(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.deviceEnergyManagement, attributeEsaType);

  static int? esaState(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.deviceEnergyManagement,
    attributeEsaState,
  );

  static bool? canGenerate(MatterEndpointApi endpoint) => endpoint
      .boolAttribute(ClusterId.deviceEnergyManagement, attributeEsaCanGenerate);

  static double? absMinPowerWatts(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.deviceEnergyManagement,
      attributeAbsMinPower,
    );
    return raw == null ? null : raw / 1000;
  }

  static double? absMaxPowerWatts(MatterEndpointApi endpoint) {
    final raw = endpoint.intAttribute(
      ClusterId.deviceEnergyManagement,
      attributeAbsMaxPower,
    );
    return raw == null ? null : raw / 1000;
  }

  static int? optOutState(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.deviceEnergyManagement,
    attributeOptOutState,
  );

  static bool supportsPausable(MatterEndpointApi endpoint) {
    final features = endpoint.intAttribute(
      ClusterId.deviceEnergyManagement,
      GlobalAttribute.featureMap,
    );
    return features != null && features & featurePausable != 0;
  }

  static TlvElement pauseFields({int durationSeconds = 3600, int cause = 0}) =>
      TlvElement.struct([
        TlvElement.uint(durationSeconds.clamp(1, 0xffffffff), tag: 0),
        TlvElement.uint(cause, tag: 1),
      ]);

  static Future<void> pause(
    MatterEndpointApi endpoint, {
    int durationSeconds = 3600,
  }) async {
    await endpoint.invoke(
      ClusterId.deviceEnergyManagement,
      commandPauseRequest,
      fields: pauseFields(durationSeconds: durationSeconds),
    );
    await _readQuiet(
      endpoint,
      ClusterId.deviceEnergyManagement,
      attributeEsaState,
    );
  }

  static Future<void> resume(MatterEndpointApi endpoint) async {
    await endpoint.invoke(
      ClusterId.deviceEnergyManagement,
      commandResumeRequest,
    );
    await _readQuiet(
      endpoint,
      ClusterId.deviceEnergyManagement,
      attributeEsaState,
    );
  }

  static Future<void> cancel(MatterEndpointApi endpoint) async {
    await endpoint.invoke(
      ClusterId.deviceEnergyManagement,
      commandCancelRequest,
    );
    await _readQuiet(
      endpoint,
      ClusterId.deviceEnergyManagement,
      attributeEsaState,
    );
  }
}

/// Electrical Grid Conditions 簇（0x00A0）：电网碳排放强度与清洁度等级。
abstract final class ElectricalGridControl {
  static const int attributeLocalGenerationAvailable = 0x0000;
  static const int attributeCurrentConditions = 0x0001;

  static const int levelLow = 0;
  static const int levelMedium = 1;
  static const int levelHigh = 2;

  static bool? localGenerationAvailable(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.electricalGridConditions,
        attributeLocalGenerationAvailable,
      );

  static int? gridCarbonIntensity(MatterEndpointApi endpoint) {
    final struct = endpoint.attribute(
      ClusterId.electricalGridConditions,
      attributeCurrentConditions,
    );
    if (struct == null || struct.type != TlvType.struct) return null;
    return struct[2]?.asIntOrNull;
  }

  static int? gridCarbonLevel(MatterEndpointApi endpoint) {
    final struct = endpoint.attribute(
      ClusterId.electricalGridConditions,
      attributeCurrentConditions,
    );
    if (struct == null || struct.type != TlvType.struct) return null;
    return struct[3]?.asIntOrNull;
  }
}

/// Commodity Metering 簇（0x0B07）：商品计量表计读数。
abstract final class CommodityMeteringReadings {
  static const int attributeMeteredQuantity = 0x0000;
  static const int attributeTariffUnit = 0x0002;

  static int? tariffUnit(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.commodityMetering, attributeTariffUnit);

  static List<int> quantities(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.commodityMetering,
      attributeMeteredQuantity,
    );
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    return [
      for (final item in element.children)
        if (item.type == TlvType.struct) ?item[1]?.asIntOrNull,
    ];
  }
}

/// Energy Preference 簇（0x009B）：能耗与效率偏好档位。
abstract final class EnergyPreferenceControl {
  static const int attributeEnergyBalances = 0x0000;
  static const int attributeCurrentEnergyBalance = 0x0001;
  static const int attributeLowPowerModeSensitivities = 0x0003;
  static const int attributeCurrentLowPowerModeSensitivity = 0x0004;

  static List<(int, String)> balances(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.energyPreference,
      attributeEnergyBalances,
    );
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    final result = <(int, String)>[];
    for (var i = 0; i < element.children.length; i++) {
      final item = element.children[i];
      if (item.type != TlvType.struct) continue;
      final label = item[1]?.value;
      final step = item[0]?.asIntOrNull;
      result.add((
        i,
        label is String && label.isNotEmpty
            ? label
            : (step != null ? '$step%' : '#$i'),
      ));
    }
    return result;
  }

  static int? currentBalance(MatterEndpointApi endpoint) => endpoint
      .intAttribute(ClusterId.energyPreference, attributeCurrentEnergyBalance);

  static Future<void> setBalance(MatterEndpointApi endpoint, int index) async {
    await endpoint.write(
      ClusterId.energyPreference,
      attributeCurrentEnergyBalance,
      TlvElement.uint(index),
    );
    await endpoint.read(
      ClusterId.energyPreference,
      attributeCurrentEnergyBalance,
    );
  }
}

/// Commodity Tariff 簇（0x0700）：阶梯/分时电价方案信息。
abstract final class CommodityTariffReadings {
  static const int attributeTariffInfo = 0x0000;
  static const int attributeTariffUnit = 0x0001;

  static String? tariffLabel(MatterEndpointApi endpoint) {
    final struct = endpoint.attribute(
      ClusterId.commodityTariff,
      attributeTariffInfo,
    );
    if (struct == null || struct.type != TlvType.struct) return null;
    final value = struct[0]?.value;
    return value is String && value.isNotEmpty ? value : null;
  }

  static String? providerName(MatterEndpointApi endpoint) {
    final struct = endpoint.attribute(
      ClusterId.commodityTariff,
      attributeTariffInfo,
    );
    if (struct == null || struct.type != TlvType.struct) return null;
    final value = struct[1]?.value;
    return value is String && value.isNotEmpty ? value : null;
  }

  static int? tariffUnit(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.commodityTariff, attributeTariffUnit);
}
