import 'package:azkaralyoum/widgets/ad_banner_bar.dart';
import 'package:flutter/material.dart';
import 'package:hijri_core/hijri_core.dart';

class HijriCalendarScreen extends StatefulWidget {
  const HijriCalendarScreen({super.key});

  @override
  State<HijriCalendarScreen> createState() => _HijriCalendarScreenState();
}

class _HijriCalendarScreenState extends State<HijriCalendarScreen> {
  static const List<String> _hijriMonthNames = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  static const List<String> _weekdayNames = [
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];

  late HijriDate? _displayedHijriMonth;
  DateTime? _selectedGregorianDate;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final todayUtc = DateTime.utc(today.year, today.month, today.day);
    _displayedHijriMonth = toHijri(todayUtc);
    _selectedGregorianDate = todayUtc;
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDarkMode
        ? const Color(0xFF111A18)
        : const Color(0xFFF6F7F2);
    final appBarColor = isDarkMode
        ? const Color(0xFF1B2924)
        : const Color(0xFFEAF0E9);
    final foregroundColor = isDarkMode ? Colors.white : const Color(0xFF233B34);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: appBarColor,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: foregroundColor),
        title: Text(
          'التقويم الهجري',
          style: TextStyle(
            color: isDarkMode ? Colors.amber : const Color(0xFF174E43),
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      bottomNavigationBar: AdBannerBar(backgroundColor: backgroundColor),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'تابع التاريخ الهجري وتصفّح أيام الشهور',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDarkMode
                    ? Colors.white.withValues(alpha: 0.7)
                    : const Color(0xFF78847F),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 18),
            _buildCalendar(),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendar() {
    final month = _displayedHijriMonth;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDarkMode ? const Color(0xFF1B2924) : Colors.white;
    final textColor = isDarkMode ? Colors.white : const Color(0xFF233B34);
    final subtitleColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.55)
        : const Color(0xFF78847F);
    final accentColor = isDarkMode
        ? const Color(0xFF8DC9AD)
        : const Color(0xFF28745D);

    if (month == null) {
      return _calendarUnavailable(cardColor, textColor);
    }

    final firstGregorianDate = toGregorian(month.hy, month.hm, 1);
    if (firstGregorianDate == null) {
      return _calendarUnavailable(cardColor, textColor);
    }

    final daysInMonth = daysInHijriMonth(month.hy, month.hm);
    final leadingDays = firstGregorianDate.weekday % 7;
    final cellCount = ((leadingDays + daysInMonth + 6) ~/ 7) * 7;
    final previousMonth = month.hm == 1
        ? HijriDate(hy: month.hy - 1, hm: 12, hd: 1)
        : HijriDate(hy: month.hy, hm: month.hm - 1, hd: 1);
    final nextMonth = month.hm == 12
        ? HijriDate(hy: month.hy + 1, hm: 1, hd: 1)
        : HijriDate(hy: month.hy, hm: month.hm + 1, hd: 1);
    final canGoPrevious =
        toGregorian(previousMonth.hy, previousMonth.hm, 1) != null;
    final canGoNext = toGregorian(nextMonth.hy, nextMonth.hm, 1) != null;
    final selectedDate = _selectedGregorianDate;
    final selectedHijriDate = selectedDate == null
        ? null
        : toHijri(selectedDate);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color:
              (isDarkMode ? const Color(0xFF30423A) : const Color(0xFFE9EDE7))
                  .withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'الشهر السابق',
                onPressed: canGoPrevious
                    ? () => _changeHijriMonth(previousMonth)
                    : null,
                icon: const Icon(Icons.chevron_right),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${_hijriMonthNames[month.hm - 1]} ${month.hy} هـ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'تقويم أم القرى',
                      style: TextStyle(color: subtitleColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'الشهر التالي',
                onPressed: canGoNext
                    ? () => _changeHijriMonth(nextMonth)
                    : null,
                icon: const Icon(Icons.chevron_left),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: _weekdayNames
                .map(
                  (weekday) => Expanded(
                    child: Center(
                      child: Text(
                        weekday,
                        style: TextStyle(
                          color: subtitleColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cellCount,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
              childAspectRatio: 0.82,
            ),
            itemBuilder: (context, index) {
              final day = index - leadingDays + 1;
              if (day < 1 || day > daysInMonth) {
                return const SizedBox.shrink();
              }

              final gregorianDate = firstGregorianDate.add(
                Duration(days: day - 1),
              );
              final isSelected =
                  selectedDate != null &&
                  selectedDate.year == gregorianDate.year &&
                  selectedDate.month == gregorianDate.month &&
                  selectedDate.day == gregorianDate.day;
              final now = DateTime.now();
              final isToday =
                  gregorianDate.year == now.year &&
                  gregorianDate.month == now.month &&
                  gregorianDate.day == now.day;

              return Material(
                color: isSelected
                    ? accentColor
                    : isToday
                    ? accentColor.withValues(alpha: 0.12)
                    : Colors.transparent,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() {
                    _selectedGregorianDate = gregorianDate;
                  }),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$day',
                        style: TextStyle(
                          color: isSelected ? Colors.white : textColor,
                          fontWeight: isSelected || isToday
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                      Text(
                        '${gregorianDate.day}',
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white.withValues(alpha: 0.75)
                              : subtitleColor,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (selectedDate != null && selectedHijriDate != null) ...[
            const SizedBox(height: 12),
            Divider(color: subtitleColor.withValues(alpha: 0.25), height: 1),
            const SizedBox(height: 10),
            Text(
              '${_weekdayNames[selectedDate.weekday % 7]}، '
              '${selectedHijriDate.hd} ${_hijriMonthNames[selectedHijriDate.hm - 1]} '
              '${selectedHijriDate.hy} هـ',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accentColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _calendarUnavailable(Color cardColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        'التقويم الهجري غير متاح لهذا التاريخ',
        textAlign: TextAlign.center,
        style: TextStyle(color: textColor),
      ),
    );
  }

  void _changeHijriMonth(HijriDate month) {
    setState(() {
      _displayedHijriMonth = month;
      _selectedGregorianDate = null;
    });
  }
}
