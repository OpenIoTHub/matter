import 'package:flutter/material.dart';
import 'package:matter/controls.dart';
import 'package:matter/matter.dart';

import 'panels_extra.dart';
import 'text.dart';
import 'widgets.dart';

export 'panels_extra.dart';

/// The panel for [endpoint], chosen from its primary device type.
Widget matterEndpointPanel(BuildContext context, MatterEndpointApi endpoint) {
  final text = MatterUiText.of(context);
  final type = endpoint.primaryDeviceType;
  return switch (type) {
    DeviceTypeId.dimmableLight ||
    DeviceTypeId.dimmablePlugInUnit ||
    DeviceTypeId.colorTemperatureLight ||
    DeviceTypeId.extendedColorLight ||
    DeviceTypeId.mountedDimmableLoadControl => MatterLightPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.onOffLight ||
    DeviceTypeId.onOffPlugInUnit ||
    DeviceTypeId.mountedOnOffControl ||
    DeviceTypeId.cooktop => MatterOnOffDevicePanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.doorLock => MatterLockPanel(endpoint: endpoint, text: text),
    DeviceTypeId.windowCovering => MatterCoveringPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.thermostat ||
    DeviceTypeId.roomAirConditioner ||
    DeviceTypeId.waterHeater ||
    DeviceTypeId.heatPump => MatterThermostatPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.fan ||
    DeviceTypeId.airPurifier ||
    DeviceTypeId.extractorHood => MatterFanPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.temperatureSensor ||
    DeviceTypeId.humiditySensor ||
    DeviceTypeId.lightSensor ||
    DeviceTypeId.pressureSensor ||
    DeviceTypeId.flowSensor ||
    DeviceTypeId.contactSensor ||
    DeviceTypeId.occupancySensor ||
    DeviceTypeId.airQualitySensor ||
    DeviceTypeId.waterLeakDetector ||
    DeviceTypeId.rainSensor ||
    DeviceTypeId.waterFreezeDetector ||
    DeviceTypeId.soilSensor => MatterSensorPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.smokeCoAlarm => MatterSmokeAlarmPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.genericSwitch ||
    DeviceTypeId.onOffLightSwitch ||
    DeviceTypeId.dimmerSwitch ||
    DeviceTypeId.colorDimmerSwitch ||
    DeviceTypeId.onOffSensor ||
    DeviceTypeId.doorbell => MatterSwitchPanel(endpoint: endpoint, text: text),
    DeviceTypeId.roboticVacuumCleaner => MatterVacuumPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.waterValve || DeviceTypeId.irrigationSystem =>
      MatterValvePanel(endpoint: endpoint, text: text),
    DeviceTypeId.pump => MatterPumpPanel(endpoint: endpoint, text: text),
    DeviceTypeId.refrigerator || DeviceTypeId.temperatureControlledCabinet =>
      MatterCabinetPanel(endpoint: endpoint, text: text),
    DeviceTypeId.dishwasher ||
    DeviceTypeId.laundryWasher ||
    DeviceTypeId.laundryDryer ||
    DeviceTypeId.oven ||
    DeviceTypeId.cookSurface => MatterAppliancePanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.microwaveOven => MatterMicrowavePanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.speaker => MatterSpeakerPanel(endpoint: endpoint, text: text),
    DeviceTypeId.chime => MatterChimePanel(endpoint: endpoint, text: text),
    DeviceTypeId.modeSelect => MatterModePanel(endpoint: endpoint, text: text),
    DeviceTypeId.energyEvse => MatterEvsePanel(endpoint: endpoint, text: text),
    DeviceTypeId.deviceEnergyManagement ||
    DeviceTypeId.solarPower ||
    DeviceTypeId.batteryStorage ||
    DeviceTypeId.electricalSensor => MatterEnergyPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.closure => MatterClosurePanel(endpoint: endpoint, text: text),
    DeviceTypeId.closurePanel => MatterDimensionPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.electricalMeter ||
    DeviceTypeId.electricalUtilityMeter ||
    DeviceTypeId.meterReferencePoint => MatterMeterPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.electricalEnergyTariff => MatterPricePanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.basicVideoPlayer ||
    DeviceTypeId.castingVideoPlayer ||
    DeviceTypeId.contentApp => MatterMediaPanel(endpoint: endpoint, text: text),
    DeviceTypeId.camera ||
    DeviceTypeId.videoDoorbell ||
    DeviceTypeId.audioDoorbell ||
    DeviceTypeId.floodlightCamera ||
    DeviceTypeId.snapshotCamera ||
    DeviceTypeId.intercom => MatterCameraPanel(endpoint: endpoint, text: text),
    DeviceTypeId.networkInfrastructureManager ||
    DeviceTypeId.threadBorderRouter => MatterNetworkPanel(
      endpoint: endpoint,
      text: text,
    ),
    _ => MatterGenericPanel(endpoint: endpoint, text: text),
  };
}

/// On/Off light, smart plug, mounted switch, or cooktop — with optional power meter.
class MatterOnOffDevicePanel extends StatelessWidget {
  const MatterOnOffDevicePanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final watts = endpoint.hasCluster(ClusterId.electricalPowerMeasurement)
            ? MeterReadings.watts(endpoint)
            : null;
        final imported =
            endpoint.hasCluster(ClusterId.electricalEnergyMeasurement)
            ? MeterReadings.importedWattHours(endpoint)
            : null;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (watts != null)
              MatterMetric(
                label: text.power,
                value: watts.toStringAsFixed(1),
                unit: 'W',
              ),
            if (imported != null)
              MatterMetric(
                label: text.energyImported,
                value: imported.toStringAsFixed(0),
                unit: 'Wh',
              ),
            MatterBatterySection(endpoint: endpoint, text: text),
          ],
        );
      },
    );
  }
}

