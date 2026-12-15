import 'dart:math' as math;

import 'package:azkaralyoum/utils/app_colors.dart';
import 'package:flutter/material.dart';

/// Classic Mushaf color palette inspired by traditional printed Mushafs.
class MushafPalette {
  MushafPalette._();

  static const primary = AppColors.navy;
  static const primaryDark = AppColors.nightNavy;
  static const gold = AppColors.gold;
  static const primarySoft = AppColors.goldTint;
  static const nightSurface = AppColors.nightSurface;
  static const paperTop = AppColors.warmPaper;
  static const paperMid = Color(0xFFF7F1E6);
  static const paperBottom = AppColors.warmPaper;
  static const ink = AppColors.paperInk;
  static const nightInk = AppColors.nightInk;
  static const outerLight = Color(0xFFEAE2D4);
  static const outerDark = AppColors.nightNavy;
}

/// Paints the outer geometric corner lattice and double inner border of a Mushaf page.
class MushafPageFramePainter extends CustomPainter {
  const MushafPageFramePainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final outerRect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    final innerRect = Rect.fromLTWH(13, 13, size.width - 26, size.height - 26);

    final cornerPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Draw subtle geometric corner lattice in all 4 corners.
    const cornerSize = 36.0;
    _drawCornerLattice(
      canvas,
      const Offset(8, 8),
      1,
      1,
      cornerSize,
      cornerPaint,
    );
    _drawCornerLattice(
      canvas,
      Offset(size.width - 8, 8),
      -1,
      1,
      cornerSize,
      cornerPaint,
    );
    _drawCornerLattice(
      canvas,
      Offset(8, size.height - 8),
      1,
      -1,
      cornerSize,
      cornerPaint,
    );
    _drawCornerLattice(
      canvas,
      Offset(size.width - 8, size.height - 8),
      -1,
      -1,
      cornerSize,
      cornerPaint,
    );

    final outerBorder = Paint()
      ..color = accentColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    canvas.drawRRect(
      RRect.fromRectAndRadius(outerRect, const Radius.circular(12)),
      outerBorder,
    );

    final innerBorder = Paint()
      ..color = accentColor.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawRRect(
      RRect.fromRectAndRadius(innerRect, const Radius.circular(8)),
      innerBorder,
    );
  }

  void _drawCornerLattice(
    Canvas canvas,
    Offset origin,
    double dx,
    double dy,
    double size,
    Paint paint,
  ) {
    final p1 = Offset(origin.dx + dx * size, origin.dy);
    final p2 = Offset(origin.dx, origin.dy + dy * size);
    final p3 = Offset(origin.dx + dx * size, origin.dy + dy * size);
    final midX = Offset(origin.dx + dx * (size * 0.55), origin.dy);
    final midY = Offset(origin.dx, origin.dy + dy * (size * 0.55));
    final center = Offset(
      origin.dx + dx * (size * 0.45),
      origin.dy + dy * (size * 0.45),
    );

    canvas.drawLine(p1, p2, paint);
    canvas.drawLine(midX, p3, paint);
    canvas.drawLine(midY, p3, paint);
    canvas.drawLine(origin, center, paint);
  }

  @override
  bool shouldRepaint(covariant MushafPageFramePainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}

/// 8-pointed Islamic star medallion used for Surah numbers and Juz/Hizb markers.
class MushafStarMedallion extends StatelessWidget {
  const MushafStarMedallion({
    required this.label,
    this.size = 34,
    this.color = MushafPalette.primary,
    this.fontSize = 12,
    super.key,
  });

  final String label;
  final double size;
  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _StarMedallionPainter(color: color),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _StarMedallionPainter extends CustomPainter {
  const _StarMedallionPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.44;
    final fillPaint = Paint()
      ..color = color.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = color.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    // Draw two overlapping rotated squares (Rub al-Hizb 8-pointed star).
    for (final angle in [0.0, math.pi / 4]) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final theta = angle + (i * math.pi / 2);
        final point = Offset(
          center.dx + r * math.cos(theta),
          center.dy + r * math.sin(theta),
        );
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _StarMedallionPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Ornamental Surah header banner matching the classic Mushaf layout.
class MushafSurahBanner extends StatelessWidget {
  const MushafSurahBanner({
    required this.surahName,
    required this.surahNumberArabic,
    required this.revelationLabel,
    this.color = MushafPalette.primary,
    super.key,
  });

  final String surahName;
  final String surahNumberArabic;
  final String revelationLabel;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.fromLTRB(2, 8, 2, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.55), width: 1.1),
      ),
      child: Row(
        children: [
          MushafStarMedallion(
            label: surahNumberArabic,
            size: 32,
            color: color,
            fontSize: 12,
          ),
          const SizedBox(width: 6),
          _DiamondDot(color: color),
          const SizedBox(width: 6),
          Expanded(
            child: CustomPaint(
              painter: _SurahCartouchePainter(
                color: color,
                fillColor: isDark
                    ? MushafPalette.nightSurface
                    : AppColors.paperSurface,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                child: Text(
                  'سورة $surahName',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: color,
                    fontFamily: 'AmiriQuran',
                    fontSize: 21,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          _DiamondDot(color: color),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Text(
              revelationLabel,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DiamondDot extends StatelessWidget {
  const _DiamondDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: math.pi / 4,
      child: Container(
        width: 6,
        height: 6,
        color: color.withValues(alpha: 0.85),
      ),
    );
  }
}

class _SurahCartouchePainter extends CustomPainter {
  const _SurahCartouchePainter({required this.color, required this.fillColor});

  final Color color;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    const tip = 10.0;
    final path = Path()
      ..moveTo(tip, 0)
      ..lineTo(size.width - tip, 0)
      ..lineTo(size.width, size.height / 2)
      ..lineTo(size.width - tip, size.height)
      ..lineTo(tip, size.height)
      ..lineTo(0, size.height / 2)
      ..close();

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = color.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _SurahCartouchePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.fillColor != fillColor;
}

/// Ornamental scalloped rosette marker for the end of each Ayah.
class MushafAyahMarker extends StatelessWidget {
  const MushafAyahMarker({
    required this.numberArabic,
    required this.selected,
    required this.onTap,
    this.color = MushafPalette.primary,
    this.numberColor = MushafPalette.primary,
    super.key,
  });

  final String numberArabic;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  final Color numberColor;

  @override
  Widget build(BuildContext context) {
    final width = numberArabic.length >= 3 ? 30.0 : 25.0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        width: width,
        height: 25,
        child: CustomPaint(
          painter: _AyahRosettePainter(color: color, selected: selected),
          child: Center(
            child: Text(
              numberArabic,
              style: TextStyle(
                color: numberColor,
                fontSize: numberArabic.length >= 3 ? 9.5 : 10.5,
                fontWeight: FontWeight.bold,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AyahRosettePainter extends CustomPainter {
  const _AyahRosettePainter({required this.color, required this.selected});

  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = math.min(size.width, size.height) * 0.46;
    final innerR = outerR * 0.78;
    const petals = 8;

    final path = Path();
    for (var i = 0; i < petals * 2; i++) {
      final r = i.isEven ? outerR : innerR;
      final theta = (i * math.pi) / petals;
      final p = Offset(
        center.dx + r * math.cos(theta),
        center.dy + r * math.sin(theta),
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();

    final fillPaint = Paint()
      ..color = selected ? color : color.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.95;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _AyahRosettePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.selected != selected;
}
