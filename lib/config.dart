import 'dart:io';

/// Các mã phải thay trước khi phát hành. Truyền khi build bằng
/// `--dart-define=...` (xem README); không truyền thì dùng ID THỬ NGHIỆM của Google.
class AppConfig {
  static const appName = 'TPEnglishGlance';
  static const removeAdsProductId = 'com.thuphuc.tpenglishglance.removeads';
  static const fallbackPrice = '9.99 USD';

  static const _bannerAndroid = String.fromEnvironment('ADMOB_BANNER_ANDROID',
      defaultValue: 'ca-app-pub-3940256099942544/6300978111');
  static const _bannerIos = String.fromEnvironment('ADMOB_BANNER_IOS',
      defaultValue: 'ca-app-pub-3940256099942544/2934735716');
  static const _interAndroid = String.fromEnvironment('ADMOB_INTER_ANDROID',
      defaultValue: 'ca-app-pub-3940256099942544/1033173712');
  static const _interIos = String.fromEnvironment('ADMOB_INTER_IOS',
      defaultValue: 'ca-app-pub-3940256099942544/4411468910');

  static String get bannerId => Platform.isIOS ? _bannerIos : _bannerAndroid;
  static String get interstitialId => Platform.isIOS ? _interIos : _interAndroid;
}