class MatterLightPanel extends StatelessWidget {
  const MatterLightPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final levelRange = LevelControl.range(endpoint);
        final level = LevelControl.level(endpoint);
        final temperature = ColorTemperatureControl.supported(endpoint)
            ? ColorTemperatureControl.range(endpoint)
            : null;
        final mireds = ColorTemperatureControl.mireds(endpoint);
        final colorSupported = ColorHueSaturationControl.supported(endpoint);
        final hue = ColorHueSaturationControl.hue(endpoint);
        final sat = ColorHueSaturationControl.saturation(endpoint);
        final previewColor = colorSupported
            ? HSVColor.fromAHSV(
                1,
                ColorHueSaturationControl.hueDegrees(hue ?? 0).toDouble(),
                (sat ?? 254).clamp(0, 254) / 254.0,
                1,
              ).toColor()
            : null;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (endpoint.hasCluster(ClusterId.levelControl))
              MatterCommandSlider(
                icon: Icons.brightness_6_outlined,
                label: text.brightness,
                min: levelRange.$1,
                max: levelRange.$2,
                value: level,
                enabled: matterAdjustable(endpoint, valueKnown: level != null),
                display: (value) =>
                    '${LevelControl.percent(value, levelRange)}%',
                onCommit: (value) => LevelControl.moveTo(endpoint, value),
              ),
            if (temperature != null)
              MatterCommandSlider(
                icon: Icons.thermostat_outlined,
                label: text.colorTemperature,
                min: temperature.$1,
                max: temperature.$2,
                value: mireds,
                enabled: matterAdjustable(
                  endpoint,
                  valueKnown: mireds != null,
                  active: true,
                ),
                display: (value) =>
                    '${ColorTemperatureControl.kelvin(value)} K',
                onCommit: (value) =>
                    ColorTemperatureControl.moveTo(endpoint, value),
              ),
            if (colorSupported) ...[
              MatterCommandSlider(
                icon: Icons.palette_outlined,
                label: text.hue,
                min: 0,
                max: 254,
                value: hue,
                enabled: matterAdjustable(
                  endpoint,
                  valueKnown: hue != null,
                  active: true,
                ),
                display: (value) =>
                    '${ColorHueSaturationControl.hueDegrees(value)}°',
                onCommit: (value) =>
                    ColorHueSaturationControl.moveToHueAndSaturation(
                      endpoint,
                      hue: value,
                      saturation: sat ?? 254,
                    ),
              ),
              Row(
                children: [
                  if (previewColor != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: previewColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: MatterCommandSlider(
                      icon: Icons.opacity_outlined,
                      label: text.saturation,
                      min: 0,
                      max: 254,
                      value: sat,
                      enabled: matterAdjustable(
                        endpoint,
                        valueKnown: sat != null,
                        active: true,
                      ),
                      display: (value) =>
                          '${ColorHueSaturationControl.saturationPercent(value)}%',
                      onCommit: (value) =>
                          ColorHueSaturationControl.moveToHueAndSaturation(
                            endpoint,
                            hue: hue ?? 0,
                            saturation: value,
                          ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class MatterSensorPanel extends StatelessWidget {
  const MatterSensorPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String _airQualityLabel(int? value) => switch (value) {
    0 => text.unknown,
    1 => text.good,
    2 => text.fair,
    3 => text.moderate,
    4 => text.poor,
    5 => text.veryPoor,
    6 => text.extremelyPoor,
    _ => '—',
  };

  String _levelLabel(int? level) => switch (level) {
    0 => text.unknown,
    1 => text.low,
    2 => text.medium,
    3 => text.high,
    4 => text.critical,
    _ => '—',
  };

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        String flag(bool? value, String yes, String no) =>
            value == null ? '—' : (value ? yes : no);
        final type = endpoint.primaryDeviceType;
        final (boolLabel, trueLabel, falseLabel) = switch (type) {
          DeviceTypeId.waterLeakDetector => (text.leak, text.leak, text.dry),
          DeviceTypeId.rainSensor => (text.rain, text.rain, text.dry),
          DeviceTypeId.waterFreezeDetector => (
            text.freeze,
            text.freeze,
            text.normal,
          ),
          // Matter BooleanState for ContactSensor: true = closed/contact, false = open.
          _ => (text.contact, text.closed, text.open),
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.temperatureMeasurement))
              MatterMetric(
                label: text.temperature,
                value: matterReading(MatterMeasurements.temperature(endpoint)),
                unit: '℃',
              ),
            if (endpoint.hasCluster(ClusterId.relativeHumidityMeasurement))
              MatterMetric(
                label: text.humidity,
                value: matterReading(MatterMeasurements.humidity(endpoint)),
                unit: '%',
              ),
            if (endpoint.hasCluster(ClusterId.illuminanceMeasurement))
              MatterMetric(
                label: text.illuminance,
                value: matterReading(
                  MatterMeasurements.illuminance(endpoint),
                  digits: 0,
                ),
                unit: 'lx',
              ),
            if (endpoint.hasCluster(ClusterId.pressureMeasurement))
              MatterMetric(
                label: text.pressure,
                value: matterReading(
                  MatterMeasurements.pressure(endpoint),
                  digits: 0,
                ),
                unit: 'hPa',
              ),
            if (endpoint.hasCluster(ClusterId.flowMeasurement))
              MatterMetric(
                label: text.flow,
                value: matterReading(
                  MatterMeasurements.flow(endpoint),
                  digits: 0,
                ),
                unit: 'm³/h',
              ),
            if (endpoint.hasCluster(ClusterId.airQuality))
              MatterMetric(
                label: text.airQuality,
                value: _airQualityLabel(
                  MatterMeasurements.airQuality(endpoint),
                ),
              ),
            for (final spec in MatterMeasurements.concentrationClusters)
              if (endpoint.hasCluster(spec.cluster))
                () {
                  final measured = MatterMeasurements.concentration(
                    endpoint,
                    spec.cluster,
                  );
                  if (measured != null) {
                    final unit =
                        MatterMeasurements.concentrationUnit(
                          endpoint,
                          spec.cluster,
                        ) ??
                        spec.defaultUnit;
                    return MatterMetric(
                      label: spec.label,
                      value: matterReading(measured),
                      unit: unit,
                    );
                  }
                  final level = MatterMeasurements.concentrationLevel(
                    endpoint,
                    spec.cluster,
                  );
                  return MatterMetric(
                    label: spec.label,
                    value: _levelLabel(level),
                  );
                }(),
            if (endpoint.hasCluster(ClusterId.booleanState))
              MatterMetric(
                label: boolLabel,
                value: flag(
                  MatterMeasurements.contact(endpoint),
                  trueLabel,
                  falseLabel,
                ),
              ),
            if (endpoint.hasCluster(ClusterId.occupancySensing))
              MatterMetric(
                label: text.occupied,
                value: flag(
                  MatterMeasurements.occupied(endpoint),
                  text.occupied,
                  text.clear,
                ),
              ),
            if (endpoint.hasCluster(ClusterId.soilMeasurement))
              MatterMetric(
                label: text.humidity,
                value: '${MatterMeasurements.soilMoisture(endpoint) ?? '—'}',
                unit: '%',
              ),
            if (endpoint.hasCluster(ClusterId.booleanStateConfiguration))
              () {
                final supported =
                    BooleanStateConfigurationControl.supportedSensitivityLevels(
                      endpoint,
                    );
                final level = BooleanStateConfigurationControl.sensitivityLevel(
                  endpoint,
                );
                if (supported == null || supported <= 1) {
                  return const SizedBox.shrink();
                }
                return MatterCommandSlider(
                  icon: Icons.tune,
                  label: text.mode,
                  min: 0,
                  max: supported - 1,
                  value: level,
                  enabled: endpoint.online && level != null,
                  display: (v) => '${v + 1} / $supported',
                  onCommit: (v) =>
                      BooleanStateConfigurationControl.setSensitivityLevel(
                        endpoint,
                        v,
                      ),
                );
              }(),
            if (endpoint.hasCluster(ClusterId.ambientContextSensing)) ...[
              if (AmbientContextReadings.humanActivityDetected(endpoint) !=
                  null)
                MatterMetric(
                  label: text.occupied,
                  value: flag(
                    AmbientContextReadings.humanActivityDetected(endpoint),
                    text.on,
                    text.off,
                  ),
                ),
              if (AmbientContextReadings.objectCount(endpoint) != null)
                MatterMetric(
                  label: text.state,
                  value: '${AmbientContextReadings.objectCount(endpoint)}',
                ),
            ],
            MatterBatterySection(endpoint: endpoint, text: text),
          ],
        );
      },
    );
  }
}

class MatterLockPanel extends StatelessWidget {
  const MatterLockPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String? _doorLabel(int? state) => switch (state) {
    DoorLockControl.doorOpen => text.open,
    DoorLockControl.doorClosed => text.closed,
    DoorLockControl.doorJammed => text.fault,
    DoorLockControl.doorForcedOpen => text.warning,
    DoorLockControl.doorAjar => text.open,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final state = DoorLockControl.lockState(endpoint);
        final door = _doorLabel(DoorLockControl.doorState(endpoint));
        final enabled =
            endpoint.online &&
            state != null &&
            DoorLockControl.actuatorEnabled(endpoint);
        final label = switch (state) {
          DoorLockControl.stateLocked => text.locked,
          DoorLockControl.stateUnlocked ||
          DoorLockControl.stateUnlatched => text.unlocked,
          DoorLockControl.stateNotFullyLocked => text.warning,
          _ => '—',
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                state == DoorLockControl.stateLocked
                    ? Icons.lock_outline
                    : Icons.lock_open_outlined,
              ),
              title: Text(label),
            ),
            if (door != null) MatterMetric(label: text.door, value: door),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: enabled && state != DoorLockControl.stateLocked
                        ? () => runMatterAction(
                            context,
                            () => DoorLockControl.setLocked(endpoint, true),
                          )
                        : null,
                    child: Text(text.lock),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: enabled && state == DoorLockControl.stateLocked
                        ? () => runMatterAction(
                            context,
                            () => DoorLockControl.setLocked(endpoint, false),
                          )
                        : null,
                    child: Text(text.unlock),
                  ),
                ),
                if (DoorLockControl.unboltSupported(endpoint)) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: enabled
                          ? () => runMatterAction(
                              context,
                              () => DoorLockControl.unbolt(endpoint),
                            )
                          : null,
                      child: Text(text.unbolt),
                    ),
                  ),
                ],
              ],
            ),
            MatterBatterySection(endpoint: endpoint, text: text),
          ],
        );
      },
    );
  }
}

