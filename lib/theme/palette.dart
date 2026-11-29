import 'package:material_ui/material_ui.dart';

/// EmuKim paleti: kırık beyaz kâğıt, mürekkep, mor/lavanta ana renkler,
/// kartlar için gece mavisi, zümrüt, gül pembesi, bordo; Taklit için metalik altın.
abstract final class EmuColors {
  // Referans ekran görüntülerinden piksel örneklenerek alınan değerler.
  static const paper = Color(0xFFFCFCFB); // neredeyse saf beyaz zemin
  static const paperDeep = Color(0xFFF1F0F3);
  static const ink = Color(0xFF0E0E10);
  static const inkSoft = Color(0xFF747474);
  static const purple = Color(0xFF6A52A8); // tozlu mor kart
  static const purpleDeep = Color(0xFF3E2F6B);
  static const lavender = Color(0xFFAC91FA); // alt menü / etiket
  static const lavenderSoft = Color(0xFFEDE7FD);
  static const label = Color(0xFF8A6BE6); // küçük mor başlıklar
  static const midnight = Color(0xFF5B6A9E); // tozlu çelik mavisi
  static const emerald = Color(0xFF38795B);
  static const mint = Color(0xFF32BD7C); // parlak yeşil hap
  static const rose = Color(0xFFB86589); // erik pembesi
  static const roseLight = Color(0xFFD095AE);
  static const burgundy = Color(0xFF932220); // kiremit bordo
  static const coral = Color(0xFFC1444A);
  static const gold = Color(0xFFD1A333);
  static const goldLight = Color(0xFFE8C260);
  static const goldDeep = Color(0xFF7A5A1E);
  static const night = Color(0xFF201F25); // koyu bilgi kartı

  static const cardCycle = [purple, midnight, emerald, rose, burgundy];

  /// Kart yüzeyindeki metin rengi.
  static Color onCard(Color c) =>
      c.computeLuminance() > 0.6 ? ink : const Color(0xFFFFFFFF);
}

abstract final class EmuText {
  /// Daktilo karakteri. Cihazdaki eş aralıklı yazı tipini kullanır.
  static const typewriter = 'PlexMono';
  static const typewriterFallback = [
    'monospace',
    'Courier New',
    'Courier',
    'Menlo',
    'Roboto Mono',
  ];

  static TextStyle tab(Color color, {double size = 12}) => TextStyle(
    fontFamily: typewriter,
    fontFamilyFallback: typewriterFallback,
    fontSize: size,
    letterSpacing: 1.2,
    fontWeight: FontWeight.w600,
    color: color,
  );

  static const display = TextStyle(
    fontSize: 44,
    height: 1.0,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.5,
    color: EmuColors.ink,
  );

  static const title = TextStyle(
    fontSize: 26,
    height: 1.1,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    color: EmuColors.ink,
  );
}

ThemeData buildEmuTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Jakarta',
    colorScheme: ColorScheme.fromSeed(
      seedColor: EmuColors.purple,
      surface: EmuColors.paper,
      onSurface: EmuColors.ink,
      primary: EmuColors.purple,
    ),
    scaffoldBackgroundColor: EmuColors.paper,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: EmuColors.ink,
      displayColor: EmuColors.ink,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: Color(0xFFE2DEEA), width: 1.2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: Color(0xFFE2DEEA), width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: EmuColors.purple, width: 2.2),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: EmuColors.ink,
    ),
  );
}
