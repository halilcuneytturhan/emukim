import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

/// Kazanan ekranı için hafif konfeti yağmuru (paket gerektirmez).
class Confetti extends StatefulWidget {
  const Confetti({super.key, this.duration = const Duration(seconds: 4)});
  final Duration duration;
  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..forward();
  final _rng = Random(11);
  late final List<_Bit> _bits = List.generate(90, (_) => _Bit(_rng));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => _c.isCompleted
            ? const SizedBox.shrink()
            : CustomPaint(
                size: Size.infinite,
                painter: _ConfettiPainter(_bits, _c.value),
              ),
      ),
    );
  }
}

class _Bit {
  _Bit(Random r)
    : x = r.nextDouble(),
      delay = r.nextDouble() * 0.35,
      speed = 0.7 + r.nextDouble() * 0.6,
      drift = (r.nextDouble() - 0.5) * 0.25,
      spin = (r.nextDouble() - 0.5) * 14,
      w = 6 + r.nextDouble() * 6,
      color = const [
        EmuColors.purple,
        EmuColors.lavender,
        EmuColors.gold,
        EmuColors.rose,
        EmuColors.emerald,
        EmuColors.coral,
      ][r.nextInt(6)];
  final double x, delay, speed, drift, spin, w;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.bits, this.t);
  final List<_Bit> bits;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    for (final b in bits) {
      final lt = ((t - b.delay) / (1 - b.delay)).clamp(0.0, 1.0);
      if (lt <= 0) continue;
      final y = -20 + lt * b.speed * (size.height + 60);
      final x = (b.x + b.drift * sin(lt * 6)) * size.width;
      p.color = b.color.withValues(alpha: (1 - lt * 0.6));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(lt * b.spin);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: b.w, height: b.w * 0.5),
          const Radius.circular(2),
        ),
        p,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter o) => o.t != t;
}
