import 'dart:math';
import 'dart:ui' show PointMode;

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

/// İnce gren + yakından seçilen sim noktaları. Tohumlu olduğu için sabittir.
class GrainPainter extends CustomPainter {
  GrainPainter({
    this.seed = 7,
    this.density = 0.9,
    this.dark = 0.06,
    this.light = 0.10,
    this.sparkle = true,
    this.sparkleColor = Colors.white,
  });

  final int seed;
  final double density;
  final double dark;
  final double light;
  final bool sparkle;
  final Color sparkleColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = Random(seed);
    final count = (size.width * size.height / 22 * density)
        .clamp(0, 20000)
        .toInt();
    final darkPts = <Offset>[];
    final lightPts = <Offset>[];
    for (var i = 0; i < count; i++) {
      final o = Offset(
        rng.nextDouble() * size.width,
        rng.nextDouble() * size.height,
      );
      (rng.nextBool() ? darkPts : lightPts).add(o);
    }
    final p = Paint()
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    p.color = Colors.black.withValues(alpha: dark);
    canvas.drawPoints(PointMode.points, darkPts, p);
    p.color = Colors.white.withValues(alpha: light);
    canvas.drawPoints(PointMode.points, lightPts, p);

    if (sparkle) {
      final n = (size.width * size.height / 1100).clamp(0, 800).toInt();
      for (var i = 0; i < n; i++) {
        final o = Offset(
          rng.nextDouble() * size.width,
          rng.nextDouble() * size.height,
        );
        p
          ..color = sparkleColor.withValues(
            alpha: 0.15 + rng.nextDouble() * 0.4,
          )
          ..strokeWidth = rng.nextDouble() < 0.12 ? 1.6 : 1.0;
        canvas.drawPoints(PointMode.points, [o], p);
      }
    }
  }

  @override
  bool shouldRepaint(GrainPainter old) =>
      old.seed != seed || old.density != density || old.sparkle != sparkle;
}

/// Neredeyse beyaz, çok hafif grenli kâğıt zemin.
class PaperBackground extends StatelessWidget {
  const PaperBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: EmuColors.paper,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: GrainPainter(
                  seed: 3,
                  density: 0.5,
                  dark: 0.035,
                  light: 0.0,
                  sparkle: false,
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Kart gövdesi + eğimle bağlanan dosya sekmesi tek bir şekil olarak.
class FolderShape {
  static Path path(
    Size size, {
    required double tabLeft,
    required double tabWidth,
    required double tabHeight,
    required double radius,
    bool hasTab = true,
  }) {
    final w = size.width, h = size.height;
    final r = min(radius, min(w, h - tabHeight) / 2);
    final top = hasTab ? tabHeight : 0.0;
    final p = Path();
    if (!hasTab) {
      return p..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r)),
      );
    }
    const tr = 12.0; // sekme üst köşe yarıçapı
    final slope = tabHeight * 1.1; // eğimli iniş genişliği
    final tl = tabLeft.clamp(0.0, max(0.0, w - tabWidth - slope));
    final tEnd = tl + tabWidth;

    // sol üst köşe: sekme en soldaysa gövde köşesi sekmeye dahil
    if (tl < r) {
      p.moveTo(0, top + r);
      p.lineTo(0, tr);
      p.quadraticBezierTo(0, 0, tr, 0);
    } else {
      p.moveTo(0, top + r);
      p.quadraticBezierTo(0, top, r, top);
      p.lineTo(tl - slope * 0.25, top);
      p.cubicTo(
        tl + slope * 0.2,
        top,
        tl + slope * 0.05,
        0,
        tl + slope * 0.55,
        0,
      );
    }
    // sekmenin üstü
    p.lineTo(tEnd - tr, 0);
    p.quadraticBezierTo(tEnd, 0, tEnd + slope * 0.15, tabHeight * 0.18);
    // eğimli iniş
    p.cubicTo(
      tEnd + slope * 0.45,
      tabHeight * 0.75,
      tEnd + slope * 0.6,
      top,
      tEnd + slope,
      top,
    );
    p.lineTo(w - r, top);
    p.quadraticBezierTo(w, top, w, top + r);
    p.lineTo(w, h - r);
    p.quadraticBezierTo(w, h, w - r, h);
    p.lineTo(r, h);
    p.quadraticBezierTo(0, h, 0, h - r);
    p.close();
    return p;
  }
}

class _FolderClipper extends CustomClipper<Path> {
  _FolderClipper(this.tabLeft, this.tabWidth, this.hasTab, this.radius);
  final double tabLeft, tabWidth, radius;
  final bool hasTab;
  @override
  Path getClip(Size size) => FolderShape.path(
    size,
    tabLeft: tabLeft,
    tabWidth: tabWidth,
    tabHeight: FolderCard.tabHeight,
    radius: radius,
    hasTab: hasTab,
  );
  @override
  bool shouldReclip(_FolderClipper o) =>
      o.tabLeft != tabLeft || o.tabWidth != tabWidth || o.hasTab != hasTab;
}

