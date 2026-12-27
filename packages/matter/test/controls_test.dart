import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:matter/controls.dart';
import 'package:matter/matter.dart';
import 'package:test/test.dart';

class MockEndpoint implements MatterEndpointApi {
  MockEndpoint({
    this.endpointId = 1,
    this.name = 'Test',
    this.deviceTypes = const [],
    this.serverClusters = const [],
    this.online = true,
    Map<int, Map<int, TlvElement>>? initial,
  }) : values = {
         if (initial != null)
           for (final e in initial.entries) e.key: Map.of(e.value),
       };

  @override
  final int endpointId;

  @override
  final String name;

  @override
  final List<int> deviceTypes;

  @override
  final List<int> serverClusters;

  @override
  bool online;

  final Map<int, Map<int, TlvElement>> values;
  final List<({int cluster, int command, TlvElement? fields, Duration? timed})>
  invocations = [];
  final List<({int cluster, int attribute, TlvElement value})> writes = [];
  final List<({int cluster, int attribute})> reads = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;

  @override
  TlvElement? attribute(int cluster, int attribute) =>
      values[cluster]?[attribute];

  @override
  Map<int, TlvElement> attributesOf(int cluster) => values[cluster] ?? const {};

  @override
  Future<InvokeResult> invoke(
    int cluster,
    int command, {
    TlvElement? fields,
    Duration? timed,
  }) async {
    invocations.add((
      cluster: cluster,
      command: command,
      fields: fields,
      timed: timed,
    ));
    return const InvokeResult();
  }

  @override
  Future<void> write(int cluster, int attribute, TlvElement value) async {
    writes.add((cluster: cluster, attribute: attribute, value: value));
    values.putIfAbsent(cluster, () => {})[attribute] = value;
  }

  @override
  Future<TlvElement> read(int cluster, int attribute) async {
    reads.add((cluster: cluster, attribute: attribute));
    return values[cluster]?[attribute] ?? const TlvElement.nil();
  }
}