class MatterCoveringPanel extends StatelessWidget {
  const MatterCoveringPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final position = WindowCoveringControl.openPercent(endpoint);
        final tiltSupported = WindowCoveringControl.tiltSupported(endpoint);
        final tilt = WindowCoveringControl.tiltOpenPercent(endpoint);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MatterActionRow(
              enabled: endpoint.online,
              actions: [
                (text.open, () => WindowCoveringControl.open(endpoint)),
                (text.stop, () => WindowCoveringControl.stop(endpoint)),
                (text.close, () => WindowCoveringControl.close(endpoint)),
              ],
            ),
            if (WindowCoveringControl.liftSupported(endpoint))
              MatterCommandSlider(
                icon: Icons.blinds,
                label: text.position,
                min: 0,
                max: 100,
                value: position,
                enabled: endpoint.online,
                display: (value) => '$value%',
                onCommit: (value) =>
                    WindowCoveringControl.moveTo(endpoint, value),
              ),
            if (tiltSupported)
              MatterCommandSlider(
                icon: Icons.view_headline_outlined,
                label: text.tilt,
                min: 0,
                max: 100,
                value: tilt,
                enabled: endpoint.online,
                display: (value) => '$value%',
                onCommit: (value) =>
                    WindowCoveringControl.moveTiltTo(endpoint, value),
              ),
            MatterBatterySection(endpoint: endpoint, text: text),
          ],
        );
      },
    );
  }
}

