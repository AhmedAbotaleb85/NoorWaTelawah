enum AzkarHomePeriod { morning, evening, general }

class AzkarPeriodHelper {
  AzkarPeriodHelper._();

  static AzkarHomePeriod periodFor({
    required DateTime now,
    required DateTime fajrTime,
    required DateTime dhuhrTime,
    required DateTime asrTime,
  }) {
    final midnight = DateTime(now.year, now.month, now.day + 1);
    if (!now.isBefore(fajrTime) && now.isBefore(dhuhrTime)) {
      return AzkarHomePeriod.morning;
    }
    if (!now.isBefore(asrTime) && now.isBefore(midnight)) {
      return AzkarHomePeriod.evening;
    }
    return AzkarHomePeriod.general;
  }
}
