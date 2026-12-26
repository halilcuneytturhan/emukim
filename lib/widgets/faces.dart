import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import 'glyphs.dart';
import 'surfaces.dart';

/// Oyuncuların karakterleri (özgün 3B çizim, assets/faces; kaynak:
/// tool/render_faces.py).
const kFaceNames = [
  'Kedi',
  'Tilki',
  'Panda',
  'Kurbağa',
  'Tavşan',
  'Ayı',
  'Köpek',
  'Aslan',
  'Koala',
  'Penguen',
  'Maymun',
  'Baykuş',
];
const _files = [
  'kedi',
  'tilki',
  'panda',
  'kurbaga',
  'tavsan',
  'ayi',
  'kopek',
  'aslan',
  'koala',
  'penguen',
  'maymun',
  'baykus',
];

/// Her hayvanın kartı tek mürekkeple basılır.
const _inks = [
  EmuColors.plum,
  EmuColors.red,
  EmuColors.blue,
  EmuColors.green,
  EmuColors.ochre,
];
Color _ink(int face) => _inks[face % _inks.length];

/// Resimlerin en/boy oranı.
const _ratio = 740 / 900;

/// Resimleri önden yükler; ekranlar boş karoyla açılmasın.
void precacheFaces(BuildContext context) {
  precacheImage(const AssetImage('assets/doku/cuha.png'), context);
  for (final f in _files) {
    precacheImage(AssetImage('assets/faces/$f.webp'), context);
  }
}

class FaceImage extends StatelessWidget {
  const FaceImage(this.face, {super.key});
  final int face;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/faces/${_files[face % _files.length]}.webp',
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}

/// Oyuncu kartı: köşede hayvanın baş harfi ve grubu, ortada resmi, altında adı.
class FaceTile extends StatelessWidget {
  const FaceTile({
    super.key,
    required this.face,
    this.name,
    this.note,
    this.onTap,
    this.dim = false,
    this.badge,
    this.unnamed = false,
    this.rays = false,
  });
  final int face;
  final String? name;

  /// Tek başına sahnedeyken arkasındaki ışınlar döner.
  final bool rays;

  /// Henüz isim yazılmamış: noktalı çizgi ve kalem.
  final bool unnamed;

  /// İsmin altındaki kısa bilgi (puan).
  final String? note;
  final VoidCallback? onTap;

