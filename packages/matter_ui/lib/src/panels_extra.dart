import 'package:flutter/material.dart';
import 'package:matter/controls.dart';
import 'package:matter/matter.dart';

import 'panels.dart';
import 'text.dart';
import 'widgets.dart';

/// Shared helper: ModeBase cluster selector chips (used by Vacuum, Appliances, EVSE, WaterHeater, etc.).
class MatterModeBaseSection extends StatelessWidget {
  const MatterModeBaseSection({
    super.key,
    required this.endpoint,
    required this.cluster,
    required this.label,
  });

  final MatterEndpointApi endpoint;
  final int cluster;
  final String label;

  @override
  Widget build(BuildContext context) {
    if (!endpoint.hasCluster(cluster)) return const SizedBox.shrink();
    final modes = ModeBaseControl.modes(endpoint, cluster);
    final current = ModeBaseControl.current(endpoint, cluster);
    if (modes.isEmpty) {
      return MatterMetric(label: label, value: '${current ?? '—'}');
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(label, style: Theme.of(context).textTheme.labelMedium),
        ),
        MatterChoiceChips(
          options: modes,
          selected: current,
          enabled: matterChoicesEnabled(
            endpoint,
            currentKnown: current != null,
          ),
          onSelected: (value) => runMatterAction(
            context,
            () => ModeBaseControl.changeTo(endpoint, cluster, value),
          ),
        ),
      ],
    );
  }
}

/// Shared helper: ResourceMonitoring (HEPA / Activated Carbon / Water Tank).
class MatterResourceSection extends StatelessWidget {
  const MatterResourceSection({
    super.key,
    required this.endpoint,
    required this.cluster,
    required this.label,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final int cluster;
  final String label;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    if (!endpoint.hasCluster(cluster)) return const SizedBox.shrink();
    final condition = ResourceMonitoringControl.condition(endpoint, cluster);
    final indication = ResourceMonitoringControl.changeIndication(
      endpoint,
      cluster,
    );
    final status = switch (indication) {
      ResourceMonitoringControl.indicationOk => text.normal,
      ResourceMonitoringControl.indicationWarning => text.warning,
      ResourceMonitoringControl.indicationCritical => text.critical,
      _ => null,
    };
    final valueText = condition != null
        ? (status == null ? '$condition%' : '$condition% ($status)')
        : (status ?? '—');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MatterMetric(label: label, value: valueText),
        if (indication != null &&
            indication != ResourceMonitoringControl.indicationOk)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: endpoint.online
                  ? () => runMatterAction(
                      context,
                      () => ResourceMonitoringControl.resetCondition(
                        endpoint,
                        cluster,
                      ),
                    )
                  : null,
              child: Text(text.resetFilter),
            ),
          ),
      ],
    );
  }
}

/// Shared helper: AlarmBase section (DishwasherAlarm / RefrigeratorAlarm / TemperatureAlarm).
class MatterAlarmSection extends StatelessWidget {
  const MatterAlarmSection({
    super.key,
    required this.endpoint,
    required this.cluster,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final int cluster;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    if (!endpoint.hasCluster(cluster)) return const SizedBox.shrink();
    final state = AlarmControl.state(endpoint, cluster);
    if (state == null) return const SizedBox.shrink();
    final active = state != 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MatterMetric(
          label: text.alarm,
          value: active
              ? '${text.warning} (0x${state.toRadixString(16)})'
              : text.normal,
        ),
        if (active && AlarmControl.resetSupported(endpoint, cluster))
          TextButton(
            onPressed: endpoint.online
                ? () => runMatterAction(
                    context,
                    () => AlarmControl.reset(endpoint, cluster, state),
                  )
                : null,
            child: Text(text.resetAlarm),
          ),
      ],
    );
  }
}

/// Shared helper: Battery level from PowerSource cluster (if present on endpoint).
class MatterBatterySection extends StatelessWidget {
  const MatterBatterySection({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    if (!endpoint.hasCluster(ClusterId.powerSource)) {
      return const SizedBox.shrink();
    }
    final pct = PowerSourceReadings.batteryPercent(endpoint);
    if (pct == null) return const SizedBox.shrink();
    final charging =
        PowerSourceReadings.chargeState(endpoint) ==
        PowerSourceReadings.chargeStateCharging;
    return MatterMetric(
      label: text.battery,
      value: charging ? '$pct% (${text.charging})' : '$pct%',
    );
  }
}

/// Shared helper: Actions cluster quick triggers.
class MatterActionsSection extends StatelessWidget {
  const MatterActionsSection({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    if (!endpoint.hasCluster(ClusterId.actions)) return const SizedBox.shrink();
    final actions = ActionsControl.actions(endpoint);
    if (actions.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(
            text.actions,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
        MatterActionRow(
          enabled: endpoint.online,
          actions: [
            for (final action in actions)
              (
                action.name,
                () => ActionsControl.instantAction(endpoint, action.id),
              ),
          ],
        ),
      ],
    );
  }
}

/// Smoke / CO Alarm panel (0x0076).
class MatterSmokeAlarmPanel extends StatelessWidget {
  const MatterSmokeAlarmPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String _expressedLabel(int? state) => switch (state) {
    SmokeAlarmControl.expressedNormal => text.normal,
    SmokeAlarmControl.expressedSmoke => text.smoke,
    SmokeAlarmControl.expressedCo => text.carbonMonoxide,
    SmokeAlarmControl.expressedBattery => text.battery,
    SmokeAlarmControl.expressedTesting => text.testing,
    SmokeAlarmControl.expressedFault => text.fault,
    SmokeAlarmControl.expressedEndOfService => text.endOfService,
    _ => '—',
  };

