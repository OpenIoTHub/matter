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
                named = await promptMatterName(context, 'Lamp');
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

  testWidgets('commission page follows the app locale', (tester) async {
    late StateSetter setLocale;
    var locale = const Locale('en');
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          setLocale = setState;
          return MaterialApp(
            locale: locale,
            localizationsDelegates: MatterUiLocalizations.delegates,
            supportedLocales: MatterUiLocalizations.supportedLocales,
            home: MatterCommissionPage(
              commission: (_, _) async => throw UnimplementedError(),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Commission'), findsOneWidget);

    setLocale(() => locale = const Locale('zh'));
    await tester.pumpAndSettle();
    expect(find.text('配网'), findsOneWidget);
    expect(find.text('Commission'), findsNothing);

    setLocale(() => locale = const Locale('es'));
    await tester.pumpAndSettle();
    expect(find.text('Emparejar'), findsOneWidget);

    setLocale(() => locale = const Locale('ja'));
    await tester.pumpAndSettle();
    expect(find.text('ペアリング'), findsOneWidget);

    setLocale(() => locale = const Locale('pt'));
    await tester.pumpAndSettle();
    expect(find.text('Parear'), findsOneWidget);

    setLocale(() => locale = const Locale('ar'));
    await tester.pumpAndSettle();
    expect(find.text('إقران'), findsOneWidget);

    setLocale(() => locale = const Locale('tr'));
    await tester.pumpAndSettle();
    expect(find.text('Eşle'), findsOneWidget);

    setLocale(() => locale = const Locale('vi'));
    await tester.pumpAndSettle();
    expect(find.text('Ghép nối'), findsOneWidget);

    setLocale(() => locale = const Locale('bn'));
    await tester.pumpAndSettle();
    expect(find.text('পেয়ার করুন'), findsOneWidget);

    setLocale(() => locale = const Locale('th'));
    await tester.pumpAndSettle();
    expect(find.text('จับคู่'), findsOneWidget);

    setLocale(() => locale = const Locale('sv'));
    await tester.pumpAndSettle();
    expect(find.text('Parkoppla'), findsOneWidget);

    setLocale(() => locale = const Locale('el'));
    await tester.pumpAndSettle();
    expect(find.text('Σύζευξη'), findsOneWidget);

    setLocale(() => locale = const Locale('fi'));
    await tester.pumpAndSettle();
    expect(find.text('Parita'), findsOneWidget);

    setLocale(() => locale = const Locale('he'));
    await tester.pumpAndSettle();
    expect(find.text('צמד'), findsOneWidget);

    setLocale(() => locale = const Locale('ta'));
    await tester.pumpAndSettle();
    expect(find.text('இணைக்கவும்'), findsOneWidget);

    setLocale(() => locale = const Locale('sw'));
    await tester.pumpAndSettle();
    expect(find.text('Oanisha'), findsOneWidget);

    setLocale(() => locale = const Locale('gu'));
    await tester.pumpAndSettle();
    expect(find.text('જોડાણ કરો'), findsOneWidget);

    setLocale(() => locale = const Locale('ml'));
    await tester.pumpAndSettle();
    expect(find.text('ജോടിയാക്കുക'), findsOneWidget);

    setLocale(() => locale = const Locale('or'));
    await tester.pumpAndSettle();
    expect(find.text('ଯୋଡ଼ି କରନ୍ତୁ'), findsOneWidget);

    setLocale(() => locale = const Locale('km'));
    await tester.pumpAndSettle();
    expect(find.text('ផ្គូផ្គង'), findsOneWidget);
  });
}
