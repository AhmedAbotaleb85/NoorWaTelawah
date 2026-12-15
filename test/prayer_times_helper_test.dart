import 'package:adhan/adhan.dart';
import 'package:azkaralyoum/utils/prayer_times_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PrayerTimesHelper', () {
    test('calculates all 6 ordered prayer entries for Cairo', () {
      final date = DateTime(2026, 11, 26, 8, 30);
      final times = PrayerTimesHelper.calculate(
        latitude: 30.0444,
        longitude: 31.2357,
        date: date,
      );
      final entries = PrayerTimesHelper.entriesForDay(times);

      expect(entries.length, 6);
      expect(entries.map((e) => e.prayer), [
        Prayer.fajr,
        Prayer.sunrise,
        Prayer.dhuhr,
        Prayer.asr,
        Prayer.maghrib,
        Prayer.isha,
      ]);

      for (var i = 0; i < entries.length - 1; i++) {
        expect(entries[i].time.isBefore(entries[i + 1].time), isTrue);
      }
    });

    test('Egyptian Dhuhr uses solar transit without an extra minute', () {
      final date = DateTime(2026, 11, 26);
      final coordinates = Coordinates(30.0444, 31.2357);
      final defaultEgyptianTimes = PrayerTimes(
        coordinates,
        DateComponents.from(date),
        CalculationMethod.egyptian.getParameters(),
      );
      final appTimes = PrayerTimesHelper.calculate(
        latitude: coordinates.latitude,
        longitude: coordinates.longitude,
        date: date,
      );

      expect(
        appTimes.dhuhr,
        defaultEgyptianTimes.dhuhr.subtract(const Duration(minutes: 1)),
      );
    });

    test('returns tomorrow Fajr when current time is after Isha', () {
      final lateNight = DateTime(2026, 11, 26, 23, 30);
      final next = PrayerTimesHelper.nextPrayer(
        latitude: 30.0444,
        longitude: 31.2357,
        now: lateNight,
      );

      expect(next.prayer, Prayer.fajr);
      expect(next.isTomorrow, isTrue);
      expect(next.time.isAfter(lateNight), isTrue);
    });

    test('formats time and countdown in Arabic cleanly', () {
      expect(
        PrayerTimesHelper.formatTimeArabic(DateTime(2026, 11, 26, 4, 55)),
        '4:55 ص',
      );
      expect(
        PrayerTimesHelper.formatTimeArabic(DateTime(2026, 11, 26, 12, 5)),
        '12:05 م',
      );
      expect(
        PrayerTimesHelper.formatTimeArabic(DateTime(2026, 11, 26, 15, 10)),
        '3:10 م',
      );
      expect(
        PrayerTimesHelper.formatCountdown(
          const Duration(hours: 2, minutes: 5, seconds: 9),
        ),
        '02:05:09',
      );
    });
  });
}
