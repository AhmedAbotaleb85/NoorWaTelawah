import 'dart:async';

import 'package:azkaralyoum/screens/profile_screen.dart';
import 'package:azkaralyoum/screens/quran_husary_moalim_screen.dart';
import 'package:azkaralyoum/screens/quran_recitations_screen.dart';
import 'package:azkaralyoum/screens/quran_screen.dart';
import 'package:azkaralyoum/services/quran_repository.dart';
import 'package:azkaralyoum/utils/ads_helper.dart';
import 'package:azkaralyoum/utils/app_colors.dart';
import 'package:azkaralyoum/utils/theme_controller.dart';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';
import 'package:azkaralyoum/widgets/share_app_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({this.themeController, super.key});

  final ThemeController? themeController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  InterstitialAd? _interstitialAd;
  bool _isHandlingExit = false;
  late final ThemeController _themeController;
  late final bool _ownsThemeController;
  QuranAyah? _lastReadAyah;
  String? _lastReadSurahName;

  @override
  void initState() {
    super.initState();
    _ownsThemeController = widget.themeController == null;
    _themeController = widget.themeController ?? ThemeController();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadInterstitialAd());
    unawaited(_loadLastRead());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _interstitialAd?.dispose();
    if (_ownsThemeController) {
      _themeController.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isHandlingExit = false;
      if (_interstitialAd == null) {
        unawaited(_loadInterstitialAd());
      }
    }
  }

  Future<void> _loadInterstitialAd() async {
    try {
      await AdsHelper.ensureInitialized();
    } catch (error) {
      debugPrint('Failed to initialize MobileAds for interstitial: $error');
      return;
    }
    if (!mounted) return;
    InterstitialAd.load(
      adUnitId: AdsHelper.interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          if (mounted) {
            _interstitialAd = ad;
          } else {
            ad.dispose();
          }
        },
        onAdFailedToLoad: (error) {
          debugPrint('Failed to load interstitial ad: $error');
          _interstitialAd = null;
        },
      ),
    );
  }

  Future<void> _exitApp() async {
    _isHandlingExit = false;
    await SystemNavigator.pop();
  }

  void _handleBackPress() {
    if (_isHandlingExit) return;
    _isHandlingExit = true;

    final ad = _interstitialAd;
    if (ad == null) {
      _exitApp();
      return;
    }

    _interstitialAd = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _exitApp();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Failed to show interstitial ad: $error');
        ad.dispose();
        _exitApp();
      },
    );
    ad.show().catchError((Object error) {
      debugPrint('Failed to show interstitial ad: $error');
      ad.dispose();
      _exitApp();
    });
  }

  Future<void> _loadLastRead() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final reference = preferences.getString('quran_last_read');
      if (reference == null) {
        if (mounted) {
          setState(() {
            _lastReadAyah = null;
            _lastReadSurahName = null;
          });
        }
        return;
      }

      final repository = await QuranRepository.load();
      final ayah = repository.ayahForReference(reference);
      if (!mounted) return;
      setState(() {
        _lastReadAyah = ayah;
        _lastReadSurahName = ayah == null
            ? null
            : repository.surahs[ayah.surahNumber - 1].name;
      });
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not load the last Quran reading position: $error\n$stackTrace',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر استعادة موضع القراءة')),
        );
      }
    }
  }

  Future<void> _openQuranScreen({bool resumeLastRead = false}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => QuranScreen(resumeLastReadOnStart: resumeLastRead),
      ),
    );
    if (mounted) await _loadLastRead();
  }

  String _arabicNumber(int number) {
    const digits = '٠١٢٣٤٥٦٧٨٩';
    return number
        .toString()
        .split('')
        .map((digit) => digits[int.parse(digit)])
        .join();
  }

  Widget _buildContinueReadingCard() {
    final ayah = _lastReadAyah;
    final surahName = _lastReadSurahName;
    if (ayah == null || surahName == null) return const SizedBox.shrink();

    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode ? AppColors.nightInk : AppColors.paperInk;
    final mutedColor = isDarkMode
        ? AppColors.mutedNightInk
        : AppColors.mutedPaperInk;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.nightSurface : AppColors.goldTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.gold.withValues(alpha: isDarkMode ? 0.3 : 0.45),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.bookmark_rounded, color: AppColors.gold, size: 25),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'متابعة القراءة',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'سورة $surahName · آية ${_arabicNumber(ayah.number)}',
                  style: TextStyle(color: mutedColor, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: FilledButton.icon(
              onPressed: () =>
                  unawaited(_openQuranScreen(resumeLastRead: true)),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('متابعة'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.navy,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDarkMode
        ? AppColors.nightNavy
        : AppColors.warmPaper;
    final foregroundColor = isDarkMode ? AppColors.nightInk : AppColors.navy;

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackPress();
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: backgroundColor,
          appBar: AppBar(
            backgroundColor: AppColors.navy,
            foregroundColor: AppColors.gold,
            centerTitle: true,
            elevation: 0,
            actions: [
              IconButton(
                tooltip: 'الإعدادات',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () {
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ProfileScreen(themeController: _themeController),
                    ),
                  );
                },
              ),
            ],
            title: const Text(
              'القرآن الكريم',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          bottomNavigationBar: AdBannerBar(backgroundColor: backgroundColor),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const SizedBox(height: 20),
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.navy.withValues(alpha: 0.14),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.asset(
                          'assets/images/banner.png',
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.menu_book_rounded,
                            size: 64,
                            color: AppColors.gold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'رفيقك مع القرآن',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: foregroundColor,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'تصفّح المصحف أو استمع للمصحف المعلّم وتلاوات الحصري والمنشاوي',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: foregroundColor.withValues(alpha: 0.7),
                        fontSize: 15,
                      ),
                    ),
                    if (_lastReadAyah != null) ...[
                      const SizedBox(height: 24),
                      _buildContinueReadingCard(),
                      const SizedBox(height: 20),
                    ] else
                      const SizedBox(height: 32),
                    _QuranFeatureCard(
                      icon: Icons.menu_book_rounded,
                      title: 'القرآن للقراءة',
                      subtitle: 'تصفّح المصحف والسور والأجزاء',
                      highlighted: true,
                      onTap: () => unawaited(_openQuranScreen()),
                    ),
                    const SizedBox(height: 14),
                    _QuranFeatureCard(
                      icon: Icons.headphones_rounded,
                      title: 'المصحف المعلّم',
                      subtitle: 'استمع إلى تلاوة الشيخ الحصري وتعلّم',
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const QuranHusaryMoalimScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _QuranFeatureCard(
                      icon: Icons.graphic_eq_rounded,
                      title: 'التلاوات الصوتية',
                      subtitle: 'تلاوات الحصري والمنشاوي والمصحف المعلّم',
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const QuranRecitationsScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const ShareAppCard(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuranFeatureCard extends StatelessWidget {
  const _QuranFeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardColor = highlighted
        ? AppColors.navy
        : isDarkMode
        ? AppColors.nightSurface
        : AppColors.paperSurface;
    final foregroundColor = highlighted
        ? Colors.white
        : isDarkMode
        ? AppColors.nightInk
        : AppColors.paperInk;
    final mutedColor = highlighted
        ? Colors.white.withValues(alpha: 0.78)
        : foregroundColor.withValues(alpha: 0.7);
    final iconBackground = highlighted
        ? AppColors.gold.withValues(alpha: 0.18)
        : isDarkMode
        ? AppColors.nightNavy
        : AppColors.goldTint;

    return Card(
      color: cardColor,
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: AppColors.gold.withValues(
            alpha: highlighted
                ? 0.8
                : isDarkMode
                ? 0.22
                : 0.4,
          ),
        ),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 12,
        ),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: iconBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.gold.withValues(alpha: highlighted ? 0.6 : 0.3),
            ),
          ),
          child: Icon(icon, color: AppColors.gold, size: 27),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: foregroundColor,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(subtitle, style: TextStyle(color: mutedColor)),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          color: highlighted ? AppColors.gold : foregroundColor,
          size: 18,
        ),
      ),
    );
  }
}