  /// Soluk ve dokunulmaz (kullanılmış isim, çevrimdışı oyuncu).
  final bool dim;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final ink = _ink(face);
    final suit = kSuits[face % kSuits.length];
    final letter = kFaceNames[face % kFaceNames.length][0];
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: dim ? 0.3 : 1,
      child: Pressable(
        onTap: onTap,
        depth: 3,
        radius: 9,
        edge: EmuColors.stockEdge,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth, h = c.maxHeight;
            final index = (min(w, h) * 0.15).clamp(13.0, 40.0);
            final nameSize = min(w * 0.15, h * 0.12).clamp(14.0, 27.0);
            Widget panel(double turn) => CustomPaint(
              painter: RaysPainter(
                turn: turn,
                color: ink.withValues(alpha: 0.17),
              ),
            );
            return Container(
              padding: const EdgeInsets.all(5),
              decoration: stockBox(shadow: false),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      clipBehavior: Clip.hardEdge,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(5),
                      ),
                      foregroundDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: ink, width: 1.6),
                      ),
                      child: LayoutBuilder(
                        builder: (context, p) {
                          final pw = p.maxWidth, ph = p.maxHeight;
                          // dar ve uzun kartta omuzlar kenardan taşar
                          final fit = pw / _ratio;
                          final ih = min(ph * 0.94, max(fit, ph * 0.72));
                          return Stack(
                            children: [
                              Positioned.fill(
                                child: rays
                                    ? Loop(
                                        seconds: 40,
                                        builder: (t, _) => panel(t),
                                      )
                                    : panel(0),
                              ),
                              Positioned(
                                bottom: 0,
                                left: (pw - ih * _ratio) / 2,
                                width: ih * _ratio,
                                height: ih,
                                child: Breathing(
                                  phase: face / _files.length,
                                  child: FaceImage(face),
                                ),
                              ),
                              Positioned(
                                left: index * .35,
                                top: index * .22,
                                child: CornerIndex(
                                  letter,
                                  suit,
                                  color: ink,
                                  size: index,
                                ),
                              ),
                              if (badge != null)
                                Positioned(top: 4, right: 4, child: badge!),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  if (name != null)
                    CardName(
                      name!,
                      note: note,
                      unnamed: unnamed,
                      size: nameSize,
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Sığmazsa biraz küçülür, hâlâ sığmazsa "…" ile kısalır: hep okunur kalır.
class ShrinkName extends StatelessWidget {
  const ShrinkName(this.name, {super.key, required this.style});
  final String name;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => FittedBox(
      fit: BoxFit.scaleDown,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: c.maxWidth / 0.75),
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    ),
  );
}

/// Oyuncunun adı: kartın altına basılı.
class CardName extends StatelessWidget {
  const CardName(
    this.name, {
    super.key,
    this.note,
    this.size = 19,
    this.unnamed = false,
  });
  final String name;
  final String? note;
  final double size;
  final bool unnamed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(3, size * 0.26, 3, size * 0.1),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (unnamed) ...[
              EmuIcon(Glyph.pencil, size: size * 0.8, color: EmuColors.pencil),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: ShrinkName(
                name,
                style: unnamed
                    ? TextStyle(
                        fontSize: size,
                        height: 1.25,
                        fontWeight: FontWeight.w500,
                        color: EmuColors.pencil,
                        decoration: TextDecoration.underline,
                        decorationStyle: TextDecorationStyle.dotted,
                        decorationColor: EmuColors.pencil,
                      )
                    : TextStyle(
                        fontFamily: kDisplay,
                        fontSize: size * .94,
                        height: 1.33,
                        fontWeight: FontWeight.w900,
                        color: EmuColors.inkDark,
                      ),
              ),
            ),
          ],
        ),
        if (note != null)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              note!,
              style: TextStyle(
                fontSize: size * 0.8,
                height: 1.1,
                fontWeight: FontWeight.w700,
                color: EmuColors.pencil,
              ),
            ),
          ),
      ],
    ),
  );
}

/// Yana kayan hayvan seçici.
class FacePicker extends StatefulWidget {
  const FacePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.taken = const {},
  });
  final int value;
  final ValueChanged<int> onChanged;

  /// Başkalarının seçtiği hayvanlar.
  final Set<int> taken;
  @override
  State<FacePicker> createState() => _FacePickerState();
}

class _FacePickerState extends State<FacePicker> {
  static const _step = 66.0;
  late final _scroll = ScrollController(
    initialScrollOffset: max(0, (widget.value - 2) * _step),
  );

  @override
  void didUpdateWidget(FacePicker old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    // ölçüler ancak yerleşimden sonra bellidir
    WidgetsBinding.instance.addPostFrameCallback((_) => _showSelected());
  }

