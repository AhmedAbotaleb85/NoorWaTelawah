import 'dart:async';

import 'package:adhan/adhan.dart';
import 'package:azkaralyoum/utils/prayer_times_helper.dart';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _LocationStatus {
  loading,
  ready,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  error,
}

class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen>
    with WidgetsBindingObserver {
  static const String _prefLatKey = 'qibla_last_lat';
  static const String _prefLngKey = 'qibla_last_lng';
  static const String _prefMethodKey = 'prayer_calc_method';
  static const String _prefMadhabKey = 'prayer_madhab';

  _LocationStatus _locationStatus = _LocationStatus.loading;
  double? _latitude;
  double? _longitude;

  PrayerCalculationPreset _preset = PrayerCalculationPreset.egyptian;
  Madhab _madhab = Madhab.shafi;

  DateTime _now = DateTime.now();
  List<PrayerEntry> _entries = const [];
  NextPrayerInfo? _nextPrayer;
  Timer? _ticker;
  bool _waitingForSettingsReturn = false;

  bool get _isDarkMode => Theme.of(context).brightness == Brightness.dark;
  Color get _bgColor =>
      _isDarkMode ? const Color(0xFF111A18) : const Color(0xFFF6F7F2);
  Color get _cardColor => _isDarkMode ? const Color(0xFF1B2924) : Colors.white;
  Color get _borderColor =>
      _isDarkMode ? const Color(0xFF30423A) : const Color(0xFFE9EDE7);
  Color get _accentColor =>
      _isDarkMode ? const Color(0xFF8DC9AD) : const Color(0xFF28745D);
  Color get _goldColor =>
      _isDarkMode ? const Color(0xFFF0C879) : const Color(0xFFC88742);
  Color get _textPrimary =>
      _isDarkMode ? const Color(0xFFE5EEE8) : const Color(0xFF233B34);
  Color get _textMuted =>
      _isDarkMode ? const Color(0xFFAAB9B1) : const Color(0xFF78847F);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    unawaited(_init());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForSettingsReturn) {
      _waitingForSettingsReturn = false;
      unawaited(_resolveLocation());
    }
  }

  Future<void> _init() async {
    await _loadPreferences();
    await _resolveLocation();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final methodId = prefs.getString(_prefMethodKey);
    final madhabName = prefs.getString(_prefMadhabKey);
    final lat = prefs.getDouble(_prefLatKey);
    final lng = prefs.getDouble(_prefLngKey);

    if (!mounted) return;
    setState(() {
      _preset = PrayerCalculationPreset.fromId(methodId);
      _madhab = madhabName == 'hanafi' ? Madhab.hanafi : Madhab.shafi;
      if (lat != null && lng != null) {
        _latitude = lat;
        _longitude = lng;
        _locationStatus = _LocationStatus.ready;
        _recomputeSchedule(DateTime.now());
      }
    });
  }

  Future<void> _saveCoordinates(double lat, double lng) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefLatKey, lat);
    await prefs.setDouble(_prefLngKey, lng);
  }

  Future<void> _saveCalculationSettings(
    PrayerCalculationPreset preset,
    Madhab madhab,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefMethodKey, preset.id);
    await prefs.setString(
      _prefMadhabKey,
      madhab == Madhab.hanafi ? 'hanafi' : 'shafi',
    );
  }

  void _recomputeSchedule(DateTime referenceNow) {
    final lat = _latitude;
    final lng = _longitude;
    if (lat == null || lng == null) return;

    final todayTimes = PrayerTimesHelper.calculate(
      latitude: lat,
      longitude: lng,
      date: referenceNow,
      preset: _preset,
      madhab: _madhab,
    );
    _now = referenceNow;
    _entries = PrayerTimesHelper.entriesForDay(todayTimes);
    _nextPrayer = PrayerTimesHelper.nextPrayer(
      latitude: lat,
      longitude: lng,
      now: referenceNow,
      preset: _preset,
      madhab: _madhab,
    );
  }

  void _onTick() {
    if (!mounted || _latitude == null || _longitude == null) return;
    final current = DateTime.now();
    final next = _nextPrayer;
    final dayChanged = current.day != _now.day || current.month != _now.month;
    final passedNext = next != null && !current.isBefore(next.time);

    setState(() {
      if (dayChanged || passedNext || next == null) {
        _recomputeSchedule(current);
      } else {
        _now = current;
      }
    });
  }

  Future<void> _resolveLocation({bool showLoading = false}) async {
    if (showLoading || _latitude == null) {
      setState(() => _locationStatus = _LocationStatus.loading);
    }

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted && _latitude == null) {
          setState(() => _locationStatus = _LocationStatus.serviceDisabled);
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        if (mounted && _latitude == null) {
          setState(() => _locationStatus = _LocationStatus.permissionDenied);
        }
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted && _latitude == null) {
          setState(
            () => _locationStatus = _LocationStatus.permissionDeniedForever,
          );
        }
        return;
      }

      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null && mounted && _latitude == null) {
        setState(() {
          _latitude = lastKnown.latitude;
          _longitude = lastKnown.longitude;
          _locationStatus = _LocationStatus.ready;
          _recomputeSchedule(DateTime.now());
        });
        unawaited(_saveCoordinates(lastKnown.latitude, lastKnown.longitude));
      }

      final current = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );

      if (!mounted) return;
      setState(() {
        _latitude = current.latitude;
        _longitude = current.longitude;
        _locationStatus = _LocationStatus.ready;
        _recomputeSchedule(DateTime.now());
      });
      unawaited(_saveCoordinates(current.latitude, current.longitude));
    } catch (_) {
      if (mounted && _latitude == null) {
        setState(() => _locationStatus = _LocationStatus.error);
      }
    }
  }

  Future<void> _showCalculationSettings() async {
    var selectedPreset = _preset;
    var selectedMadhab = _madhab;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: _borderColor,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'إعدادات حساب المواقيت',
                          style: TextStyle(
                            color: _textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'المذهب الفقهي (لصلاة العصر)',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: const Center(child: Text('الجمهور')),
                                selected: selectedMadhab == Madhab.shafi,
                                selectedColor: _accentColor.withValues(
                                  alpha: 0.2,
                                ),
                                onSelected: (_) {
                                  setSheetState(
                                    () => selectedMadhab = Madhab.shafi,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ChoiceChip(
                                label: const Center(child: Text('الحنفي')),
                                selected: selectedMadhab == Madhab.hanafi,
                                selectedColor: _accentColor.withValues(
                                  alpha: 0.2,
                                ),
                                onSelected: (_) {
                                  setSheetState(
                                    () => selectedMadhab = Madhab.hanafi,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'طريقة الحساب',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...PrayerCalculationPreset.values.map((preset) {
                          final isSelected = preset == selectedPreset;
                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            title: Text(
                              preset.arabicName,
                              style: TextStyle(
                                color: _textPrimary,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            trailing: isSelected
                                ? Icon(Icons.check_circle, color: _accentColor)
                                : null,
                            onTap: () {
                              setSheetState(() => selectedPreset = preset);
                            },
                          );
                        }),
                        const SizedBox(height: 14),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _preset = selectedPreset;
                              _madhab = selectedMadhab;
                              _recomputeSchedule(DateTime.now());
                            });
                            unawaited(
                              _saveCalculationSettings(
                                selectedPreset,
                                selectedMadhab,
                              ),
                            );
                            Navigator.pop(ctx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accentColor,
                            foregroundColor: _isDarkMode
                                ? const Color(0xFF153328)
                                : Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'حفظ وتحديث المواقيت',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgColor,
        appBar: AppBar(
          backgroundColor: _bgColor,
          elevation: 0,
          centerTitle: true,
          title: Text(
            'مواقيت الصلاة',
            style: TextStyle(
              color: _textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          iconTheme: IconThemeData(color: _textPrimary),
          actions: [
            IconButton(
              icon: const Icon(Icons.tune_rounded),
              tooltip: 'إعدادات الحساب',
              onPressed: _showCalculationSettings,
            ),
            IconButton(
              icon: const Icon(Icons.my_location_rounded),
              tooltip: 'تحديث الموقع',
              onPressed: () => _resolveLocation(showLoading: true),
            ),
          ],
        ),
        bottomNavigationBar: AdBannerBar(backgroundColor: _bgColor),
        body: SafeArea(
          child: switch (_locationStatus) {
            _LocationStatus.loading => _buildLoadingState(),
            _LocationStatus.serviceDisabled => _buildPermissionOrErrorState(
              icon: Icons.location_off_rounded,
              title: 'خدمة الموقع غير مفعلة',
              subtitle:
                  'يرجى تفعيل خدمة تحديد الموقع (GPS) لحساب مواقيت الصلاة حسب مدينتك.',
              buttonLabel: 'فتح إعدادات الموقع',
              onPressed: () async {
                _waitingForSettingsReturn = true;
                await Geolocator.openLocationSettings();
              },
            ),
            _LocationStatus.permissionDenied => _buildPermissionOrErrorState(
              icon: Icons.location_searching_rounded,
              title: 'إذن الموقع مطلوب',
              subtitle:
                  'نحتاج إلى معرفة موقعك الحالي لحساب مواقيت الصلاة بدقة.',
              buttonLabel: 'السماح بالوصول للموقع',
              onPressed: () => _resolveLocation(showLoading: true),
            ),
            _LocationStatus.permissionDeniedForever =>
              _buildPermissionOrErrorState(
                icon: Icons.settings_outlined,
                title: 'تم رفض إذن الموقع',
                subtitle:
                    'يرجى السماح لتطبيق أذكار اليوم بالوصول إلى الموقع من إعدادات التطبيق.',
                buttonLabel: 'فتح إعدادات التطبيق',
                onPressed: () async {
                  _waitingForSettingsReturn = true;
                  await Geolocator.openAppSettings();
                },
              ),
            _LocationStatus.error => _buildPermissionOrErrorState(
              icon: Icons.wifi_tethering_error_rounded,
              title: 'تعذر تحديد الموقع',
              subtitle: 'تأكد من تفعيل الموقع وحاول مرة أخرى.',
              buttonLabel: 'إعادة المحاولة',
              onPressed: () => _resolveLocation(showLoading: true),
            ),
            _LocationStatus.ready => _buildScheduleBody(),
          },
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: _accentColor),
          const SizedBox(height: 16),
          Text(
            'جاري تحديد موقعك وحساب مواقيت الصلاة...',
            style: TextStyle(color: _textMuted, fontSize: 15),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionOrErrorState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required VoidCallback onPressed,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: _accentColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 34, color: _accentColor),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(color: _textMuted, fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 22),
              ElevatedButton(
                onPressed: onPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accentColor,
                  foregroundColor: _isDarkMode
                      ? const Color(0xFF153328)
                      : Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  buttonLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScheduleBody() {
    final next = _nextPrayer;
    final remaining = next != null ? next.time.difference(_now) : Duration.zero;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeroCard(next, remaining),
          const SizedBox(height: 18),
          ..._entries.map((entry) {
            final isNext =
                next != null && !next.isTomorrow && next.prayer == entry.prayer;
            final hasPassed = entry.time.isBefore(_now);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildPrayerRow(
                entry: entry,
                isNext: isNext,
                hasPassed: hasPassed,
              ),
            );
          }),
          const SizedBox(height: 6),
          _buildMethodFooter(),
        ],
      ),
    );
  }

  Widget _buildHeroCard(NextPrayerInfo? next, Duration remaining) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF174E43), Color(0xFF28745D)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF174E43).withValues(alpha: 0.2),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                PrayerTimesHelper.formatArabicDate(_now),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 13,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  next?.isTomorrow == true ? 'صلاة الغد' : 'الصلاة القادمة',
                  style: const TextStyle(
                    color: Color(0xFFF0C879),
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      next?.arabicName ?? '--',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      next != null
                          ? PrayerTimesHelper.formatTimeArabic(next.time)
                          : '--:--',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'متبقي',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    PrayerTimesHelper.formatCountdown(remaining),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      color: Color(0xFFF0C879),
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPrayerRow({
    required PrayerEntry entry,
    required bool isNext,
    required bool hasPassed,
  }) {
    final rowBorderColor = isNext ? _accentColor : _borderColor;
    final rowBgColor = isNext
        ? _accentColor.withValues(alpha: _isDarkMode ? 0.16 : 0.1)
        : _cardColor;
    final contentColor = hasPassed && !isNext ? _textMuted : _textPrimary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: rowBgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: rowBorderColor, width: isNext ? 1.6 : 1.0),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: (isNext ? _accentColor : _goldColor).withValues(
                alpha: 0.14,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              entry.icon,
              color: isNext ? _accentColor : _goldColor,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Row(
              children: [
                Text(
                  entry.arabicName,
                  style: TextStyle(
                    color: contentColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (isNext) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _accentColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'القادمة',
                      style: TextStyle(
                        color: _isDarkMode
                            ? const Color(0xFF153328)
                            : Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            PrayerTimesHelper.formatTimeArabic(entry.time),
            style: TextStyle(
              color: isNext ? _accentColor : contentColor,
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMethodFooter() {
    return InkWell(
      onTap: _showCalculationSettings,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Icon(Icons.tune_rounded, size: 19, color: _accentColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'طريقة الحساب: ${_preset.arabicName} (${_madhab == Madhab.hanafi ? 'الحنفي' : 'الجمهور'})',
                style: TextStyle(color: _textMuted, fontSize: 12.5),
              ),
            ),
            Icon(Icons.chevron_left_rounded, color: _textMuted),
          ],
        ),
      ),
    );
  }
}
