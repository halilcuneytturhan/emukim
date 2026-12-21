import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

/// Oyuncuların hayvan resimleri (özgün çizim, assets/faces).
const kFaceNames = ['Kedi', 'Tilki', 'Panda', 'Kurbağa', 'Tavşan', 'Ayı'];
const _files = ['kedi', 'tilki', 'panda', 'kurbaga', 'tavsan', 'ayi'];
const kFaceColors = [
  Color(0xFF5B8DEF),
  Color(0xFF2FB8A6),
  Color(0xFFF2709C),
  Color(0xFFF5C24B),
  Color(0xFF8E6CF0),
  Color(0xFF7CC95B),
];

Color faceColor(int face) => kFaceColors[face % kFaceColors.length];

/// Resimleri önden yükler; ekranlar boş karoyla açılmasın.
void precacheFaces(BuildContext context) {
  for (final f in _files) {
    precacheImage(AssetImage('assets/faces/$f.png'), context);
  }
}

class FaceImage extends StatelessWidget {
  const FaceImage(this.face, {super.key});
  final int face;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/faces/${_files[face % _files.length]}.png',
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}

/// Verilen alanı dolduran renkli karo: kocaman resim, altında isim.
class FaceTile extends StatelessWidget {
  const FaceTile({
    super.key,
    required this.face,
    this.name,
    this.onTap,
    this.dim = false,
    this.badge,
  });
  final int face;
  final String? name;
  final VoidCallback? onTap;

  /// Soluk ve dokunulmaz (kullanılmış isim, çevrimdışı oyuncu).
  final bool dim;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: dim ? 0.22 : 1,
      child: Semantics(
        button: onTap != null,
        child: Material(
          color: faceColor(face),
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      children: [
                        Expanded(child: Center(child: FaceImage(face))),
                        if (name != null)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              name!,
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 24,
                                height: 1.25,
                                fontWeight: FontWeight.w800,
                                color: EmuColors.inkDark,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (badge != null) Positioned(top: 4, right: 4, child: badge!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Karoları alanı boşluksuz dolduracak satırlara dizer.
class FillGrid extends StatelessWidget {
  const FillGrid({super.key, required this.children, this.columns});
  final List<Widget> children;
  final int? columns;

  @override
  Widget build(BuildContext context) {
    final n = children.length;
    final cols = columns ?? (n <= 3 ? max(1, n) : (n == 4 ? 2 : 3));
    return Column(
      children: [
        for (var i = 0; i < n; i += cols) ...[
          if (i > 0) const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < min(i + cols, n); j++) ...[
                  if (j > i) const SizedBox(width: 10),
                  Expanded(child: children[j]),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Alanına sığan en büyük boyda yazı.
class AutoText extends StatelessWidget {
  const AutoText(
    this.text, {
    super.key,
    this.max = 46,
    this.min = 15,
    this.color = EmuColors.ink,
  });
  final String text;
  final double max;
  final double min;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        height: 1.2,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: color,
      ),
    );
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, c) {
        bool fits(double size) {
          final style = base.copyWith(fontSize: size);
          final tp = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            textScaler: scaler,
          )..layout(maxWidth: c.maxWidth);
          // kelime ortasından bölünmesin
          final ok =
              tp.height <= c.maxHeight &&
              tp.minIntrinsicWidth <= c.maxWidth + 0.5;
          tp.dispose();
          return ok;
        }

        var size = max;
        while (size > min && !fits(size)) {
          size -= 1;
        }
        return Center(
          child: SingleChildScrollView(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: base.copyWith(fontSize: size),
            ),
          ),
        );
      },
    );
  }
}

/// Düz renkli, yuvarlak köşeli büyük kart.
class BigCard extends StatelessWidget {
  const BigCard({
    super.key,
    required this.child,
    this.color = EmuColors.surface,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(32),
    ),
    child: child,
  );
}
