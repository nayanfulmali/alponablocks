import 'package:flutter/widgets.dart';

import 'services/ads.dart';
import 'services/audio.dart';
import 'services/purchases.dart';
import 'services/storage.dart';

/// Gives every screen access to the shared services.
class AppServices extends InheritedWidget {
  const AppServices({
    super.key,
    required this.storage,
    required this.ads,
    required this.purchases,
    required this.sfx,
    required super.child,
  });

  final Storage storage;
  final AdService ads;
  final PurchaseService purchases;
  final Sfx sfx;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppServices>();
    assert(scope != null, 'AppServices missing above this context');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppServices old) => false;
}
