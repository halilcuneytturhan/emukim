import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

/// Oyunun kendi işaretleri: linol baskı gibi dolgun, köşeli çizimler.
enum Glyph {
  add,
  close,
  paste,
  pencil,
  flag,
  share,
  play,
  film,
  shield,
  hourglass,
  undo,
  sound,
  mute,
  offline,
  star,
  crown,
  question,
  balloon,
  eye,
}

/// Kart grupları: kupa ya da maça yerine bu oyunun dört işareti.
const kSuits = [Glyph.balloon, Glyph.pencil, Glyph.eye, Glyph.star];

class EmuIcon extends StatelessWidget {
  const EmuIcon(this.glyph, {super.key, this.size = 24, this.color});
  final Glyph glyph;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(
      glyph,
      color ??
          IconTheme.of(context).color ??
          DefaultTextStyle.of(context).style.color ??
          EmuColors.ink,
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.g, this.color);
  final Glyph g;
  final Color color;

  static Path _poly(List<double> p) {
    final o = Path()..moveTo(p[0], p[1]);
    for (var i = 2; i < p.length; i += 2) {
      o.lineTo(p[i], p[i + 1]);
    }
    return o..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 24);
    final f = Paint()..color = color;
    final s = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.butt;
    void fill(List<double> p) => canvas.drawPath(_poly(p), f);
    void line(List<double> p) {
      final o = Path()..moveTo(p[0], p[1]);
      for (var i = 2; i < p.length; i += 2) {
        o.lineTo(p[i], p[i + 1]);
      }
      canvas.drawPath(o, s);
    }

    Path cut(Path a, Path b) => Path.combine(PathOperation.difference, a, b);

