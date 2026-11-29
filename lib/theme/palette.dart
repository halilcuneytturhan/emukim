import 'package:material_ui/material_ui.dart';

/// EmuKim paleti: kırık beyaz kâğıt, mürekkep, mor/lavanta ana renkler,
/// kartlar için gece mavisi, zümrüt, gül pembesi, bordo; Taklit için metalik altın.
abstract final class EmuColors {
  static const paper = Color(0xFFF5F0E6);
  static const paperDeep = Color(0xFFEAE2D3);
  static const ink = Color(0xFF1D1A26);
  static const inkSoft = Color(0xFF4A4458);
  static const purple = Color(0xFF6A4BD8);
  static const purpleDeep = Color(0xFF4B2FA8);
  static const lavender = Color(0xFFCBBBF2);
  static const lavenderSoft = Color(0xFFE6DDF9);
  static const midnight = Color(0xFF1E2A5E);
  static const emerald = Color(0xFF17795A);
  static const rose = Color(0xFFE48AAE);
  static const burgundy = Color(0xFF7B1E3C);
  static const gold = Color(0xFFC9A04A);
  static const goldLight = Color(0xFFF1D98E);
  static const goldDeep = Color(0xFF8E6A22);

  static const cardCycle = [purple, midnight, emerald, rose, burgundy];

  /// Kart yüzeyindeki metin rengi (gül pembesi açık olduğu için mürekkep).
  static Color onCard(Color c) =>
      c.computeLuminance() > 0.38 ? ink : const Color(0xFFFBF8F2);
}

abstract final class EmuText {
  /// Daktilo karakteri. Cihazdaki eş aralıklı yazı tipini kullanır.
  static const typewriter = 'monospace';
  static const typewriterFallback = [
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
    fontWeight: FontWeight.w900,
    letterSpacing: -1.5,
    color: EmuColors.ink,
  );

  static const title = TextStyle(
    fontSize: 26,
    height: 1.1,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.6,
    color: EmuColors.ink,
  );
}

ThemeData buildEmuTheme() {
  final base = ThemeData(
    useMaterial3: true,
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
      fillColor: Colors.white.withValues(alpha: 0.7),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: EmuColors.ink, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: EmuColors.ink, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: EmuColors.purple, width: 2.2),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: EmuColors.ink,
    ),
  );
}
