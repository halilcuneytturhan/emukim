import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import '../widgets/faces.dart';
import 'home_screen.dart';

/// Yerel açılış ekranıyla ve logoyla aynı lacivert (dikişsiz geçiş).
const kSplashBackground = EmuColors.navy;

const _rose = Color(0xFFE58BA9);
const _cream = Color(0xFFF8E9D4);

/// EMU ailesinin açılış dili (EmuAstro ile aynı sıra): önce EMU harfleri,
/// ardından pembe yay soldan sağa çizilir, en son "KİM" yazısı açılır. Arkada
/// yelpaze gibi açılan kartlar, altta ince yükleme çubuğu.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.next});

  /// Testlerde değiştirilebilir.
  final Widget? next;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _started = false;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _go();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    for (final a in ['emu', 'arc']) {
      precacheImage(AssetImage('assets/brand/layer_$a.png'), context);
    }
    precacheFaces(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _go());
    } else {
      _c.forward();
    }
  }

  void _go() {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (_, _, _) => widget.next ?? const HomeScreen(),
        transitionsBuilder: (_, a, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _phase(double s, double e, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((_c.value - s) / (e - s)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final w = (MediaQuery.sizeOf(context).shortestSide * 0.52).clamp(
      150.0,
      260.0,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: kSplashBackground,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _go, // dokununca beklemeden geç
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(child: CustomPaint(painter: _FanPainter(_c, w))),
              Center(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) => _logo(w),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _logo(double w) {
    final emu = _phase(0, .32);
    final arc = _phase(.26, .66, Curves.easeInOutCubic);
    final word = _phase(.6, .84);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: w,
          height: w * 897 / 900,
          child: Semantics(
            label: 'EmuKim',
            image: true,
            excludeSemantics: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: emu,
                  child: Transform.scale(
                    scale: .94 + .06 * emu,
                    child: Image.asset('assets/brand/layer_emu.png'),
                  ),
                ),
                ClipRect(
                  clipper: _Wipe(arc),
                  child: Image.asset('assets/brand/layer_arc.png'),
                ),
                Opacity(
                  opacity: word,
                  child: Transform.translate(
                    offset: Offset(0, 10 * (1 - word)),
                    child: _KimWord(w: w, t: word),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ClipRect(
          child: Container(
            width: w * .62,
            height: 3,
            color: Colors.white.withValues(alpha: .12),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: Curves.easeOutCubic.transform(_c.value),
              heightFactor: 1,
              child: const ColoredBox(color: _cream),
            ),
          ),
        ),
      ],
    );
  }
}

/// Logonun arkasında, masaya yelpaze gibi açılan kart sırtları.
class _FanPainter extends CustomPainter {
  _FanPainter(this.t, this.logo) : super(repaint: t);
  final Animation<double> t;
  final double logo;

  @override
  void paint(Canvas canvas, Size size) {
    final open = Curves.easeInOutCubic.transform(
      (t.value / .7).clamp(0.0, 1.0),
    );
    final c = Offset(size.width / 2, size.height / 2 - 20);
    final w = logo * .44, h = w * 1.42, r = logo * .72;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = _cream.withValues(alpha: .34);
    final face = Paint()..color = kSplashBackground;
    final net = Paint()
      ..strokeWidth = 1
      ..color = _cream.withValues(alpha: .13);
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / n * open;
      canvas
        ..save()
        ..translate(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r)
        ..rotate(a + math.pi / 2 + .22);
      final box = Rect.fromCenter(center: Offset.zero, width: w, height: h);
      final rr = RRect.fromRectAndRadius(box, Radius.circular(w * .1));
      final inner = box.deflate(w * .1);
      canvas
        ..drawRRect(rr, face)
        ..drawRRect(rr, edge)
        ..drawRect(inner, net..style = PaintingStyle.stroke)
        ..clipRect(inner);
      final step = w * .16;
      for (var x = -h; x < w; x += step) {
        final l = inner.left + x;
        canvas
          ..drawLine(Offset(l, inner.top), Offset(l + h, inner.top + h), net)
          ..drawLine(Offset(l, inner.top + h), Offset(l + h, inner.top), net);
      }
      canvas.restore();
    }
    // logonun durduğu boş masa
    canvas.drawCircle(c, logo * .66, face);
  }

  @override
  bool shouldRepaint(_FanPainter o) => o.logo != logo;
}

/// Logonun altındaki "KİM": geniş aralıklı harfler, iki yanda ince çizgiler.
/// Belirirken harf aralığı hafifçe açılır.
class _KimWord extends StatelessWidget {
  const _KimWord({required this.w, required this.t});
  final double w;
  final double t;

  @override
  Widget build(BuildContext context) {
    Widget rule() => Container(width: w * .17 * t, height: 1, color: _rose);
    return Align(
      alignment: const Alignment(0, .92),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            rule(),
            SizedBox(width: w * .05),
            for (final (i, ch) in const ['K', 'İ', 'M'].indexed) ...[
              if (i > 0) SizedBox(width: w * (.06 + .035 * t)),
              Text(
                ch,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontFamily: kDisplay,
                  fontWeight: FontWeight.w900,
                  fontSize: w * .115,
                  color: _cream,
                ),
              ),
            ],
            SizedBox(width: w * .05),
            rule(),
          ],
        ),
      ),
    );
  }
}

class _Wipe extends CustomClipper<Rect> {
  _Wipe(this.t);
  final double t;
  @override
  Rect getClip(Size s) => Rect.fromLTWH(0, 0, s.width * t, s.height);
  @override
  bool shouldReclip(_Wipe o) => o.t != t;
}
