/// App-wide constants.
///
/// Ad unit IDs default to Google's official TEST IDs. For release builds the
/// GitHub Actions workflow passes your real IDs via --dart-define when the
/// matching repository secrets exist, so no code edit is ever needed.
class AppConfig {
  static const String appName = 'Alpona Blocks';
  static const String developer = 'Nayan Fulmali';
  static const String contactEmail = 'info@nayanfulmali.com';
  static const String version = '1.1.0';

  /// Set by CI (GitHub Pages URL of docs/privacy.html).
  static const String privacyUrl = String.fromEnvironment(
    'PRIVACY_URL',
    defaultValue: 'https://example.com/privacy.html',
  );
}

class AdIds {
  static const String banner = String.fromEnvironment(
    'ADMOB_BANNER_ID',
    defaultValue: 'ca-app-pub-3940256099942544/9214589741',
  );
  static const String interstitial = String.fromEnvironment(
    'ADMOB_INTERSTITIAL_ID',
    defaultValue: 'ca-app-pub-3940256099942544/1033173712',
  );
  static const String rewarded = String.fromEnvironment(
    'ADMOB_REWARDED_ID',
    defaultValue: 'ca-app-pub-3940256099942544/5224354917',
  );
}

/// In-app product id. Create a one-time product with this exact id in
/// Play Console > Monetize > In-app products.
const String kRemoveAdsProductId = 'remove_ads';
