import 'package:material_ui/material_ui.dart';

/// Kahve masası: yeşil çuha, kalın karton kartlar ve az sayıda baskı mürekkebi.
abstract final class EmuColors {
  static const navy = Color(0xFF162240); // logo ve açılış zemini

  // masa
  static const felt = Color(0xFF1D5742);
  static const feltDark = Color(0xFF123B2C); // pencere, boş yer
  static const ink = Color(0xFFF7F0DF); // çuha üstündeki yazı
  static const inkSoft = Color(0xFFB9CDBB);
  static const alarm = Color(0xFFFFB9A3); // çuha üstünde hata

  // karton
  static const stock = Color(0xFFF7F0DF);
  static const stockEdge = Color(0xFFC4B592);
  static const inkDark = Color(0xFF1F1B17);
  static const pencil = Color(0xFF706754);
  static const pen = Color(0xFF223A85); // tükenmez kalem

  // baskı mürekkepleri
  static const red = Color(0xFFBF3420);
  static const redDark = Color(0xFF74190D);
  static const blue = Color(0xFF27478C);
  static const green = Color(0xFF2B6B4B);
  static const ochre = Color(0xFFAF6A0E);
  static const plum = Color(0xFF7A2E54);
  static const mustard = Color(0xFFE6A62C);
}

/// Başlık, düğme ve isimler: ağır, tırnaklı baskı harfi (logodaki "Kim" gibi).
const kDisplay = 'Coustard';

/// Oyuncuların cevapları: tükenmez kalemle yazılmış.
const kHand = 'Kalam';

/// Tuşların köşesi içe oyuk: eski kart kutusu etiketi.
class TicketBorder extends ShapeBorder {
  const TicketBorder({this.cut = 9});
  final double cut;

  static Path of(Rect r, double k) {
    final c = Radius.circular(k);
    return Path()
      ..moveTo(r.left + k, r.top)
      ..lineTo(r.right - k, r.top)
      ..arcToPoint(Offset(r.right, r.top + k), radius: c, clockwise: false)
      ..lineTo(r.right, r.bottom - k)
      ..arcToPoint(Offset(r.right - k, r.bottom), radius: c, clockwise: false)
      ..lineTo(r.left + k, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - k), radius: c, clockwise: false)
      ..lineTo(r.left, r.top + k)
      ..arcToPoint(Offset(r.left + k, r.top), radius: c, clockwise: false)
      ..close();
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => of(rect, cut);
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => of(rect, cut);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
  @override
  ShapeBorder scale(double t) => TicketBorder(cut: cut * t);
}

ThemeData buildEmuTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Podkova',
    brightness: Brightness.dark,
    splashFactory: NoSplash.splashFactory,
    colorScheme: ColorScheme.fromSeed(
      seedColor: EmuColors.felt,
      brightness: Brightness.dark,
      surface: EmuColors.feltDark,
      onSurface: EmuColors.ink,
      primary: EmuColors.mustard,
      error: EmuColors.alarm,
    ),
    scaffoldBackgroundColor: EmuColors.felt,
  );
  OutlineInputBorder line(Color c, double w) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(4),
    borderSide: BorderSide(color: c, width: w),
  );
  const sheetEdge = BorderSide(color: Color(0x66F7F0DF), width: 1.5);
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: EmuColors.ink,
      displayColor: EmuColors.ink,
    ),
    // yazı alanı: kesilmiş kâğıt parçası
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFFFFDF6),
      hintStyle: const TextStyle(color: EmuColors.pencil),
      counterStyle: const TextStyle(color: EmuColors.inkSoft),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: line(EmuColors.stockEdge, 1.5),
      enabledBorder: line(EmuColors.stockEdge, 1.5),
      focusedBorder: line(EmuColors.pen, 2),
      suffixIconColor: EmuColors.pencil,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: EmuColors.stock,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      contentTextStyle: const TextStyle(
        fontFamily: 'Podkova',
        fontSize: 16,
        color: EmuColors.inkDark,
        fontWeight: FontWeight.w700,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: EmuColors.mustard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        textStyle: const TextStyle(
          fontFamily: 'Podkova',
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: EmuColors.red,
      selectionHandleColor: EmuColors.red,
      selectionColor: Color(0x55E6A62C),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: EmuColors.feltDark,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: sheetEdge,
      ),
      titleTextStyle: const TextStyle(
        fontFamily: kDisplay,
        fontWeight: FontWeight.w900,
        fontSize: 22,
        height: 1.25,
        color: EmuColors.ink,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: 'Podkova',
        fontWeight: FontWeight.w500,
        fontSize: 17,
        height: 1.35,
        color: EmuColors.ink,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: EmuColors.feltDark,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
        side: sheetEdge,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(EmuColors.stock),
      trackColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? EmuColors.red : EmuColors.felt,
      ),
    ),
  );
}
