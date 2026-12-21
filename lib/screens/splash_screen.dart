import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import '../widgets/faces.dart';
import 'home_screen.dart';

/// Yerel açılış ekranı ve uygulama zeminiyle aynı lacivert (dikişsiz geçiş).
const kSplashBackground = EmuColors.paper;

const _rose = Color(0xFFE58BA9);
const _lavender = Color(0xFFB59AF7);
const _cream = Color(0xFFF8E9D4);

/// EMU ailesinin açılış dili (EmuAstro ile aynı sıra): önce EMU harfleri,
/// ardından pembe yay soldan sağa çizilir, en son "KİM" yazısı açılır. Arkada
/// yavaşça dönen "kim?" çarkı ve parıltılar, altta ince yükleme çubuğu.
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
              RepaintBoundary(
                child: CustomPaint(painter: _WheelPainter(_c, w)),
              ),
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
        const SizedBox(height: 36),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: Container(
            width: w * .62,
            height: 3,
            color: Colors.white.withValues(alpha: .12),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: Curves.easeOutCubic.transform(_c.value),
              heightFactor: 1,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [_rose, _lavender]),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Parıltılar ve logonun arkasında silik "kim?" çarkı: 12 dilimde sırayla
/// soru işareti ve "yazıyor…" balonu.
class _WheelPainter extends CustomPainter {
  _WheelPainter(this.t, this.logo) : super(repaint: t);
  final Animation<double> t;
  final double logo;

  // Sabit tohumlu: her açılışta aynı düzen. x, y, yarıçap, faz, pembe mi
  static final _stars = () {
    final r = math.Random(7);
    return List.generate(
      46,
      (_) => (
        r.nextDouble(),
        r.nextDouble(),
        .6 + r.nextDouble() * 1.4,
        r.nextDouble(),
        r.nextDouble() < .25,
      ),
    );
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    final c = Offset(size.width / 2, size.height / 2 - 20);

    final starIn = Curves.easeOut.transform((v / .35).clamp(0.0, 1.0));
    final paint = Paint();
    for (final (x, y, r, phase, pink) in _stars) {
      final tw =
          .35 + .65 * (.5 + .5 * math.sin((v * 3 + phase) * 2 * math.pi));
      final p = Offset(x * size.width, y * size.height);
      final near = ((p - c).distance / (logo * .7)).clamp(.25, 1.0);
      paint.color = (pink ? _rose : Colors.white).withValues(
        alpha: .55 * tw * starIn * near,
      );
      canvas.drawCircle(p, r, paint);
    }

    final wheelIn = Curves.easeOutCubic.transform((v / .5).clamp(0.0, 1.0));
    final rot =
        -math.pi / 6 * (1 - Curves.easeOutCubic.transform(v)) +
        v * math.pi / 40;
    final outer = logo * .93;
    final inner = outer * .84;
    final alpha = .34 * wheelIn;
    final color = _lavender.withValues(alpha: alpha);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(.92 + .08 * wheelIn);
    canvas.rotate(rot);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = color;
    canvas.drawCircle(Offset.zero, outer, line..strokeWidth = 1.1);
    canvas.drawCircle(Offset.zero, inner, line..strokeWidth = .8);
    final q = TextPainter(
      text: TextSpan(
        text: '?',
        style: TextStyle(
          fontFamily: 'Jakarta',
          fontWeight: FontWeight.w800,
          fontSize: logo * .1,
          height: 1,
          color: _rose.withValues(alpha: alpha * 1.7),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final m = (inner + outer) / 2;
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(d * inner, d * outer, line);
      final g = a + math.pi / 12;
      canvas.save();
      canvas.translate(math.cos(g) * m, math.sin(g) * m);
      canvas.rotate(-rot); // işaretler dik kalsın
      if (i.isEven) {
        q.paint(canvas, Offset(-q.width / 2, -q.height / 2));
      } else {
        _bubble(canvas, logo * .05, alpha * 1.7);
      }
      canvas.restore();
    }
    q.dispose();
    canvas.restore();
  }

  void _bubble(Canvas canvas, double s, double alpha) {
    final p = Paint()..color = _lavender.withValues(alpha: alpha);
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: s * 2, height: s * 1.35),
          Radius.circular(s * .5),
        ),
      )
      ..moveTo(-s * .55, s * .5)
      ..lineTo(-s * .6, s * 1.1)
      ..lineTo(0, s * .6)
      ..close();
    canvas.drawPath(body, p);
    p.color = kSplashBackground;
    for (var k = -1; k <= 1; k++) {
      canvas.drawCircle(Offset(k * s * .5, 0), s * .16, p);
    }
  }

  @override
  bool shouldRepaint(_WheelPainter o) => o.logo != logo;
}

/// Logonun altındaki "KİM": geniş aralıklı harfler, iki yanda ince çizgiler.
/// Belirirken harf aralığı hafifçe açılır.
class _KimWord extends StatelessWidget {
  const _KimWord({required this.w, required this.t});
  final double w;
  final double t;

  @override
  Widget build(BuildContext context) {
    Widget rule(bool left) => Container(
      width: w * .17 * t,
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: left
              ? [_rose.withValues(alpha: 0), _rose]
              : [_rose, _rose.withValues(alpha: 0)],
        ),
      ),
    );
    return Align(
      alignment: const Alignment(0, .92),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            rule(true),
            SizedBox(width: w * .05),
            for (final (i, ch) in const ['K', 'İ', 'M'].indexed) ...[
              if (i > 0) SizedBox(width: w * (.06 + .035 * t)),
              Text(
                ch,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: w * .115,
                  color: _cream,
                ),
              ),
            ],
            SizedBox(width: w * .05),
            rule(false),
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