  String _levelLabel(int? level) => switch (level) {
    SmokeAlarmControl.levelNormal => text.normal,
    SmokeAlarmControl.levelWarning => text.warning,
    SmokeAlarmControl.levelCritical => text.critical,
    _ => '—',
  };

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final expressed = SmokeAlarmControl.expressedState(endpoint);
        final smoke = SmokeAlarmControl.smokeState(endpoint);
        final co = SmokeAlarmControl.coState(endpoint);
        final battery = SmokeAlarmControl.batteryAlert(endpoint);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MatterMetric(label: text.state, value: _expressedLabel(expressed)),
            if (smoke != null)
              MatterMetric(label: text.smoke, value: _levelLabel(smoke)),
            if (co != null)
              MatterMetric(label: text.carbonMonoxide, value: _levelLabel(co)),
            if (battery != null)
              MatterMetric(label: text.battery, value: _levelLabel(battery)),
            MatterBatterySection(endpoint: endpoint, text: text),
            const SizedBox(height: 4),
            FilledButton.tonal(
              onPressed: endpoint.online
                  ? () => runMatterAction(
                      context,
                      () => SmokeAlarmControl.selfTest(endpoint),
                    )
                  : null,
              child: Text(text.selfTest),
            ),
          ],
        );
      },
    );
  }
}

/// Pump panel (0x0303): On/Off + Speed + OperationMode + optional sensors.
class MatterPumpPanel extends StatelessWidget {
  const MatterPumpPanel({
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
        final mode = PumpControl.mode(endpoint);
        final speed = PumpControl.speed(endpoint);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (speed != null)
              MatterMetric(label: text.speed, value: '$speed', unit: 'RPM'),
            if (endpoint.hasCluster(ClusterId.pumpConfigurationAndControl)) ...[
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Text(
                  text.mode,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              MatterChoiceChips(
                options: [
                  (PumpControl.modeNormal, text.normal),
                  (PumpControl.modeMinimum, text.minimum),
                  (PumpControl.modeMaximum, text.maximum),
                  (PumpControl.modeLocal, text.local),
                ],
                selected: mode,
                enabled: matterChoicesEnabled(
                  endpoint,
                  currentKnown: mode != null,
                ),
                onSelected: (value) => runMatterAction(
                  context,
                  () => PumpControl.setMode(endpoint, value),
                ),
              ),
            ],
            if (endpoint.hasCluster(ClusterId.flowMeasurement))
              MatterMetric(
                label: text.flow,
                value: matterReading(
                  MatterMeasurements.flow(endpoint),
                  digits: 0,
                ),
                unit: 'm³/h',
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
            if (endpoint.hasCluster(ClusterId.temperatureMeasurement))
              MatterMetric(
                label: text.temperature,
                value: matterReading(MatterMeasurements.temperature(endpoint)),
                unit: '℃',
              ),
          ],
        );
      },
    );
  }
}

