import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import 'glyphs.dart';

/// Oyunun oynandığı masa: yeşil çuha.
class TableTop extends StatelessWidget {
  const TableTop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: EmuColors.felt,
      image: DecorationImage(
        image: AssetImage('assets/doku/cuha.png'),
        repeat: ImageRepeat.repeat,
        scale: 1.5,
      ),
    ),
    child: child,
  );
}

/// Masadaki kartın gölgesi: karton ince olduğu için dibinde, kısa.
const kCardShadow = [
  BoxShadow(color: Color(0x59000000), blurRadius: 5, offset: Offset(1, 3)),
];

/// Karton yüzey.
BoxDecoration stockBox({double radius = 9, bool shadow = true}) =>
    BoxDecoration(
      color: EmuColors.stock,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: shadow ? kCardShadow : null,
    );

/// Karton üstündeki yazılar koyu olur.
class OnStock extends StatelessWidget {
  const OnStock({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: const TextStyle(color: EmuColors.inkDark),
    child: child,
  );
}

/// Resmin arkasındaki tek renk baskı ışınları.
class RaysPainter extends CustomPainter {
  const RaysPainter({this.turn = 0, this.color = const Color(0x22000000)});

  /// 0–1 arası dönüş.
  final double turn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 16;
    final c = Offset(size.width / 2, size.height * 0.56);
    final r = size.longestSide;
    final p = Paint()..color = color;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    for (var i = 0; i < n; i++) {
      final a = (i + turn * 2) * 2 * pi / n;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + cos(a) * r, c.dy + sin(a) * r)
          ..lineTo(c.dx + cos(a + pi / n) * r, c.dy + sin(a + pi / n) * r)
          ..close(),
        p,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RaysPainter o) => o.turn != turn || o.color != color;
}

/// Kart arkası: karton kenar, tek renk zemin, çapraz ağ ve ortada soru işareti.
class CardBackPainter extends CustomPainter {
  const CardBackPainter(this.color, {this.mark = true});
  final Color color;
  final bool mark;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(all, const Radius.circular(9)),
      Paint()..color = EmuColors.stock,
    );
    final r = all.deflate(7);
    if (r.width <= 0 || r.height <= 0) return;
    canvas.drawRect(r, Paint()..color = color);
    final net = Paint()
      ..color = EmuColors.stock.withValues(alpha: 0.55)
      ..strokeWidth = 1.3;
    canvas
      ..save()
      ..clipRect(r.deflate(5));
    const step = 17.0;
    for (var x = -r.height; x < r.width; x += step) {
      final a = r.left + x;
      canvas
        ..drawLine(Offset(a, r.top), Offset(a + r.height, r.bottom), net)
        ..drawLine(Offset(a, r.bottom), Offset(a + r.height, r.top), net);
    }
    canvas.restore();
    canvas.drawRect(
      r.deflate(5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = EmuColors.stock,
    );
    if (!mark) return;
    final m = min(size.width, size.height) * 0.42;
    final box = Rect.fromCenter(center: all.center, width: m, height: m * 1.24);
    canvas
      ..drawPath(
        TicketBorder.of(box.inflate(5), m * .16),
        Paint()..color = color,
      )
      ..drawPath(
        TicketBorder.of(box, m * .16),
        Paint()..color = EmuColors.stock,
      );
    final t = TextPainter(
      text: TextSpan(
        text: '?',
        style: TextStyle(
          fontFamily: kDisplay,
          fontWeight: FontWeight.w900,
          fontSize: m * 1.02,
          height: 1,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    t.paint(canvas, all.center - Offset(t.width / 2, t.height / 2));
    t.dispose();
  }

  @override
  bool shouldRepaint(CardBackPainter o) => o.color != color || o.mark != mark;
}

/// Kartın köşe işareti: harf ve altında grubun simgesi.
class CornerIndex extends StatelessWidget {
  const CornerIndex(
    this.letter,
    this.suit, {
    super.key,
    required this.color,
    this.size = 20,
    this.flipped = false,
  });
  final String letter;
  final Glyph suit;
  final Color color;
  final double size;
  final bool flipped;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RotatedBox(
      quarterTurns: flipped ? 2 : 0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            letter,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: kDisplay,
              fontWeight: FontWeight.w900,
              fontSize: size,
              height: 1.05,
              color: color,
            ),
          ),
          SizedBox(height: size * .08),
          EmuIcon(suit, size: size * .62, color: color),
        ],
      ),
    ),
  );
}

