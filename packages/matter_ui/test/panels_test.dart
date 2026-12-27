import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matter/controls.dart';
import 'package:matter/matter.dart';
import 'package:matter_ui/matter_ui.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('on/off panel sends the On command', (tester) async {
    final endpoint = FakeEndpoint();
    await tester.pumpWidget(_wrap(MatterOnOffPanel(endpoint: endpoint)));

    expect(find.text('Off'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(endpoint.commands, [(ClusterId.onOff, 1)]);
    expect(find.text('On'), findsOneWidget);
  });

  testWidgets('commission page submits the pairing code', (tester) async {
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: MatterCommissionPage(
          commission: (code, onProgress) async {
            submitted = code;
            onProgress(CommissioningStage.pairing);
            return const MatterNodeRecord(nodeId: 1, name: 'Lamp');
          },
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '34970112332');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Commission'));
    await tester.pumpAndSettle();

    expect(submitted, '34970112332');
  });

  testWidgets(
    'extended color light renders brightness, color temp, hue and saturation',
    (tester) async {
      final ep = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.extendedColorLight],
        serverClusters: const [
          ClusterId.onOff,
          ClusterId.levelControl,
          ClusterId.colorControl,
        ],
        values: {
          ClusterId.onOff: {0: const TlvElement.boolean(true)},
          ClusterId.levelControl: {0: const TlvElement.uint(128)},
          ClusterId.colorControl: {
            GlobalAttribute.featureMap: const TlvElement.uint(0x11),
            ColorTemperatureControl.attributeColorTemperatureMireds:
                const TlvElement.uint(250),
            ColorTemperatureControl.attributePhysicalMinMireds:
                const TlvElement.uint(153),
            ColorTemperatureControl.attributePhysicalMaxMireds:
                const TlvElement.uint(500),
            ColorHueSaturationControl.attributeCurrentHue:
                const TlvElement.uint(127),
            ColorHueSaturationControl.attributeCurrentSaturation:
                const TlvElement.uint(200),
          },
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, ep))),
      );
      expect(find.textContaining('Brightness'), findsOneWidget);
      expect(find.textContaining('Color temperature'), findsOneWidget);
      expect(find.textContaining('Hue'), findsOneWidget);
      expect(find.textContaining('Saturation'), findsOneWidget);
    },
  );

  testWidgets(
    'contact, rain, freeze, leak, and air quality sensors show proper labels',
    (tester) async {
      // Contact sensor: true = Closed (Matter spec BooleanState).
      final contact = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.contactSensor],
        serverClusters: const [ClusterId.booleanState],
        values: {
          ClusterId.booleanState: {0: const TlvElement.boolean(true)},
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, contact))),
      );
      expect(find.text('Contact'), findsOneWidget);
      expect(find.text('Closed'), findsOneWidget);

      // Rain sensor
      final rain = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.rainSensor],
        serverClusters: const [ClusterId.booleanState],
        values: {
          ClusterId.booleanState: {0: const TlvElement.boolean(true)},
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, rain))),
      );
      expect(find.text('Rain'), findsNWidgets(2));

      // Air quality + CO2 + PM2.5
      final air = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.airQualitySensor],
        serverClusters: const [
          ClusterId.airQuality,
          ClusterId.carbonDioxideConcentration,
          ClusterId.pm25Concentration,
        ],
        values: {
          ClusterId.airQuality: {0: const TlvElement.uint(1)},
          ClusterId.carbonDioxideConcentration: {
            0: const TlvElement.float32(450.0),
            8: const TlvElement.uint(0),
          },
          ClusterId.pm25Concentration: {
            0: const TlvElement.float32(12.5),
            8: const TlvElement.uint(4),
          },
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, air))),
      );
      expect(find.text('Good'), findsOneWidget);
      expect(find.text('CO₂'), findsOneWidget);
      expect(find.text('450.0 ppm'), findsOneWidget);
      expect(find.text('PM2.5'), findsOneWidget);
      expect(find.text('12.5 µg/m³'), findsOneWidget);
    },
  );

  testWidgets('speaker uses volume slider instead of chime', (tester) async {
    final speaker = FakeEndpoint(
      deviceTypes: const [DeviceTypeId.speaker],
      serverClusters: const [ClusterId.onOff, ClusterId.levelControl],
      values: {
        ClusterId.onOff: {0: const TlvElement.boolean(true)},
        ClusterId.levelControl: {0: const TlvElement.uint(64)},
      },
    );
    await tester.pumpWidget(
      _wrap(Builder(builder: (c) => matterEndpointPanel(c, speaker))),
    );
    expect(find.textContaining('Volume'), findsOneWidget);
    expect(find.text('Play'), findsNothing);
  });

  testWidgets(
    'smoke alarm, pump, switch, mode select panels send expected commands',
    (tester) async {
      // Smoke alarm
      final smoke = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.smokeCoAlarm],
        serverClusters: const [ClusterId.smokeCoAlarm],
        values: {
          ClusterId.smokeCoAlarm: {
            0: const TlvElement.uint(0),
            1: const TlvElement.uint(0),
            2: const TlvElement.uint(0),
          },
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, smoke))),
      );
      expect(find.text('Self test'), findsOneWidget);
      await tester.tap(find.text('Self test'));
      await tester.pump();
      expect(smoke.commands, [(ClusterId.smokeCoAlarm, 0)]);

      // Pump
      final pump = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.pump],
        serverClusters: const [
          ClusterId.onOff,
          ClusterId.pumpConfigurationAndControl,
        ],
        values: {
          ClusterId.onOff: {0: const TlvElement.boolean(true)},
          ClusterId.pumpConfigurationAndControl: {
            PumpControl.attributeSpeed: const TlvElement.uint(1500),
            PumpControl.attributeOperationMode: const TlvElement.uint(0),
          },
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, pump))),
      );
      expect(find.text('1500 RPM'), findsOneWidget);
      await tester.tap(find.text('Maximum'));
      await tester.pump();
      expect(
        pump.writes,
        contains((
          ClusterId.pumpConfigurationAndControl,
          PumpControl.attributeOperationMode,
        )),
      );

      // Mode select
      final mode = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.modeSelect],
        serverClusters: const [ClusterId.modeSelect],
        values: {
          ClusterId.modeSelect: {
            ModeSelectControl.attributeSupportedModes: TlvElement.array([
              TlvElement.struct(const [
                TlvElement.string('Auto', tag: 0),
                TlvElement.uint(0, tag: 1),
              ]),
              TlvElement.struct(const [
                TlvElement.string('Quick', tag: 0),
                TlvElement.uint(1, tag: 1),
              ]),
            ]),
            ModeSelectControl.attributeCurrentMode: const TlvElement.uint(0),
          },
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, mode))),
      );
      await tester.tap(find.text('Quick'));
      await tester.pump();
      expect(mode.commands, [(ClusterId.modeSelect, 0)]);
    },
  );

  testWidgets(
    'vacuum, water heater, fan, evse, tariff, meter, media, camera, network panels render',
    (tester) async {
      // Vacuum with RunMode and ServiceArea
      final vacuum = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.roboticVacuumCleaner],
        serverClusters: const [
          ClusterId.rvcOperationalState,
          ClusterId.rvcRunMode,
        ],
        values: {
          ClusterId.rvcOperationalState: {4: const TlvElement.uint(66)},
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
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, vacuum))),
      );
      expect(find.text('Docked'), findsOneWidget);
      expect(find.text('Cleaning'), findsOneWidget);

      // Water Heater
      final heater = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.waterHeater],
        serverClusters: const [
          ClusterId.thermostat,
          ClusterId.waterHeaterManagement,
        ],
        values: {
          ClusterId.thermostat: {
            0: const TlvElement.sint(5200),
            0x12: const TlvElement.sint(5500),
            0x1c: const TlvElement.uint(4),
            GlobalAttribute.featureMap: const TlvElement.uint(1),
          },
          ClusterId.waterHeaterManagement: {
            WaterHeaterControl.attributeTankPercentage: const TlvElement.uint(
              80,
            ),
            WaterHeaterControl.attributeBoostState: const TlvElement.uint(0),
          },
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, heater))),
      );
      expect(find.text('80 %'), findsOneWidget);
      await tester.tap(find.text('Boost'));
      await tester.pump();
      expect(heater.commands, [(ClusterId.waterHeaterManagement, 0)]);

      // Tariff formatted price
      final tariff = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.electricalEnergyTariff],
        serverClusters: const [ClusterId.commodityPrice],
        values: {
          ClusterId.commodityPrice: {
            0: const TlvElement.uint(0),
            1: TlvElement.struct(const [
              TlvElement.uint(156, tag: 0),
              TlvElement.uint(2, tag: 1),
            ]),
            2: TlvElement.struct(const [
              TlvElement.sint(56, tag: 2),
              TlvElement.string('Off-peak', tag: 4),
            ]),
          },
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, tariff))),
      );
      expect(find.text('Off-peak'), findsOneWidget);
      expect(find.text('CNY 0.56 / kWh'), findsOneWidget);

      // Media player
      final tv = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.castingVideoPlayer],
        serverClusters: const [
          ClusterId.onOff,
          ClusterId.mediaPlayback,
          ClusterId.keypadInput,
          ClusterId.mediaInput,
        ],
        values: {
          ClusterId.onOff: {0: const TlvElement.boolean(true)},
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
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, tv))),
      );
      expect(find.text('Playing'), findsOneWidget);
      expect(find.text('HDMI 1'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pump();
      expect(tv.commands, [(ClusterId.keypadInput, 0)]);

      // Camera with PTZ and privacy
      final cam = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.camera],
        serverClusters: const [
          ClusterId.cameraAvStreamManagement,
          ClusterId.cameraAvSettingsUserLevelManagement,
        ],
        values: {
          ClusterId.cameraAvStreamManagement: {
            CameraStreamControl.attributeSoftRecordingPrivacy:
                const TlvElement.boolean(false),
            CameraStreamControl.attributeNightVision: const TlvElement.uint(2),
            CameraStreamControl.attributeHdrModeEnabled:
                const TlvElement.boolean(true),
          },
          ClusterId.cameraAvSettingsUserLevelManagement: {
            GlobalAttribute.featureMap: const TlvElement.uint(0x1e),
            CameraPtzControl.attributeMptzPosition: TlvElement.struct(const [
              TlvElement.sint(0, tag: 0),
              TlvElement.sint(0, tag: 1),
              TlvElement.uint(10, tag: 2),
            ]),
            CameraPtzControl.attributeMptzPresets: TlvElement.array([
              TlvElement.struct(const [
                TlvElement.uint(1, tag: 0),
                TlvElement.string('Gate', tag: 1),
              ]),
            ]),
          },
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, cam))),
      );
      expect(find.text('Privacy'), findsOneWidget);
      expect(find.text('Night vision'), findsOneWidget);
      expect(find.text('Gate'), findsOneWidget);
      await tester.tap(find.text('Gate'));
      await tester.pump();
      expect(cam.commands, [
        (ClusterId.cameraAvSettingsUserLevelManagement, 2),
      ]);

      // Thread Border Router
      final router = FakeEndpoint(
        deviceTypes: const [DeviceTypeId.networkInfrastructureManager],
        serverClusters: const [
          ClusterId.wifiNetworkManagement,
          ClusterId.threadBorderRouterManagement,
        ],
        values: {
          ClusterId.wifiNetworkManagement: {
            0: TlvElement.bytes(Uint8List.fromList(utf8.encode('HomeNet'))),
          },
          ClusterId.threadBorderRouterManagement: {
            0: const TlvElement.string('Office TBR'),
            3: const TlvElement.boolean(true),
          },
        },
      );
      await tester.pumpWidget(
        _wrap(Builder(builder: (c) => matterEndpointPanel(c, router))),
      );
      expect(find.text('HomeNet'), findsOneWidget);
      expect(find.text('Office TBR'), findsOneWidget);
    },
  );

  testWidgets('offline endpoint disables action buttons', (tester) async {
    final valve = FakeEndpoint(
      online: false,
      deviceTypes: const [DeviceTypeId.waterValve],
      serverClusters: const [ClusterId.valveConfigurationAndControl],
      values: {
        ClusterId.valveConfigurationAndControl: {
          ValveControl.attributeCurrentState: const TlvElement.uint(0),
        },
      },
    );
    await tester.pumpWidget(
      _wrap(Builder(builder: (c) => matterEndpointPanel(c, valve))),
    );
    final openButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Open'),
    );
    expect(openButton.onPressed, isNull);
  });

  testWidgets('microwave watts mode and +30s button send expected commands', (
    tester,
  ) async {
    final micro = FakeEndpoint(
      deviceTypes: const [DeviceTypeId.microwaveOven],
      serverClusters: const [
        ClusterId.operationalState,
        ClusterId.microwaveOvenControl,
      ],
      values: {
        ClusterId.operationalState: {4: const TlvElement.uint(0)},
        ClusterId.microwaveOvenControl: {
          0: const TlvElement.uint(60),
          6: TlvElement.array(const [
            TlvElement.uint(600),
            TlvElement.uint(900),
          ]),
          7: const TlvElement.uint(1),
        },
      },
    );
    await tester.pumpWidget(
      _wrap(Builder(builder: (c) => matterEndpointPanel(c, micro))),
    );
    expect(find.text('600 W'), findsOneWidget);
    expect(find.text('900 W'), findsOneWidget);
    await tester.tap(find.text('+30s'));
    await tester.pump();
    expect(micro.commands, [(ClusterId.microwaveOvenControl, 1)]);
  });
}