/// Speaker panel (0x0022): On/Off + Volume (LevelControl without OnOff) + AudioOutput.
class MatterSpeakerPanel extends StatelessWidget {
  const MatterSpeakerPanel({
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
        final range = LevelControl.range(endpoint);
        final level = LevelControl.level(endpoint);
        final outputs = endpoint.hasCluster(ClusterId.audioOutput)
            ? AudioOutputControl.outputs(endpoint)
            : const <(int, String)>[];
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (endpoint.hasCluster(ClusterId.levelControl))
              MatterCommandSlider(
                icon: Icons.volume_up_outlined,
                label: text.volume,
                min: range.$1,
                max: range.$2,
                value: level,
                enabled: matterAdjustable(endpoint, valueKnown: level != null),
                display: (value) => '${LevelControl.percent(value, range)}%',
                onCommit: (value) => LevelControl.moveToLevel(endpoint, value),
              ),
            if (outputs.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  text.audioOutput,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              MatterChoiceChips(
                options: outputs,
                selected: AudioOutputControl.currentOutput(endpoint),
                enabled: endpoint.online,
                onSelected: (value) => runMatterAction(
                  context,
                  () => AudioOutputControl.selectOutput(endpoint, value),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Switch / Button / Doorbell panel (GenericSwitch, LightSwitches, Doorbell).
class MatterSwitchPanel extends StatelessWidget {
  const MatterSwitchPanel({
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
        final current = SwitchPosition.current(endpoint);
        final total = SwitchPosition.positions(endpoint);
        final posText = current == null
            ? '—'
            : (total == null ? '$current' : '$current / $total');
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (endpoint.hasCluster(ClusterId.switchCluster))
              MatterMetric(label: text.position, value: posText),
            if (endpoint.hasCluster(ClusterId.chime))
              MatterChimePanel(endpoint: endpoint, text: text),
            MatterBatterySection(endpoint: endpoint, text: text),
          ],
        );
      },
    );
  }
}

/// Robotic Vacuum Cleaner panel (0x0074).
class MatterVacuumPanel extends StatelessWidget {
  const MatterVacuumPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String _stateLabel(int? state) => switch (state) {
    VacuumControl.stateStopped => text.stopped,
    VacuumControl.stateRunning => text.running,
    VacuumControl.statePaused => text.paused,
    VacuumControl.stateError => text.error,
    VacuumControl.stateSeekingCharger => text.seekingCharger,
    VacuumControl.stateCharging => text.charging,
    VacuumControl.stateDocked => text.docked,
    _ => '—',
  };

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final areas = endpoint.hasCluster(ClusterId.serviceArea)
            ? ServiceAreaControl.supportedAreas(endpoint)
            : const <(int, String)>[];
        final selectedAreas = endpoint.hasCluster(ClusterId.serviceArea)
            ? ServiceAreaControl.selectedAreas(endpoint).toSet()
            : const <int>{};
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MatterMetric(
              label: text.state,
              value: _stateLabel(VacuumControl.state(endpoint)),
            ),
            MatterActionRow(
              enabled: endpoint.online,
              actions: [
                (
                  text.pause,
                  () => VacuumControl.invoke(
                    endpoint,
                    VacuumControl.commandPause,
                  ),
                ),
                (
                  text.resume,
                  () => VacuumControl.invoke(
                    endpoint,
                    VacuumControl.commandResume,
                  ),
                ),
                (
                  text.goHome,
                  () => VacuumControl.invoke(
                    endpoint,
                    VacuumControl.commandGoHome,
                  ),
                ),
              ],
            ),
            MatterModeBaseSection(
              endpoint: endpoint,
              cluster: ClusterId.rvcRunMode,
              label: text.mode,
            ),
            MatterModeBaseSection(
              endpoint: endpoint,
              cluster: ClusterId.rvcCleanMode,
              label: '${text.mode} (Clean)',
            ),
            if (areas.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  text.areas,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final (id, name) in areas)
                    FilterChip(
                      label: Text(name),
                      selected: selectedAreas.contains(id),
                      onSelected: endpoint.online
                          ? (selected) {
                              final next = Set<int>.of(selectedAreas);
                              if (selected) {
                                next.add(id);
                              } else {
                                next.remove(id);
                              }
                              runMatterAction(
                                context,
                                () => ServiceAreaControl.selectAreas(
                                  endpoint,
                                  next.toList(),
                                ),
                              );
                            }
                          : null,
                    ),
                ],
              ),
            ],
            MatterBatterySection(endpoint: endpoint, text: text),
          ],
        );
      },
    );
  }
}

/// Appliances panel (Dishwasher, LaundryWasher, LaundryDryer, Oven, CookSurface).
class MatterAppliancePanel extends StatelessWidget {
  const MatterAppliancePanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String _opStateLabel(int? state) => switch (state) {
    ApplianceControl.stateStopped => text.stopped,
    ApplianceControl.stateRunning => text.running,
    ApplianceControl.statePaused => text.paused,
    ApplianceControl.stateError => text.error,
    _ => '—',
  };

  String _rinseLabel(int value) => switch (value) {
    LaundryWasherControlsControl.rinseNone => text.off,
    LaundryWasherControlsControl.rinseNormal => text.normal,
    LaundryWasherControlsControl.rinseExtra => text.high,
    LaundryWasherControlsControl.rinseMax => text.maximum,
    _ => '$value',
  };