class MatterThermostatPanel extends StatelessWidget {
  const MatterThermostatPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final hasThermostat = endpoint.hasCluster(ClusterId.thermostat);
        final room = hasThermostat
            ? ThermostatControl.localTemperature(endpoint)
            : null;
        final mode = hasThermostat
            ? ThermostatControl.systemMode(endpoint)
            : null;
        final heat = hasThermostat
            ? ThermostatControl.range(endpoint, heating: true)
            : (ThermostatControl.defaultMin, ThermostatControl.defaultMax);
        final cool = hasThermostat
            ? ThermostatControl.range(endpoint, heating: false)
            : (ThermostatControl.defaultMin, ThermostatControl.defaultMax);
        final hasWaterHeater = endpoint.hasCluster(
          ClusterId.waterHeaterManagement,
        );
        final tankPct = hasWaterHeater
            ? WaterHeaterControl.tankPercentage(endpoint)
            : null;
        final boostActive =
            hasWaterHeater &&
            WaterHeaterControl.boostState(endpoint) ==
                WaterHeaterControl.boostActive;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (hasThermostat) ...[
              MatterMetric(
                label: text.room,
                value: room == null
                    ? '—'
                    : ThermostatControl.format((room * 100).round()),
                unit: '℃',
              ),
              if (ThermostatControl.outdoorTemperature(endpoint) != null)
                MatterMetric(
                  label: text.temperature,
                  value: ThermostatControl.format(
                    (ThermostatControl.outdoorTemperature(endpoint)! * 100)
                        .round(),
                  ),
                  unit: '℃',
                ),
              if (endpoint.hasCluster(ClusterId.relativeHumidityMeasurement))
                MatterMetric(
                  label: text.humidity,
                  value: matterReading(MatterMeasurements.humidity(endpoint)),
                  unit: '%',
                ),
              MatterChoiceChips(
                options: [
                  (ThermostatControl.modeOff, text.off),
                  if (ThermostatControl.supports(
                    endpoint,
                    ThermostatControl.featureHeating,
                  ))
                    (ThermostatControl.modeHeat, text.heat),
                  if (ThermostatControl.supports(
                    endpoint,
                    ThermostatControl.featureCooling,
                  ))
                    (ThermostatControl.modeCool, text.cool),
                  if (ThermostatControl.supports(
                    endpoint,
                    ThermostatControl.featureAuto,
                  ))
                    (ThermostatControl.modeAuto, text.auto),
                ],
                selected: mode,
                enabled: matterChoicesEnabled(
                  endpoint,
                  currentKnown: mode != null,
                ),
                onSelected: (value) => runMatterAction(
                  context,
                  () => ThermostatControl.setMode(endpoint, value),
                ),
              ),
              if (ThermostatControl.supports(
                endpoint,
                ThermostatControl.featureHeating,
              ))
                MatterCommandSlider(
                  icon: Icons.local_fire_department_outlined,
                  label: text.heatSetpoint,
                  min: heat.$1,
                  max: heat.$2,
                  value: ThermostatControl.heatingSetpoint(endpoint),
                  enabled: matterAdjustable(
                    endpoint,
                    valueKnown:
                        ThermostatControl.heatingSetpoint(endpoint) != null,
                    active:
                        mode == ThermostatControl.modeHeat ||
                        mode == ThermostatControl.modeAuto,
                  ),
                  display: (value) => '${ThermostatControl.format(value)} ℃',
                  onCommit: (value) =>
                      ThermostatControl.setHeating(endpoint, value),
                ),
              if (ThermostatControl.supports(
                endpoint,
                ThermostatControl.featureCooling,
              ))
                MatterCommandSlider(
                  icon: Icons.ac_unit,
                  label: text.coolSetpoint,
                  min: cool.$1,
                  max: cool.$2,
                  value: ThermostatControl.coolingSetpoint(endpoint),
                  enabled: matterAdjustable(
                    endpoint,
                    valueKnown:
                        ThermostatControl.coolingSetpoint(endpoint) != null,
                    active:
                        mode == ThermostatControl.modeCool ||
                        mode == ThermostatControl.modeAuto,
                  ),
                  display: (value) => '${ThermostatControl.format(value)} ℃',
                  onCommit: (value) =>
                      ThermostatControl.setCooling(endpoint, value),
                ),
            ],
            if (endpoint.hasCluster(ClusterId.fanControl))
              _FanControlsBody(endpoint: endpoint, text: text),
            if (hasWaterHeater) ...[
              if (tankPct != null)
                MatterMetric(label: text.tank, value: '$tankPct', unit: '%'),
              MatterActionRow(
                enabled: endpoint.online,
                actions: [
                  if (!boostActive)
                    (text.boost, () => WaterHeaterControl.boost(endpoint))
                  else
                    (
                      text.cancelBoost,
                      () => WaterHeaterControl.cancelBoost(endpoint),
                    ),
                ],
              ),
            ],
            MatterModeBaseSection(
              endpoint: endpoint,
              cluster: ClusterId.waterHeaterMode,
              label: text.mode,
            ),
            if (endpoint.hasCluster(ClusterId.deviceEnergyManagement))
              MatterEnergyPanel(endpoint: endpoint, text: text),
            if (endpoint.hasCluster(
              ClusterId.thermostatUserInterfaceConfiguration,
            ))
              () {
                final lockout = ThermostatUiControl.keypadLockout(endpoint);
                if (lockout == null) return const SizedBox.shrink();
                return SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(text.lock),
                  value: lockout != ThermostatUiControl.lockoutNone,
                  onChanged: endpoint.online
                      ? (locked) => runMatterAction(
                          context,
                          () => ThermostatUiControl.setKeypadLockout(
                            endpoint,
                            locked
                                ? ThermostatUiControl.lockoutLevel1
                                : ThermostatUiControl.lockoutNone,
                          ),
                        )
                      : null,
                );
              }(),
          ],
        );
      },
    );
  }
}