/// Renkli sekmeli dosya kartı: çerçevesiz, koyulaşan geçiş, geniş çapraz ışık
/// bandı, ince sim dokusu ve kendi renginde yumuşak parlama.
class FolderCard extends StatelessWidget {
  const FolderCard({
    super.key,
    required this.color,
    this.tabLabel,
    this.tabAlignment = 0.0,
    this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 18, 22, 22),
    this.gold = false,
    this.elevation = 1,
    this.tabWidth = 150,
    this.radius = 30,
    this.outlined = false,
    this.showTab = true,
  });

  final Color color;
  final String? tabLabel;
  final double tabAlignment;
  final Widget? child;
  final EdgeInsets padding;
  final bool gold;
  final double elevation;
  final double tabWidth;
  final double radius;
  final bool outlined; // geriye dönük uyumluluk; çerçeve çizilmez
  final bool showTab;

  static const double tabHeight = 38;

  List<Color> get _colors => gold
      ? const [EmuColors.goldLight, EmuColors.gold, EmuColors.goldDeep]
      : [
          Color.lerp(color, Colors.white, 0.08)!,
          color,
          Color.lerp(color, Colors.black, 0.30)!,
        ];

  @override
  Widget build(BuildContext context) {
    final fg = gold ? EmuColors.inkDark : EmuColors.onCard(color);
    final hasTab = showTab;
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.hasBoundedWidth ? c.maxWidth : 320.0;
        final tw = min(tabWidth, w * 0.55);
        final slope = tabHeight * 1.1;
        final tabLeft = max(0.0, (w - tw - slope)) * tabAlignment;
        final topInset = hasTab ? tabHeight : 0.0;
        final glow = (gold ? EmuColors.gold : color);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // kendi renginde yumuşak parlama (gövdenin arkasında)
            if (elevation > 0)
              Positioned(
                left: 26,
                right: 26,
                top: topInset + 30,
                bottom: 22,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    boxShadow: [
                      BoxShadow(
                        color: glow.withValues(alpha: 0.45 * elevation),
                        blurRadius: 46 * elevation,
                        spreadRadius: 6,
                        offset: Offset(0, 10 * elevation),
                      ),
                    ],
                  ),
                ),
              ),
            ClipPath(
              clipper: _FolderClipper(tabLeft, tw, hasTab, radius),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: const Alignment(-0.6, -1),
                          end: const Alignment(0.6, 1),
                          colors: _colors,
                          stops: const [0, 0.45, 1],
                        ),
                      ),
                    ),
                  ),
                  // geniş çapraz ışık bandı
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: const Alignment(-1, -0.4),
                            end: const Alignment(1, 0.6),
                            colors: [
                              Colors.white.withValues(alpha: 0),
                              Colors.white.withValues(
                                alpha: gold ? 0.32 : 0.22,
                              ),
                              Colors.white.withValues(alpha: 0),
                            ],
                            stops: const [0.30, 0.58, 0.85],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // sol üstten yumuşak ışık
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(-0.9, -1),
                            radius: 1.1,
                            colors: [
                              Colors.white.withValues(alpha: 0.18),
                              Colors.white.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: GrainPainter(
                            seed: color.toARGB32() & 0xff,
                            density: 1,
                            dark: 0.08,
                            light: 0.07,
                            sparkleColor: gold
                                ? const Color(0xFFFFF4C8)
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Kart her zaman verilen genişliği kaplar; içerik dar olsa da
                  // gövde ve parlama aynı boyda kalır.
                  SizedBox(
                    width: c.hasBoundedWidth ? c.maxWidth : null,
                    child: Padding(
                      padding: padding.copyWith(top: padding.top + topInset),
                      child: DefaultTextStyle.merge(
                        style: TextStyle(color: fg),
                        child: IconTheme.merge(
                          data: IconThemeData(color: fg),
                          child: child ?? const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (hasTab && tabLabel != null)
              Positioned(
                left: tabLeft + (tabLeft < radius ? 22 : slope * 0.55 + 4),
                top: 0,
                height: tabHeight,
                width: tw - 10,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tabLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EmuText.tab(fg.withValues(alpha: 0.92), size: 13),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Ana ekrandaki yelpaze deste: arkadan mavi ve pembe sekmeler görünür.
class CardFan extends StatelessWidget {
  const CardFan({super.key, required this.front});
  final Widget front;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.0,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          final h = c.maxHeight;
          Widget back(
            Color color,
            String label,
            double top,
            double inset,
            double tab,
          ) => Positioned(
            left: inset,
            right: inset * 0.4,
            top: top,
            bottom: h * 0.12,
            child: FolderCard(
              color: color,
              tabLabel: label,
              tabAlignment: tab,
              elevation: 0,
            ),
          );
          return Stack(
            children: [
              back(EmuColors.rose, 'YILDIZ', 0, w * 0.10, 0.85),
              back(EmuColors.midnight, 'AY', h * 0.07, w * 0.05, 0.55),
              Positioned(
                left: 0,
                right: 0,
                top: h * 0.14,
                bottom: 0,
                child: front,
              ),
            ],
          );
        },
      ),
    );
  }
}
