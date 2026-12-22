import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ads/ads.dart';
import 'feedback/sfx.dart';
import 'online/invite_links.dart';
import 'screens/splash_screen.dart';
import 'theme/palette.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Fx.init();
  InviteLinks.init();
  Ads.instance.init();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const EmuKimApp());
}

class EmuKimApp extends StatelessWidget {
  const EmuKimApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EmuKim',
      debugShowCheckedModeBanner: false,
      theme: buildEmuTheme(),
      locale: const Locale('tr', 'TR'),
      builder: (context, child) {
        // Çok büyük yazı boyutlarında kartların taşmaması için üst sınır
        final mq = MediaQuery.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light, // koyu zeminde açık durum çubuğu
          child: MediaQuery(
            data: mq.copyWith(
              textScaler: mq.textScaler.clamp(maxScaleFactor: 1.3),
            ),
            child: child!,
          ),
        );
      },
      home: const SplashScreen(),
    );
  }
}
