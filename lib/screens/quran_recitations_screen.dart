import 'package:azkaralyoum/screens/quran_husary_moalim_screen.dart';
import 'package:azkaralyoum/utils/app_colors.dart';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';
import 'package:flutter/material.dart';

class QuranRecitationsScreen extends StatelessWidget {
  const QuranRecitationsScreen({super.key});

  static const _recitations = [
    _QuranRecitation(
      title: 'الحصري مرتل',
      reciterLabel: 'الشيخ محمود خليل الحصري • مرتل',
      subtitle: 'تلاوة مرتلة للقرآن الكريم',
      assetPath: 'assets/data/quran_mahmoud_husary.json',
      audioDirectoryName: 'quran_husary_murattal_audio',
      icon: Icons.menu_book_rounded,
    ),
    _QuranRecitation(
      title: 'الحصري مجوّد',
      reciterLabel: 'الشيخ محمود خليل الحصري • مجوّد',
      subtitle: 'تلاوة مجوّدة للقرآن الكريم',
      assetPath: 'assets/data/quran_mahmoud_husary_mojawad.json',
      audioDirectoryName: 'quran_husary_mujawwad_audio',
      icon: Icons.graphic_eq_rounded,
    ),
    _QuranRecitation(
      title: 'الحصري برواية ورش',
      reciterLabel: 'الشيخ محمود خليل الحصري • رواية ورش',
      subtitle: 'القرآن الكريم برواية ورش عن نافع',
      assetPath: 'assets/data/quran_mahmoud_husary_warsh.json',
      audioDirectoryName: 'quran_husary_warsh_audio',
      icon: Icons.auto_stories_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDarkMode
        ? AppColors.nightNavy
        : AppColors.warmPaper;
    final textColor = isDarkMode ? AppColors.nightInk : AppColors.paperInk;
    final mutedColor = isDarkMode
        ? AppColors.mutedNightInk
        : AppColors.mutedPaperInk;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          backgroundColor: AppColors.navy,
          foregroundColor: AppColors.gold,
          centerTitle: true,
          title: const Text(
            'تلاوات الشيخ الحصري',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        bottomNavigationBar: AdBannerBar(backgroundColor: backgroundColor),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'اختر التلاوة التي تفضّلها',
              style: TextStyle(
                color: textColor,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'استمع إلى السور أو نزّلها للاستماع دون إنترنت.',
              style: TextStyle(color: mutedColor, fontSize: 14),
            ),
            const SizedBox(height: 18),
            for (final recitation in _recitations) ...[
              _RecitationCard(
                recitation: recitation,
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => QuranHusaryMoalimScreen(
                      assetPath: recitation.assetPath,
                      screenTitle: recitation.title,
                      reciterLabel: recitation.reciterLabel,
                      audioDirectoryName: recitation.audioDirectoryName,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuranRecitation {
  const _QuranRecitation({
    required this.title,
    required this.reciterLabel,
    required this.subtitle,
    required this.assetPath,
    required this.audioDirectoryName,
    required this.icon,
  });

  final String title;
  final String reciterLabel;
  final String subtitle;
  final String assetPath;
  final String audioDirectoryName;
  final IconData icon;
}

class _RecitationCard extends StatelessWidget {
  const _RecitationCard({required this.recitation, required this.onTap});

  final _QuranRecitation recitation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDarkMode
        ? AppColors.nightSurface
        : AppColors.paperSurface;
    final textColor = isDarkMode ? AppColors.nightInk : AppColors.paperInk;
    final mutedColor = isDarkMode
        ? AppColors.mutedNightInk
        : AppColors.mutedPaperInk;

    return Card(
      color: cardColor,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: AppColors.gold.withValues(alpha: isDarkMode ? 0.25 : 0.4),
        ),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 10,
        ),
        leading: Icon(recitation.icon, color: AppColors.gold, size: 28),
        title: Text(
          recitation.title,
          style: TextStyle(
            color: textColor,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(recitation.subtitle, style: TextStyle(color: mutedColor)),
        ),
        trailing: Icon(
          Icons.arrow_back_ios_new_rounded,
          color: mutedColor,
          size: 16,
        ),
      ),
    );
  }
}
