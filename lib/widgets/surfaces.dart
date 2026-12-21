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
      child: child,
    ),
  );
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
