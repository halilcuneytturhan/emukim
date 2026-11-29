import 'dart:math';
import 'dart:ui' show PointMode;

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

/// İnce gren + yakından seçilen sim noktaları. Deterministik (tohumlu) olduğu
/// için her karede aynı görünür ve yeniden çizilmez.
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
    final count = (size.width * size.height / 26 * density)
        .clamp(0, 16000)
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
      final n = (size.width * size.height / 900).clamp(0, 900).toInt();
      for (var i = 0; i < n; i++) {
        final o = Offset(
          rng.nextDouble() * size.width,
          rng.nextDouble() * size.height,
        );
        final a = 0.25 + rng.nextDouble() * 0.55;
        p
          ..color = sparkleColor.withValues(alpha: a)
          ..strokeWidth = rng.nextDouble() < 0.15 ? 1.8 : 1.1;
        canvas.drawPoints(PointMode.points, [o], p);
      }
    }
  }

  @override
  bool shouldRepaint(GrainPainter old) =>
      old.seed != seed || old.density != density || old.sparkle != sparkle;
}

/// Kırık beyaz, grenli kâğıt zemin.
class PaperBackground extends StatelessWidget {
  const PaperBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-0.6, -0.9),
          radius: 1.5,
          colors: [Color(0xFFFFFCF5), EmuColors.paper, EmuColors.paperDeep],
          stops: [0, 0.55, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: GrainPainter(
                  seed: 3,
                  density: 0.7,
                  dark: 0.05,
                  light: 0.25,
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

/// Renkli sekmeli dosya kartı. Yüzeyde geniş yumuşak ışık geçişi ve sim dokusu.
class FolderCard extends StatelessWidget {
  const FolderCard({
    super.key,
    required this.color,
    this.tabLabel,
    this.tabAlignment = 0.08,
    this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 22, 22, 22),
    this.gold = false,
    this.elevation = 1,
    this.tabWidth = 112,
    this.radius = 26,
    this.outlined = true,
  });

  final Color color;
  final String? tabLabel;

  /// Sekmenin yatay konumu (0 = sol, 1 = sağ).
  final double tabAlignment;
  final Widget? child;
  final EdgeInsets padding;
  final bool gold;
  final double elevation;
  final double tabWidth;
  final double radius;
  final bool outlined;

  static const double tabHeight = 30;

  @override
  Widget build(BuildContext context) {
    final fg = gold ? EmuColors.ink : EmuColors.onCard(color);
    final gradient = gold
        ? const LinearGradient(
            begin: Alignment(-1, -1),
            end: Alignment(1, 1),
            colors: [
              EmuColors.goldLight,
              EmuColors.gold,
              EmuColors.goldDeep,
              EmuColors.gold,
              EmuColors.goldLight,
            ],
            stops: [0, 0.3, 0.55, 0.78, 1],
          )
        : LinearGradient(
            begin: const Alignment(-1, -1),
            end: const Alignment(1, 1),
            colors: [
              Color.lerp(color, Colors.white, 0.22)!,
              color,
              Color.lerp(color, Colors.black, 0.18)!,
            ],
            stops: const [0, 0.5, 1],
          );
    final border = outlined
        ? Border.all(color: EmuColors.ink.withValues(alpha: 0.85), width: 1.6)
        : null;

    return LayoutBuilder(
      builder: (context, c) {
        final tw = min(tabWidth, c.maxWidth * 0.5);
        final left = (c.hasBoundedWidth ? c.maxWidth - tw : 0) * tabAlignment;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: tabHeight - 2),
              child: Container(
                decoration: BoxDecoration(
                  gradient: gradient,
                  borderRadius: BorderRadius.circular(radius),
                  border: border,
                  boxShadow: [
                    if (elevation > 0)
                      BoxShadow(
                        color: EmuColors.ink.withValues(
                          alpha: 0.18 * elevation,
                        ),
                        blurRadius: 18 * elevation,
                        offset: Offset(0, 8 * elevation),
                      ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: Stack(
                    children: [
                      // geniş yumuşak ışık geçişi
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: const Alignment(-0.7, -0.8),
                                radius: 1.3,
                                colors: [
                                  Colors.white.withValues(
                                    alpha: gold ? 0.45 : 0.28,
                                  ),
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
                                dark: 0.07,
                                light: 0.09,
                                sparkleColor: gold
                                    ? const Color(0xFFFFF6D0)
                                    : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: padding,
                        child: DefaultTextStyle.merge(
                          style: TextStyle(color: fg),
                          child: IconTheme.merge(
                            data: IconThemeData(color: fg),
                            child: child ?? const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: left,
              top: 0,
              child: _Tab(
                width: tw,
                gradient: gradient,
                outlined: outlined,
                label: tabLabel,
                fg: fg,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.width,
    required this.gradient,
    required this.outlined,
    required this.label,
    required this.fg,
  });

  final double width;
  final Gradient gradient;
  final bool outlined;
  final String? label;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: FolderCard.tabHeight + 2,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
        border: outlined
            ? Border(
                top: BorderSide(
                  color: EmuColors.ink.withValues(alpha: 0.85),
                  width: 1.6,
                ),
                left: BorderSide(
                  color: EmuColors.ink.withValues(alpha: 0.85),
                  width: 1.6,
                ),
                right: BorderSide(
                  color: EmuColors.ink.withValues(alpha: 0.85),
                  width: 1.6,
                ),
              )
            : null,
      ),
      child: label == null
          ? null
          : Text(
              label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EmuText.tab(fg, size: 11),
            ),
    );
  }
}

/// Ana ekrandaki yelpaze deste.
class CardFan extends StatelessWidget {
  const CardFan({super.key, required this.front});
  final Widget front;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.05,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth * 0.78;
          final h = c.maxHeight * 0.82;
          Widget back(
            Color color,
            String label,
            double angle,
            double dx,
            double tab,
          ) => Transform.translate(
            offset: Offset(dx, 0),
            child: Transform.rotate(
              angle: angle,
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: w,
                height: h,
                child: FolderCard(
                  color: color,
                  tabLabel: label,
                  tabAlignment: tab,
                  elevation: 0.6,
                ),
              ),
            ),
          );
          return Stack(
            alignment: Alignment.bottomCenter,
            children: [
              back(
                EmuColors.burgundy,
                'NO.04',
                -0.20,
                -c.maxWidth * 0.08,
                0.05,
              ),
              back(
                EmuColors.midnight,
                'NO.03',
                -0.09,
                -c.maxWidth * 0.03,
                0.55,
              ),
              back(EmuColors.rose, 'NO.02', 0.12, c.maxWidth * 0.07, 0.95),
              SizedBox(width: w, height: h, child: front),
            ],
          );
        },
      ),
    );
  }
}