  void _showSelected() {
    if (!mounted || !_scroll.hasClients) return;
    final p = _scroll.position;
    if (!p.hasContentDimensions) return;
    final left = widget.value * _step;
    if (left < p.pixels || left + _step > p.pixels + p.viewportDimension) {
      _scroll.jumpTo(
        (left - 2 * _step).clamp(0.0, p.maxScrollExtent).toDouble(),
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 64,
    child: ListView.builder(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      itemExtent: _step,
      itemCount: kFaceNames.length,
      itemBuilder: (context, i) {
        final taken = widget.taken.contains(i) && i != widget.value;
        return Semantics(
          label: kFaceNames[i],
          selected: i == widget.value,
          child: Pressable(
            onTap: taken ? null : () => widget.onChanged(i),
            child: Center(
              // seçilen kart desteden yukarı çekilir
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                offset: Offset(0, i == widget.value ? -0.08 : 0.06),
                child: Opacity(
                  opacity: taken ? 0.25 : 1,
                  child: FaceAvatar(i, size: 54, picked: i == widget.value),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Karakter, boyu puana göre yükselen kart destesinin üstünde durur.
class PodiumColumn extends StatelessWidget {
  const PodiumColumn({
    super.key,
    required this.face,
    required this.name,
    required this.points,
    required this.share,
    this.gained = 0,
  });
  final int face;
  final String name;
  final int points;

  /// Bu turda kazanılan.
  final int gained;

  /// 0–1: en yüksek puana oranı.
  final double share;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final figure = min(c.maxWidth / _ratio, c.maxHeight * 0.45);
        final room = c.maxHeight - figure;
        return Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SizedBox(
              height: figure,
              child: Breathing(
                phase: face / _files.length,
                child: FaceImage(face),
              ),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 0.4 + 0.6 * share),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, t, child) =>
                  SizedBox(height: room * t, child: child),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
                alignment: Alignment.topCenter,
                decoration: stockBox(radius: 6),
                foregroundDecoration: const _DeckEdge(),
                child: OnStock(
                  child: SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: StarPoints(points, size: 36),
                        ),
                        ShrinkName(
                          name,
                          style: const TextStyle(
                            fontFamily: kDisplay,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (gained > 0) ...[
                          const SizedBox(height: 8),
                          PopIn(
                            delay: 0.45,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: GainStamp(gained),
                            ),
                          ),
                        ],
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
}

/// Üst üste duran kartların kenar çizgileri.
class _DeckEdge extends Decoration {
  const _DeckEdge();
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _DeckEdgePainter();
}

class _DeckEdgePainter extends BoxPainter {
  /// Puan ve ismin durduğu en üstteki kart.
  static const _front = 122.0;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    final size = cfg.size!;
    final p = Paint()..strokeWidth = 1.2;
    for (var y = _front; y < size.height - 4; y += 5) {
      p.color = EmuColors.pencil.withValues(alpha: y == _front ? .7 : .38);
      canvas.drawLine(offset + Offset(0, y), offset + Offset(size.width, y), p);
    }
  }
}

/// Sürekli hareketler (nefes, ışın). Testler ve "hareketi azalt" kapatır.
abstract final class Motion {
  static bool enabled = true;
}

/// 0–1 arası sonsuz döngü.
class Loop extends StatefulWidget {
  const Loop({
    super.key,
    required this.seconds,
    required this.builder,
    this.child,
  });
  final double seconds;
  final Widget Function(double t, Widget? child) builder;
  final Widget? child;
  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (widget.seconds * 1000).round()),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = Motion.enabled && !MediaQuery.disableAnimationsOf(context);
    if (on && !_c.isAnimating) _c.repeat();
    if (!on) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, child) => widget.builder(_c.value, child),
      child: widget.child,
    ),
  );
}

/// Karakter nefes alır: ayağı yerde, hafifçe esner ve sallanır.
class Breathing extends StatelessWidget {
  const Breathing({super.key, required this.child, this.phase = 0});
  final Widget child;
  final double phase;

  @override
  Widget build(BuildContext context) => Loop(
    seconds: 5.2,
    builder: (t, child) {
      final a = (t + phase) * 2 * pi;
      final breath = sin(a * 2) * 0.014;
      return Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.identity()
          ..rotateZ(sin(a) * 0.022)
          ..scaleByDouble(1 - breath * 0.6, 1 + breath, 1, 1),
        child: child,
      );
    },
    child: child,
  );
}

/// Küçükten büyüyerek yerine oturur. [delay]: sürenin ne kadarı beklenir.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child, this.delay = 0});
  final Widget child;
  final double delay;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: (420 / (1 - delay)).round()),
    curve: Interval(delay, 1, curve: Curves.easeOutBack),
    builder: (_, t, child) => Transform.scale(scale: t, child: child),
    child: child,
  );
}

/// Puan: basılı yıldız ve sayı.
class StarPoints extends StatelessWidget {
  const StarPoints(this.points, {super.key, this.size = 22});
  final int points;
  final double size;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      EmuIcon(Glyph.star, size: size * .84, color: EmuColors.mustard),
      SizedBox(width: size * 0.18),
      Text(
        '$points',
        style: TextStyle(
          fontFamily: kDisplay,
          fontSize: size,
          height: 1.2,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );
}

/// Bu turda kazanılan puan: kırmızı lastik damga.
class GainStamp extends StatelessWidget {
  const GainStamp(this.points, {super.key});
  final int points;
  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -0.14,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: EmuColors.red, width: 2.2),
      ),
      child: Text(
        '+$points',
        style: const TextStyle(
          fontFamily: kDisplay,
          fontSize: 16,
          height: 1.4,
          fontWeight: FontWeight.w900,
          color: EmuColors.red,
        ),
      ),
    ),
  );
}

