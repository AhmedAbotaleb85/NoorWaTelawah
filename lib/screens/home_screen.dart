import 'dart:async';

import 'package:azkaralyoum/screens/profile_screen.dart';
import 'package:azkaralyoum/screens/quran_husary_moalim_screen.dart';
import 'package:azkaralyoum/screens/quran_screen.dart';
import 'package:azkaralyoum/utils/ads_helper.dart';
import 'package:azkaralyoum/utils/app_colors.dart';
import 'package:azkaralyoum/utils/theme_controller.dart';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';
import 'package:azkaralyoum/widgets/share_app_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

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

  @override
  void initState() {
    super.initState();
    _ownsThemeController = widget.themeController == null;
    _themeController = widget.themeController ?? ThemeController();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadInterstitialAd());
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
                  padding: const EdgeInsets.all(20),
                  children: [
                    const SizedBox(height: 16),
                    Icon(
                      Icons.menu_book_rounded,
                      size: 64,
                      color: AppColors.gold,
                    ),
                    const SizedBox(height: 16),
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
                      'اختر القراءة من المصحف أو الاستماع للمصحف المعلّم',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: foregroundColor.withValues(alpha: 0.7),
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 32),
                    _QuranFeatureCard(
                      icon: Icons.menu_book_rounded,
                      title: 'القرآن للقراءة',
                      subtitle: 'تصفّح المصحف والسور والأجزاء',
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const QuranScreen(),
                        ),
                      ),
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
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final foregroundColor = isDarkMode
        ? AppColors.nightInk
        : AppColors.paperInk;

    return Card(
      color: isDarkMode ? AppColors.nightSurface : AppColors.paperSurface,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 12,
        ),
        leading: Icon(icon, color: AppColors.gold, size: 30),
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
          child: Text(
            subtitle,
            style: TextStyle(color: foregroundColor.withValues(alpha: 0.7)),
          ),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          color: foregroundColor,
          size: 18,
        ),
      ),
    );
  }
}
