import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_scope.dart';
import 'config.dart';
import 'services/ads.dart';
import 'services/audio.dart';
import 'services/purchases.dart';
import 'services/storage.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
    [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown],
  );

  final storage = await Storage.load();
  final ads = AdService(storage);
  final purchases = PurchaseService(storage);
  final sfx = Sfx(storage);

  // Start the app immediately; ads, billing and audio finish loading in the
  // background so a slow network never delays the first screen.
  unawaited(sfx.init());
  unawaited(purchases.init());
  unawaited(ads.init());

  runApp(
    AppServices(
      storage: storage,
      ads: ads,
      purchases: purchases,
      sfx: sfx,
      child: const AlponaApp(),
    ),
  );
}

class AlponaApp extends StatelessWidget {
  const AlponaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final storage = AppServices.of(context).storage;
    return ListenableBuilder(
      listenable: storage,
      builder: (context, _) {
        final theme = AlponaTheme.byId(storage.themeId);
        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: theme.brightness == Brightness.dark
                ? Brightness.light
                : Brightness.dark,
            systemNavigationBarColor: theme.backgroundAlt,
            systemNavigationBarIconBrightness:
                theme.brightness == Brightness.dark
                    ? Brightness.light
                    : Brightness.dark,
          ),
        );
        return MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          theme: theme.toMaterial(),
          home: const HomeScreen(),
        );
      },
    );
  }
}
