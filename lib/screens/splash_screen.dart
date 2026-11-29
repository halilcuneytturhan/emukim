import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import 'home_screen.dart';

/// Siyah zemin; yerel açılış ekranı ve uygulamayla aynı (dikişsiz geçiş).
const kSplashBackground = Color(0xFF0A0A0C);

/// Animasyonlu açılış: logo belirir, slogan daktiloyla yazılır, sonra ana ekran.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.next});

  /// Testlerde değiştirilebilir.
  final Widget? next;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _tagline = 'Bunu kim yazdı?';
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _go();
    });
  }

  void _go() {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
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

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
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
              AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final t = reduce ? 1.0 : _c.value;
                  // logo: 0-0.45 arası büyüyerek belirir
                  final lt = Curves.easeOutBack.transform(
                    (t / 0.45).clamp(0, 1),
                  );
                  final glow = sin((t * pi).clamp(0, pi));
                  // slogan: 0.45-0.85 arası harf harf
                  final tt = ((t - 0.45) / 0.4).clamp(0.0, 1.0);
                  final shown = (_tagline.length * tt).round();
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Opacity(
                          opacity: lt.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: 0.85 + 0.15 * lt,
                            child: Container(
                              width: 200,
                              height: 200,
                              decoration: BoxDecoration(
                                boxShadow: [
                                  BoxShadow(
                                    color: EmuColors.lavender.withValues(
                                      alpha: 0.25 * glow,
                                    ),
                                    blurRadius: 60,
                                    spreadRadius: -10,
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(46),
                                child: Image.asset(
                                  'assets/brand/emukim_logo.png',
                                  semanticLabel: 'EmuKim',
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 24,
                          child: Text(
                            _tagline.substring(0, shown),
                            style: EmuText.tab(
                              EmuColors.lavender,
                              size: 16,
                            ).copyWith(letterSpacing: 1.5),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              // alt kısımda ince yükleme noktaları
              Positioned(
                left: 0,
                right: 0,
                bottom: 48 + MediaQuery.paddingOf(context).bottom,
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 3; i++)
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: EmuColors.lavender.withValues(
                              alpha:
                                  0.3 +
                                  0.7 *
                                      ((sin((_c.value * 3 - i / 3) * 2 * pi) +
                                              1) /
                                          2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
