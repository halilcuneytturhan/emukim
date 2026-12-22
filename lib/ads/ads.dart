import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' show min;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// AdMob birimleri. Gerçek birimler yalnız yayın (release) derlemesinde
/// kullanılır; diğerlerinde Google'ın resmî TEST birimleri çalışır (kendi
/// reklamına dokunmak hesabı riske atar). Uygulama kimliği Info.plist ve
/// AndroidManifest.xml içindedir. Android birimleri henüz açılmadı.
abstract final class AdConfig {
  static const _iosInterstitial = 'ca-app-pub-6421157294075465/9911547285';
  static const _iosRewarded = 'ca-app-pub-6421157294075465/1350530985';

  static const _testInterstitial = (
    ios: 'ca-app-pub-3940256099942544/4411468910',
    android: 'ca-app-pub-3940256099942544/1033173712',
  );
  static const _testRewarded = (
    ios: 'ca-app-pub-3940256099942544/1712485313',
    android: 'ca-app-pub-3940256099942544/5224354917',
  );

  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  static bool get supported =>
      !kIsWeb && (_ios || defaultTargetPlatform == TargetPlatform.android);

  static String get interstitial => !_ios
      ? _testInterstitial.android
      : kReleaseMode && _iosInterstitial.isNotEmpty
      ? _iosInterstitial
      : _testInterstitial.ios;

  static String get rewarded => !_ios
      ? _testRewarded.android
      : kReleaseMode && _iosRewarded.isNotEmpty
      ? _iosRewarded
      : _testRewarded.ios;

  /// Geçiş reklamı kaç bitmiş maçta bir çıkar.
  static const interstitialEvery = 2;

  /// İki tam ekran reklam arasında en az bu kadar süre geçer.
  static const minGap = Duration(minutes: 3);
}

/// Reklamlar: maç bitince ara sıra geçiş reklamı, bir de isteğe bağlı ödüllü
/// reklam. Tur sırasında hiç reklam çıkmaz. Reklamlar kişiselleştirilmeden
/// istenir (izleme ve ATT izni yok).
class Ads {
  Ads._();
  static final Ads instance = Ads._();

  static const matchesKey = 'emukim.ads.matches';
  static const _request = AdRequest(nonPersonalizedAds: true);

  /// Testlerde reklam altyapısı hiç çalışmaz.
  static final bool _on =
      !kIsWeb &&
      !Platform.environment.containsKey('FLUTTER_TEST') &&
      AdConfig.supported;

  /// Testlerde ödüllü reklamın yerine geçer: true dönerse izlendi sayılır.
  @visibleForTesting
  static Future<bool> Function()? fakeRewarded;

  /// Testlerde geçiş reklamının yerine geçer.
  @visibleForTesting
  static void Function()? fakeInterstitial;

  /// Ödüllü reklam şu an izlenebilir mi (değilse düğme hiç görünmez).
  final ValueNotifier<bool> rewardedReady = ValueNotifier(false);

  Future<void>? _started;
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  bool _loadingI = false, _loadingR = false;
  int _failsI = 0, _failsR = 0;
  DateTime? _lastShown;

  Future<void> init() => _started ??= _init();

  Future<void> _init() async {
    if (!_on) return;
    try {
      await _gatherConsent();
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(maxAdContentRating: MaxAdContentRating.pg),
      );
      await MobileAds.instance.initialize();
      _loadInterstitial();
      _loadRewarded();
    } catch (e) {
      debugPrint('Reklamlar başlatılamadı: $e');
      _started = null;
    }
  }

  /// Gereken ülkelerde Google'ın izin formunu gösterir. İnternet yoksa ya da
  /// cevap gelmezse oyunu bekletmez.
  Future<void> _gatherConsent() {
    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((_) => finish()),
      (_) => finish(),
    );
    return done.future;
  }

  /// Yüklenmeyen reklam 30 sn, 1 dk, 2 dk … en çok 8 dk sonra yeniden denenir.
  static Duration _backoff(int fails) => Duration(seconds: 30 << min(fails, 4));

  void _loadInterstitial() {
    if (_interstitial != null || _loadingI) return;
    _loadingI = true;
    InterstitialAd.load(
      adUnitId: AdConfig.interstitial,
      request: _request,
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingI = false;
          _failsI = 0;
          _interstitial = ad;
        },
        onAdFailedToLoad: (_) {
          _loadingI = false;
          Timer(_backoff(_failsI++), _loadInterstitial);
        },
      ),
    );
  }

  void _loadRewarded() {
    if (_rewarded != null || _loadingR) return;
    _loadingR = true;
    RewardedAd.load(
      adUnitId: AdConfig.rewarded,
      request: _request,
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingR = false;
          _failsR = 0;
          _rewarded = ad;
          rewardedReady.value = true;
        },
        onAdFailedToLoad: (_) {
          _loadingR = false;
          Timer(_backoff(_failsR++), _loadRewarded);
        },
      ),
    );
  }

  /// Bitmiş bir maçın sonuç ekranından ayrılırken çağrılır. Sırası geldiyse
  /// geçiş reklamını gösterir ve kapanınca döner; yoksa hemen döner.
  Future<void> matchFinished() async {
    final prefs = await SharedPreferences.getInstance();
    final n = (prefs.getInt(matchesKey) ?? 0) + 1;
    await prefs.setInt(matchesKey, n);
    if (n % AdConfig.interstitialEvery != 0) return;
    if (fakeInterstitial case final fake?) return fake();
    final last = _lastShown;
    if (last != null && DateTime.now().difference(last) < AdConfig.minGap) {
      return;
    }
    final ad = _interstitial;
    if (ad == null) return;
    _interstitial = null;
    final done = Completer<void>();
    void close(Ad ad) {
      ad.dispose();
      _loadInterstitial();
      if (!done.isCompleted) done.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _lastShown = DateTime.now(),
      onAdDismissedFullScreenContent: close,
      onAdFailedToShowFullScreenContent: (ad, _) => close(ad),
    );
    await ad.show();
    return done.future;
  }

  /// Ödüllü reklamı gösterir. Sonuna kadar izlendiyse true döner.
  Future<bool> watchRewarded() async {
    if (fakeRewarded case final fake?) return fake();
    final ad = _rewarded;
    if (ad == null) return false;
    _rewarded = null;
    rewardedReady.value = false;
    var earned = false;
    final done = Completer<bool>();
    void close(Ad ad) {
      ad.dispose();
      _loadRewarded();
      if (!done.isCompleted) done.complete(earned);
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _lastShown = DateTime.now(),
      onAdDismissedFullScreenContent: close,
      onAdFailedToShowFullScreenContent: (ad, _) => close(ad),
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    return done.future;
  }
}