  String _drynessLabel(int value) => switch (value) {
    LaundryDryerControlsControl.levelLow => text.low,
    LaundryDryerControlsControl.levelNormal => text.normal,
    LaundryDryerControlsControl.levelExtra => text.high,
    LaundryDryerControlsControl.levelMax => text.maximum,
    _ => '$value',
  };

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final hasOp = endpoint.hasCluster(ClusterId.operationalState);
        final hasOvenOp = endpoint.hasCluster(
          ClusterId.ovenCavityOperationalState,
        );
        final spinSpeeds = endpoint.hasCluster(ClusterId.laundryWasherControls)
            ? LaundryWasherControlsControl.spinSpeeds(endpoint)
            : const <String>[];
        final rinses = endpoint.hasCluster(ClusterId.laundryWasherControls)
            ? LaundryWasherControlsControl.supportedRinses(endpoint)
            : const <int>[];
        final dryness = endpoint.hasCluster(ClusterId.laundryDryerControls)
            ? LaundryDryerControlsControl.supportedLevels(endpoint)
            : const <int>[];
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (hasOp) ...[
              MatterMetric(
                label: text.state,
                value: _opStateLabel(ApplianceControl.state(endpoint)),
              ),
              MatterActionRow(
                enabled: endpoint.online,
                actions: [
                  (
                    text.start,
                    () => ApplianceControl.invoke(
                      endpoint,
                      ApplianceControl.commandStart,
                    ),
                  ),
                  (
                    text.pause,
                    () => ApplianceControl.invoke(
                      endpoint,
                      ApplianceControl.commandPause,
                    ),
                  ),
                  (
                    text.resume,
                    () => ApplianceControl.invoke(
                      endpoint,
                      ApplianceControl.commandResume,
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
              ),
            ] else if (hasOvenOp) ...[
              MatterMetric(
                label: text.state,
                value: _opStateLabel(OvenCavityControl.state(endpoint)),
              ),
              MatterActionRow(
                enabled: endpoint.online,
                actions: [
                  (
                    text.start,
                    () => OvenCavityControl.invoke(
                      endpoint,
                      OvenCavityControl.commandStart,
                    ),
                  ),
                  (
                    text.pause,
                    () => OvenCavityControl.invoke(
                      endpoint,
                      OvenCavityControl.commandPause,
                    ),
                  ),
                  (
                    text.resume,
                    () => OvenCavityControl.invoke(
                      endpoint,
                      OvenCavityControl.commandResume,
                    ),
                  ),
                  (
                    text.stop,
                    () => OvenCavityControl.invoke(
                      endpoint,
                      OvenCavityControl.commandStop,
                    ),
                  ),
                ],
              ),
            ],
            if (endpoint.hasCluster(ClusterId.temperatureControl))
              MatterCabinetPanel(endpoint: endpoint, text: text),
            if (endpoint.hasCluster(ClusterId.temperatureMeasurement))
              MatterMetric(
                label: text.temperature,
                value: matterReading(MatterMeasurements.temperature(endpoint)),
                unit: '℃',
              ),
            MatterModeBaseSection(
              endpoint: endpoint,
              cluster: ClusterId.dishwasherMode,
              label: text.mode,
            ),
            MatterModeBaseSection(
              endpoint: endpoint,
              cluster: ClusterId.laundryWasherMode,
              label: text.mode,
            ),
            MatterModeBaseSection(
              endpoint: endpoint,
              cluster: ClusterId.ovenMode,
              label: text.mode,
            ),
            if (spinSpeeds.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  text.spinSpeed,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              MatterChoiceChips(
                options: [
                  for (var i = 0; i < spinSpeeds.length; i++)
                    (i, spinSpeeds[i]),
                ],
                selected: LaundryWasherControlsControl.spinSpeedCurrent(
                  endpoint,
                ),
                enabled: endpoint.online,
                onSelected: (value) => runMatterAction(
                  context,
                  () => LaundryWasherControlsControl.setSpinSpeed(
                    endpoint,
                    value,
                  ),
                ),
              ),
            ],
            if (rinses.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  text.rinse,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              MatterChoiceChips(
                options: [for (final r in rinses) (r, _rinseLabel(r))],
                selected: LaundryWasherControlsControl.numberOfRinses(endpoint),
                enabled: endpoint.online,
                onSelected: (value) => runMatterAction(
                  context,
                  () => LaundryWasherControlsControl.setNumberOfRinses(
                    endpoint,
                    value,
                  ),
                ),
              ),
            ],
            if (dryness.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  text.dryness,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              MatterChoiceChips(
                options: [for (final d in dryness) (d, _drynessLabel(d))],
                selected: LaundryDryerControlsControl.selectedLevel(endpoint),
                enabled: endpoint.online,
                onSelected: (value) => runMatterAction(
                  context,
                  () => LaundryDryerControlsControl.setDrynessLevel(
                    endpoint,
                    value,
                  ),
                ),
              ),
            ],
            MatterAlarmSection(
              endpoint: endpoint,
              cluster: ClusterId.dishwasherAlarm,
              text: text,
            ),
            MatterAlarmSection(
              endpoint: endpoint,
              cluster: ClusterId.temperatureAlarm,
              text: text,
            ),
          ],
        );
      },
    );
  }
}

