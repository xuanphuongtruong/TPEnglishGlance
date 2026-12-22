import 'dart:async';
import 'dart:io';
import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../config.dart';
import 'purchase_service.dart';

/// Giới hạn tần suất quảng cáo toàn màn hình.
class InterstitialPolicy {
  static const firstDelay = Duration(minutes: 1);
  static const gap = Duration(minutes: 3);
  final DateTime started;
  DateTime? lastShown;
  InterstitialPolicy(this.started);

  bool allow(DateTime now) =>
      now.difference(started) >= firstDelay &&
      (lastShown == null || now.difference(lastShown!) >= gap);
}

class AdService {
  AdService._();
  static final instance = AdService._();

  final ready = ValueNotifier<bool>(false);
  final _policy = InterstitialPolicy(DateTime.now());
  InterstitialAd? _inter;

  /// Hỏi đồng ý (UMP cho châu Âu, ATT trên iOS) rồi mới khởi tạo AdMob.
  Future<void> init() async {
    if (PurchaseService.instance.premium.value) return;
    try {
      await _gatherConsent().timeout(const Duration(seconds: 60), onTimeout: () {});
      if (Platform.isIOS &&
          await AppTrackingTransparency.trackingAuthorizationStatus ==
              TrackingStatus.notDetermined) {
        await AppTrackingTransparency.requestTrackingAuthorization();
      }
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.initialize();
      ready.value = true;
      _loadInterstitial();
    } catch (e) {
      debugPrint('Ads: $e'); // quảng cáo lỗi không được làm hỏng app
    }
  }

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

  void _loadInterstitial() {
    InterstitialAd.load(
      adUnitId: AppConfig.interstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _inter = ad,
        onAdFailedToLoad: (e) => debugPrint('Interstitial: $e'),
      ),
    );
  }

  /// Gọi khi rời một màn hình; tự bỏ qua nếu chưa đủ thời gian.
  void maybeShowInterstitial() {
    if (!ready.value || PurchaseService.instance.premium.value) return;
    final now = DateTime.now();
    if (!_policy.allow(now)) return;
    final ad = _inter;
    if (ad == null) return _loadInterstitial();
    _inter = null;
    _policy.lastShown = now;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        _loadInterstitial();
      },
    );
    ad.show();
  }
}
