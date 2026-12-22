import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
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
const _hues = [
  Color(0xFF7A66C4),
  Color(0xFF3E8F8C),
  Color(0xFFC56B8C),
  Color(0xFFC79A48),
  Color(0xFF9C86E0),
  Color(0xFF4F75BA),
  Color(0xFFB9554C),
  Color(0xFF4A8F7C),
  Color(0xFFCF9149),
  Color(0xFF6FA3D0),
  Color(0xFF6B9C5A),
  Color(0xFF6466B0),
];

/// Resimlerin en/boy oranı.
const _ratio = 740 / 900;

/// Resimleri önden yükler; ekranlar boş karoyla açılmasın.
void precacheFaces(BuildContext context) {
  for (final f in [..._files, 'soru', 'tac', 'yildiz', 'baslik']) {
    precacheImage(AssetImage('assets/faces/$f.webp'), context);
  }
}

class ClayImage extends StatelessWidget {
  const ClayImage(this.file, {super.key});
  const ClayImage.question({super.key}) : file = 'soru';
  const ClayImage.crown({super.key}) : file = 'tac';
  const ClayImage.star({super.key}) : file = 'yildiz';
  const ClayImage.title({super.key}) : file = 'baslik';
  final String file;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/faces/$file.webp',
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}

BoxDecoration _tone(
  int face, {
  bool circle = false,
  Alignment center = const Alignment(0, -0.05),
  double glow = 0.95,
}) {
  final hue = _hues[face % _hues.length];
  return BoxDecoration(
    shape: circle ? BoxShape.circle : BoxShape.rectangle,
    borderRadius: circle ? null : BorderRadius.circular(30),
    border: Border.all(
      width: circle ? 1 : 2,
      color: Colors.white.withValues(alpha: circle ? 0.14 : 0.22),
    ),
    // karakterin arkasında kendi renginde ışık
    gradient: RadialGradient(
      center: center,
      radius: glow,
      colors: [
        Color.lerp(hue, Colors.white, 0.10)!,
        Color.lerp(hue, EmuColors.paper, 0.45)!,
        Color.lerp(hue, EmuColors.paper, 0.72)!,
      ],
      stops: const [0, 0.62, 1],
    ),
  );
}