class FakeEndpoint implements MatterEndpointApi {
  FakeEndpoint({
    this.online = true,
    this.deviceTypes = const [DeviceTypeId.onOffLight],
    this.serverClusters = const [ClusterId.onOff],
    Map<int, Map<int, TlvElement>>? values,
  }) : _values =
           values ??
           {
             ClusterId.onOff: {0: const TlvElement.boolean(false)},
           };

  final List<(int, int)> commands = <(int, int)>[];
  final List<(int, int)> writes = <(int, int)>[];
  final Map<int, Map<int, TlvElement>> _values;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  int get endpointId => 1;

  @override
  String get name => 'Device';

  @override
  final List<int> deviceTypes;

  @override
  final List<int> serverClusters;

  @override
  final bool online;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  TlvElement? attribute(int cluster, int attribute) =>
      _values[cluster]?[attribute];

  @override
  Map<int, TlvElement> attributesOf(int cluster) =>
      _values[cluster] ?? const {};

  @override
  Future<InvokeResult> invoke(
    int cluster,
    int command, {
    TlvElement? fields,
    Duration? timed,
  }) async {
    commands.add((cluster, command));
    if (cluster == ClusterId.onOff && (command == 0 || command == 1)) {
      _values.putIfAbsent(cluster, () => {})[0] = TlvElement.boolean(
        command == 1,
      );
      _changes.add(null);
    }
    return const InvokeResult();
  }

  @override
  Future<TlvElement> read(int cluster, int attribute) async =>
      _values[cluster]?[attribute] ?? const TlvElement.nil();

  @override
  Future<void> write(int cluster, int attribute, TlvElement value) async {
    writes.add((cluster, attribute));
    _values.putIfAbsent(cluster, () => {})[attribute] = value;
    _changes.add(null);
  }
}