/// Energy / Solar / BatteryStorage / DeviceEnergyManagement / ElectricalSensor panel.
class MatterEnergyPanel extends StatelessWidget {
  const MatterEnergyPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String _esaStateLabel(int? state) => switch (state) {
    DeviceEnergyManagementControl.stateOffline => text.offline,
    DeviceEnergyManagementControl.stateOnline => text.online,
    DeviceEnergyManagementControl.stateFault => text.fault,
    DeviceEnergyManagementControl.statePowerAdjustActive => text.running,
    DeviceEnergyManagementControl.statePaused => text.paused,
    _ => '—',
  };

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final hasDem = endpoint.hasCluster(ClusterId.deviceEnergyManagement);
        final watts = MeterReadings.watts(endpoint);
        final volts = MeterReadings.volts(endpoint);
        final amps = MeterReadings.amps(endpoint);
        final hz = MeterReadings.hertz(endpoint);
        final imported = MeterReadings.importedWattHours(endpoint);
        final exported = MeterReadings.exportedWattHours(endpoint);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            MatterBatterySection(endpoint: endpoint, text: text),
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
            if (hasDem) ...[
              MatterMetric(
                label: text.state,
                value: _esaStateLabel(
                  DeviceEnergyManagementControl.esaState(endpoint),
                ),
              ),
              if (DeviceEnergyManagementControl.supportsPausable(endpoint))
                MatterActionRow(
                  enabled: endpoint.online,
                  actions: [
                    (
                      text.pause,
                      () => DeviceEnergyManagementControl.pause(endpoint),
                    ),
                    (
                      text.resume,
                      () => DeviceEnergyManagementControl.resume(endpoint),
                    ),
                    (
                      text.cancel,
                      () => DeviceEnergyManagementControl.cancel(endpoint),
                    ),
                  ],
                ),
            ],
            MatterModeBaseSection(
              endpoint: endpoint,
              cluster: ClusterId.deviceEnergyManagementMode,
              label: text.mode,
            ),
            if (endpoint.hasCluster(ClusterId.energyPreference))
              () {
                final balances = EnergyPreferenceControl.balances(endpoint);
                if (balances.isEmpty) return const SizedBox.shrink();
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      child: Text(
                        text.mode,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    MatterChoiceChips(
                      options: balances,
                      selected: EnergyPreferenceControl.currentBalance(
                        endpoint,
                      ),
                      enabled: endpoint.online,
                      onSelected: (v) => runMatterAction(
                        context,
                        () => EnergyPreferenceControl.setBalance(endpoint, v),
                      ),
                    ),
                  ],
                );
              }(),
            if (endpoint.hasCluster(ClusterId.electricalGridConditions))
              () {
                final intensity = ElectricalGridControl.gridCarbonIntensity(
                  endpoint,
                );
                if (intensity == null) return const SizedBox.shrink();
                return MatterMetric(
                  label: 'CO₂',
                  value: '$intensity',
                  unit: 'g/kWh',
                );
              }(),
          ],
        );
      },
    );
  }
}

/// Media / Video Player / Content App panel (0x0028, 0x0023, 0x0024).
class MatterMediaPanel extends StatelessWidget {
  const MatterMediaPanel({
    super.key,
    required this.endpoint,
    required this.text,
  });

  final MatterEndpointApi endpoint;
  final MatterUiText text;

