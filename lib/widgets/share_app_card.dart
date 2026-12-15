import 'package:azkaralyoum/utils/app_colors.dart';
import 'package:azkaralyoum/utils/app_share.dart';
import 'package:flutter/material.dart';

class ShareAppCard extends StatelessWidget {
  const ShareAppCard({super.key});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode ? AppColors.darkText : AppColors.lightText;
    final mutedColor = isDarkMode ? AppColors.darkMuted : AppColors.lightMuted;
    final accentColor = isDarkMode
        ? AppColors.turquoiseBright
        : AppColors.turquoiseDeep;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.midnightRaised : AppColors.turquoiseTint,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: accentColor.withValues(alpha: isDarkMode ? 0.24 : 0.18),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ادعُ أحبابك إلى الخير',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '«مَن دلَّ على خيرٍ فله مثلُ أجرِ فاعلِه»',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'شارك التطبيق مع من تحب، ولك مثل أجرهم بإذن الله',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: _shareApp,
            style: FilledButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: isDarkMode
                  ? AppColors.midnightBlue
                  : Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            child: const Text(
              'ادعُ الآن',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _shareApp() async {
    await AppShare.shareText(
      'تطبيق نُورٌ وَتِلَاوَة  - رفيقك المسلم اليومي 🌿\n'
      'يجمع بين نُورٌ وَتِلَاوَة  مكتوبة ومسموعة، القرآن الكريم كاملاً (بدون إعلانات)، مواقيت الصلاة، التقويم الهجري، واتجاه القبلة.\n\n'
      'حمّل التطبيق الآن واجعله صدقة جارية:\n'
      'https://play.google.com/store/apps/details?id=com.gdary.quran.noor',
      subject: 'شارك تطبيق نُورٌ وَتِلَاوَة ',
    );
  }
}
