import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matter_ui/matter_ui.dart';

void main() {
  testWidgets('rename dialog returns the entered name', (tester) async {
    String? named;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () async {
                named = await promptMatterName(
                  context,
                  const MatterUiText(),
                  'Lamp',
                );
              },
              child: const Text('rename'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Desk lamp');
    await tester.tap(find.widgetWithText(FilledButton, 'Rename'));
    await tester.pumpAndSettle();

    expect(named, 'Desk lamp');
  });
}
