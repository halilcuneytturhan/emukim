import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'ui.dart';

/// Yayındaki yasal metinler. App Store 5.1.1: gizlilik politikası uygulamanın
/// içinden de açılabilmeli.
abstract final class LegalLinks {
  static final privacy = Uri.parse(
    'https://halilcuneytturhan.github.io/emukim/privacy.html',
  );
  static final terms = Uri.parse(
    'https://halilcuneytturhan.github.io/emukim/terms.html',
  );

  /// Testlerde tarayıcının yerine geçer.
  @visibleForTesting
  static Future<bool> Function(Uri)? fakeOpen;

  static Future<void> open(BuildContext context, Uri uri) async {
    var ok = false;
    try {
      ok =
          await (fakeOpen?.call(uri) ??
              launchUrl(uri, mode: LaunchMode.externalApplication));
    } catch (_) {
      // tarayıcı açılamadı; aşağıda adres gösterilir
    }
    if (!ok && context.mounted) showEmuSnack(context, 'Açılamadı: $uri');
  }
}