  String _playbackStateLabel(int? state) => switch (state) {
    MediaPlaybackControl.statePlaying => text.playing,
    MediaPlaybackControl.statePaused => text.paused,
    MediaPlaybackControl.stateNotPlaying => text.stopped,
    MediaPlaybackControl.stateBuffering => text.buffering,
    _ => '—',
  };

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: endpoint,
      builder: (context) {
        final hasPlayback = endpoint.hasCluster(ClusterId.mediaPlayback);
        final hasKeypad = endpoint.hasCluster(ClusterId.keypadInput);
        final hasChannel = endpoint.hasCluster(ClusterId.channel);
        final hasLowPower = endpoint.hasCluster(ClusterId.lowPower);
        final inputs = endpoint.hasCluster(ClusterId.mediaInput)
            ? MediaInputControl.inputs(endpoint)
            : const <(int, String)>[];
        final outputs = endpoint.hasCluster(ClusterId.audioOutput)
            ? AudioOutputControl.outputs(endpoint)
            : const <(int, String)>[];
        final targets = endpoint.hasCluster(ClusterId.targetNavigator)
            ? TargetNavigatorControl.targets(endpoint)
            : const <(int, String)>[];
        final appName = endpoint.hasCluster(ClusterId.applicationBasic)
            ? ApplicationBasicReadings.applicationName(endpoint)
            : null;
        final channelName = hasChannel
            ? ChannelControl.currentChannelName(endpoint)
            : null;
        final levelRange = LevelControl.range(endpoint);
        final level = LevelControl.level(endpoint);

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (appName != null && appName.isNotEmpty)
              MatterMetric(label: text.mode, value: appName),
            if (hasPlayback) ...[
              MatterMetric(
                label: text.playback,
                value: _playbackStateLabel(
                  MediaPlaybackControl.state(endpoint),
                ),
              ),
              Wrap(
                spacing: 4,
                children: [
                  IconButton.filledTonal(
                    tooltip: 'Previous',
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => MediaPlaybackControl.previous(endpoint),
                          )
                        : null,
                    icon: const Icon(Icons.skip_previous),
                  ),
                  IconButton.filledTonal(
                    tooltip: text.play,
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => MediaPlaybackControl.play(endpoint),
                          )
                        : null,
                    icon: const Icon(Icons.play_arrow),
                  ),
                  IconButton.filledTonal(
                    tooltip: text.pause,
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => MediaPlaybackControl.pause(endpoint),
                          )
                        : null,
                    icon: const Icon(Icons.pause),
                  ),
                  IconButton.filledTonal(
                    tooltip: text.stop,
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => MediaPlaybackControl.stop(endpoint),
                          )
                        : null,
                    icon: const Icon(Icons.stop),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Next',
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => MediaPlaybackControl.next(endpoint),
                          )
                        : null,
                    icon: const Icon(Icons.skip_next),
                  ),
                ],
              ),
            ],
            if (endpoint.hasCluster(ClusterId.levelControl))
              MatterCommandSlider(
                icon: Icons.volume_up_outlined,
                label: text.volume,
                min: levelRange.$1,
                max: levelRange.$2,
                value: level,
                enabled: matterAdjustable(endpoint, valueKnown: level != null),
                display: (v) => '${LevelControl.percent(v, levelRange)}%',
                onCommit: (v) => LevelControl.moveToLevel(endpoint, v),
              ),
            if (hasChannel) ...[
              MatterMetric(label: text.channel, value: channelName ?? '—'),
              MatterActionRow(
                enabled: endpoint.online,
                actions: [
                  (
                    '${text.channel} -',
                    () => ChannelControl.skipChannel(endpoint, -1),
                  ),
                  (
                    '${text.channel} +',
                    () => ChannelControl.skipChannel(endpoint, 1),
                  ),
                ],
              ),
            ],
            if (hasKeypad) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  IconButton.outlined(
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => KeypadInputControl.sendKey(
                              endpoint,
                              KeypadInputControl.keyUp,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.keyboard_arrow_up),
                  ),
                  IconButton.outlined(
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => KeypadInputControl.sendKey(
                              endpoint,
                              KeypadInputControl.keyDown,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.keyboard_arrow_down),
                  ),
                  IconButton.outlined(
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => KeypadInputControl.sendKey(
                              endpoint,
                              KeypadInputControl.keyLeft,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.keyboard_arrow_left),
                  ),
                  IconButton.outlined(
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => KeypadInputControl.sendKey(
                              endpoint,
                              KeypadInputControl.keyRight,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.keyboard_arrow_right),
                  ),
                  FilledButton.tonal(
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => KeypadInputControl.sendKey(
                              endpoint,
                              KeypadInputControl.keySelect,
                            ),
                          )
                        : null,
                    child: const Text('OK'),
                  ),
                  IconButton.outlined(
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => KeypadInputControl.sendKey(
                              endpoint,
                              KeypadInputControl.keyExit,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  IconButton.outlined(
                    onPressed: endpoint.online
                        ? () => runMatterAction(
                            context,
                            () => KeypadInputControl.sendKey(
                              endpoint,
                              KeypadInputControl.keyRootMenu,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.home_outlined),
                  ),
                ],
              ),
            ],
            if (inputs.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  text.input,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              MatterChoiceChips(
                options: inputs,
                selected: MediaInputControl.currentInput(endpoint),
                enabled: endpoint.online,
                onSelected: (value) => runMatterAction(
                  context,
                  () => MediaInputControl.selectInput(endpoint, value),
                ),
              ),
            ],
            if (outputs.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  text.audioOutput,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              MatterChoiceChips(
                options: outputs,
                selected: AudioOutputControl.currentOutput(endpoint),
                enabled: endpoint.online,
                onSelected: (value) => runMatterAction(
                  context,
                  () => AudioOutputControl.selectOutput(endpoint, value),
                ),
              ),
            ],
            if (targets.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  text.mode,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              MatterChoiceChips(
                options: targets,
                selected: TargetNavigatorControl.currentTarget(endpoint),
                enabled: endpoint.online,
                onSelected: (value) => runMatterAction(
                  context,
                  () => TargetNavigatorControl.navigateTarget(endpoint, value),
                ),
              ),
            ],
            if (hasLowPower)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FilledButton.tonal(
                  onPressed: endpoint.online
                      ? () => runMatterAction(
                          context,
                          () => LowPowerControl.sleep(endpoint),
                        )
                      : null,
                  child: Text(text.sleep),
                ),
              ),
            if (endpoint.hasCluster(ClusterId.wakeOnLan))
              () {
                final mac = WakeOnLanReadings.macAddress(endpoint);
                if (mac == null || mac.isEmpty) return const SizedBox.shrink();
                return MatterMetric(label: 'MAC', value: mac);
              }(),
          ],
        );
      },
    );
  }
}

