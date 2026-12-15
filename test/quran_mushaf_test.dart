import 'package:azkaralyoum/screens/quran_mushaf_reader_screen.dart';
import 'package:azkaralyoum/services/quran_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'QuranRepository loads 60 hizbs, 240 quarters, and surah revelation types',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final repository = await QuranRepository.load();

      expect(repository.hizbs, hasLength(QuranRepository.expectedHizbCount));
      expect(
        repository.quarters,
        hasLength(QuranRepository.expectedQuarterCount),
      );
      expect(repository.sajdas, hasLength(QuranRepository.expectedSajdahCount));
      expect(repository.surahs.first.revelationLabel, 'مكية');
      expect(repository.surahs[1].revelationLabel, 'مدنية');

      // Every odd Hizb must match the corresponding Juz start.
      for (var i = 0; i < repository.juzs.length; i++) {
        expect(
          repository.hizbs[i * 2].startIndex,
          repository.juzs[i].startIndex,
        );
      }
    },
  );

  testWidgets(
    'QuranMushafReaderScreen shows Juz, Hizb, revelation type, and toggles wakelock',
    (WidgetTester tester) async {
      final calls = <MethodCall>[];
      const channel = MethodChannel('com.gdary.quran.noor/screen_wakelock');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      final repository = await tester.runAsync(QuranRepository.load);
      await tester.pumpWidget(
        MaterialApp(
          home: QuranMushafReaderScreen(
            repository: repository!,
            initialSurah: repository.surahs.first,
            initialAyah: 1,
            bookmarks: const <String>{},
            onToggleBookmark: (_) async {},
            onSaveLastRead: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الجزء ١'), findsWidgets);
      expect(find.textContaining('الحزب ١'), findsWidgets);
      expect(find.text('مكية'), findsOneWidget);
      expect(
        calls.any(
          (c) =>
              c.method == 'setKeepScreenOn' &&
              (c.arguments as Map)['enabled'] == true,
        ),
        isTrue,
      );

      // Disposing the reader must turn wakelock back off.
      await tester.pumpWidget(const SizedBox.shrink());
      expect(
        calls.any(
          (c) =>
              c.method == 'setKeepScreenOn' &&
              (c.arguments as Map)['enabled'] == false,
        ),
        isTrue,
      );
    },
  );

  testWidgets('QuranMushafReaderScreen highlights Sajdah ayah with badge', (
    WidgetTester tester,
  ) async {
    final repository = await tester.runAsync(QuranRepository.load);
    // Surah 7 (Al-A'raf), Ayah 206 is the first Sajdah in the Quran.
    await tester.pumpWidget(
      MaterialApp(
        home: QuranMushafReaderScreen(
          repository: repository!,
          initialSurah: repository.surahs[6],
          initialAyah: 206,
          bookmarks: const <String>{},
          onToggleBookmark: (_) async {},
          onSaveLastRead: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('سجدة مستحبة'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
