import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

/// 5x7 nokta matrisli rakamlar (skorlar için gerçek nokta matrisi).
const Map<String, List<String>> _dotFont = {
  '0': ['01110', '10001', '10011', '10101', '11001', '10001', '01110'],
  '1': ['00100', '01100', '00100', '00100', '00100', '00100', '01110'],
  '2': ['01110', '10001', '00001', '00010', '00100', '01000', '11111'],
  '3': ['11110', '00001', '00001', '01110', '00001', '00001', '11110'],
  '4': ['00010', '00110', '01010', '10010', '11111', '00010', '00010'],
  '5': ['11111', '10000', '11110', '00001', '00001', '10001', '01110'],
  '6': ['00110', '01000', '10000', '11110', '10001', '10001', '01110'],
  '7': ['11111', '00001', '00010', '00100', '01000', '01000', '01000'],
  '8': ['01110', '10001', '10001', '01110', '10001', '10001', '01110'],
  '9': ['01110', '10001', '10001', '01111', '00001', '00010', '01100'],
  '+': ['00000', '00100', '00100', '11111', '00100', '00100', '00000'],
  '/': ['00001', '00001', '00010', '00100', '01000', '10000', '10000'],
  ':': ['00000', '00100', '00100', '00000', '00100', '00100', '00000'],
  ' ': ['00000', '00000', '00000', '00000', '00000', '00000', '00000'],
};

class DotMatrixText extends StatelessWidget {
  const DotMatrixText(
    this.text, {
    super.key,
    this.dot = 4,
    this.color = EmuColors.ink,
    this.offAlpha = 0.0,
  });

  final String text;
  final double dot;
  final Color color;
  final double offAlpha;

  @override
  Widget build(BuildContext context) {
    final chars = text.split('').where(_dotFont.containsKey).toList();
    final gap = dot * 0.35;
    final cell = dot + gap;
    final width = chars.isEmpty ? 0.0 : chars.length * 6 * cell - cell;
    return Semantics(
      label: text,
      child: CustomPaint(
        size: Size(width, 7 * cell - gap),
        painter: _DotPainter(chars, dot, cell, color, offAlpha),
      ),
    );
  }
}

class _DotPainter extends CustomPainter {
  _DotPainter(this.chars, this.dot, this.cell, this.color, this.offAlpha);
  final List<String> chars;
  final double dot, cell, offAlpha;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final on = Paint()..color = color;
    final glow = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, dot * 0.7);
    final off = Paint()..color = color.withValues(alpha: offAlpha);
    for (var ci = 0; ci < chars.length; ci++) {
      final rows = _dotFont[chars[ci]]!;
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 5; x++) {
          final c = Offset(
            ci * 6 * cell + x * cell + dot / 2,
            y * cell + dot / 2,
          );
          if (rows[y][x] == '1') {
            canvas.drawCircle(c, dot * 0.6, glow);
            canvas.drawCircle(c, dot / 2, on);
          } else if (offAlpha > 0) {
            canvas.drawCircle(c, dot / 2, off);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter o) =>
      o.chars.join() != chars.join() || o.color != color || o.dot != dot;
}

/// Özgün piksel ikonlar (12x12). '#' = mürekkep, 'o' = vurgu rengi, '.' = boş.
enum PixelGlyph { chat, mask, envelope, phone, crown, lock, eye, spark }

const Map<PixelGlyph, List<String>> _glyphs = {
  PixelGlyph.chat: [
    '............',
    '.##########.',
    '#oooooooooo#',
    '#oooooooooo#',
    '#oo#oo#oo#o#',
    '#oooooooooo#',
    '#oooooooooo#',
    '.####o#####.',
    '....#o#.....',
    '....##......',
    '............',
    '............',
  ],
  PixelGlyph.mask: [
    '............',
    '............',
    '.##########.',
    '#oooooooooo#',
    '#o##oooo##o#',
    '#o##oooo##o#',
    '#oooo##oooo#',
    '.#oo#..#oo#.',
    '..##....##..',
    '............',
    '............',
    '............',
  ],
  PixelGlyph.envelope: [
    '....####....',
    '...#oooo#...',
    '..#oooooo#..',
    '.#oo####oo#.',
    '############',
    '##oooooooo##',
    '#o#oooooo#o#',
    '#oo#oooo#oo#',
    '#ooo####ooo#',
    '#oooooooooo#',
    '############',
    '............',
  ],
  PixelGlyph.phone: [
    '...######...',
    '..#oooooo#..',
    '..#o####o#..',
    '..#o#..#o#..',
    '..#o#..#o#..',
    '..#o#..#o#..',
    '..#o#..#o#..',
    '..#o####o#..',
    '..#oooooo#..',
    '..#ooo#oo#..',
    '..#oooooo#..',
    '...######...',
  ],
  PixelGlyph.crown: [
    '............',
    '#....##....#',
    '##..#oo#..##',
    '#o##oooo##o#',
    '#oooooooooo#',
    '#oo#oooo#oo#',
    '#oooooooooo#',
    '############',
    '#oooooooooo#',
    '############',
    '............',
    '............',
  ],
  PixelGlyph.lock: [
    '....####....',
    '...#....#...',
    '..#......#..',
    '..#......#..',
    '.##########.',
    '.#oooooooo#.',
    '.#oooo#ooo#.',
    '.#ooo###oo#.',
    '.#oooo#ooo#.',
    '.#oooooooo#.',
    '.##########.',
    '............',
  ],
  PixelGlyph.eye: [
    '............',
    '............',
    '....####....',
    '..##oooo##..',
    '.#oo####oo#.',
    '#oo##..##oo#',
    '#oo##..##oo#',
    '.#oo####oo#.',
    '..##oooo##..',
    '....####....',
    '............',
    '............',
  ],
  PixelGlyph.spark: [
    '.....#......',
    '.....#......',
    '....#o#.....',
    '....#o#.....',
    '.###ooo###..',
    '#oooooooooo#',
    '.###ooo###..',
    '....#o#.....',
    '....#o#.....',
    '.....#......',
    '.....#......',
    '............',
  ],
};

class PixelIcon extends StatelessWidget {
  const PixelIcon(
    this.glyph, {
    super.key,
    this.size = 28,
    this.ink = EmuColors.ink,
    this.fill = EmuColors.lavender,
  });

  final PixelGlyph glyph;
  final double size;
  final Color ink;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _PixelPainter(_glyphs[glyph]!, ink, fill),
    );
  }
}

class _PixelPainter extends CustomPainter {
  _PixelPainter(this.rows, this.ink, this.fill);
  final List<String> rows;
  final Color ink, fill;

  @override
  void paint(Canvas canvas, Size size) {
    final px = size.width / 12;
    final a = Paint()..color = ink;
    final b = Paint()..color = fill;
    for (var y = 0; y < rows.length; y++) {
      for (var x = 0; x < rows[y].length; x++) {
        final ch = rows[y][x];
        if (ch == '.') continue;
        canvas.drawRect(
          Rect.fromLTWH(x * px, y * px, px + 0.3, px + 0.3),
          ch == '#' ? a : b,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PixelPainter o) =>
      o.rows != rows || o.ink != ink || o.fill != fill;
}