class _FanControlsBody extends StatelessWidget {
  const _FanControlsBody({required this.endpoint, required this.text});

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String _modeLabel(int mode) => switch (mode) {
    FanSpeedControl.modeOff => text.off,
    FanSpeedControl.modeLow => text.low,
    FanSpeedControl.modeMedium => text.medium,
    FanSpeedControl.modeHigh => text.high,
    FanSpeedControl.modeOn => text.on,
    FanSpeedControl.modeAuto => text.auto,
    _ => '$mode',
  };

  @override
  Widget build(BuildContext context) {
    final mode = FanSpeedControl.mode(endpoint);
    final percent = FanSpeedControl.percent(endpoint);
    final modes = FanSpeedControl.modes(endpoint);
    final supportsDir = FanSpeedControl.supports(
      endpoint,
      FanSpeedControl.featureAirflowDirection,
    );
    final dir = supportsDir ? FanSpeedControl.airflowDirection(endpoint) : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MatterChoiceChips(
          options: [for (final m in modes) (m, _modeLabel(m))],
          selected: mode,
          enabled: endpoint.online,
          onSelected: (value) => runMatterAction(
            context,
            () => FanSpeedControl.setMode(endpoint, value),
          ),
        ),
        MatterCommandSlider(
          icon: Icons.mode_fan_off_outlined,
          label: text.fan,
          min: 0,
          max: 100,
          value: percent,
          enabled: matterAdjustable(
            endpoint,
            valueKnown: percent != null,
            active: mode != null && mode != FanSpeedControl.modeOff,
          ),
          display: (value) => '$value%',
          onCommit: (value) => FanSpeedControl.setPercent(endpoint, value),
        ),
        if (supportsDir) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 4),
            child: Text(
              text.airflow,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
          MatterChoiceChips(
            options: [
              (FanSpeedControl.directionForward, text.forward),
              (FanSpeedControl.directionReverse, text.reverse),
            ],
            selected: dir,
            enabled: endpoint.online,
            onSelected: (value) => runMatterAction(
              context,
              () => FanSpeedControl.setAirflowDirection(endpoint, value),
            ),
          ),
        ],
        if (FanSpeedControl.supports(endpoint, FanSpeedControl.featureRocking))
          () {
            final support = FanSpeedControl.rockSupport(endpoint) ?? 0;
            final setting = FanSpeedControl.rockSetting(endpoint);
            if (support == 0 || setting == null) return const SizedBox.shrink();
            return SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(text.auto),
              value: setting != 0,
              onChanged: endpoint.online
                  ? (on) => runMatterAction(
                      context,
                      () => FanSpeedControl.setRockSetting(
                        endpoint,
                        on ? support : 0,
                      ),
                    )
                  : null,
            );
          }(),
      ],
    );
  }
}

class MatterFanPanel extends StatelessWidget {
  const MatterFanPanel({super.key, required this.endpoint, required this.text});

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (endpoint.hasCluster(ClusterId.fanControl))
              _FanControlsBody(endpoint: endpoint, text: text),
            MatterResourceSection(
              endpoint: endpoint,
              cluster: ClusterId.hepaFilterMonitoring,
              label: '${text.filter} (HEPA)',
              text: text,
            ),
            MatterResourceSection(
              endpoint: endpoint,
              cluster: ClusterId.activatedCarbonFilterMonitoring,
              label: '${text.filter} (Carbon)',
              text: text,
            ),
            if (endpoint.hasCluster(ClusterId.airQuality))
              MatterSensorPanel(endpoint: endpoint, text: text),
          ],
        );
      },
    );
  }
}

class MatterValvePanel extends StatelessWidget {
  const MatterValvePanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String _stateLabel(int? state) => switch (state) {
    ValveControl.stateClosed => text.closed,
    ValveControl.stateOpen => text.open,
    ValveControl.stateTransitioning => text.transitioning,
    _ => '—',
  };

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(
              ClusterId.valveConfigurationAndControl,
            )) ...[
              MatterMetric(
                label: text.state,
                value: _stateLabel(ValveControl.state(endpoint)),
              ),
              MatterActionRow(
                enabled: endpoint.online,
                actions: [
                  (text.open, () => ValveControl.open(endpoint)),
                  (text.close, () => ValveControl.close(endpoint)),
                ],
              ),
              if (ValveControl.levelSupported(endpoint))
                MatterCommandSlider(
                  icon: Icons.water_drop_outlined,
                  label: text.position,
                  min: 0,
                  max: 100,
                  value: ValveControl.level(endpoint),
                  enabled: endpoint.online,
                  display: (value) => '$value%',
                  onCommit: (value) => ValveControl.openTo(endpoint, value),
                ),
            ],
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (endpoint.hasCluster(ClusterId.flowMeasurement))
              MatterMetric(
                label: text.flow,
                value: matterReading(
                  MatterMeasurements.flow(endpoint),
                  digits: 0,
                ),
                unit: 'm³/h',
              ),
            MatterResourceSection(
              endpoint: endpoint,
              cluster: ClusterId.waterTankLevelMonitoring,
              label: text.tank,
              text: text,
            ),
            MatterBatterySection(endpoint: endpoint, text: text),
          ],
        );
      },
    );
  }
}

