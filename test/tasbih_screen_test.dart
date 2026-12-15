import 'package:azkaralyoum/screens/tasbih_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('zekr selector starts from the right in Arabic reading order', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: TasbihScreen()));
    await tester.pumpAndSettle();

    final firstZekr = tester.getCenter(find.text('سُبْحَانَ اللهِ').first);
    final secondZekr = tester.getCenter(find.text('الْحَمْدُ لِلَّهِ').first);
    expect(firstZekr.dx, greaterThan(secondZekr.dx));
    expect(tester.takeException(), isNull);
  });

  testWidgets('selecting a zekr and undoing a count updates the tasbih', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: TasbihScreen()));
    await tester.pumpAndSettle();

    expect(find.text('سُبْحَانَ اللهِ'), findsNWidgets(2));
    await tester.tap(find.text('الْحَمْدُ لِلَّهِ').first);
    await tester.pumpAndSettle();
    expect(find.text('الْحَمْدُ لِلَّهِ'), findsNWidgets(2));

    await tester.tap(find.text('٠').first);
    await tester.pumpAndSettle();
    expect(find.text('١'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('تراجع عن آخر تسبيحة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('تراجع عن آخر تسبيحة'));
    await tester.pumpAndSettle();
    expect(find.text('٠'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('legacy target preferences keep their selected target', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'tasbih_target_index': 1,
      'tasbih_custom_target': 33,
    });
    await tester.pumpWidget(const MaterialApp(home: TasbihScreen()));
    await tester.pumpAndSettle();

    expect(find.text('من ١٠٠'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