/// Vesikalık gibi küçük kart.
class FaceAvatar extends StatelessWidget {
  const FaceAvatar(
    this.face, {
    super.key,
    this.size = 52,
    this.badge,
    this.picked = false,
  });
  final int face;
  final double size;
  final Widget? badge;
  final bool picked;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Container(
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              color: Color.lerp(EmuColors.stock, _ink(face), 0.16),
              borderRadius: BorderRadius.circular(5),
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: picked ? EmuColors.red : _ink(face),
                width: picked ? 3.5 : 1.5,
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: size * 0.05,
                  height: size / _ratio,
                  child: FaceImage(face),
                ),
              ],
            ),
          ),
        ),
        if (badge != null) Positioned(right: -5, bottom: -5, child: badge!),
      ],
    ),
  );
}

/// Dokunma alanı. [depth] verilirse kalın bir oyun tuşu gibi durur ve basınca
/// iner; verilmezse hafifçe küçülür.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.depth = 0,
    this.edge = Colors.black,
    this.radius = 9,
    this.ticket = false,
  });
  final Widget child;
  final VoidCallback? onTap;

  /// Köşeleri içe oyuk tuş.
  final bool ticket;

  /// Alt kenarın kalınlığı ve rengi.
  final double depth;
  final Color edge;
  final double radius;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    return Semantics(
      button: on,
      enabled: on ? true : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: on ? (_) => _set(true) : null,
        onTapUp: on ? (_) => _set(false) : null,
        onTapCancel: on ? () => _set(false) : null,
        child: widget.depth > 0
            ? _key()
            : AnimatedScale(
                scale: _down ? 0.965 : 1,
                duration: const Duration(milliseconds: 130),
                curve: Curves.easeOut,
                child: widget.child,
              ),
      ),
    );
  }

  Widget _key() => Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        top: widget.depth * 2,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: widget.edge,
            shape: widget.ticket
                ? const TicketBorder()
                : RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(widget.radius),
                  ),
            shadows: kCardShadow,
          ),
        ),
      ),
      Padding(
        padding: EdgeInsets.only(bottom: widget.depth),
        child: AnimatedContainer(
          duration: Duration(milliseconds: _down ? 50 : 140),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(
            0,
            _down ? widget.depth - 1 : 0,
            0,
          ),
          child: widget.child,
        ),
      ),
    ],
  );
}

/// Karoları alanı boşluksuz dolduracak satırlara dizer.
class FillGrid extends StatelessWidget {
  const FillGrid({super.key, required this.children, this.columns});
  final List<Widget> children;
  final int? columns;

  @override
  Widget build(BuildContext context) {
    const gap = 12.0;
    final n = children.length;
    final cols = columns ?? (n <= 3 ? max(1, n) : (n == 4 ? 2 : 3));
    return Column(
      children: [
        for (var i = 0; i < n; i += cols) ...[
          if (i > 0) const SizedBox(height: gap),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < min(i + cols, n); j++) ...[
                  if (j > i) const SizedBox(width: gap),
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
    this.max = 30,
    this.min = 14,
    this.color,
    this.weight = FontWeight.w700,
    this.font,
  });
  final String text;
  final double max;
  final double min;

  /// Verilmezse çevrenin yazı rengi (çuhada açık, kartonda koyu).
  final Color? color;
  final FontWeight weight;

  /// [kDisplay] ya da [kHand].
  final String? font;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        height: font == kHand ? 1.35 : 1.22,
        fontFamily: font,
        fontWeight: font == kDisplay
            ? FontWeight.w900
            : font == kHand
            ? FontWeight.w400
            : weight,
        color: color,
      ),
    );
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, c) {
        bool fits(double size) {
          final tp = TextPainter(
            text: TextSpan(
              text: text,
              style: base.copyWith(fontSize: size),
            ),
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
