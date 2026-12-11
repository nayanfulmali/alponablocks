import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../config.dart';
import 'storage.dart';

/// All advertising lives here.
///
/// Player-friendly rules (the main complaint in competing games' reviews):
///  * No ad while playing, and never an ad when a game starts.
///  * A full-screen ad appears at most after every 3rd finished game AND at
///    least 3 minutes after the previous one.
///  * Rewarded ads are always optional (revive / undo).
///  * Nobody sees ads after buying "Remove Ads" (rewarded ads stay optional
///    so players can still choose to watch one).
class AdService extends ChangeNotifier {
  AdService(this._storage);

  final Storage _storage;

  bool _initialised = false;
  bool get ready => _initialised;

  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  bool _loadingInterstitial = false;
  bool _loadingRewarded = false;

  int _gamesSinceInterstitial = 0;
  DateTime _lastInterstitial = DateTime.fromMillisecondsSinceEpoch(0);

  static const int gamesBetweenInterstitials = 3;
  static const Duration minGap = Duration(minutes: 3);

  bool get adsRemoved => _storage.removeAds;
  bool get rewardedAvailable => _rewarded != null;

  Future<void> init() async {
    try {
      await _gatherConsent();
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(
          tagForChildDirectedTreatment: TagForChildDirectedTreatment.no,
          tagForUnderAgeOfConsent: TagForUnderAgeOfConsent.no,
          maxAdContentRating: MaxAdContentRating.t,
        ),
      );
      await MobileAds.instance.initialize();
      _initialised = true;
      _loadRewarded();
      if (!adsRemoved) _loadInterstitial();
      notifyListeners();
    } catch (e) {
      debugPrint('Ads init failed: $e');
    }
  }

  /// Google's User Messaging Platform (needed for GDPR regions).
  Future<void> _gatherConsent() async {
    final completer = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((FormError? e) {
            if (!completer.isCompleted) completer.complete();
          });
        } catch (_) {
          if (!completer.isCompleted) completer.complete();
        }
      },
      (FormError e) {
        if (!completer.isCompleted) completer.complete();
      },
    );
    await completer.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () {},
    );
  }

  // ---- Banner -----------------------------------------------------------

  /// Creates a banner. The caller must call [BannerAd.dispose].
  BannerAd? createBanner({required void Function() onLoaded}) {
    if (!_initialised || adsRemoved) return null;
    final ad = BannerAd(
      adUnitId: AdIds.banner,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => onLoaded(),
        onAdFailedToLoad: (ad, error) {
          debugPrint('Banner failed: $error');
          ad.dispose();
        },
      ),
    );
    ad.load();
    return ad;
  }

  // ---- Interstitial -----------------------------------------------------

  void _loadInterstitial() {
    if (_loadingInterstitial || _interstitial != null || adsRemoved) return;
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: AdIds.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitial = ad;
          _loadingInterstitial = false;
        },
        onAdFailedToLoad: (error) {
          _loadingInterstitial = false;
          debugPrint('Interstitial failed: $error');
        },
      ),
    );
  }

  /// Call once each time a game ends. Shows an ad only if the frequency rules
  /// allow it. [onDone] is always called afterwards.
  void gameFinished({required VoidCallback onDone}) {
    if (adsRemoved || !_initialised) {
      onDone();
      return;
    }
    _gamesSinceInterstitial++;
    final due = _gamesSinceInterstitial >= gamesBetweenInterstitials &&
        DateTime.now().difference(_lastInterstitial) >= minGap;
    final ad = _interstitial;
    if (!due || ad == null) {
      onDone();
      return;
    }
    _interstitial = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadInterstitial();
        onDone();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _loadInterstitial();
        onDone();
      },
    );
    _gamesSinceInterstitial = 0;
    _lastInterstitial = DateTime.now();
    ad.show();
  }

  // ---- Rewarded ---------------------------------------------------------

  void _loadRewarded() {
    if (_loadingRewarded || _rewarded != null) return;
    _loadingRewarded = true;
    RewardedAd.load(
      adUnitId: AdIds.rewarded,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewarded = ad;
          _loadingRewarded = false;
          notifyListeners();
        },
        onAdFailedToLoad: (error) {
          _loadingRewarded = false;
          debugPrint('Rewarded failed: $error');
        },
      ),
    );
  }

  /// Shows an optional rewarded ad. [onReward] runs only if the player earned
  /// it. Returns false if no ad was available.
  bool showRewarded({required VoidCallback onReward}) {
    final ad = _rewarded;
    if (ad == null) {
      _loadRewarded();
      return false;
    }
    _rewarded = null;
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadRewarded();
        if (earned) onReward();
        notifyListeners();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _loadRewarded();
        notifyListeners();
      },
    );
    ad.show(onUserEarnedReward: (_, __) => earned = true);
    return true;
  }

  @override
  void dispose() {
    _interstitial?.dispose();
    _rewarded?.dispose();
    super.dispose();
  }
}
