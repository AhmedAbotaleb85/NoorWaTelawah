// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:azkaralyoum/main.dart';
import 'package:azkaralyoum/screens/audio_library_screen.dart';
import 'package:azkaralyoum/screens/home_screen.dart';
import 'package:azkaralyoum/screens/quran_screen.dart';
import 'package:azkaralyoum/screens/quran_husary_moalim_screen.dart';
import 'package:azkaralyoum/screens/quran_mushaf_reader_screen.dart';
import 'package:azkaralyoum/services/quran_repository.dart';
import 'package:azkaralyoum/utils/azkar_period_helper.dart';
import 'package:azkaralyoum/utils/theme_controller.dart';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';

void main() {
  test('home azkar period follows Fajr, Dhuhr, Asr, and midnight', () {
    final fajrTime = DateTime(2026, 11, 26, 4, 55);
    final dhuhrTime = DateTime(2026, 11, 26, 11, 44);
    final asrTime = DateTime(2026, 11, 26, 15, 42);
    AzkarHomePeriod periodAt(int hour, [int minute = 0]) =>
        AzkarPeriodHelper.periodFor(
          now: DateTime(2026, 11, 26, hour, minute),
          fajrTime: fajrTime,
          dhuhrTime: dhuhrTime,
          asrTime: asrTime,
        );

    expect(periodAt(4, 54), AzkarHomePeriod.general);
    expect(periodAt(4, 55), AzkarHomePeriod.morning);
    expect(periodAt(11, 43), AzkarHomePeriod.morning);
    expect(periodAt(11, 44), AzkarHomePeriod.general);
    expect(periodAt(15, 41), AzkarHomePeriod.general);
    expect(periodAt(15, 42), AzkarHomePeriod.evening);
    expect(periodAt(23, 59), AzkarHomePeriod.evening);
    expect(periodAt(0), AzkarHomePeriod.general);
  });

  test(
    'Quran assets contain all surahs and ayahs with expected text',
    () async {
      final repository = await QuranRepository.load();

      expect(repository.surahs, hasLength(114));
      expect(
        repository.ayahs.values.fold<int>(
          0,
          (total, ayahs) => total + ayahs.length,
        ),
        QuranRepository.expectedAyahCount,
      );
      expect(
        repository.ayahs[1]!.first.text,
        'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
      );
      expect(QuranRepository.normalizeSearchText('ٱلرَّحْمَـٰنِ'), 'الرحمن');
      expect(QuranRepository.normalizeSearchText('الرَّحْمَٰنِ'), 'الرحمن');
      expect(
        repository.ayahs[2]!.first.text,
        startsWith('بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ '),
      );
      expect(
        repository.surahs
            .where((surah) => surah.number != 1 && surah.number != 9)
            .every((surah) {
              final text = repository.ayahs[surah.number]!.first.text;
              return text.startsWith(
                    'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ ',
                  ) ||
                  text.startsWith('بِّسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ ');
            }),
        isTrue,
      );
      expect(repository.surahs.last.name, 'الناس');
      expect(repository.ayahForReference('2:142')?.number, 142);
      expect(repository.ayahForReference('2:999'), isNull);
      expect(repository.pages, hasLength(QuranRepository.expectedPageCount));
      expect(repository.juzs, hasLength(QuranRepository.expectedJuzCount));
      expect(repository.pages.first.startIndex, 0);
      expect(repository.pages.last.endIndex, QuranRepository.expectedAyahCount);
      expect(repository.juzs.first.startIndex, 0);
    },
  );

  testWidgets('Quran menu and reader work offline without reader ads', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(SharedPreferences.getInstance);
    await tester.runAsync(QuranRepository.load);
    await tester.pumpWidget(const MaterialApp(home: QuranScreen()));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(
      find.text('تصفّح المصحف صفحةً صفحة، مع السور والأجزاء'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'الفلق');
    await tester.pumpAndSettle();
    expect(find.text('الفلق · آية ١'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.byType(AdBannerBar), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.widget<ListTile>(find.byType(ListTile).first).onTap!();
    await tester.pumpAndSettle();

    expect(find.byType(QuranMushafReaderScreen), findsOneWidget);
    expect(find.textContaining('صفحة ١ من ٦٠٤'), findsOneWidget);
    expect(find.text('الجزء ١'), findsWidgets);
    expect(find.byTooltip('حفظ موضع القراءة'), findsOneWidget);
    expect(find.byType(AdBannerBar), findsNothing);

    await tester.tap(find.byTooltip('الصفحة التالية'));
    await tester.pumpAndSettle();
    expect(find.textContaining('صفحة ٢ من ٦٠٤'), findsOneWidget);
    expect(
      find.text('بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ'),
      findsOneWidget,
    );
    expect(
      find.text('بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ'),
      findsOneWidget,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('متابعة من آخر موضع · البقرة · آية 1'), findsOneWidget);
    await tester.tap(find.text('متابعة من آخر موضع · البقرة · آية 1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('صفحة ٢ من ٦٠٤'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('الأجزاء'));
    await tester.pumpAndSettle();
    expect(find.text('يبدأ من سورة الفاتحة · آية ١'), findsOneWidget);

    await tester.tap(find.text('استمع للمصحف المعلم بصوت الشيخ الحصري'));
    await tester.pumpAndSettle();
    expect(find.byType(QuranHusaryMoalimScreen), findsOneWidget);
    expect(find.text('سورة الفاتحة'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Audio library loads tracks from its asset', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AudioLibraryScreen()));
    await tester.pumpAndSettle();

    expect(find.text('الاستماع للأذكار'), findsOneWidget);
    expect(find.text('اذكار اليوم والليلة للشيخ ناصر القطامي'), findsOneWidget);
    expect(
      tester.getCenter(find.byType(BackButton)).dx,
      lessThan(
        tester.view.physicalSize.width / tester.view.devicePixelRatio / 2,
      ),
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Quran app builds the splash screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(AzkarApp(themeController: ThemeController()));

    expect(find.text('رفيقك مع القرآن الكريم'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Home screen offers Quran features and app sharing', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(find.text('القرآن للقراءة'), findsOneWidget);
    expect(find.text('المصحف المعلّم'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.text('التلاوات الصوتية'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.text('ادعُ أحبابك إلى الخير'), findsOneWidget);
    expect(find.byType(AdBannerBar), findsOneWidget);
    expect(find.text('أذكار اليوم'), findsNothing);
    expect(find.text('مواقيت الصلاة'), findsNothing);
    expect(find.text('اتجاه القبلة'), findsNothing);

    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
