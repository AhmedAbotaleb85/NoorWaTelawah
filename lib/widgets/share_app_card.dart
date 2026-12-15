import 'package:azkaralyoum/utils/app_colors.dart';
import 'package:azkaralyoum/utils/app_share.dart';
import 'package:flutter/material.dart';

class ShareAppCard extends StatelessWidget {
  const ShareAppCard({super.key});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode ? AppColors.nightInk : AppColors.paperInk;
    final mutedColor = isDarkMode
        ? AppColors.mutedNightInk
        : AppColors.mutedPaperInk;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.nightSurface : AppColors.paperSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.gold.withValues(alpha: isDarkMode ? 0.3 : 0.45),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.share_rounded,
              color: AppColors.gold,
              size: 23,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ادعُ أحبابك إلى الخير',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '«مَن دلَّ على خيرٍ فله مثلُ أجرِ فاعلِه»',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: AppColors.gold,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'شارك التطبيق مع من تحب، ولك مثل أجرهم بإذن الله',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: _shareApp,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.navy,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'ادعُ الآن',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _shareApp() async {
    await AppShare.shareText(
      'تطبيق نُورٌ وَتِلَاوَة - رفيقك المسلم اليومي 🌿\n'
      'القرآن الكريم والأذكار، مع مواقيت الصلاة والتقويم الهجري واتجاه القبلة.\n\n'
      'حمّل التطبيق من هنا:\n'
      'https://play.google.com/store/apps/details?id=com.gdary.quran.noor',
      subject: 'شارك تطبيق نُورٌ وَتِلَاوَة',
    );
  }
}
