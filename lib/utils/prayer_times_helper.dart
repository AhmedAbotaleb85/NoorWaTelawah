import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';

enum PrayerCalculationPreset {
  egyptian('egyptian', 'الهيئة المصرية العامة للمساحة'),
  ummAlQura('umm_al_qura', 'أم القرى (مكة المكرمة)'),
  muslimWorldLeague('muslim_world_league', 'رابطة العالم الإسلامي'),
  dubai('dubai', 'دبي'),
  kuwait('kuwait', 'الكويت'),
  qatar('qatar', 'قطر'),
  turkey('turkey', 'تركيا (رئاسة الشؤون الدينية)'),
  karachi('karachi', 'جامعة العلوم الإسلامية (كراتشي)'),
  northAmerica('north_america', 'أمريكا الشمالية (ISNA)');

  const PrayerCalculationPreset(this.id, this.arabicName);

  final String id;
  final String arabicName;

  static PrayerCalculationPreset fromId(String? id) {
    return PrayerCalculationPreset.values.firstWhere(
      (preset) => preset.id == id,
      orElse: () => PrayerCalculationPreset.egyptian,
    );
  }

  CalculationParameters toParameters(Madhab madhab) {
    final params = switch (this) {
      PrayerCalculationPreset.egyptian =>
        CalculationMethod.egyptian.getParameters(),
      PrayerCalculationPreset.ummAlQura =>
        CalculationMethod.umm_al_qura.getParameters(),
      PrayerCalculationPreset.muslimWorldLeague =>
        CalculationMethod.muslim_world_league.getParameters(),
      PrayerCalculationPreset.dubai => CalculationMethod.dubai.getParameters(),
      PrayerCalculationPreset.kuwait =>
        CalculationMethod.kuwait.getParameters(),
      PrayerCalculationPreset.qatar => CalculationMethod.qatar.getParameters(),
      PrayerCalculationPreset.turkey =>
        CalculationMethod.turkey.getParameters(),
      PrayerCalculationPreset.karachi =>
        CalculationMethod.karachi.getParameters(),
      PrayerCalculationPreset.northAmerica =>
        CalculationMethod.north_america.getParameters(),
    };
    if (this == PrayerCalculationPreset.egyptian) {
      // The Egyptian preset adds one minute to Dhuhr; use calculated solar transit.
      params.methodAdjustments.dhuhr = 0;
    }
    params.madhab = madhab;
    return params;
  }
}

class PrayerEntry {
  const PrayerEntry({
    required this.prayer,
    required this.arabicName,
    required this.time,
    required this.icon,
  });

  final Prayer prayer;
  final String arabicName;
  final DateTime time;
  final IconData icon;
}

class NextPrayerInfo {
  const NextPrayerInfo({
    required this.prayer,
    required this.arabicName,
    required this.time,
    required this.isTomorrow,
  });

  final Prayer prayer;
  final String arabicName;
  final DateTime time;
  final bool isTomorrow;
}

class PrayerTimesHelper {
  PrayerTimesHelper._();

  static PrayerTimes calculate({
    required double latitude,
    required double longitude,
    required DateTime date,
    PrayerCalculationPreset preset = PrayerCalculationPreset.egyptian,
    Madhab madhab = Madhab.shafi,
  }) {
    final coordinates = Coordinates(latitude, longitude);
    final components = DateComponents.from(date);
    final params = preset.toParameters(madhab);
    return PrayerTimes(coordinates, components, params);
  }

  static List<PrayerEntry> entriesForDay(PrayerTimes times) {
    return [
      PrayerEntry(
        prayer: Prayer.fajr,
        arabicName: 'الفجر',
        time: times.fajr,
        icon: Icons.nights_stay_outlined,
      ),
      PrayerEntry(
        prayer: Prayer.sunrise,
        arabicName: 'الشروق',
        time: times.sunrise,
        icon: Icons.wb_twilight_rounded,
      ),
      PrayerEntry(
        prayer: Prayer.dhuhr,
        arabicName: 'الظهر',
        time: times.dhuhr,
        icon: Icons.wb_sunny_outlined,
      ),
      PrayerEntry(
        prayer: Prayer.asr,
        arabicName: 'العصر',
        time: times.asr,
        icon: Icons.light_mode_outlined,
      ),
      PrayerEntry(
        prayer: Prayer.maghrib,
        arabicName: 'المغرب',
        time: times.maghrib,
        icon: Icons.wb_shade_outlined,
      ),
      PrayerEntry(
        prayer: Prayer.isha,
        arabicName: 'العشاء',
        time: times.isha,
        icon: Icons.bedtime_outlined,
      ),
    ];
  }

  static NextPrayerInfo nextPrayer({
    required double latitude,
    required double longitude,
    required DateTime now,
    PrayerCalculationPreset preset = PrayerCalculationPreset.egyptian,
    Madhab madhab = Madhab.shafi,
  }) {
    final todayTimes = calculate(
      latitude: latitude,
      longitude: longitude,
      date: now,
      preset: preset,
      madhab: madhab,
    );

    for (final entry in entriesForDay(todayTimes)) {
      if (entry.time.isAfter(now)) {
        return NextPrayerInfo(
          prayer: entry.prayer,
          arabicName: entry.arabicName,
          time: entry.time,
          isTomorrow: false,
        );
      }
    }

    final tomorrow = now.add(const Duration(days: 1));
    final tomorrowTimes = calculate(
      latitude: latitude,
      longitude: longitude,
      date: tomorrow,
      preset: preset,
      madhab: madhab,
    );

    return NextPrayerInfo(
      prayer: Prayer.fajr,
      arabicName: arabicPrayerName(Prayer.fajr),
      time: tomorrowTimes.fajr,
      isTomorrow: true,
    );
  }

  static String arabicPrayerName(Prayer prayer) {
    return switch (prayer) {
      Prayer.fajr => 'الفجر',
      Prayer.sunrise => 'الشروق',
      Prayer.dhuhr => 'الظهر',
      Prayer.asr => 'العصر',
      Prayer.maghrib => 'المغرب',
      Prayer.isha => 'العشاء',
      Prayer.none => '',
    };
  }

  static String formatTimeArabic(DateTime time) {
    final local = time.toLocal();
    final isPm = local.hour >= 12;
    var hour12 = local.hour % 12;
    if (hour12 == 0) hour12 = 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = isPm ? 'م' : 'ص';
    return '$hour12:$minute $period';
  }

  static String formatCountdown(Duration duration) {
    final safe = duration.isNegative ? Duration.zero : duration;
    final hours = safe.inHours.toString().padLeft(2, '0');
    final minutes = safe.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = safe.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  static String formatArabicDate(DateTime date) {
    const weekdays = [
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    const months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    final weekday = weekdays[date.weekday - 1];
    final month = months[date.month - 1];
    return '$weekday، ${date.day} $month ${date.year}';
  }
}
