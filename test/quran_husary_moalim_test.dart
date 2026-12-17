import 'package:azkaralyoum/screens/quran_husary_moalim_screen.dart';
import 'package:azkaralyoum/screens/quran_recitations_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Husary Moalim screen loads surahs from its bundled data', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: QuranHusaryMoalimScreen()));
    await tester.pumpAndSettle();

    expect(find.text('المصحف المعلم'), findsNWidgets(2));
    expect(find.text('سورة الفاتحة'), findsOneWidget);
    expect(find.text('الشيخ محمود خليل الحصري'), findsOneWidget);
    expect(find.byTooltip('تنزيل للاستماع دون إنترنت'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'الناس');
    await tester.pumpAndSettle();
    expect(find.text('سورة الناس'), findsOneWidget);
    expect(find.text('سورة الفاتحة'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recitation choices load their surah catalogues', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: QuranRecitationsScreen()));

    for (final recitation in [
      'الحصري مرتل',
      'الحصري مجوّد',
      'الحصري برواية ورش',
      'المنشاوي مرتل',
      'المنشاوي مجوّد',
    ]) {
      await tester.scrollUntilVisible(
        find.text(recitation),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(recitation));
      for (
        var frame = 0;
        frame < 50 && find.text('سورة الفاتحة').evaluate().isEmpty;
        frame++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('سورة الفاتحة'), findsOneWidget, reason: recitation);
      expect(find.text(recitation), findsWidgets, reason: recitation);

      Navigator.of(tester.element(find.byType(QuranHusaryMoalimScreen))).pop();
      await tester.pumpAndSettle();
    }

    await tester.scrollUntilVisible(
      find.text('المصحف المعلم'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('المصحف المعلم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