/// Verilen alanı dolduran karo: alt kenardan yükselen karakter ve ismi.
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

  /// Tek başına sahnedeyken arkasında dönen ışınlar.
  final bool rays;

  /// Henüz isim yazılmamış: krem etiket yerine kalemli, soluk etiket.
  final bool unnamed;

  /// İsmin altındaki kısa bilgi (puan).
  final String? note;
  final VoidCallback? onTap;

  /// Soluk ve dokunulmaz (kullanılmış isim, çevrimdışı oyuncu).
  final bool dim;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: dim ? 0.25 : 1,
      child: Pressable(
        onTap: onTap,
        depth: 7,
        edge: Color.lerp(_hues[face % _hues.length], Colors.black, 0.52)!,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth, h = c.maxHeight;
            // dar ve uzun karoda karakter biraz büyür, omuzları kırpılır
            final fit = w / _ratio;
            // isim etiketi yüzü kapatmasın diye karakter biraz yukarıda
            final lift = name == null ? 0.0 : min(26.0, h * 0.10);
            final ih = min(
              h * 0.96 - lift,
              max(fit, min(h * 0.80, fit * 1.28)),
            );
            return Container(
              decoration: _tone(
                face,
                // ışık başın tam arkasında
                center: Alignment(0, 1 - 2 * min(1, (ih * 0.58 + lift) / h)),
                glow: max(w, ih) * 0.75 / min(w, h),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Stack(
                  children: [
                    if (rays)
                      Positioned.fill(
                        child: Loop(
                          seconds: 24,
                          builder: (t, _) =>
                              CustomPaint(painter: RaysPainter(turn: t)),
                        ),
                      ),
                    Positioned(
                      bottom: lift,
                      left: (w - ih * _ratio) / 2,
                      width: ih * _ratio,
                      height: ih,
                      child: Breathing(
                        phase: face / _files.length,
                        child: ClayImage(_files[face % _files.length]),
                      ),
                    ),
                    if (name != null)
                      Positioned(
                        left: 7,
                        right: 7,
                        bottom: 7,
                        child: NameTag(
                          name!,
                          note: note,
                          unnamed: unnamed,
                          size: min(w * 0.15, h * 0.13).clamp(15.0, 28.0),
                        ),
                      ),
                    if (badge != null)
                      Positioned(top: 6, right: 6, child: badge!),
                  ],
                ),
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

/// Oyuncunun adı: krem isim etiketi.
class NameTag extends StatelessWidget {
  const NameTag(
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
  Widget build(BuildContext context) {
    final fg = unnamed ? EmuColors.ink : EmuColors.inkDark;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: size * 0.32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(23),
        color: unnamed ? EmuColors.paper.withValues(alpha: 0.72) : null,
        border: unnamed
            ? Border.all(color: Colors.white.withValues(alpha: 0.22))
            : null,
        gradient: unnamed
            ? null
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFF6E9), EmuColors.play],
              ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (unnamed) ...[
                Icon(
                  Icons.edit_rounded,
                  size: size * 0.8,
                  color: EmuColors.play,
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: ShrinkName(
                  name,
                  style: TextStyle(
                    fontSize: size,
                    height: 1.2,
                    fontWeight: unnamed ? FontWeight.w600 : FontWeight.w700,
                    letterSpacing: -0.3,
                    color: fg,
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
                  fontSize: size * 0.75,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: fg.withValues(alpha: 0.7),
                ),
              ),
            ),
        ],
      ),
    );
  }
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
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 2.5,
                    color: i == widget.value
                        ? EmuColors.play
                        : Colors.transparent,
                  ),
                ),
                child: Opacity(
                  opacity: taken ? 0.25 : 1,
                  child: FaceAvatar(i, size: 50),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Kürsü: karakter, boyu puana göre yükselen sütunun üstünde durur.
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
    final hue = _hues[face % _hues.length];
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
                child: ClayImage(_files[face]),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 12,
                ),
                alignment: Alignment.topCenter,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  // üstten ışık alan blok
                  border: Border(
                    top: BorderSide(
                      width: 7,
                      color: Color.lerp(hue, Colors.white, 0.42)!,
                    ),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(hue, EmuColors.paper, 0.15)!,
                      Color.lerp(hue, EmuColors.paper, 0.8)!,
                    ],
                  ),
                ),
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
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (gained > 0) ...[
                        const SizedBox(height: 8),
                        PopIn(
                          delay: 0.45,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: GainChip(gained),
                          ),
                        ),
                      ],
                    ],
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

/// Puan: altın yıldız ve sayı.
class StarPoints extends StatelessWidget {
  const StarPoints(this.points, {super.key, this.size = 22});
  final int points;
  final double size;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(dimension: size * 1.0, child: const ClayImage.star()),
      SizedBox(width: size * 0.14),
      Text(
        '$points',
        style: TextStyle(
          fontSize: size,
          height: 1.1,
          fontWeight: FontWeight.w800,
          color: EmuColors.play,
        ),
      ),
    ],
  );
}

/// Bu turda kazanılan puan.
class GainChip extends StatelessWidget {
  const GainChip(this.points, {super.key});
  final int points;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      color: const Color(0xFFF0B545),
    ),
    child: Text(
      '+$points',
      style: const TextStyle(
        fontSize: 16,
        height: 1.25,
        fontWeight: FontWeight.w800,
        color: EmuColors.inkDark,
      ),
    ),
  );
}

/// Yuvarlak küçük portre.
class FaceAvatar extends StatelessWidget {
  const FaceAvatar(this.face, {super.key, this.size = 52, this.badge});
  final int face;
  final double size;
  final Widget? badge;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          decoration: _tone(face, circle: true),
          child: ClipOval(
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: size * 0.04,
                  height: size / _ratio,
                  child: ClayImage(_files[face % _files.length]),
                ),
              ],
            ),
          ),
        ),
        if (badge != null) Positioned(right: -3, bottom: -3, child: badge!),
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
    this.radius = 30,
  });
  final Widget child;
  final VoidCallback? onTap;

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
          decoration: BoxDecoration(
            color: widget.edge,
            borderRadius: BorderRadius.circular(widget.radius),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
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
    this.color = EmuColors.ink,
    this.weight = FontWeight.w700,
  });
  final String text;
  final double max;
  final double min;
  final Color color;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        height: 1.28,
        fontWeight: weight,
        letterSpacing: max < 20 ? 0 : -0.5,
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
