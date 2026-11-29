import 'package:material_ui/material_ui.dart';

/// EmuKim paleti: kırık beyaz kâğıt, mürekkep, mor/lavanta ana renkler,
/// kartlar için gece mavisi, zümrüt, gül pembesi, bordo; Taklit için metalik altın.
abstract final class EmuColors {
  static const paper = Color(0xFFF7F6F4);
  static const paperDeep = Color(0xFFEDEBF0);
  static const ink = Color(0xFF111014);
  static const inkSoft = Color(0xFF6E6A78);
  static const purple = Color(0xFF6C4FD6);
  static const purpleDeep = Color(0xFF3B2390);
  static const lavender = Color(0xFFB9A6F7);
  static const lavenderSoft = Color(0xFFE9E2FB);
  static const midnight = Color(0xFF34478C);
  static const emerald = Color(0xFF2E8A62);
  static const rose = Color(0xFFD47FA6);
  static const burgundy = Color(0xFFA3263A);
  static const gold = Color(0xFFC9962E);
  static const goldLight = Color(0xFFF0CF72);
  static const goldDeep = Color(0xFF6E4C12);

  static const cardCycle = [purple, midnight, emerald, rose, burgundy];

  /// Kart yüzeyindeki metin rengi (gül pembesi açık olduğu için mürekkep).
  static Color onCard(Color c) =>
      c.computeLuminance() > 0.55 ? ink : const Color(0xFFFFFFFF);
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
