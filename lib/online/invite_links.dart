import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

/// Davet bağlantıları: emukim://katil/123456
abstract final class InviteLinks {
  /// Açılmayı bekleyen oda kodu (ana ekran dinler).
  static final ValueNotifier<String?> pendingCode = ValueNotifier(null);
  static StreamSubscription<Uri>? _sub;

  static String linkFor(String code) => 'emukim://katil/$code';

  /// Bağlantıdaki 6 haneli kodu çıkarır; uygun değilse null.
  static String? codeFrom(Uri uri) {
    if (uri.scheme != 'emukim' || uri.host != 'katil') return null;
    final raw = uri.pathSegments.isNotEmpty
        ? uri.pathSegments.first
        : uri.queryParameters['kod'] ?? '';
    return RegExp(r'^\d{6}$').hasMatch(raw) ? raw : null;
  }

  static Future<void> init() async {
    try {
      final links = AppLinks();
      final first = await links.getInitialLink();
      if (first != null) pendingCode.value = codeFrom(first);
      _sub ??= links.uriLinkStream.listen((u) {
        final c = codeFrom(u);
        if (c != null) pendingCode.value = c;
      });
    } catch (_) {
      // eklenti yok (test) ya da desteklenmeyen platform
    }
  }
}
