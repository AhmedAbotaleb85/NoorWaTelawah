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
      imagePath: 'assets/images/husary.jpg',
    ),
    _QuranRecitation(
      title: 'الحصري مجوّد',
      reciterLabel: 'الشيخ محمود خليل الحصري • مجوّد',
      subtitle: 'تلاوة مجوّدة للقرآن الكريم',
      assetPath: 'assets/data/quran_mahmoud_husary_mojawad.json',
      audioDirectoryName: 'quran_husary_mujawwad_audio',
      icon: Icons.graphic_eq_rounded,
      imagePath: 'assets/images/husary.jpg',
    ),
    _QuranRecitation(
      title: 'الحصري برواية ورش',
      reciterLabel: 'الشيخ محمود خليل الحصري • رواية ورش',
      subtitle: 'القرآن الكريم برواية ورش عن نافع',
      assetPath: 'assets/data/quran_mahmoud_husary_warsh.json',
      audioDirectoryName: 'quran_husary_warsh_audio',
      icon: Icons.auto_stories_rounded,
      imagePath: 'assets/images/husary.jpg',
    ),
    _QuranRecitation(
      title: 'المصحف المعلم',
      reciterLabel: 'الشيخ محمود خليل الحصري',
      subtitle: 'استمع وتعلّم تلاوة القرآن الكريم',
      assetPath: 'assets/data/quran_husary_moalim.json',
      audioDirectoryName: 'quran_moalim_audio',
      icon: Icons.record_voice_over_rounded,
      imagePath: 'assets/images/husary.jpg',
    ),
    _QuranRecitation(
      title: 'المنشاوي مرتل',
      reciterLabel: 'الشيخ محمد صديق المنشاوي • مرتل',
      subtitle: 'تلاوة مرتلة للقرآن الكريم',
      assetPath: 'assets/data/quran_muhammad_minshawi.json',
      audioDirectoryName: 'quran_minshawi_murattal_audio',
      icon: Icons.menu_book_rounded,
      imagePath: 'assets/images/minshawi.jpg',
    ),
    _QuranRecitation(
      title: 'المنشاوي مجوّد',
      reciterLabel: 'الشيخ محمد صديق المنشاوي • مجوّد',
      subtitle: 'تلاوة مجوّدة للقرآن الكريم',
      assetPath: 'assets/data/quran_muhammad_minshawi_mojawwad.json',
      audioDirectoryName: 'quran_minshawi_mujawwad_audio',
      icon: Icons.graphic_eq_rounded,
      imagePath: 'assets/images/minshawi.jpg',
    ),
    _QuranRecitation(
      title: 'عبدالباسط مرتل',
      reciterLabel: 'الشيخ عبدالباسط عبدالصمد • مرتل',
      subtitle: 'تلاوة مرتلة للقرآن الكريم',
      assetPath: 'assets/data/quran_abdulbasit.json',
      audioDirectoryName: 'quran_abdulbasit_murattal_audio',
      icon: Icons.menu_book_rounded,
      imagePath: 'assets/images/abdelbaset.jpg',
    ),
    _QuranRecitation(
      title: 'عبدالباسط مجوّد',
      reciterLabel: 'الشيخ عبدالباسط عبدالصمد • مجوّد',
      subtitle: 'تلاوة مجوّدة للقرآن الكريم',
      assetPath: 'assets/data/quran_abdulbasit_mjwd.json',
      audioDirectoryName: 'quran_abdulbasit_mujawwad_audio',
      icon: Icons.graphic_eq_rounded,
      imagePath: 'assets/images/abdelbaset.jpg',
    ),
    _QuranRecitation(
      title: 'عبدالباسط برواية ورش',
      reciterLabel: 'الشيخ عبدالباسط عبدالصمد • رواية ورش',
      subtitle: 'القرآن الكريم برواية ورش عن نافع',
      assetPath: 'assets/data/quran_abdulbasit_warsh.json',
      audioDirectoryName: 'quran_abdulbasit_warsh_audio',
      icon: Icons.auto_stories_rounded,
      imagePath: 'assets/images/abdelbaset.jpg',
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
            'تلاوات القرآن الكريم',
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
              'اختر القارئ والتلاوة، واستمع إلى السور أو نزّلها دون إنترنت.',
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
    required this.imagePath,
  });

  final String title;
  final String reciterLabel;
  final String subtitle;
  final String assetPath;
  final String audioDirectoryName;
  final IconData icon;
  final String imagePath;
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
        leading: ClipOval(
          child: Image.asset(
            recitation.imagePath,
            width: 48,
            height: 48,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                Icon(recitation.icon, color: AppColors.gold, size: 28),
          ),
        ),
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