/// Desteden çekilmiş soru kartı: arkasında sırtı dönük iki kart daha.
class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.child, this.tag});
  final Widget child;

  /// Kartın üstündeki tur göstergesi.
  final Widget? tag;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final roomy = c.maxHeight > 210;
      // uzun kartta aynı açı yana daha çok taşar
      final tilt = 26 / max(c.maxHeight, 240);
      Widget back(Color color, double angle) => Positioned.fill(
        child: Transform.rotate(
          angle: angle,
          child: DecoratedBox(
            decoration: stockBox(),
            child: CustomPaint(painter: CardBackPainter(color, mark: false)),
          ),
        ),
      );
      const pip = CornerIndex(
        '?',
        Glyph.pencil,
        color: EmuColors.red,
        size: 28,
      );
      return Stack(
        clipBehavior: Clip.none,
        children: [
          back(EmuColors.blue, tilt),
          back(EmuColors.red, -tilt * .8),
          // desteden gelir gibi yerine oturur
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              builder: (context, t, child) => Transform.translate(
                offset: Offset(0, 46 * t),
                child: Transform.rotate(angle: 0.07 * t, child: child),
              ),
              child: DecoratedBox(
                decoration: stockBox(),
                child: OnStock(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Container(
                          margin: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: EmuColors.red,
                              width: 1.6,
                            ),
                          ),
                        ),
                      ),
                      if (roomy) ...[
                        const Positioned(left: 17, top: 15, child: pip),
                        const Positioned(
                          right: 17,
                          bottom: 15,
                          child: CornerIndex(
                            '?',
                            Glyph.pencil,
                            color: EmuColors.red,
                            size: 28,
                            flipped: true,
                          ),
                        ),
                        if (tag != null)
                          Positioned(
                            left: 50,
                            right: 50,
                            top: 16,
                            child: Center(child: tag),
                          ),
                      ],
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: roomy ? 26 : 14,
                          vertical: roomy ? 50 : 8,
                        ),
                        child: Center(child: child),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Boş oyuncu yeri: masada kart bekleyen kesikli çerçeve.
class DashedSlot extends StatelessWidget {
  const DashedSlot({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: const _DashPainter(), child: child);
}

class _DashPainter extends CustomPainter {
  const _DashPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(2),
      const Radius.circular(9),
    );
    canvas.drawRRect(rr, Paint()..color = const Color(0x24000000));
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = EmuColors.ink.withValues(alpha: 0.5);
    for (final m in (Path()..addRRect(rr)).computeMetrics()) {
      final n = max(1, (m.length / 14).round());
      final step = m.length / n;
      for (var i = 0; i < n; i++) {
        canvas.drawPath(m.extractPath(i * step, i * step + step * 0.6), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter o) => false;
}

/// İçerik kartı.
class BigCard extends StatelessWidget {
  const BigCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: stockBox(),
    child: OnStock(child: child),
  );
}

/// Bir cevabı gösteren, kareli defterden koparılmış kâğıt.
class AnswerSlip extends StatelessWidget {
  const AnswerSlip({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -0.012,
    child: CustomPaint(
      painter: const _SlipPainter(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        child: SizedBox.expand(
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: EmuColors.pen),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class _SlipPainter extends CustomPainter {
  const _SlipPainter();
  @override
  void paint(Canvas canvas, Size size) {
    // üst kenar elle koparılmış
    final rnd = Random(3);
    final path = Path()..moveTo(0, 7);
    for (var x = 0.0; x < size.width;) {
      x = min(size.width, x + 5 + rnd.nextDouble() * 9);
      path.lineTo(x, 3 + rnd.nextDouble() * 6);
    }
    path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..drawPath(
        path.shift(const Offset(1, 3)),
        Paint()
          ..color = const Color(0x59000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawPath(path, Paint()..color = const Color(0xFFFDFCF5))
      ..save()
      ..clipPath(path);
    final grid = Paint()
      ..color = const Color(0x4A7FA6CF)
      ..strokeWidth = 1;
    const step = 17.0;
    for (var x = step * .6; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SlipPainter o) => false;
}