class MatterCabinetPanel extends StatelessWidget {
  const MatterCabinetPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final hasTempCtrl = endpoint.hasCluster(ClusterId.temperatureControl);
        final setpoint = hasTempCtrl ? CabinetControl.setpoint(endpoint) : null;
        final range = hasTempCtrl
            ? CabinetControl.range(endpoint)
            : (CabinetControl.defaultMin, CabinetControl.defaultMax);
        final levels = hasTempCtrl
            ? CabinetControl.supportedLevels(endpoint)
            : const <String>[];
        final selectedLevel = hasTempCtrl
            ? CabinetControl.selectedLevel(endpoint)
            : null;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (endpoint.hasCluster(ClusterId.temperatureMeasurement))
              MatterMetric(
                label: text.temperature,
                value: matterReading(MatterMeasurements.temperature(endpoint)),
                unit: '℃',
              ),
            if (hasTempCtrl && CabinetControl.supportsNumber(endpoint))
              MatterCommandSlider(
                icon: Icons.kitchen_outlined,
                label: text.temperature,
                min: range.$1,
                max: range.$2,
                value: setpoint,
                enabled: matterAdjustable(
                  endpoint,
                  valueKnown: setpoint != null,
                ),
                display: (value) => '${ThermostatControl.format(value)} ℃',
                onCommit: (value) =>
                    CabinetControl.setTemperature(endpoint, value),
              ),
            if (hasTempCtrl &&
                CabinetControl.supportsLevel(endpoint) &&
                levels.isNotEmpty)
              MatterChoiceChips(
                options: [
                  for (var i = 0; i < levels.length; i++) (i, levels[i]),
                ],
                selected: selectedLevel,
                enabled: endpoint.online,
                onSelected: (value) => runMatterAction(
                  context,
                  () => CabinetControl.setTemperatureLevel(endpoint, value),
                ),
              ),
            MatterModeBaseSection(
              endpoint: endpoint,
              cluster:
                  ClusterId.refrigeratorAndTemperatureControlledCabinetMode,
              label: text.mode,
            ),
            MatterAlarmSection(
              endpoint: endpoint,
              cluster: ClusterId.refrigeratorAlarm,
              text: text,
            ),
          ],
        );
      },
    );
  }
}

class MatterMicrowavePanel extends StatefulWidget {
  const MatterMicrowavePanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  State<MatterMicrowavePanel> createState() => _MatterMicrowavePanelState();
}

class _MatterMicrowavePanelState extends State<MatterMicrowavePanel> {
  int? _seconds;
  int? _power;
  int? _wattIndex;

  String _opStateLabel(int? state) => switch (state) {
    ApplianceControl.stateStopped => widget.text.stopped,
    ApplianceControl.stateRunning => widget.text.running,
    ApplianceControl.statePaused => widget.text.paused,
    ApplianceControl.stateError => widget.text.error,
    _ => '—',
  };

