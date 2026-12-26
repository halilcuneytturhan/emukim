import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../feedback/sfx.dart';
import '../game/rules.dart';
import '../theme/palette.dart';
import 'faces.dart';
import 'glyphs.dart';
import 'surfaces.dart';
import 'ui.dart';

/// Cevap yazma: üstte kocaman soru, altta yazı alanı, tek düğme.
class AnswerComposer extends StatefulWidget {
  const AnswerComposer({
    super.key,
    required this.question,
    required this.onSubmit,
    this.targetName,
    this.targetFace = 0,
    this.busy = false,
    this.header,
    this.secondsLeft,
    this.round = 1,
    this.rounds = 1,
  });

  final String question;
  final int round;
  final int rounds;

  /// Son tur: gizlice taklit edilecek kişi.
  final String? targetName;
  final int targetFace;
  final bool busy;
  final Widget? header;

  /// Online: süre biterken yazılmış cevap kendiliğinden gönderilir.
  final int? secondsLeft;
  final ValueChanged<String> onSubmit;

  @override
  State<AnswerComposer> createState() => _AnswerComposerState();
}

class _AnswerComposerState extends State<AnswerComposer> {
  final _c = TextEditingController();
  bool _autoSent = false;

  @override
  void didUpdateWidget(AnswerComposer old) {
    super.didUpdateWidget(old);
    final left = widget.secondsLeft;
    if (left == null || left > 2 || _autoSent || widget.busy) return;
    final text = _c.text.trim();
    if (text.isEmpty) return;
    _autoSent = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onSubmit(text);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _c.text.trim();
    final target = widget.targetName;
    return EmuPage(
      header: widget.header,
      fillMin: target == null ? 270 : 380,
      bottom: EmuButton(
        label: 'Gönder',
        busy: widget.busy,
        onPressed: text.isEmpty
            ? null
            : () {
                Fx.play(Sfx.lock);
                widget.onSubmit(text);
              },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (target != null) ...[
            Container(
              height: 88,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: stockBox(),
              child: OnStock(
                child: Row(
                  children: [
                    FaceAvatar(widget.targetFace, size: 62),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AutoText(
                        '$target gibi yaz!',
                        max: 24,
                        font: kDisplay,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
              child: GameCard(
                tag: widget.rounds < 2
                    ? null
                    : RoundDots(round: widget.round, rounds: widget.rounds),
                child: AutoText(widget.question, max: 35),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _c,
            autofocus: true,
            maxLength: kMaxAnswerLength,
            inputFormatters: const [MaxRunes(kMaxAnswerLength)],
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(
              fontFamily: kHand,
              fontSize: 21,
              height: 1.35,
              color: EmuColors.pen,
            ),
            decoration: const InputDecoration(
              hintText: 'Cevabın…',
              counterText: '',
            ),
          ),
        ],
      ),
    );
  }
}

class AnonCard {
  const AnonCard(this.id, this.text);
  final String id;
  final String text;
}

/// Tahmin: bir cevap, altında arkadaşların resimleri. Dokununca sıradaki
/// cevaba geçer; hepsi bitince kendiliğinden gönderilir.
class GuessBoard extends StatefulWidget {
  const GuessBoard({
    super.key,
    required this.cards,
    required this.names,
    required this.faces,
    required this.onLock,
    this.header,
    this.busy = false,
  });

  final List<AnonCard> cards;

  /// oyuncu kimliği -> isim (tahmin eden hariç)
  final Map<String, String> names;
  final Map<String, int> faces;
  final ValueChanged<Map<String, String>> onLock;
  final Widget? header;
  final bool busy;

  @override
  State<GuessBoard> createState() => _GuessBoardState();
}

class _GuessBoardState extends State<GuessBoard> {
  /// Kart sırasıyla seçilen oyuncular.
  final List<String> _picked = [];

  int get _need => min(widget.cards.length, widget.names.length);
  bool get _done => _picked.length >= _need;

  void _send() {
    Fx.play(Sfx.lock);
    widget.onLock({
      for (var i = 0; i < _need; i++) widget.cards[i].id: _picked[i],
    });
  }

  void _pick(String id) {
    if (_done || _picked.contains(id)) return;
    Fx.play(Sfx.tap);
    setState(() => _picked.add(id));
    if (_done) _send();
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    final i = min(_picked.length, cards.length - 1);
    return EmuPage(
      header: widget.header,
      fillMin: 420,
      // Yalnızca gönderim yarıda kaldıysa (bağlantı) ya da kart yoksa görünür.
      bottom: _done
          ? EmuButton(
              label: cards.isEmpty ? 'Devam' : 'Tekrar gönder',
              busy: widget.busy,
              onPressed: _send,
            )
          : null,
      child: cards.isEmpty
          ? const BigCard(child: AutoText('Bu tur kimse yazmadı.'))
          : Column(
              children: [
                Expanded(
                  flex: 5,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, a) => ScaleTransition(
                      scale: Tween(begin: 0.9, end: 1.0).animate(a),
                      child: FadeTransition(opacity: a, child: child),
                    ),
                    child: AnswerSlip(
                      key: ValueKey(cards[i].id),
                      child: AutoText(cards[i].text, font: kHand, max: 34),
                    ),
                  ),
                ),
                SizedBox(
                  height: 60,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 48,
                        child: _picked.isEmpty || widget.busy
                            ? null
                            : IconButton(
                                tooltip: 'Geri al',
                                onPressed: () =>
                                    setState(() => _picked.removeLast()),
                                icon: const EmuIcon(
                                  Glyph.undo,
                                  size: 23,
                                  color: EmuColors.ink,
                                ),
                              ),
                      ),
                      const Expanded(
                        child: AutoText(
                          'Bunu kim yazdı?',
                          max: 22,
                          font: kDisplay,
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${i + 1}/${cards.length}',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: EmuColors.inkSoft,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 6,
                  child: FillGrid(
                    children: [
                      for (final e in widget.names.entries)
                        FaceTile(
                          face: widget.faces[e.key] ?? 0,
                          name: e.value,
                          dim: _picked.contains(e.key),
                          onTap: _picked.contains(e.key)
                              ? null
                              : () => _pick(e.key),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// Sonuçlar: cevaplar tek tek açılır, en sonda puanlar.
class RevealStepper extends StatefulWidget {
  const RevealStepper({
    super.key,
    required this.result,
    required this.names,
    required this.faces,
    required this.totals,
    required this.last,
    this.header,
    this.autoShow = false,
    this.extra,
  });
  final RoundResult result;
  final Map<String, String> names;
  final Map<String, int> faces;
  final Map<String, int> totals;

  /// Puan ekranının altındaki düğme.
  final Widget last;
  final Widget? header;

  /// Online: süre sınırlı olduğu için yazar kendiliğinden açılır.
  final bool autoShow;
  final Widget? extra;

  @override
  State<RevealStepper> createState() => _RevealStepperState();
}

class _RevealStepperState extends State<RevealStepper> {
  late int _i = widget.result.skipped ? widget.result.cards.length : 0;
  bool _shown = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _arm() {
    if (!widget.autoShow || _i >= widget.result.cards.length) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) _show();
    });
  }

  void _show() {
    if (_shown) return;
    _timer?.cancel();
    Fx.play(Sfx.flip);
    setState(() => _shown = true);
  }

  void _next() {
    setState(() {
      _i++;
      _shown = false;
    });
    _arm();
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.result.cards;
    if (_i >= cards.length) {
      return EmuPage(
        header: widget.header,
        fillMin: 64.0 * widget.names.length + (widget.extra == null ? 0 : 80),
        bottom: widget.last,
        child: Column(
          children: [
            if (widget.result.skipped)
              const SizedBox(
                height: 60,
                child: AutoText('Az cevap geldi, puan yok.', max: 24),
              ),
            Expanded(
              child: ScoreBoard(
                totals: widget.totals,
                names: widget.names,
                faces: widget.faces,
                gained: widget.result.points,
              ),
            ),
            ?widget.extra,
          ],
        ),
      );
    }
    final c = cards[_i];
    return EmuPage(
      header: widget.header,
      fillMin: 400,
      bottom: EmuButton(
        label: !_shown
            ? 'Göster'
            : _i + 1 < cards.length
            ? 'Sıradaki'
            : 'Puanlar',
        onPressed: _shown ? _next : _show,
      ),
      child: Column(
        children: [
          Expanded(
            flex: 4,
            child: AnswerSlip(child: AutoText(c.text, font: kHand, max: 34)),
          ),
          const SizedBox(height: 12),
          Expanded(
            flex: 6,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              // kart çevrilir: önce kapalı yüz incelir, sonra açığı genişler
              transitionBuilder: (child, a) => AnimatedBuilder(
                animation: a,
                builder: (_, child) => Transform.scale(
                  scaleX: max(0.001, a.value * 2 - 1),
                  child: child,
                ),
                child: child,
              ),
              child: _shown
                  ? _author(c)
                  : _MysteryTile(key: ValueKey('gizli$_i')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _author(RevealCard c) {
    final target = c.imitatedId;
    return Column(
      key: ValueKey('yazar$_i'),
      children: [
        Expanded(
          child: FaceTile(
            face: widget.faces[c.authorId] ?? 0,
            name: widget.names[c.authorId] ?? '?',
            rays: true,
          ),
        ),
        if (target != null)
          SizedBox(
            height: 40,
            child: AutoText(
              'Taklit ettiği: ${widget.names[target] ?? '?'}',
              max: 18,
              color: EmuColors.mustard,
            ),
          ),
        const SizedBox(height: 10),
        // kim bildi, kim bilemedi
        SizedBox(
          height: 80,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final g in c.guesses.entries)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _Verdict(
                      face: widget.faces[g.key] ?? 0,
                      name: widget.names[g.key] ?? '?',
                      right: g.value == c.authorId,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Yazar açılmadan önce kart kapalı durur.
class _MysteryTile extends StatelessWidget {
  const _MysteryTile({super.key});
  @override
  Widget build(BuildContext context) => const Pressable(
    depth: 3,
    edge: EmuColors.stockEdge,
    child: CustomPaint(
      painter: CardBackPainter(EmuColors.red),
      child: SizedBox.expand(),
    ),
  );
}

class _Verdict extends StatelessWidget {
  const _Verdict({required this.face, required this.name, required this.right});
  final int face;
  final String name;
  final bool right;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$name ${right ? 'bildi' : 'bilemedi'}',
    excludeSemantics: true,
    child: Column(
      children: [
        Expanded(
          child: FittedBox(
            child: FaceAvatar(
              face,
              size: 54,
              // bilen yıldız (puan) kazanır
              badge: right
                  ? const PopIn(
                      delay: 0.5,
                      child: _Mark(Glyph.star, EmuColors.ochre),
                    )
                  : const _Mark(Glyph.close, EmuColors.red),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.2),
          style: const TextStyle(
            fontSize: 15,
            height: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

/// Portrenin köşesine yapışan küçük işaret.
class _Mark extends StatelessWidget {
  const _Mark(this.glyph, this.color);
  final Glyph glyph;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: EmuColors.stock,
      borderRadius: BorderRadius.circular(3),
      border: Border.all(color: color, width: 1.4),
    ),
    child: EmuIcon(glyph, size: 14, color: color),
  );
}

/// Maçın kaçıncı turunda olunduğu: açılan küçük kartlar.
class RoundDots extends StatelessWidget {
  const RoundDots({super.key, required this.round, required this.rounds});
  final int round;
  final int rounds;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Tur $round, toplam $rounds',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= rounds; i++)
          Container(
            width: 13,
            height: 18,
            margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              color: i <= round ? EmuColors.red : null,
              border: Border.all(
                color: i <= round ? EmuColors.red : EmuColors.stockEdge,
                width: 1.6,
              ),
            ),
          ),
      ],
    ),
  );
}

/// Puanlar: birkaç kişiyse boyu puana göre değişen kürsü, kalabalıksa liste.
class ScoreBoard extends StatelessWidget {
  const ScoreBoard({
    super.key,
    required this.totals,
    required this.names,
    required this.faces,
    this.gained,
  });
  final Map<String, int> totals;
  final Map<String, String> names;
  final Map<String, int> faces;
  final Map<String, int>? gained;

  @override
  Widget build(BuildContext context) {
    if (totals.length > 4) {
      return Center(
        child: ScoreRows(
          totals: totals,
          names: names,
          faces: faces,
          gained: gained,
        ),
      );
    }
    final best = totals.values.fold(1, max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, e) in totals.entries.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: PodiumColumn(
              face: faces[e.key] ?? 0,
              name: names[e.key] ?? '?',
              points: e.value,
              gained: gained?[e.key] ?? 0,
              share: e.value / best,
            ),
          ),
        ],
      ],
    );
  }
}

/// Puan listesi: portre, isim, puan.
class ScoreRows extends StatelessWidget {
  const ScoreRows({
    super.key,
    required this.totals,
    required this.names,
    required this.faces,
    this.gained,
  });
  static const rowHeight = 64.0;
  final Map<String, int> totals;
  final Map<String, String> names;
  final Map<String, int> faces;
  final Map<String, int>? gained;

  @override
  Widget build(BuildContext context) {
    final rows = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final r in rows)
          Container(
            height: rowHeight - 8,
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.only(left: 7, right: 20),
            decoration: stockBox(radius: 6),
            child: OnStock(
              child: Row(
                children: [
                  FaceAvatar(faces[r.key] ?? 0, size: 42),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      names[r.key] ?? '?',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: kDisplay,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if ((gained?[r.key] ?? 0) > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: PopIn(
                        delay: 0.4,
                        child: GainStamp(gained![r.key]!),
                      ),
                    ),
                  StarPoints(r.value),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
