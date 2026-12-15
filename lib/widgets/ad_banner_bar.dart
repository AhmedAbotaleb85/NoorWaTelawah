import 'dart:async';

import 'package:azkaralyoum/utils/ads_helper.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// A reusable AdMob banner widget that waits for SDK initialization
/// and retries transient load failures automatically.
class AdBannerBar extends StatefulWidget {
  const AdBannerBar({this.backgroundColor, super.key});

  final Color? backgroundColor;

  @override
  State<AdBannerBar> createState() => _AdBannerBarState();
}

class _AdBannerBarState extends State<AdBannerBar> {
  static const int _maxRetries = 2;

  BannerAd? _bannerAd;
  bool _isReady = false;
  int _retryAttempt = 0;
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAd());
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _bannerAd?.dispose();
    super.dispose();
  }

  Future<void> _loadAd() async {
    try {
      await AdsHelper.ensureInitialized();
    } catch (error) {
      debugPrint('Failed to initialize MobileAds: $error');
      _scheduleRetry();
      return;
    }

    if (!mounted) return;

    _bannerAd?.dispose();
    _bannerAd = null;
    _isReady = false;

    final ad = BannerAd(
      adUnitId: AdsHelper.bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (loadedAd) {
          if (!mounted) {
            loadedAd.dispose();
            return;
          }
          setState(() {
            _isReady = true;
            _retryAttempt = 0;
          });
        },
        onAdFailedToLoad: (failedAd, error) {
          debugPrint('Failed to load a banner ad: $error');
          failedAd.dispose();
          if (identical(_bannerAd, failedAd)) {
            _bannerAd = null;
          }
          if (mounted) {
            setState(() => _isReady = false);
            _scheduleRetry();
          }
        },
      ),
    );

    _bannerAd = ad;
    await ad.load();
  }

  void _scheduleRetry() {
    if (!mounted || _retryAttempt >= _maxRetries) return;
    _retryAttempt++;
    final delay = Duration(seconds: 3 * _retryAttempt);
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      if (mounted) {
        unawaited(_loadAd());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ad = _bannerAd;
    if (!_isReady || ad == null) {
      return const SizedBox.shrink();
    }

    return Container(
      color: widget.backgroundColor,
      alignment: Alignment.center,
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}

