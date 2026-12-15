import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matter/matter.dart';
import 'package:matter_ui/matter_ui.dart';

void main() {
  testWidgets('discover lists a device that is ready to add', (tester) async {
    final directory = MatterDirectory.create();
    await tester.pumpWidget(
      MaterialApp(
        home: MatterDiscoverPage(
          directory: directory,
          discover: () async => [
            const MatterDiscoveredDevice(
              kind: MatterDeviceKinds.commissionable,
              instance: 'lamp',
              host: 'lamp.local',
              port: 5540,
              addresses: ['192.0.2.10'],
              txt: {'DN': 'Ceiling Light'},
            ),
          ],
          commission: (device, code, onProgress) =>
              Future.error(StateError(code)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ready to add'), findsOneWidget);
    expect(find.text('Ceiling Light'), findsOneWidget);
  });
}
