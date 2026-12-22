import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

/// Gece laciverti zemin: yukarıdan süzülen yumuşak lavanta ışığı.
class NightBackground extends StatelessWidget {
  const NightBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF1D2A52), EmuColors.paper, Color(0xFF0D1329)],
        stops: [0, 0.42, 1],
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -1.1),
          radius: 1.1,
          colors: [
            EmuColors.lavender.withValues(alpha: 0.20),
            EmuColors.lavender.withValues(alpha: 0),
          ],
        ),
      ),
      child: CustomPaint(painter: const _DoodlePainter(), child: child),
    ),
  );
}

/// Zemindeki çok silik oyun deseni: soru işaretleri ve mesaj balonları.
class _DoodlePainter extends CustomPainter {
  const _DoodlePainter();

  @override
  void paint(Canvas canvas, Size size) {
    const step = 92.0;
    final ink = Paint()..color = Colors.white.withValues(alpha: 0.030);
    final mark = TextPainter(
      text: TextSpan(
        text: '?',
        style: TextStyle(
          fontFamily: 'Jakarta',
          fontSize: 40,
          fontWeight: FontWeight.w800,
          color: ink.color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    var row = 0;
    for (var y = 26.0; y < size.height; y += step * 0.8, row++) {
      var col = 0;
      for (var x = row.isOdd ? 0.0 : step / 2; x < size.width; x += step) {
        canvas
          ..save()
          ..translate(x, y)
          ..rotate(((row * 7 + col * 5) % 9 - 4) * 0.09);
        if ((row + col).isEven) {
          mark.paint(canvas, Offset(-mark.width / 2, -mark.height / 2));
        } else {
          canvas.drawPath(
            Path.combine(
              PathOperation.union,
              Path()..addRRect(
                RRect.fromLTRBR(-19, -14, 19, 10, const Radius.circular(9)),
              ),
              Path()
                ..moveTo(-12, 6)
                ..lineTo(-15, 18)
                ..lineTo(0, 8)
                ..close(),
            ),
            ink,
          );
        }
        canvas.restore();
        col++;
      }
    }
    mark.dispose();
  }

  @override
  bool shouldRepaint(_DoodlePainter o) => false;
}

/// Karakterin arkasından yayılan ışınlar.
class RaysPainter extends CustomPainter {
  const RaysPainter({this.turn = 0, this.alpha = 0.075});

  /// 0–1 arası dönüş.
  final double turn;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 12;
    final c = Offset(size.width / 2, size.height * 0.52);
    final r = size.longestSide;
    final p = Paint()..color = Colors.white.withValues(alpha: alpha);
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
  bool shouldRepaint(RaysPainter o) => o.turn != turn || o.alpha != alpha;
}

/// Desteden çekilmiş soru kartı: arkasında iki kart daha, köşelerinde "?".
class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.child, this.tag});
  final Widget child;

  /// Kartın üstündeki küçük etiket ("Tur 1/3").
  final Widget? tag;

  static BoxDecoration _face(Color top, Color bottom) => BoxDecoration(
    borderRadius: BorderRadius.circular(28),
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [top, bottom],
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final roomy = c.maxHeight > 210;
      // uzun kartta aynı açı yana daha çok taşar
      final tilt = 22 / max(c.maxHeight, 240);
      Widget pip() => Text(
        '?',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: 30,
          height: 1,
          fontWeight: FontWeight.w800,
          color: Colors.white.withValues(alpha: 0.42),
        ),
      );
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Transform.rotate(
              angle: tilt,
              child: DecoratedBox(
                decoration: _face(
                  const Color(0xFFB5668F),
                  const Color(0xFF7E4366),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Transform.rotate(
              angle: -tilt,
              child: DecoratedBox(
                decoration: _face(
                  const Color(0xFF4C8EA6),
                  const Color(0xFF316279),
                ),
              ),
            ),
          ),
          // desteden gelir gibi yerine oturur
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: const Duration(milliseconds: 460),
              curve: Curves.easeOutBack,
              builder: (context, t, child) => Transform.translate(
                offset: Offset(0, 46 * t),
                child: Transform.rotate(angle: 0.07 * t, child: child),
              ),
              child: DecoratedBox(
                decoration:
                    _face(
                      const Color(0xFF7A66C4),
                      const Color(0xFF4A3C8E),
                    ).copyWith(
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0xFF2F2563),
                          offset: Offset(0, 6),
                        ),
                        BoxShadow(
                          color: Color(0x55000000),
                          blurRadius: 18,
                          offset: Offset(0, 12),
                        ),
                      ],
                    ),
                child: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(21),
                    border: Border.all(
                      width: 2,
                      color: Colors.white.withValues(alpha: 0.20),
                    ),
                  ),
                  child: Stack(
                    children: [
                      if (roomy) ...[
                        Positioned(left: 14, top: 12, child: pip()),
                        Positioned(
                          right: 14,
                          bottom: 12,
                          child: Transform.rotate(angle: pi, child: pip()),
                        ),
                        if (tag != null)
                          Positioned(
                            left: 50,
                            right: 50,
                            top: 12,
                            child: Center(child: tag),
                          ),
                      ],
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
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

/// Boş oyuncu yeri: kesikli çerçeve.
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
      const Radius.circular(28),
    );
    canvas.drawRRect(rr, Paint()..color = const Color(0x2E060A1C));
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = EmuColors.lavender.withValues(alpha: 0.42);
    for (final m in (Path()..addRRect(rr)).computeMetrics()) {
      final n = max(1, (m.length / 20).round());
      final step = m.length / n;
      for (var i = 0; i < n; i++) {
        canvas.drawPath(m.extractPath(i * step, i * step + step * 0.5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter o) => false;
}

/// Buzlu cam gibi yarı saydam, ince kenarlı yüzey.
BoxDecoration glass({double radius = 28, double alpha = 0.07}) => BoxDecoration(
  color: Colors.white.withValues(alpha: alpha),
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
);

/// İçerik kartı.
class BigCard extends StatelessWidget {
  const BigCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
  });
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: glass(radius: 30),
    child: child,
  );
}

/// Bir cevabı gösteren krem mesaj balonu.
class AnswerBubble extends StatelessWidget {
  const AnswerBubble({super.key, required this.child});
  final Widget child;

  static const tail = 16.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _BubblePainter(),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20 + tail),
      child: SizedBox.expand(child: child),
    ),
  );
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter();
  @override
  void paint(Canvas canvas, Size size) {
    const t = AnswerBubble.tail;
    final h = size.height - t;
    final path = Path.combine(
      PathOperation.union,
      Path()..addRRect(
        RRect.fromLTRBR(0, 0, size.width, h, const Radius.circular(30)),
      ),
      Path()
        ..moveTo(38, h - 18)
        ..quadraticBezierTo(42, h + 6, 26, h + t)
        ..quadraticBezierTo(58, h + t, 76, h - 6)
        ..close(),
    );
    canvas.drawPath(
      path.shift(const Offset(0, 10)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    // kalın karton gibi alt kenar
    canvas.drawPath(
      path.shift(const Offset(0, 6)),
      Paint()..color = const Color(0xFFC9A98A),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF7EC), Color(0xFFF1E1CF)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_BubblePainter o) => false;
}
