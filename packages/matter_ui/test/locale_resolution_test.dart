import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matter_ui/matter_ui.dart';

void main() {
  Future<void> pumpDeviceLocale(WidgetTester tester, Locale device) async {
    tester.platformDispatcher.localesTestValue = <Locale>[device];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        localeListResolutionCallback: MatterUiLocalizations.resolve,
        localizationsDelegates: MatterUiLocalizations.delegates,
        supportedLocales: MatterUiLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Text(MatterUiText.of(context).pairingCode),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('device language uses the matching translation', (tester) async {
    await pumpDeviceLocale(tester, const Locale('zh', 'CN'));
    expect(find.text('配对码'), findsOneWidget);
  });

  testWidgets('legacy device codes use the existing translation', (
    tester,
  ) async {
    await pumpDeviceLocale(tester, const Locale('no'));
    expect(find.text('Paringskode'), findsOneWidget);

    await pumpDeviceLocale(tester, const Locale('tl'));
    expect(find.text('Code ng pagpapares'), findsOneWidget);
  });

  testWidgets('an unmatched device language uses English', (tester) async {
    await pumpDeviceLocale(tester, const Locale('xx'));
    expect(find.text('Pairing code'), findsOneWidget);
  });
}