  @override
  Widget build(BuildContext context) {
    final endpoint = widget.endpoint;
    final text = widget.text;
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final powerRange = MicrowaveControl.powerRange(endpoint);
        final watts = MicrowaveControl.supportedWatts(endpoint);
        final maxSeconds = MicrowaveControl.maxCookTime(
          endpoint,
        ).clamp(10, 3600);
        final seconds = (_seconds ?? MicrowaveControl.cookTime(endpoint) ?? 60)
            .clamp(10, maxSeconds);
        final power =
            (_power ?? MicrowaveControl.power(endpoint) ?? powerRange.$2).clamp(
              powerRange.$1,
              powerRange.$2,
            );
        final wattIndex =
            _wattIndex ?? MicrowaveControl.selectedWattIndex(endpoint) ?? 0;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.operationalState))
              MatterMetric(
                label: text.state,
                value: _opStateLabel(ApplianceControl.state(endpoint)),
              ),
            MatterModeBaseSection(
              endpoint: endpoint,
              cluster: ClusterId.microwaveOvenMode,
              label: text.mode,
            ),
            if (endpoint.hasCluster(ClusterId.microwaveOvenControl)) ...[
              Row(
                children: [
                  const Icon(Icons.timer_outlined),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${text.cookTime}  $seconds s'),
                        Slider(
                          min: 10,
                          max: maxSeconds.toDouble(),
                          value: seconds.toDouble(),
                          onChanged: endpoint.online
                              ? (v) => setState(() => _seconds = v.round())
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (watts.isNotEmpty)
                MatterChoiceChips(
                  options: [
                    for (var i = 0; i < watts.length; i++) (i, '${watts[i]} W'),
                  ],
                  selected: wattIndex,
                  enabled: endpoint.online,
                  onSelected: (v) => setState(() => _wattIndex = v),
                )
              else
                Row(
                  children: [
                    const Icon(Icons.bolt_outlined),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${text.power}  $power'),
                          Slider(
                            min: powerRange.$1.toDouble(),
                            max: powerRange.$2.toDouble(),
                            value: power.toDouble(),
                            onChanged: endpoint.online
                                ? (v) => setState(() => _power = v.round())
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
            MatterActionRow(
              enabled: endpoint.online,
              actions: [
                if (endpoint.hasCluster(ClusterId.microwaveOvenControl)) ...[
                  (
                    text.start,
                    () => watts.isNotEmpty
                        ? MicrowaveControl.startWithWattIndex(
                            endpoint,
                            seconds: seconds,
                            wattIndex: wattIndex,
                          )
                        : MicrowaveControl.start(
                            endpoint,
                            seconds: seconds,
                            power: power,
                          ),
                  ),
                  (
                    text.addTime,
                    () => MicrowaveControl.addMoreTime(endpoint, 30),
                  ),
                ],
                if (endpoint.hasCluster(ClusterId.operationalState)) ...[
                  (
                    text.pause,
                    () => ApplianceControl.invoke(
                      endpoint,
                      ApplianceControl.commandPause,
                    ),
                  ),
                  (
                    text.stop,
                    () => ApplianceControl.invoke(
                      endpoint,
                      ApplianceControl.commandStop,
                    ),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

class MatterChimePanel extends StatelessWidget {
  const MatterChimePanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final enabled = ChimeControl.enabled(endpoint);
        final sounds = ChimeControl.sounds(endpoint);
        final selected = ChimeControl.selected(endpoint);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(text.enable),
              value: enabled ?? false,
              onChanged: endpoint.online && enabled != null
                  ? (value) => runMatterAction(
                      context,
                      () => ChimeControl.setEnabled(endpoint, value),
                    )
                  : null,
            ),
            if (sounds.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Text(
                  text.sound,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              MatterChoiceChips(
                options: sounds,
                selected: selected,
                enabled: endpoint.online,
                onSelected: (value) => runMatterAction(
                  context,
                  () => ChimeControl.select(endpoint, value),
                ),
              ),
            ],
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: endpoint.online
                  ? () => runMatterAction(
                      context,
                      () => ChimeControl.play(endpoint),
                    )
                  : null,
              child: Text(text.play),
            ),
          ],
        );
      },
    );
  }
}

class MatterModePanel extends StatelessWidget {
  const MatterModePanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final modes = ModeSelectControl.modes(endpoint);
        final current = ModeSelectControl.current(endpoint);
        if (modes.isEmpty) {
          return MatterMetric(label: text.mode, value: '${current ?? '—'}');
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            MatterChoiceChips(
              options: modes,
              selected: current,
              enabled: matterChoicesEnabled(
                endpoint,
                currentKnown: current != null,
              ),
              onSelected: (value) => runMatterAction(
                context,
                () => ModeSelectControl.changeTo(endpoint, value),
              ),
            ),
          ],
        );
      },
    );
  }
}

class MatterEvsePanel extends StatelessWidget {
  const MatterEvsePanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String _stateLabel(int? state) => switch (state) {
    EvseControl.stateNotPluggedIn => text.notPluggedIn,
    EvseControl.stateNoDemand || EvseControl.stateDemand => text.pluggedIn,
    EvseControl.stateCharging => text.charging,
    EvseControl.stateDischarging => text.discharging,
    EvseControl.stateEnding => text.stopped,
    EvseControl.stateFault => text.fault,
    _ => '—',
  };

  String _supplyLabel(int? state) => switch (state) {
    EvseControl.supplyDisabled => text.disable,
    EvseControl.supplyCharging => text.charging,
    EvseControl.supplyDischarging => text.discharging,
    _ => '—',
  };

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final energy = EvseControl.sessionWattHours(endpoint);
        final supply = EvseControl.supplyState(endpoint);
        final currentRange = EvseControl.currentRange(endpoint);
        final userMax = EvseControl.userMaxCurrentMilliAmps(endpoint);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MatterMetric(
              label: text.state,
              value: _stateLabel(EvseControl.state(endpoint)),
            ),
            if (supply != null)
              MatterMetric(label: text.power, value: _supplyLabel(supply)),
            if (energy != null)
              MatterMetric(
                label: text.sessionEnergy,
                value: energy.toStringAsFixed(0),
                unit: 'Wh',
              ),
            MatterModeBaseSection(
              endpoint: endpoint,
              cluster: ClusterId.energyEvseMode,
              label: text.mode,
            ),
            if (userMax != null)
              MatterCommandSlider(
                icon: Icons.ev_station_outlined,
                label: text.maxCurrent,
                min: (currentRange.$1 / 1000).round(),
                max: (currentRange.$2 / 1000).round(),
                value: (userMax / 1000).round(),
                enabled: endpoint.online,
                display: (amps) => '$amps A',
                onCommit: (amps) =>
                    EvseControl.setUserMaxCurrent(endpoint, amps * 1000),
              ),
            const SizedBox(height: 4),
            MatterActionRow(
              enabled: endpoint.online,
              actions: [
                (text.enable, () => EvseControl.enable(endpoint)),
                (text.disable, () => EvseControl.disable(endpoint)),
              ],
            ),
          ],
        );
      },
    );
  }
}

class MatterClosurePanel extends StatelessWidget {
  const MatterClosurePanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String _stateLabel(int? state) => switch (state) {
    ClosureMotion.stateStopped => text.stopped,
    ClosureMotion.stateMoving => text.transitioning,
    ClosureMotion.stateWaiting => text.paused,
    ClosureMotion.stateError => text.error,
    _ => '—',
  };

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final pos = ClosureMotion.position(endpoint);
        final posLabel = switch (pos) {
          ClosureMotion.positionClosed => text.closed,
          ClosureMotion.positionOpen => text.open,
          _ => null,
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MatterMetric(
              label: text.state,
              value: _stateLabel(ClosureMotion.state(endpoint)),
            ),
            if (posLabel != null)
              MatterMetric(label: text.position, value: posLabel),
            MatterActionRow(
              enabled: endpoint.online,
              actions: [
                (text.open, () => ClosureMotion.open(endpoint)),
                (text.stop, () => ClosureMotion.stop(endpoint)),
                (text.close, () => ClosureMotion.close(endpoint)),
              ],
            ),
          ],
        );
      },
    );
  }
}