/// Camera / Doorbell / Intercom / FloodlightCamera / SnapshotCamera panel (Matter 1.5).
class MatterCameraPanel extends StatelessWidget {
  const MatterCameraPanel({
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
        final hasStream = endpoint.hasCluster(
          ClusterId.cameraAvStreamManagement,
        );
        final hasPtz = endpoint.hasCluster(
          ClusterId.cameraAvSettingsUserLevelManagement,
        );
        final recPrivacy = hasStream
            ? CameraStreamControl.softRecordingPrivacy(endpoint)
            : null;
        final livePrivacy = hasStream
            ? CameraStreamControl.softLivestreamPrivacy(endpoint)
            : null;
        final hardPrivacy = hasStream
            ? CameraStreamControl.hardPrivacyOn(endpoint)
            : null;
        final nightVision = hasStream
            ? CameraStreamControl.nightVision(endpoint)
            : null;
        final hdr = hasStream
            ? CameraStreamControl.hdrModeEnabled(endpoint)
            : null;
        final statusLight = hasStream
            ? CameraStreamControl.statusLightEnabled(endpoint)
            : null;
        final speakerMuted = hasStream
            ? CameraStreamControl.speakerMuted(endpoint)
            : null;
        final speakerVol = hasStream
            ? CameraStreamControl.speakerVolume(endpoint)
            : null;
        final micMuted = hasStream
            ? CameraStreamControl.microphoneMuted(endpoint)
            : null;
        final flipH = hasStream
            ? CameraStreamControl.imageFlipHorizontal(endpoint)
            : null;
        final flipV = hasStream
            ? CameraStreamControl.imageFlipVertical(endpoint)
            : null;
        final ptzPos = hasPtz
            ? CameraPtzControl.position(endpoint)
            : (pan: null, tilt: null, zoom: null);
        final presets = hasPtz
            ? CameraPtzControl.presets(endpoint)
            : const <(int, String)>[];

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (endpoint.hasCluster(ClusterId.onOff))
              MatterOnOffPanel(endpoint: endpoint),
            if (hardPrivacy == true)
              MatterMetric(label: text.privacy, value: text.on),
            if (recPrivacy != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(text.privacy),
                value: recPrivacy,
                onChanged: endpoint.online
                    ? (v) => runMatterAction(
                        context,
                        () => CameraStreamControl.setSoftRecordingPrivacy(
                          endpoint,
                          v,
                        ),
                      )
                    : null,
              ),
            if (livePrivacy != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(text.livestreamPrivacy),
                value: livePrivacy,
                onChanged: endpoint.online
                    ? (v) => runMatterAction(
                        context,
                        () => CameraStreamControl.setSoftLivestreamPrivacy(
                          endpoint,
                          v,
                        ),
                      )
                    : null,
              ),
            if (nightVision != null) ...[
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Text(
                  text.nightVision,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              MatterChoiceChips(
                options: [
                  (CameraStreamControl.triStateOff, text.off),
                  (CameraStreamControl.triStateOn, text.on),
                  (CameraStreamControl.triStateAuto, text.auto),
                ],
                selected: nightVision,
                enabled: endpoint.online,
                onSelected: (v) => runMatterAction(
                  context,
                  () => CameraStreamControl.setNightVision(endpoint, v),
                ),
              ),
            ],
            if (hdr != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(text.hdr),
                value: hdr,
                onChanged: endpoint.online
                    ? (v) => runMatterAction(
                        context,
                        () => CameraStreamControl.setHdrMode(endpoint, v),
                      )
                    : null,
              ),
            if (statusLight != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(text.statusLight),
                value: statusLight,
                onChanged: endpoint.online
                    ? (v) => runMatterAction(
                        context,
                        () => CameraStreamControl.setStatusLightEnabled(
                          endpoint,
                          v,
                        ),
                      )
                    : null,
              ),
            if (speakerMuted != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(text.speakerMute),
                value: speakerMuted,
                onChanged: endpoint.online
                    ? (v) => runMatterAction(
                        context,
                        () => CameraStreamControl.setSpeakerMuted(endpoint, v),
                      )
                    : null,
              ),
            if (speakerVol != null) ...[
              () {
                final range = CameraStreamControl.speakerVolumeRange(endpoint);
                return MatterCommandSlider(
                  icon: Icons.volume_up_outlined,
                  label: text.volume,
                  min: range.$1,
                  max: range.$2,
                  value: speakerVol,
                  enabled: endpoint.online,
                  display: (v) => '${LevelControl.percent(v, range)}%',
                  onCommit: (v) =>
                      CameraStreamControl.setSpeakerVolume(endpoint, v),
                );
              }(),
            ],
            if (micMuted != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(text.micMute),
                value: micMuted,
                onChanged: endpoint.online
                    ? (v) => runMatterAction(
                        context,
                        () =>
                            CameraStreamControl.setMicrophoneMuted(endpoint, v),
                      )
                    : null,
              ),
            if (flipH != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(text.flipHorizontal),
                value: flipH,
                onChanged: endpoint.online
                    ? (v) => runMatterAction(
                        context,
                        () => CameraStreamControl.setImageFlipHorizontal(
                          endpoint,
                          v,
                        ),
                      )
                    : null,
              ),
            if (flipV != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(text.flipVertical),
                value: flipV,
                onChanged: endpoint.online
                    ? (v) => runMatterAction(
                        context,
                        () => CameraStreamControl.setImageFlipVertical(
                          endpoint,
                          v,
                        ),
                      )
                    : null,
              ),
            if (hasPtz &&
                (ptzPos.pan != null ||
                    CameraPtzControl.supports(
                      endpoint,
                      CameraPtzControl.featureMechanicalPan,
                    ))) ...[
              () {
                final range = CameraPtzControl.panRange(endpoint);
                return MatterCommandSlider(
                  icon: Icons.swap_horiz,
                  label: text.pan,
                  min: range.$1,
                  max: range.$2,
                  value: ptzPos.pan,
                  enabled: endpoint.online,
                  display: (v) => '$v°',
                  onCommit: (v) =>
                      CameraPtzControl.setPosition(endpoint, pan: v),
                );
              }(),
            ],
            if (hasPtz &&
                (ptzPos.tilt != null ||
                    CameraPtzControl.supports(
                      endpoint,
                      CameraPtzControl.featureMechanicalTilt,
                    ))) ...[
              () {
                final range = CameraPtzControl.tiltRange(endpoint);
                return MatterCommandSlider(
                  icon: Icons.swap_vert,
                  label: text.tilt,
                  min: range.$1,
                  max: range.$2,
                  value: ptzPos.tilt,
                  enabled: endpoint.online,
                  display: (v) => '$v°',
                  onCommit: (v) =>
                      CameraPtzControl.setPosition(endpoint, tilt: v),
                );
              }(),
            ],
            if (hasPtz &&
                (ptzPos.zoom != null ||
                    CameraPtzControl.supports(
                      endpoint,
                      CameraPtzControl.featureMechanicalZoom,
                    )))
              MatterCommandSlider(
                icon: Icons.zoom_in,
                label: text.zoom,
                min: 1,
                max: CameraPtzControl.zoomMax(endpoint).clamp(2, 100),
                value: ptzPos.zoom,
                enabled: endpoint.online,
                display: (v) => '$v%',
                onCommit: (v) =>
                    CameraPtzControl.setPosition(endpoint, zoom: v),
              ),
            if (presets.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  text.presets,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              MatterActionRow(
                enabled: endpoint.online,
                actions: [
                  for (final (id, name) in presets)
                    (name, () => CameraPtzControl.moveToPreset(endpoint, id)),
                ],
              ),
            ],
            if (endpoint.hasCluster(ClusterId.chime))
              MatterChimePanel(endpoint: endpoint, text: text),
            if (endpoint.hasCluster(ClusterId.switchCluster))
              MatterMetric(
                label: text.position,
                value: '${SwitchPosition.current(endpoint) ?? '—'}',
              ),
            if (endpoint.hasCluster(ClusterId.zoneManagement))
              () {
                final sens = ZoneManagementControl.sensitivity(endpoint);
                final max = ZoneManagementControl.sensitivityMax(endpoint);
                if (sens == null || max <= 1) return const SizedBox.shrink();
                return MatterCommandSlider(
                  icon: Icons.radar_outlined,
                  label: text.mode,
                  min: 1,
                  max: max,
                  value: sens,
                  enabled: endpoint.online,
                  display: (v) => '$v / $max',
                  onCommit: (v) =>
                      ZoneManagementControl.setSensitivity(endpoint, v),
                );
              }(),
            MatterBatterySection(endpoint: endpoint, text: text),
          ],
        );
      },
    );
  }
}

