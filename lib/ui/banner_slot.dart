import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../app_scope.dart';
import '../services/ads.dart';

/// A bottom banner that takes no space when ads are off or not loaded yet.
class BannerSlot extends StatefulWidget {
  const BannerSlot({super.key});

  @override
  State<BannerSlot> createState() => _BannerSlotState();
}

class _BannerSlotState extends State<BannerSlot> {
  AdService? _ads;
  BannerAd? _banner;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ads != null) return;
    final ads = AppServices.of(context).ads;
    _ads = ads;
    // Ads may still be starting up (consent form, network). Retry whenever
    // the service reports a change.
    ads.addListener(_tryCreate);
    _tryCreate();
  }

  void _tryCreate() {
    if (_banner != null) return;
    final ads = _ads;
    if (ads == null) return;
    _banner = ads.createBanner(onLoaded: () {
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _ads?.removeListener(_tryCreate);
    _banner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banner = _banner;
    if (banner == null || !_loaded) return const SizedBox.shrink();
    return SizedBox(
      width: banner.size.width.toDouble(),
      height: banner.size.height.toDouble(),
      child: AdWidget(ad: banner),
    );
  }
}