class MatterDimensionPanel extends StatelessWidget {
  const MatterDimensionPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final position = ClosureDimensionControl.position(endpoint);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (ClosureDimensionControl.positioning(endpoint))
              MatterCommandSlider(
                icon: Icons.sensor_door_outlined,
                label: text.position,
                min: 0,
                max: 10000,
                value: position,
                enabled: endpoint.online,
                display: (v) => '${ClosureDimensionControl.percentText(v)}%',
                onCommit: (value) =>
                    ClosureDimensionControl.moveTo(endpoint, value),
              ),
            MatterActionRow(
              enabled: endpoint.online,
              actions: [
                (
                  '−',
                  () => ClosureDimensionControl.step(
                    endpoint,
                    ClosureDimensionControl.stepDecrease,
                  ),
                ),
                (
                  '+',
                  () => ClosureDimensionControl.step(
                    endpoint,
                    ClosureDimensionControl.stepIncrease,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class MatterMeterPanel extends StatelessWidget {
  const MatterMeterPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String? _meterTypeLabel(int? type) => switch (type) {
    MeterIdentity.typeUtility => 'Utility',
    MeterIdentity.typePrivate => 'Private',
    MeterIdentity.typeGeneric => 'Generic',
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final watts = MeterReadings.watts(endpoint);
        final volts = MeterReadings.volts(endpoint);
        final amps = MeterReadings.amps(endpoint);
        final hz = MeterReadings.hertz(endpoint);
        final imported = MeterReadings.importedWattHours(endpoint);
        final exported = MeterReadings.exportedWattHours(endpoint);
        final meterType = _meterTypeLabel(MeterIdentity.meterType(endpoint));
        final serial = MeterIdentity.serialNumber(endpoint);
        final pod = MeterIdentity.pointOfDelivery(endpoint);
        final proto = MeterIdentity.protocolVersion(endpoint);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (watts != null)
              MatterMetric(
                label: text.power,
                value: watts.toStringAsFixed(1),
                unit: 'W',
              ),
            if (volts != null)
              MatterMetric(
                label: text.voltage,
                value: volts.toStringAsFixed(1),
                unit: 'V',
              ),
            if (amps != null)
              MatterMetric(
                label: text.current,
                value: amps.toStringAsFixed(2),
                unit: 'A',
              ),
            if (hz != null)
              MatterMetric(
                label: text.frequency,
                value: hz.toStringAsFixed(1),
                unit: 'Hz',
              ),
            if (imported != null)
              MatterMetric(
                label: text.energyImported,
                value: imported.toStringAsFixed(0),
                unit: 'Wh',
              ),
            if (exported != null)
              MatterMetric(
                label: text.energyExported,
                value: exported.toStringAsFixed(0),
                unit: 'Wh',
              ),
            if (meterType != null)
              MatterMetric(label: text.meterType, value: meterType),
            if (serial != null)
              MatterMetric(label: text.serialNumber, value: serial),
            if (pod != null)
              MatterMetric(label: text.pointOfDelivery, value: pod),
            if (proto != null) MatterMetric(label: text.details, value: proto),
            if (endpoint.hasCluster(ClusterId.commodityMetering))
              () {
                final quantities = CommodityMeteringReadings.quantities(
                  endpoint,
                );
                if (quantities.isEmpty) return const SizedBox.shrink();
                return MatterMetric(
                  label: text.energyImported,
                  value: quantities.join(', '),
                );
              }(),
          ],
        );
      },
    );
  }
}

class MatterPricePanel extends StatelessWidget {
  const MatterPricePanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final rawPrice = CommodityPriceReading.rawPrice(endpoint);
        final currency = CommodityPriceReading.currency(endpoint);
        final unit = CommodityPriceReading.unitLabel(
          CommodityPriceReading.tariffUnit(endpoint) ??
              CommodityTariffReadings.tariffUnit(endpoint),
        );
        final description =
            CommodityPriceReading.description(endpoint) ??
            CommodityTariffReadings.tariffLabel(endpoint);
        final provider = CommodityTariffReadings.providerName(endpoint);
        final formatted = rawPrice == null
            ? '—'
            : currency != null
            ? CommodityPriceReading.format(
                rawPrice,
                currency.code,
                currency.decimals,
              )
            : '$rawPrice';
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MatterMetric(
              label: description ?? text.price,
              value: unit == null ? formatted : '$formatted / $unit',
            ),
            if (provider != null)
              MatterMetric(label: text.details, value: provider),
          ],
        );
      },
    );
  }
}

class MatterCommandPanel extends StatelessWidget {
  const MatterCommandPanel({
    super.key,
    required this.endpoint,
    required this.text,
    required this.readState,
    required this.actions,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;
  final int? Function(MatterEndpointApi endpoint) readState;
  final List<(String, Future<void> Function())> actions;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MatterMetric(
              label: text.state,
              value: '${readState(endpoint) ?? '—'}',
            ),
            MatterActionRow(enabled: endpoint.online, actions: actions),
          ],
        );
      },
    );
  }
}

class MatterActionRow extends StatelessWidget {
  const MatterActionRow({
    super.key,
    required this.actions,
    this.enabled = true,
  });

  final List<(String, Future<void> Function())> actions;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (label, action) in actions)
          FilledButton.tonal(
            onPressed: enabled ? () => runMatterAction(context, action) : null,
            child: Text(label),
          ),
      ],
    );
  }
}

class MatterGenericPanel extends StatelessWidget {
  const MatterGenericPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final types = endpoint.deviceTypes
            .map((id) => DeviceTypeId.name(id) ?? '0x${id.toRadixString(16)}')
            .join(', ');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            MatterActionsSection(endpoint: endpoint, text: text),
            MatterBatterySection(endpoint: endpoint, text: text),
            Text('${text.deviceTypes}: ${types.isEmpty ? '—' : types}'),
            for (final cluster in endpoint.serverClusters)
              _ClusterTile(endpoint: endpoint, cluster: cluster, text: text),
          ],
        );
      },
    );
  }
}

class _ClusterTile extends StatelessWidget {
  const _ClusterTile({
    required this.endpoint,
    required this.cluster,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final int cluster;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    final attributes = endpoint.attributesOf(cluster);
    final ids = attributes.keys.toList()..sort();
    final name =
        ClusterId.name(cluster) ??
        '0x${cluster.toRadixString(16).padLeft(4, '0')}';
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(name),
      subtitle: Text('${ids.length} ${text.attributes}'),
      children: [
        for (final id in ids)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('0x${id.toRadixString(16).padLeft(4, '0')}'),
            subtitle: Text('${attributes[id]!.toDart()}'),
          ),
      ],
    );
  }
}
