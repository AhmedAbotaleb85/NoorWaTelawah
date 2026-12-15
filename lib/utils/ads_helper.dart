import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Shared helper to ensure the Google Mobile Ads SDK is initialized once
/// before any banner or interstitial ad request is sent.
class AdsHelper {
  AdsHelper._();

  static Future<InitializationStatus>? _initFuture;

  static const String bannerAdUnitId = String.fromEnvironment(
    'ADMOB_BANNER_AD_UNIT_ID',
    defaultValue: 'ca-app-pub-1517658763567597/5645232356',
  );

  static const String interstitialAdUnitId = String.fromEnvironment(
    'ADMOB_INTERSTITIAL_AD_UNIT_ID',
    defaultValue: 'ca-app-pub-1517658763567597/9313103910',
  );

  static Future<InitializationStatus> ensureInitialized() {
    return _initFuture ??= MobileAds.instance.initialize().catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      _initFuture = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }
}