void main() {
  test('ClusterId and DeviceTypeId names cover all Matter 1.5 additions', () {
    expect(ClusterId.name(ClusterId.mediaPlayback), 'Media Playback');
    expect(ClusterId.name(ClusterId.cameraAvStreamManagement), isNotNull);
    expect(ClusterId.name(ClusterId.waterHeaterManagement), isNotNull);
    expect(ClusterId.name(ClusterId.deviceEnergyManagement), isNotNull);
    expect(ClusterId.name(ClusterId.hepaFilterMonitoring), isNotNull);
    expect(ClusterId.name(ClusterId.serviceArea), isNotNull);
    expect(ClusterId.name(ClusterId.radonConcentration), isNotNull);

    expect(DeviceTypeId.name(DeviceTypeId.camera), 'Camera');
    expect(
      DeviceTypeId.name(DeviceTypeId.basicVideoPlayer),
      'Basic Video Player',
    );
    expect(DeviceTypeId.name(DeviceTypeId.refrigerator), 'Refrigerator');
    expect(DeviceTypeId.name(DeviceTypeId.oven), 'Oven');
    expect(DeviceTypeId.name(DeviceTypeId.solarPower), 'Solar Power');
    expect(DeviceTypeId.name(DeviceTypeId.batteryStorage), 'Battery Storage');
    expect(DeviceTypeId.name(DeviceTypeId.heatPump), 'Heat Pump');
    expect(
      DeviceTypeId.name(DeviceTypeId.threadBorderRouter),
      'Thread Border Router',
    );
  });

  test(
    'Identify, PowerSource, and BooleanStateConfiguration controls',
    () async {
      final ep = MockEndpoint(
        serverClusters: [
          ClusterId.identify,
          ClusterId.powerSource,
          ClusterId.booleanStateConfiguration,
        ],
        initial: {
          ClusterId.identify: {0: const TlvElement.uint(0)},
          ClusterId.powerSource: {
            PowerSourceReadings.attributeBatPercentRemaining:
                const TlvElement.uint(150),
            PowerSourceReadings.attributeBatChargeLevel: const TlvElement.uint(
              0,
            ),
            PowerSourceReadings.attributeBatChargeState: const TlvElement.uint(
              1,
            ),
          },
          ClusterId.booleanStateConfiguration: {
            0: const TlvElement.uint(2),
            1: const TlvElement.uint(5),
            3: const TlvElement.uint(1),
          },
        },
      );

      await IdentifyControl.identify(ep, seconds: 10);
      expect(ep.invocations.last.cluster, ClusterId.identify);
      expect(ep.invocations.last.command, IdentifyControl.commandIdentify);
      expect(ep.invocations.last.fields?[0]?.asInt, 10);

      expect(PowerSourceReadings.batteryPercent(ep), 75);
      expect(
        PowerSourceReadings.chargeLevel(ep),
        PowerSourceReadings.chargeLevelOk,
      );
      expect(
        PowerSourceReadings.chargeState(ep),
        PowerSourceReadings.chargeStateCharging,
      );

      expect(BooleanStateConfigurationControl.sensitivityLevel(ep), 2);
      await BooleanStateConfigurationControl.setSensitivityLevel(ep, 3);
      expect(ep.writes.last.value.asInt, 3);
      await BooleanStateConfigurationControl.suppressAlarm(ep, 1);
      expect(
        ep.invocations.last.command,
        BooleanStateConfigurationControl.commandSuppressAlarm,
      );
    },
  );

  test(
    'ColorHueSaturationControl encodes MoveToHueAndSaturation and MoveToColor',
    () async {
      final ep = MockEndpoint(
        serverClusters: [ClusterId.colorControl],
        initial: {
          ClusterId.colorControl: {
            GlobalAttribute.featureMap: const TlvElement.uint(0x19),
            ColorHueSaturationControl.attributeCurrentHue:
                const TlvElement.uint(127),
            ColorHueSaturationControl.attributeCurrentSaturation:
                const TlvElement.uint(254),
          },
        },
      );
      expect(ColorHueSaturationControl.supported(ep), isTrue);
      expect(ColorHueSaturationControl.xySupported(ep), isTrue);
      expect(ColorHueSaturationControl.hueDegrees(127), 180);
      expect(ColorHueSaturationControl.saturationPercent(254), 100);

      await ColorHueSaturationControl.moveToHueAndSaturation(
        ep,
        hue: 85,
        saturation: 200,
      );
      expect(
        ep.invocations.last.command,
        ColorHueSaturationControl.commandMoveToHueAndSaturation,
      );
      expect(ep.invocations.last.fields?[0]?.asInt, 85);
      expect(ep.invocations.last.fields?[1]?.asInt, 200);
      expect(ep.invocations.last.fields?[3]?.asInt, 1);

      await ColorHueSaturationControl.moveToColor(ep, x: 30000, y: 20000);
      expect(
        ep.invocations.last.command,
        ColorHueSaturationControl.commandMoveToColor,
      );
      expect(ep.invocations.last.fields?[0]?.asInt, 30000);
      expect(ep.invocations.last.fields?[1]?.asInt, 20000);
    },
  );

  test(
    'MatterMeasurements handles all 10 concentration clusters and units',
    () {
      final ep = MockEndpoint(
        serverClusters: [
          ClusterId.carbonDioxideConcentration,
          ClusterId.radonConcentration,
          ClusterId.pm25Concentration,
        ],
        initial: {
          ClusterId.carbonDioxideConcentration: {
            0: const TlvElement.float32(612.5),
            8: const TlvElement.uint(0),
          },
          ClusterId.radonConcentration: {
            0: const TlvElement.float32(42.0),
            8: const TlvElement.uint(7),
          },
          ClusterId.pm25Concentration: {0x000a: const TlvElement.uint(2)},
        },
      );
      expect(MatterMeasurements.concentrationClusters.length, 10);
      expect(
        MatterMeasurements.concentration(
          ep,
          ClusterId.carbonDioxideConcentration,
        ),
        612.5,
      );
      expect(
        MatterMeasurements.concentrationUnit(ep, ClusterId.radonConcentration),
        'Bq/m³',
      );
      expect(
        MatterMeasurements.concentrationLevel(ep, ClusterId.pm25Concentration),
        2,
      );
    },
  );

  test('DoorLock unbolt and WindowCovering tilt controls', () async {
    final ep = MockEndpoint(
      serverClusters: [ClusterId.doorLock, ClusterId.windowCovering],
      initial: {
        ClusterId.doorLock: {
          GlobalAttribute.featureMap: const TlvElement.uint(0x1000),
          DoorLockControl.attributeLockState: const TlvElement.uint(1),
          DoorLockControl.attributeDoorState: const TlvElement.uint(1),
        },
        ClusterId.windowCovering: {
          GlobalAttribute.featureMap: const TlvElement.uint(0x17),
          WindowCoveringControl.attributeCurrentPositionLiftPercent100ths:
              const TlvElement.uint(2500),
          WindowCoveringControl.attributeCurrentPositionTiltPercent100ths:
              const TlvElement.uint(4000),
        },
      },
    );

    expect(DoorLockControl.unboltSupported(ep), isTrue);
    expect(DoorLockControl.doorState(ep), DoorLockControl.doorClosed);
    await DoorLockControl.unbolt(ep);
    expect(ep.invocations.last.command, DoorLockControl.commandUnbolt);
    expect(ep.invocations.last.timed, DoorLockControl.timedWindow);

    expect(WindowCoveringControl.tiltSupported(ep), isTrue);
    expect(WindowCoveringControl.openPercent(ep), 75);
    expect(WindowCoveringControl.tiltOpenPercent(ep), 60);
    await WindowCoveringControl.moveTiltTo(ep, 80);
    expect(
      ep.invocations.last.command,
      WindowCoveringControl.commandGoToTiltPercentage,
    );
    expect(ep.invocations.last.fields?[0]?.asInt, 2000);
  });

  test(
    'ModeBase, ResourceMonitoring, Alarm, Washer/Dryer, ServiceArea, Actions',
    () async {
      final ep = MockEndpoint(
        serverClusters: [
          ClusterId.rvcRunMode,
          ClusterId.hepaFilterMonitoring,
          ClusterId.dishwasherAlarm,
          ClusterId.laundryWasherControls,
          ClusterId.laundryDryerControls,
          ClusterId.ovenCavityOperationalState,
          ClusterId.serviceArea,
          ClusterId.actions,
        ],
        initial: {
          ClusterId.rvcRunMode: {
            0: TlvElement.array([
              TlvElement.struct(const [
                TlvElement.string('Idle', tag: 0),
                TlvElement.uint(0, tag: 1),
              ]),
              TlvElement.struct(const [
                TlvElement.string('Cleaning', tag: 0),
                TlvElement.uint(1, tag: 1),
              ]),
            ]),
            1: const TlvElement.uint(0),
          },
          ClusterId.hepaFilterMonitoring: {
            0: const TlvElement.uint(85),
            2: const TlvElement.uint(1),
          },
          ClusterId.dishwasherAlarm: {
            GlobalAttribute.featureMap: const TlvElement.uint(1),
            2: const TlvElement.uint(0x04),
          },
          ClusterId.laundryWasherControls: {
            0: TlvElement.array(const [
              TlvElement.string('800 RPM'),
              TlvElement.string('1200 RPM'),
            ]),
            1: const TlvElement.uint(0),
            2: const TlvElement.uint(1),
            3: TlvElement.array(const [TlvElement.uint(1), TlvElement.uint(2)]),
          },
          ClusterId.laundryDryerControls: {
            0: TlvElement.array(const [TlvElement.uint(0), TlvElement.uint(1)]),
            1: const TlvElement.uint(1),
          },
          ClusterId.ovenCavityOperationalState: {4: const TlvElement.uint(1)},
          ClusterId.serviceArea: {
            0: TlvElement.array([
              TlvElement.struct([
                const TlvElement.uint(10, tag: 0),
                TlvElement.struct([
                  TlvElement.struct(const [
                    TlvElement.string('Kitchen', tag: 0),
                  ], tag: 0),
                ], tag: 2),
              ]),
            ]),
            2: TlvElement.array(const [TlvElement.uint(10)]),
          },
          ClusterId.actions: {
            0: TlvElement.array([
              TlvElement.struct(const [
                TlvElement.uint(7, tag: 0),
                TlvElement.string('Good Night', tag: 1),
                TlvElement.uint(0, tag: 5),
              ]),
            ]),
          },
        },
      );

      expect(ModeBaseControl.modes(ep, ClusterId.rvcRunMode), [
        (0, 'Idle'),
        (1, 'Cleaning'),
      ]);
      await ModeBaseControl.changeTo(ep, ClusterId.rvcRunMode, 1);
      expect(ep.invocations.last.fields?[0]?.asInt, 1);

      expect(
        ResourceMonitoringControl.condition(ep, ClusterId.hepaFilterMonitoring),
        85,
      );
      await ResourceMonitoringControl.resetCondition(
        ep,
        ClusterId.hepaFilterMonitoring,
      );
      expect(ep.invocations.last.cluster, ClusterId.hepaFilterMonitoring);

      expect(
        AlarmControl.hasActiveAlarms(ep, ClusterId.dishwasherAlarm),
        isTrue,
      );
      await AlarmControl.reset(ep, ClusterId.dishwasherAlarm, 0x04);
      expect(ep.invocations.last.fields?[0]?.asInt, 0x04);

      expect(LaundryWasherControlsControl.spinSpeeds(ep), [
        '800 RPM',
        '1200 RPM',
      ]);
      await LaundryWasherControlsControl.setSpinSpeed(ep, 1);
      expect(ep.writes.last.value.asInt, 1);
      await LaundryDryerControlsControl.setDrynessLevel(ep, 0);
      expect(ep.writes.last.value.asInt, 0);

      expect(OvenCavityControl.state(ep), 1);
      await OvenCavityControl.invoke(ep, OvenCavityControl.commandStop);
      expect(ep.invocations.last.cluster, ClusterId.ovenCavityOperationalState);

      expect(ServiceAreaControl.supportedAreas(ep), [(10, 'Kitchen')]);
      await ServiceAreaControl.selectAreas(ep, [10]);
      expect(
        ep.invocations.last.command,
        ServiceAreaControl.commandSelectAreas,
      );

      expect(ActionsControl.actions(ep).single.name, 'Good Night');
      await ActionsControl.instantAction(ep, 7);
      expect(ep.invocations.last.fields?[0]?.asInt, 7);
    },
  );

  test('Energy, WaterHeater, MeterReadings, EVSE controls', () async {
    final ep = MockEndpoint(
      serverClusters: [
        ClusterId.waterHeaterManagement,
        ClusterId.deviceEnergyManagement,
        ClusterId.electricalPowerMeasurement,
        ClusterId.electricalEnergyMeasurement,
        ClusterId.energyEvse,
        ClusterId.electricalGridConditions,
        ClusterId.commodityMetering,
      ],
      initial: {
        ClusterId.waterHeaterManagement: {
          WaterHeaterControl.attributeTankPercentage: const TlvElement.uint(70),
          WaterHeaterControl.attributeBoostState: const TlvElement.uint(0),
        },
        ClusterId.deviceEnergyManagement: {
          GlobalAttribute.featureMap: const TlvElement.uint(0x10),
          DeviceEnergyManagementControl.attributeEsaState:
              const TlvElement.uint(1),
          DeviceEnergyManagementControl.attributeAbsMaxPower:
              const TlvElement.sint(5000000),
        },
        ClusterId.electricalPowerMeasurement: {
          MeterReadings.attributeVoltage: const TlvElement.sint(230000),
          MeterReadings.attributeActiveCurrent: const TlvElement.sint(10500),
          MeterReadings.attributeActivePower: const TlvElement.sint(2400000),
          MeterReadings.attributeFrequency: const TlvElement.sint(50000),
          MeterReadings.attributePowerFactor: const TlvElement.sint(9850),
        },
        ClusterId.electricalEnergyMeasurement: {
          MeterReadings.attributeCumulativeEnergyImported: TlvElement.struct(
            const [TlvElement.sint(1500000, tag: 0)],
          ),
          MeterReadings.attributeCumulativeEnergyExported: TlvElement.struct(
            const [TlvElement.sint(400000, tag: 0)],
          ),
        },
        ClusterId.energyEvse: {
          EvseControl.attributeMinimumChargeCurrent: const TlvElement.sint(
            6000,
          ),
          EvseControl.attributeMaximumChargeCurrent: const TlvElement.sint(
            32000,
          ),
          EvseControl.attributeUserMaximumChargeCurrent: const TlvElement.sint(
            16000,
          ),
        },
        ClusterId.electricalGridConditions: {
          0: const TlvElement.boolean(true),
          1: TlvElement.struct(const [
            TlvElement.sint(120, tag: 2),
            TlvElement.uint(0, tag: 3),
          ]),
        },
        ClusterId.commodityMetering: {
          0: TlvElement.array([
            TlvElement.struct(const [TlvElement.sint(500, tag: 1)]),
          ]),
          2: const TlvElement.uint(0),
        },
      },
    );

    expect(WaterHeaterControl.tankPercentage(ep), 70);
    await WaterHeaterControl.boost(ep, durationSeconds: 900);
    expect(ep.invocations.last.cluster, ClusterId.waterHeaterManagement);
    expect(ep.invocations.last.fields?[0]?[0]?.asInt, 900);
    await WaterHeaterControl.cancelBoost(ep);
    expect(ep.invocations.last.command, WaterHeaterControl.commandCancelBoost);

    expect(DeviceEnergyManagementControl.absMaxPowerWatts(ep), 5000.0);
    await DeviceEnergyManagementControl.pause(ep, durationSeconds: 600);
    expect(
      ep.invocations.last.command,
      DeviceEnergyManagementControl.commandPauseRequest,
    );
    await DeviceEnergyManagementControl.resume(ep);
    expect(
      ep.invocations.last.command,
      DeviceEnergyManagementControl.commandResumeRequest,
    );

    expect(MeterReadings.watts(ep), 2400.0);
    expect(MeterReadings.volts(ep), 230.0);
    expect(MeterReadings.amps(ep), 10.5);
    expect(MeterReadings.hertz(ep), 50.0);
    expect(MeterReadings.powerFactorPercent(ep), 98.5);
    expect(MeterReadings.importedWattHours(ep), 1500.0);
    expect(MeterReadings.exportedWattHours(ep), 400.0);

    await EvseControl.setUserMaxCurrent(ep, 20000);
    expect(ep.writes.last.value.asInt, 20000);

    expect(ElectricalGridControl.localGenerationAvailable(ep), isTrue);
    expect(ElectricalGridControl.gridCarbonIntensity(ep), 120);
    expect(CommodityMeteringReadings.quantities(ep), [500]);
  });

  test('Media, Camera, PTZ, and Network controls', () async {
    final ep = MockEndpoint(
      serverClusters: [
        ClusterId.mediaPlayback,
        ClusterId.keypadInput,
        ClusterId.mediaInput,
        ClusterId.audioOutput,
        ClusterId.channel,
        ClusterId.targetNavigator,
        ClusterId.applicationBasic,
        ClusterId.contentLauncher,
        ClusterId.lowPower,
        ClusterId.cameraAvStreamManagement,
        ClusterId.cameraAvSettingsUserLevelManagement,
        ClusterId.wifiNetworkManagement,
        ClusterId.threadBorderRouterManagement,
      ],
      initial: {
        ClusterId.mediaPlayback: {0: const TlvElement.uint(0)},
        ClusterId.mediaInput: {
          0: TlvElement.array([
            TlvElement.struct(const [
              TlvElement.uint(1, tag: 0),
              TlvElement.string('HDMI 1', tag: 2),
            ]),
          ]),
          1: const TlvElement.uint(1),
        },
        ClusterId.audioOutput: {
          0: TlvElement.array([
            TlvElement.struct(const [
              TlvElement.uint(0, tag: 0),
              TlvElement.string('TV Speaker', tag: 2),
            ]),
          ]),
          1: const TlvElement.uint(0),
        },
        ClusterId.channel: {
          2: TlvElement.struct(const [
            TlvElement.uint(5, tag: 0),
            TlvElement.uint(1, tag: 1),
            TlvElement.string('News HD', tag: 2),
          ]),
        },
        ClusterId.targetNavigator: {
          0: TlvElement.array([
            TlvElement.struct(const [
              TlvElement.uint(0, tag: 0),
              TlvElement.string('Home', tag: 1),
            ]),
          ]),
          1: const TlvElement.uint(0),
        },
        ClusterId.applicationBasic: {
          2: const TlvElement.string('Player'),
          5: const TlvElement.uint(1),
        },
        ClusterId.cameraAvStreamManagement: {
          CameraStreamControl.attributeHdrModeEnabled: const TlvElement.boolean(
            true,
          ),
          CameraStreamControl.attributeNightVision: const TlvElement.uint(2),
          CameraStreamControl.attributeSpeakerVolumeLevel:
              const TlvElement.uint(120),
        },
        ClusterId.cameraAvSettingsUserLevelManagement: {
          GlobalAttribute.featureMap: const TlvElement.uint(0x1e),
          CameraPtzControl.attributeMptzPosition: TlvElement.struct(const [
            TlvElement.sint(15, tag: 0),
            TlvElement.sint(-10, tag: 1),
            TlvElement.uint(50, tag: 2),
          ]),
          CameraPtzControl.attributeMptzPresets: TlvElement.array([
            TlvElement.struct(const [
              TlvElement.uint(1, tag: 0),
              TlvElement.string('Front Door', tag: 1),
            ]),
          ]),
        },
        ClusterId.wifiNetworkManagement: {
          0: TlvElement.bytes(Uint8List.fromList(utf8.encode('HomeWiFi'))),
        },
        ClusterId.threadBorderRouterManagement: {
          0: const TlvElement.string('Living TBR'),
          2: const TlvElement.uint(4),
          3: const TlvElement.boolean(true),
        },
      },
    );

    expect(MediaPlaybackControl.state(ep), MediaPlaybackControl.statePlaying);
    await MediaPlaybackControl.pause(ep);
    expect(ep.invocations.last.command, MediaPlaybackControl.commandPause);

    await KeypadInputControl.sendKey(ep, KeypadInputControl.keySelect);
    expect(ep.invocations.last.fields?[0]?.asInt, KeypadInputControl.keySelect);

    expect(MediaInputControl.inputs(ep), [(1, 'HDMI 1')]);
    await MediaInputControl.selectInput(ep, 1);
    expect(AudioOutputControl.outputs(ep), [(0, 'TV Speaker')]);
    await AudioOutputControl.selectOutput(ep, 0);
    expect(ChannelControl.currentChannelName(ep), 'News HD');
    await ChannelControl.skipChannel(ep, 1);
    expect(ep.invocations.last.command, ChannelControl.commandSkipChannel);
    expect(TargetNavigatorControl.targets(ep), [(0, 'Home')]);
    await TargetNavigatorControl.navigateTarget(ep, 0);
    expect(ApplicationBasicReadings.applicationName(ep), 'Player');
    await ContentLauncherControl.launchUrl(ep, 'https://example.com/v.mp4');
    expect(
      ep.invocations.last.command,
      ContentLauncherControl.commandLaunchUrl,
    );
    await LowPowerControl.sleep(ep);
    expect(ep.invocations.last.cluster, ClusterId.lowPower);

    expect(CameraStreamControl.hdrModeEnabled(ep), isTrue);
    expect(
      CameraStreamControl.nightVision(ep),
      CameraStreamControl.triStateAuto,
    );
    await CameraStreamControl.setSoftRecordingPrivacy(ep, true);
    expect(
      ep.writes.last.attribute,
      CameraStreamControl.attributeSoftRecordingPrivacy,
    );

    final pos = CameraPtzControl.position(ep);
    expect((pos.pan, pos.tilt, pos.zoom), (15, -10, 50));
    await CameraPtzControl.setPosition(ep, pan: 30);
    expect(ep.invocations.last.fields?[0]?.asInt, 30);
    await CameraPtzControl.moveToPreset(ep, 1);
    expect(
      ep.invocations.last.command,
      CameraPtzControl.commandMptzMoveToPreset,
    );

    expect(NetworkManagementReadings.wifiSsid(ep), 'HomeWiFi');
    expect(NetworkManagementReadings.borderRouterName(ep), 'Living TBR');
    expect(NetworkManagementReadings.threadVersion(ep), 4);
    expect(NetworkManagementReadings.threadInterfaceEnabled(ep), isTrue);
  });

  test(
    'Scenes, ThermostatUI, AmbientContext, EnergyPreference, Tariff, WoL, ZoneManagement, Microwave watts',
    () async {
      final ep = MockEndpoint(
        serverClusters: [
          ClusterId.scenesManagement,
          ClusterId.thermostatUserInterfaceConfiguration,
          ClusterId.ambientContextSensing,
          ClusterId.energyPreference,
          ClusterId.commodityTariff,
          ClusterId.wakeOnLan,
          ClusterId.zoneManagement,
          ClusterId.microwaveOvenControl,
        ],
        initial: {
          ClusterId.thermostatUserInterfaceConfiguration: {
            0: const TlvElement.uint(0),
            1: const TlvElement.uint(0),
          },
          ClusterId.ambientContextSensing: {
            0: const TlvElement.boolean(true),
            7: const TlvElement.uint(3),
          },
          ClusterId.energyPreference: {
            0: TlvElement.array([
              TlvElement.struct(const [
                TlvElement.uint(0, tag: 0),
                TlvElement.string('Efficiency', tag: 1),
              ]),
              TlvElement.struct(const [
                TlvElement.uint(100, tag: 0),
                TlvElement.string('Comfort', tag: 1),
              ]),
            ]),
            1: const TlvElement.uint(0),
          },
          ClusterId.commodityTariff: {
            0: TlvElement.struct(const [
              TlvElement.string('Time-of-Use', tag: 0),
              TlvElement.string('GridCo', tag: 1),
            ]),
            1: const TlvElement.uint(0),
          },
          ClusterId.wakeOnLan: {
            0: const TlvElement.string('AA:BB:CC:DD:EE:FF'),
          },
          ClusterId.zoneManagement: {
            4: const TlvElement.uint(10),
            5: const TlvElement.uint(5),
          },
          ClusterId.microwaveOvenControl: {
            0: const TlvElement.uint(60),
            6: TlvElement.array(const [
              TlvElement.uint(600),
              TlvElement.uint(900),
            ]),
            7: const TlvElement.uint(0),
          },
        },
      );

      await ScenesControl.recallScene(ep, groupId: 1, sceneId: 2);
      expect(ep.invocations.last.cluster, ClusterId.scenesManagement);
      expect(ep.invocations.last.command, ScenesControl.commandRecallScene);

      await ThermostatUiControl.setKeypadLockout(
        ep,
        ThermostatUiControl.lockoutLevel1,
      );
      expect(
        ThermostatUiControl.keypadLockout(ep),
        ThermostatUiControl.lockoutLevel1,
      );

      expect(AmbientContextReadings.humanActivityDetected(ep), isTrue);
      expect(AmbientContextReadings.objectCount(ep), 3);

      expect(EnergyPreferenceControl.balances(ep), [
        (0, 'Efficiency'),
        (1, 'Comfort'),
      ]);
      await EnergyPreferenceControl.setBalance(ep, 1);
      expect(EnergyPreferenceControl.currentBalance(ep), 1);

      expect(CommodityTariffReadings.tariffLabel(ep), 'Time-of-Use');
      expect(CommodityTariffReadings.providerName(ep), 'GridCo');

      expect(WakeOnLanReadings.macAddress(ep), 'AA:BB:CC:DD:EE:FF');

      expect(ZoneManagementControl.sensitivity(ep), 5);
      await ZoneManagementControl.setSensitivity(ep, 8);
      expect(ZoneManagementControl.sensitivity(ep), 8);

      await MicrowaveControl.startWithWattIndex(ep, seconds: 90, wattIndex: 1);
      expect(ep.invocations.last.fields?[3]?.asInt, 1);
      await MicrowaveControl.addMoreTime(ep, 30);
      expect(ep.invocations.last.command, MicrowaveControl.commandAddMoreTime);
    },
  );
}
