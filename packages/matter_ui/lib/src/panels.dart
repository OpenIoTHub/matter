import 'package:flutter/material.dart';
import 'package:matter/controls.dart';
import 'package:matter/matter.dart';

import 'text.dart';
import 'widgets.dart';

/// The panel for [endpoint], chosen from its primary device type.
Widget matterEndpointPanel(
  MatterEndpointApi endpoint, {
  MatterUiText text = const MatterUiText(),
}) {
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
    DeviceTypeId.cooktop => MatterOnOffPanel(
      endpoint: endpoint,
      onLabel: text.on,
      offLabel: text.off,
    ),
    DeviceTypeId.doorLock => MatterLockPanel(endpoint: endpoint, text: text),
    DeviceTypeId.windowCovering => MatterCoveringPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.thermostat ||
    DeviceTypeId.roomAirConditioner ||
    DeviceTypeId.waterHeater => MatterThermostatPanel(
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
    DeviceTypeId.roboticVacuumCleaner => MatterCommandPanel(
      endpoint: endpoint,
      text: text,
      readState: VacuumControl.state,
      actions: [
        (
          text.pause,
          () => VacuumControl.invoke(endpoint, VacuumControl.commandPause),
        ),
        (
          text.resume,
          () => VacuumControl.invoke(endpoint, VacuumControl.commandResume),
        ),
        (
          text.goHome,
          () => VacuumControl.invoke(endpoint, VacuumControl.commandGoHome),
        ),
      ],
    ),
    DeviceTypeId.waterValve => MatterValvePanel(endpoint: endpoint, text: text),
    DeviceTypeId.pump => _withOnOff(endpoint, text),
    DeviceTypeId.temperatureControlledCabinet => MatterCabinetPanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.dishwasher ||
    DeviceTypeId.laundryWasher ||
    DeviceTypeId.laundryDryer => MatterCommandPanel(
      endpoint: endpoint,
      text: text,
      readState: ApplianceControl.state,
      actions: [
        (
          text.start,
          () =>
              ApplianceControl.invoke(endpoint, ApplianceControl.commandStart),
        ),
        (
          text.pause,
          () =>
              ApplianceControl.invoke(endpoint, ApplianceControl.commandPause),
        ),
        (
          text.resume,
          () =>
              ApplianceControl.invoke(endpoint, ApplianceControl.commandResume),
        ),
        (
          text.stop,
          () => ApplianceControl.invoke(endpoint, ApplianceControl.commandStop),
        ),
      ],
    ),
    DeviceTypeId.microwaveOven => MatterMicrowavePanel(
      endpoint: endpoint,
      text: text,
    ),
    DeviceTypeId.speaker ||
    DeviceTypeId.chime ||
    DeviceTypeId.doorbell => MatterChimePanel(endpoint: endpoint, text: text),
    DeviceTypeId.modeSelect => MatterModePanel(endpoint: endpoint, text: text),
    DeviceTypeId.energyEvse => MatterEvsePanel(endpoint: endpoint, text: text),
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
    _ => MatterGenericPanel(endpoint: endpoint, text: text),
  };
}