/// Network Infrastructure Manager & Thread Border Router panel (0x0090, 0x0091).
class MatterNetworkPanel extends StatelessWidget {
  const MatterNetworkPanel({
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
        final ssid = endpoint.hasCluster(ClusterId.wifiNetworkManagement)
            ? NetworkManagementReadings.wifiSsid(endpoint)
            : null;
        final routerName =
            endpoint.hasCluster(ClusterId.threadBorderRouterManagement)
            ? NetworkManagementReadings.borderRouterName(endpoint)
            : null;
        final threadVersion =
            endpoint.hasCluster(ClusterId.threadBorderRouterManagement)
            ? NetworkManagementReadings.threadVersion(endpoint)
            : null;
        final enabled =
            endpoint.hasCluster(ClusterId.threadBorderRouterManagement)
            ? NetworkManagementReadings.threadInterfaceEnabled(endpoint)
            : null;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (ssid != null) MatterMetric(label: 'Wi-Fi', value: ssid),
            if (routerName != null)
              MatterMetric(label: 'Thread', value: routerName),
            if (threadVersion != null)
              MatterMetric(label: 'Thread', value: 'v$threadVersion'),
            if (enabled != null)
              MatterMetric(
                label: text.state,
                value: enabled ? text.on : text.off,
              ),
          ],
        );
      },
    );
  }
}
