import 'dart:async';
import 'dart:math' as math;

import 'package:azkaralyoum/utils/qibla_calculator.dart';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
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

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> with WidgetsBindingObserver {
  static const String _prefLatKey = 'qibla_last_lat';
  static const String _prefLngKey = 'qibla_last_lng';

  _LocationStatus _locationStatus = _LocationStatus.loading;
  double? _qiblaBearing;
  double? _distanceKm;

  StreamSubscription<CompassEvent>? _compassSubscription;
  double? _heading;
  bool _hasCompassSensor = true;
  bool _needsCalibration = false;
  bool _wasAligned = false;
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
    _initQibla();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _compassSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForSettingsReturn) {
      _waitingForSettingsReturn = false;
      _resolveLocation();
    }
  }

  Future<void> _initQibla() async {
    await _loadCachedLocation();
    _startCompass();
    await _resolveLocation();
  }

  Future<void> _loadCachedLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_prefLatKey);
    final lng = prefs.getDouble(_prefLngKey);
    if (lat != null && lng != null && mounted) {
      _applyCoordinates(lat, lng, status: _LocationStatus.ready);
    }
  }

  Future<void> _saveCachedLocation(double lat, double lng) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefLatKey, lat);
    await prefs.setDouble(_prefLngKey, lng);
  }

  void _applyCoordinates(
    double lat,
    double lng, {
    required _LocationStatus status,
  }) {
    setState(() {
      _qiblaBearing = QiblaCalculator.calculateBearing(lat, lng);
      _distanceKm = QiblaCalculator.calculateDistanceKm(lat, lng);
      _locationStatus = status;
    });
  }

  void _startCompass() {
    final stream = FlutterCompass.events;
    if (stream == null) {
      setState(() => _hasCompassSensor = false);
      return;
    }

    _compassSubscription = stream.listen(
      (event) {
        if (!mounted) return;
        final rawHeading = event.heading;
        if (rawHeading == null) {
          setState(() => _hasCompassSensor = false);
          return;
        }

        final normalized = QiblaCalculator.normalizeAngle(rawHeading);
        final smoothed = _heading == null
            ? normalized
            : QiblaCalculator.normalizeAngle(
                _heading! +
                    QiblaCalculator.shortestAngleDelta(_heading!, normalized) *
                        0.22,
              );

        final accuracy = event.accuracy;
        final lowAccuracy = accuracy != null && (accuracy < 0 || accuracy > 25);

        final alignedNow =
            _qiblaBearing != null &&
            QiblaCalculator.isAligned(
              heading: smoothed,
              qiblaBearing: _qiblaBearing!,
            );

        if (alignedNow && !_wasAligned) {
          HapticFeedback.mediumImpact();
        }
        _wasAligned = alignedNow;

        setState(() {
          _hasCompassSensor = true;
          _heading = smoothed;
          _needsCalibration = lowAccuracy;
        });
      },
      onError: (_) {
        if (mounted) {
          setState(() => _hasCompassSensor = false);
        }
      },
    );
  }

  Future<void> _resolveLocation({bool showLoading = false}) async {
    if (showLoading || _qiblaBearing == null) {
      setState(() => _locationStatus = _LocationStatus.loading);
    }

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted && _qiblaBearing == null) {
          setState(() => _locationStatus = _LocationStatus.serviceDisabled);
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        if (mounted && _qiblaBearing == null) {
          setState(() => _locationStatus = _LocationStatus.permissionDenied);
        }
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted && _qiblaBearing == null) {
          setState(
            () => _locationStatus = _LocationStatus.permissionDeniedForever,
          );
        }
        return;
      }

      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null && mounted && _qiblaBearing == null) {
        _applyCoordinates(
          lastKnown.latitude,
          lastKnown.longitude,
          status: _LocationStatus.ready,
        );
      }

      final current = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );

      if (!mounted) return;
      _applyCoordinates(
        current.latitude,
        current.longitude,
        status: _LocationStatus.ready,
      );
      unawaited(_saveCachedLocation(current.latitude, current.longitude));
    } catch (_) {
      if (mounted && _qiblaBearing == null) {
        setState(() => _locationStatus = _LocationStatus.error);
      }
    }
  }

  String _formatDistance(double km) {
    final rounded = km.round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < rounded.length; i++) {
      final reverseIndex = rounded.length - i;
      buffer.write(rounded[i]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write(',');
      }
    }
    return '$buffer كم';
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
            'اتجاه القبلة',
            style: TextStyle(
              color: _textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          iconTheme: IconThemeData(color: _textPrimary),
          actions: [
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
                  'يرجى تفعيل خدمة تحديد الموقع (GPS) لحساب اتجاه القبلة بدقة.',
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
                  'نحتاج إلى معرفة موقعك الحالي لتحديد زاوية القبلة والمسافة إلى مكة المكرمة.',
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
              subtitle:
                  'تأكد من تفعيل الموقع وحاول مرة أخرى في مكان مفتوح.',
              buttonLabel: 'إعادة المحاولة',
              onPressed: () => _resolveLocation(showLoading: true),
            ),
            _LocationStatus.ready => _buildCompassBody(),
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
            'جاري تحديد موقعك وحساب اتجاه القبلة...',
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

  Widget _buildCompassBody() {
    final bearing = _qiblaBearing ?? 0.0;
    final heading = _heading ?? 0.0;
    final isAligned =
        _hasCompassSensor &&
        _heading != null &&
        QiblaCalculator.isAligned(heading: heading, qiblaBearing: bearing);

    final dialRotationRad = _hasCompassSensor && _heading != null
        ? -heading * (math.pi / 180.0)
        : 0.0;
    final qiblaAngleRad = bearing * (math.pi / 180.0);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStatusPill(isAligned),
          const SizedBox(height: 20),
          Center(
            child: SizedBox(
              width: 300,
              height: 300,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Fixed top alignment pointer
                  Positioned(
                    top: 0,
                    child: Icon(
                      Icons.arrow_drop_down_rounded,
                      size: 34,
                      color: isAligned ? _accentColor : _goldColor,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Transform.rotate(
                      angle: dialRotationRad,
                      child: CustomPaint(
                        size: const Size(268, 268),
                        painter: _QiblaCompassPainter(
                          qiblaAngleRad: qiblaAngleRad,
                          isAligned: isAligned,
                          isDarkMode: _isDarkMode,
                          accentColor: _accentColor,
                          goldColor: _goldColor,
                          textPrimary: _textPrimary,
                          textMuted: _textMuted,
                          cardColor: _cardColor,
                          borderColor: _borderColor,
                        ),
                      ),
                    ),
                  ),
                  // Center Kaaba emblem
                  Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      color: isAligned
                          ? _accentColor.withValues(alpha: 0.16)
                          : _cardColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isAligned ? _accentColor : _borderColor,
                        width: isAligned ? 2.5 : 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: CustomPaint(
                      painter: _KaabaIconPainter(goldColor: _goldColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.explore_outlined,
                  label: 'زاوية القبلة',
                  value: '${bearing.round()}°',
                  subvalue: QiblaCalculator.cardinalDirectionArabic(bearing),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.mosque_outlined,
                  label: 'المسافة إلى مكة',
                  value: _distanceKm != null
                      ? _formatDistance(_distanceKm!)
                      : '--',
                  subvalue: 'المسجد الحرام',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildTipCard(),
        ],
      ),
    );
  }

  Widget _buildStatusPill(bool isAligned) {
    final String text;
    final Color bg;
    final Color fg;
    final IconData icon;

    if (!_hasCompassSensor) {
      text = 'البوصلة غير متوفرة؛ اعتمد على زاوية القبلة من الشمال';
      bg = _goldColor.withValues(alpha: 0.14);
      fg = _goldColor;
      icon = Icons.info_outline_rounded;
    } else if (isAligned) {
      text = 'أنت الآن باتجاه القبلة';
      bg = _accentColor.withValues(alpha: 0.16);
      fg = _accentColor;
      icon = Icons.check_circle_rounded;
    } else if (_needsCalibration) {
      text = 'حرّك الهاتف على شكل رقم 8 لمعايرة البوصلة';
      bg = _goldColor.withValues(alpha: 0.14);
      fg = _goldColor;
      icon = Icons.screen_rotation_rounded;
    } else {
      text = 'وجّه أعلى الهاتف نحو رمز الكعبة';
      bg = _cardColor;
      fg = _textPrimary;
      icon = Icons.explore_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAligned ? _accentColor : _borderColor,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: fg,
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String label,
    required String value,
    required String subvalue,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: _accentColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(color: _textMuted, fontSize: 12.5),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              color: _textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subvalue,
            style: TextStyle(color: _accentColor, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildTipCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Icon(Icons.tips_and_updates_outlined, color: _goldColor, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'للحصول على أدق قراءة، ضع الهاتف بشكل أفقي وبعيدًا عن الأجسام المعدنية أو المغناطيسية.',
              style: TextStyle(
                color: _textMuted,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QiblaCompassPainter extends CustomPainter {
  _QiblaCompassPainter({
    required this.qiblaAngleRad,
    required this.isAligned,
    required this.isDarkMode,
    required this.accentColor,
    required this.goldColor,
    required this.textPrimary,
    required this.textMuted,
    required this.cardColor,
    required this.borderColor,
  });

  final double qiblaAngleRad;
  final bool isAligned;
  final bool isDarkMode;
  final Color accentColor;
  final Color goldColor;
  final Color textPrimary;
  final Color textMuted;
  final Color cardColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Outer circle background
    final bgPaint = Paint()
      ..color = cardColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, bgPaint);

    // Outer border ring
    final ringPaint = Paint()
      ..color = isAligned ? accentColor : borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = isAligned ? 3.5 : 2.0;
    canvas.drawCircle(center, radius - 1, ringPaint);

    // Inner subtle guide ring
    final innerRingPaint = Paint()
      ..color = borderColor.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, radius - 34, innerRingPaint);

    // Degree tick marks
    for (var deg = 0; deg < 360; deg += 5) {
      final isMajor = deg % 30 == 0;
      final isCardinal = deg % 90 == 0;
      final angle = (deg - 90) * (math.pi / 180.0);
      final tickLength = isCardinal ? 14.0 : (isMajor ? 10.0 : 5.0);

      final start = Offset(
        center.dx + (radius - 6) * math.cos(angle),
        center.dy + (radius - 6) * math.sin(angle),
      );
      final end = Offset(
        center.dx + (radius - 6 - tickLength) * math.cos(angle),
        center.dy + (radius - 6 - tickLength) * math.sin(angle),
      );

      final tickPaint = Paint()
        ..color = deg == 0
            ? const Color(0xFFD65A4F)
            : (isMajor ? textMuted : borderColor)
        ..strokeWidth = isCardinal ? 2.4 : (isMajor ? 1.6 : 1.0)
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(start, end, tickPaint);
    }

    // Cardinal direction labels
    const cardinals = [
      (angleDeg: 0.0, label: 'ش', isNorth: true),
      (angleDeg: 90.0, label: 'ق', isNorth: false),
      (angleDeg: 180.0, label: 'ج', isNorth: false),
      (angleDeg: 270.0, label: 'غ', isNorth: false),
    ];

    for (final c in cardinals) {
      final angle = (c.angleDeg - 90) * (math.pi / 180.0);
      final labelPos = Offset(
        center.dx + (radius - 28) * math.cos(angle),
        center.dy + (radius - 28) * math.sin(angle),
      );
      final textPainter = TextPainter(
        text: TextSpan(
          text: c.label,
          style: TextStyle(
            color: c.isNorth ? const Color(0xFFD65A4F) : textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      textPainter.paint(
        canvas,
        labelPos - Offset(textPainter.width / 2, textPainter.height / 2),
      );
    }

    // Qibla direction ray & pointer
    final qiblaAngleFromTop = qiblaAngleRad - math.pi / 2;
    final tipRadius = radius - 14;
    final tip = Offset(
      center.dx + tipRadius * math.cos(qiblaAngleFromTop),
      center.dy + tipRadius * math.sin(qiblaAngleFromTop),
    );

    final rayPaint = Paint()
      ..color = isAligned ? accentColor : goldColor
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, tip, rayPaint);

    // Arrowhead at Qibla bearing
    const arrowSize = 13.0;
    final arrowLeft = Offset(
      tip.dx - arrowSize * math.cos(qiblaAngleFromTop - 0.45),
      tip.dy - arrowSize * math.sin(qiblaAngleFromTop - 0.45),
    );
    final arrowRight = Offset(
      tip.dx - arrowSize * math.cos(qiblaAngleFromTop + 0.45),
      tip.dy - arrowSize * math.sin(qiblaAngleFromTop + 0.45),
    );
    final arrowPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(arrowLeft.dx, arrowLeft.dy)
      ..lineTo(arrowRight.dx, arrowRight.dy)
      ..close();

    canvas.drawPath(
      arrowPath,
      Paint()
        ..color = isAligned ? accentColor : goldColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _QiblaCompassPainter oldDelegate) {
    return oldDelegate.qiblaAngleRad != qiblaAngleRad ||
        oldDelegate.isAligned != isAligned ||
        oldDelegate.isDarkMode != isDarkMode;
  }
}

class _KaabaIconPainter extends CustomPainter {
  _KaabaIconPainter({required this.goldColor});

  final Color goldColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const boxSize = 26.0;
    final rect = Rect.fromCenter(
      center: center,
      width: boxSize,
      height: boxSize,
    );

    final bodyPaint = Paint()
      ..color = const Color(0xFF1D2422)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      bodyPaint,
    );

    // Gold Kiswah band near top
    final bandRect = Rect.fromLTWH(
      rect.left,
      rect.top + 6,
      rect.width,
      4.2,
    );
    canvas.drawRect(
      bandRect,
      Paint()..color = goldColor,
    );
  }

  @override
  bool shouldRepaint(covariant _KaabaIconPainter oldDelegate) =>
      oldDelegate.goldColor != goldColor;
}