Widget _withOnOff(MatterEndpointApi endpoint, MatterUiText text) {
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (endpoint.hasCluster(ClusterId.onOff))
        MatterOnOffPanel(
          endpoint: endpoint,
          onLabel: text.on,
          offLabel: text.off,
        ),
    ],
  );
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
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(
                endpoint: endpoint,
                onLabel: text.on,
                offLabel: text.off,
              ),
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

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        String flag(bool? value, String yes, String no) =>
            value == null ? '—' : (value ? yes : no);
        final leak =
            endpoint.primaryDeviceType == DeviceTypeId.waterLeakDetector;
        return Column(
          mainAxisSize: MainAxisSize.min,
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
                value: '${MatterMeasurements.airQuality(endpoint) ?? '—'}',
              ),
            if (endpoint.hasCluster(ClusterId.booleanState))
              MatterMetric(
                label: leak ? text.leak : text.contact,
                value: flag(
                  MatterMeasurements.contact(endpoint),
                  leak ? text.leak : text.open,
                  leak ? text.dry : text.closed,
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

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final state = DoorLockControl.lockState(endpoint);
        final enabled =
            endpoint.online &&
            state != null &&
            DoorLockControl.actuatorEnabled(endpoint);
        final label = switch (state) {
          DoorLockControl.stateLocked => text.locked,
          DoorLockControl.stateUnlocked ||
          DoorLockControl.stateUnlatched => text.unlocked,
          _ => '—',
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lock_outline),
              title: Text(label),
            ),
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
              ],
            ),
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
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MatterActionRow(
              actions: [
                (text.open, () => WindowCoveringControl.open(endpoint)),
                (text.stop, () => WindowCoveringControl.stop(endpoint)),
                (text.closed, () => WindowCoveringControl.close(endpoint)),
              ],
            ),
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
        final room = ThermostatControl.localTemperature(endpoint);
        final mode = ThermostatControl.systemMode(endpoint);
        final heat = ThermostatControl.range(endpoint, heating: true);
        final cool = ThermostatControl.range(endpoint, heating: false);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(
                endpoint: endpoint,
                onLabel: text.on,
                offLabel: text.off,
              ),
            MatterMetric(
              label: text.room,
              value: room == null
                  ? '—'
                  : ThermostatControl.format((room * 100).round()),
              unit: '℃',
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
        );
      },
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
        final mode = FanSpeedControl.mode(endpoint);
        final percent = FanSpeedControl.percent(endpoint);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(
                endpoint: endpoint,
                onLabel: text.on,
                offLabel: text.off,
              ),
            MatterChoiceChips(
              options: [
                (FanSpeedControl.modeOff, text.off),
                (FanSpeedControl.modeLow, text.low),
                (FanSpeedControl.modeMedium, text.medium),
                (FanSpeedControl.modeHigh, text.high),
                (FanSpeedControl.modeOn, text.on),
              ],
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
                active: mode != FanSpeedControl.modeOff,
              ),
              display: (value) => '$value%',
              onCommit: (value) => FanSpeedControl.setPercent(endpoint, value),
            ),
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

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MatterMetric(
              label: text.state,
              value: '${ValveControl.state(endpoint) ?? '—'}',
            ),
            MatterActionRow(
              actions: [
                (text.open, () => ValveControl.open(endpoint)),
                (text.closed, () => ValveControl.close(endpoint)),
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
        final setpoint = CabinetControl.setpoint(endpoint);
        final range = CabinetControl.range(endpoint);
        return MatterCommandSlider(
          icon: Icons.kitchen_outlined,
          label: text.temperature,
          min: range.$1,
          max: range.$2,
          value: setpoint,
          enabled: endpoint.online && setpoint != null,
          display: (value) => '${ThermostatControl.format(value)} ℃',
          onCommit: (value) => CabinetControl.setTemperature(endpoint, value),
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
  @override
  Widget build(BuildContext context) {
    final endpoint = widget.endpoint;
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final power = MicrowaveControl.powerRange(endpoint);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MatterMetric(
              label: widget.text.state,
              value: '${MicrowaveControl.cookTime(endpoint) ?? '—'} s',
            ),
            FilledButton.tonal(
              onPressed: endpoint.online
                  ? () => runMatterAction(
                      context,
                      () => MicrowaveControl.start(
                        endpoint,
                        seconds: 60,
                        power: power.$2,
                      ),
                    )
                  : null,
              child: Text(widget.text.start),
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
        return Column(
          mainAxisSize: MainAxisSize.min,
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
        return MatterMetric(
          label: text.mode,
          value: '${ModeSelectControl.current(endpoint) ?? '—'}',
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

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final energy = EvseControl.sessionWattHours(endpoint);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MatterMetric(
              label: text.state,
              value: '${EvseControl.state(endpoint) ?? '—'}',
            ),
            if (energy != null)
              MatterMetric(label: 'Wh', value: energy.toStringAsFixed(0)),
            MatterActionRow(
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

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MatterMetric(
              label: text.state,
              value: '${ClosureMotion.state(endpoint) ?? '—'}',
            ),
            MatterActionRow(
              actions: [
                (text.open, () => ClosureMotion.open(endpoint)),
                (text.stop, () => ClosureMotion.stop(endpoint)),
                (text.closed, () => ClosureMotion.close(endpoint)),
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
        return MatterCommandSlider(
          icon: Icons.sensor_door_outlined,
          label: text.position,
          min: 0,
          max: 10000,
          value: position,
          enabled: endpoint.online,
          display: ClosureDimensionControl.percentText,
          onCommit: (value) => ClosureDimensionControl.moveTo(endpoint, value),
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

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (MeterReadings.watts(endpoint) != null)
              MatterMetric(
                label: 'W',
                value: MeterReadings.watts(endpoint)!.toStringAsFixed(1),
              ),
            if (MeterReadings.volts(endpoint) != null)
              MatterMetric(
                label: 'V',
                value: MeterReadings.volts(endpoint)!.toStringAsFixed(1),
              ),
            if (MeterIdentity.serialNumber(endpoint) != null)
              MatterMetric(
                label: text.deviceTypes,
                value: MeterIdentity.serialNumber(endpoint)!,
              ),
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
        final price = CommodityPriceReading.rawPrice(endpoint);
        final description = CommodityPriceReading.description(endpoint);
        return MatterMetric(
          label: description ?? text.state,
          value: price == null ? '—' : '$price',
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
          children: [
            MatterMetric(
              label: text.state,
              value: '${readState(endpoint) ?? '—'}',
            ),
            MatterActionRow(actions: actions),
          ],
        );
      },
    );
  }
}

class MatterActionRow extends StatelessWidget {
  const MatterActionRow({super.key, required this.actions});

  final List<(String, Future<void> Function())> actions;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final (label, action) in actions)
          FilledButton.tonal(
            onPressed: () => runMatterAction(context, action),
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
              MatterOnOffPanel(
                endpoint: endpoint,
                onLabel: text.on,
                offLabel: text.off,
              ),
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
