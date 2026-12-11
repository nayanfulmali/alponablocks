import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../config.dart';
import 'storage.dart';

/// Handles the one-time "Remove Ads" purchase.
class PurchaseService extends ChangeNotifier {
  PurchaseService(this._storage);

  final Storage _storage;
  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  ProductDetails? product;
  bool available = false;
  bool busy = false;
  String? message;

  String get priceLabel => product?.price ?? '';

  Future<void> init() async {
    try {
      available = await _iap.isAvailable();
      if (!available) {
        notifyListeners();
        return;
      }
      _sub = _iap.purchaseStream.listen(
        _onPurchases,
        onError: (Object e) {
          busy = false;
          message = 'Purchase failed. Please try again.';
          notifyListeners();
        },
      );
      final response = await _iap.queryProductDetails({kRemoveAdsProductId});
      if (response.productDetails.isNotEmpty) {
        product = response.productDetails.first;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('IAP init failed: $e');
    }
  }

  Future<void> buy() async {
    final p = product;
    if (p == null) {
      message = 'The store is not ready yet. Please try again later.';
      notifyListeners();
      return;
    }
    busy = true;
    message = null;
    notifyListeners();
    try {
      await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: p),
      );
    } catch (e) {
      busy = false;
      message = 'Could not start the purchase.';
      notifyListeners();
    }
  }

  Future<void> restore() async {
    busy = true;
    message = null;
    notifyListeners();
    try {
      await _iap.restorePurchases();
      // The stream reports restored items; stop the spinner if nothing comes.
      Future<void>.delayed(const Duration(seconds: 6), () {
        if (busy) {
          busy = false;
          if (!_storage.removeAds) message = 'No earlier purchase was found.';
          notifyListeners();
        }
      });
    } catch (e) {
      busy = false;
      message = 'Could not restore purchases.';
      notifyListeners();
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final purchase in list) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          busy = true;
        case PurchaseStatus.error:
          busy = false;
          message = 'Purchase was not completed.';
        case PurchaseStatus.canceled:
          busy = false;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (purchase.productID == kRemoveAdsProductId) {
            await _storage.setRemoveAds(true);
            message = 'Thank you! Ads are removed.';
          }
          busy = false;
      }
      if (purchase.pendingCompletePurchase) {
        await _iap.completePurchase(purchase);
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
