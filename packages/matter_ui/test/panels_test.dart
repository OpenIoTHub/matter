import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matter/matter.dart';
import 'package:matter_ui/matter_ui.dart';

void main() {
  testWidgets('on/off panel sends the On command', (tester) async {
    final endpoint = FakeEndpoint();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MatterOnOffPanel(
            endpoint: endpoint,
            onLabel: 'On',
            offLabel: 'Off',
          ),
        ),
      ),
    );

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
}

class FakeEndpoint implements MatterEndpointApi {
  final List<(int, int)> commands = <(int, int)>[];
  final Map<int, Map<int, TlvElement>> _values = {
    ClusterId.onOff: {0: const TlvElement.boolean(false)},
  };
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  int get endpointId => 1;

  @override
  String get name => 'Light';

  @override
  List<int> get deviceTypes => const [DeviceTypeId.onOffLight];

  @override
  List<int> get serverClusters => const [ClusterId.onOff];

  @override
  bool get online => true;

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
      _values[cluster]![0] = TlvElement.boolean(command == 1);
      _changes.add(null);
    }
    return const InvokeResult();
  }

  @override
  Future<TlvElement> read(int cluster, int attribute) async =>
      _values[cluster]![attribute]!;

  @override
  Future<void> write(int cluster, int attribute, TlvElement value) async {
    _values.putIfAbsent(cluster, () => {})[attribute] = value;
  }
}