    switch (g) {
      case Glyph.add:
        fill([
          10.2, 3.4, 14, 3, 13.8, 10.1, 21, 10, 20.6, 13.9, 13.9, 13.8, //
          13.8, 21, 10, 20.6, 10.2, 13.9, 3, 14, 3.4, 10.2, 10.1, 10.1,
        ]);
      case Glyph.close:
        fill([
          5.6, 3.4, 12, 9.4, 18.6, 3.6, 20.6, 5.8, 14.6, 12, 20.4, 18.5, //
          18.2, 20.6, 12, 14.7, 5.6, 20.5, 3.5, 18.3, 9.4, 12, 3.4, 5.7,
        ]);
      case Glyph.paste:
        canvas.drawPath(
          cut(
            _poly([4, 4.5, 20, 4, 20.4, 22, 3.8, 21.6]),
            _poly([6.6, 7.6, 17.4, 7.4, 17.7, 19.4, 6.5, 19.2]),
          ),
          f,
        );
        fill([8.4, 2, 15.8, 2, 16.4, 7.4, 7.8, 7.4]);
        line([8.6, 11.6, 15.6, 11.4]);
        line([8.6, 15.8, 13.4, 15.7]);
      case Glyph.pencil:
        fill([15.2, 2.6, 21.4, 8.6, 19, 11, 13, 4.9]);
        fill([11.8, 6.2, 17.8, 12.2, 8.6, 21, 2.4, 21.8, 3, 15.4]);
      case Glyph.flag:
        fill([4, 2.4, 6.8, 2.2, 7, 22, 4.2, 22]);
        fill([8, 3.4, 20.8, 3.8, 17, 8.8, 20.6, 14, 8, 14.2]);
      case Glyph.share:
        fill([
          12, 1.8, 17.8, 8.2, 13.5, 8, 13.6, 15.4, 10.4, 15.4, 10.5, 8, //
          6.2, 8.2,
        ]);
        line([
          7.6, 11.2, 4.2, 11.2, 4.4, 20.8, 19.6, 20.8, 19.8, 11.2, //
          16.4, 11.2,
        ]);
      case Glyph.play:
        fill([5.4, 2.6, 21.2, 11.8, 5.8, 21.6]);
      case Glyph.film:
        canvas.drawPath(
          cut(
            _poly([2.4, 4.6, 21.4, 4.2, 21.8, 19.6, 2.2, 19.8]),
            _poly([9.2, 7.8, 16.4, 12, 9.4, 16.4]),
          ),
          f,
        );
      case Glyph.shield:
        canvas.drawPath(
          cut(
            _poly([12, 1.8, 20.6, 4.8, 19.8, 14, 12, 22.4, 4.2, 14, 3.4, 4.8]),
            _poly([12, 5, 17.6, 7, 17, 12.9, 12, 18.6]),
          ),
          f,
        );
      case Glyph.hourglass:
        fill([4.6, 2, 19.4, 2, 19.2, 5, 4.8, 5]);
        fill([4.8, 19, 19.2, 19, 19.4, 22, 4.6, 22]);
        fill([6.4, 5.8, 17.6, 5.8, 13, 12, 17.6, 18.2, 6.4, 18.2, 11, 12]);
      case Glyph.undo:
        fill([9.4, 2.6, 9.6, 13, 2.2, 8]);
        canvas.drawPath(
          Path()
            ..moveTo(8.4, 7.8)
            ..lineTo(14, 7.8)
            ..arcToPoint(
              const Offset(14, 19.4),
              radius: const Radius.circular(5.8),
            )
            ..lineTo(6, 19.4),
          s..strokeWidth = 3,
        );
      case Glyph.sound:
      case Glyph.mute:
        fill([2.4, 8.4, 6.6, 8.2, 12.6, 3, 12.6, 21, 6.6, 15.8, 2.4, 15.6]);
        if (g == Glyph.mute) {
          line([15.4, 8.6, 21.6, 15.4]);
          line([21.6, 8.6, 15.4, 15.4]);
        } else {
          line([15.6, 8.4, 17.2, 12, 15.6, 15.6]);
          line([18.6, 5.2, 21.4, 12, 18.6, 18.8]);
        }
      case Glyph.offline:
        fill([10.4, 2.6, 13.8, 2.4, 13.2, 14.6, 10.8, 14.6]);
        fill([10.4, 17.4, 13.7, 17.2, 13.8, 20.8, 10.3, 20.9]);
      case Glyph.star:
        fill([
          for (var i = 0; i < 10; i++) ...[
            12 + cos(i * pi / 5 - pi / 2) * (i.isEven ? 11 : 4.9),
            12.6 + sin(i * pi / 5 - pi / 2) * (i.isEven ? 11 : 4.9),
          ],
        ]);
      case Glyph.crown:
        fill([
          1.4, 6.2, 7, 11.4, 12, 3, 17, 11.4, 22.6, 6.2, 20.6, 17, //
          3.4, 17,
        ]);
        fill([3.6, 18.6, 20.4, 18.6, 20.6, 21.6, 3.4, 21.6]);
      case Glyph.question:
        final t = TextPainter(
          text: TextSpan(
            text: '?',
            style: TextStyle(
              fontFamily: kDisplay,
              fontWeight: FontWeight.w900,
              fontSize: 27,
              height: 1,
              color: color,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        t.paint(canvas, Offset(12 - t.width / 2, 12 - t.height / 2));
        t.dispose();
      case Glyph.balloon:
        fill([
          2, 3.4, 22, 3, 21.6, 16.6, 11.4, 16.4, 5.4, 22, 6.2, 16.6, //
          2.4, 16.8,
        ]);
      case Glyph.eye:
        canvas.drawPath(
          cut(
            Path()
              ..moveTo(.8, 12)
              ..quadraticBezierTo(12, .4, 23.2, 12)
              ..quadraticBezierTo(12, 23.6, .8, 12)
              ..close(),
            Path()..addOval(
              Rect.fromCircle(center: const Offset(12, 12), radius: 4.6),
            ),
          ),
          f,
        );
        canvas.drawCircle(const Offset(12, 12), 2.2, f);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter o) => o.g != g || o.color != color;
}
