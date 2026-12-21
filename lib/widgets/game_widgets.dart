import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../feedback/sfx.dart';
import '../game/rules.dart';
import '../theme/palette.dart';
import 'faces.dart';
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
  });

  final String question;

  /// Son tur: gizlice taklit edilecek kişi.
  final String? targetName;
  final int targetFace;
  final bool busy;
  final Widget? header;
  final ValueChanged<String> onSubmit;

  @override
  State<AnswerComposer> createState() => _AnswerComposerState();
}

class _AnswerComposerState extends State<AnswerComposer> {
  final _c = TextEditingController();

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
        color: EmuColors.play,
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
              height: 104,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: faceColor(widget.targetFace),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Row(
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: FaceImage(widget.targetFace),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AutoText(
                      '$target gibi yaz!',
                      max: 30,
                      color: EmuColors.inkDark,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Expanded(
            child: BigCard(
              color: EmuColors.purple,
              padding: const EdgeInsets.all(16),
              child: AutoText(widget.question),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _c,
            autofocus: true,
            maxLength: kMaxAnswerLength,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [
              LengthLimitingTextInputFormatter(kMaxAnswerLength),
            ],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 22, height: 1.25),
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
              color: EmuColors.play,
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
                    child: BigCard(
                      key: ValueKey(cards[i].id),
                      color: EmuColors.purple,
                      child: AutoText('“${cards[i].text}”'),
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
                                icon: const Icon(
                                  Icons.undo_rounded,
                                  size: 32,
                                  color: EmuColors.ink,
                                ),
                              ),
                      ),
                      const Expanded(
                        child: AutoText('Bunu kim yazdı?', max: 28),
                      ),
                      SizedBox(
                        width: 48,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${i + 1}/${cards.length}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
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
              child: ScoreRows(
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
        color: EmuColors.play,
        onPressed: _shown ? _next : _show,
      ),
      child: Column(
        children: [
          Expanded(
            flex: 4,
            child: BigCard(
              color: EmuColors.purple,
              child: AutoText('“${c.text}”'),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            flex: 6,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (child, a) =>
                  ScaleTransition(scale: a, child: child),
              child: _shown
                  ? _author(c)
                  : BigCard(
                      key: ValueKey('gizli$_i'),
                      child: const AutoText('?', max: 180),
                    ),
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
          ),
        ),
        if (target != null)
          SizedBox(
            height: 40,
            child: AutoText(
              'Taklit ettiği: ${widget.names[target] ?? '?'}',
              max: 22,
              color: EmuColors.goldLight,
            ),
          ),
        const SizedBox(height: 10),
        // kim bildi, kim bilemedi
        SizedBox(
          height: 66,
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

class _Verdict extends StatelessWidget {
  const _Verdict({required this.face, required this.name, required this.right});
  final int face;
  final String name;
  final bool right;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$name ${right ? 'bildi' : 'bilemedi'}',
    child: AspectRatio(
      aspectRatio: 1,
      child: FaceTile(
        face: face,
        badge: Container(
          decoration: BoxDecoration(
            color: right ? const Color(0xFF1FA05A) : EmuColors.coral,
            shape: BoxShape.circle,
          ),
          child: Icon(
            right ? Icons.check_rounded : Icons.close_rounded,
            size: 22,
            color: Colors.white,
          ),
        ),
      ),
    ),
  );
}

/// Puanlar: her oyuncu alanı dolduran renkli bir satır.
class ScoreRows extends StatelessWidget {
  const ScoreRows({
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
    final rows = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    const style = TextStyle(
      fontWeight: FontWeight.w800,
      color: EmuColors.inkDark,
    );
    return Column(
      children: [
        for (final r in rows)
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: faceColor(faces[r.key] ?? 0),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Row(
                children: [
                  SizedBox(width: 72, child: FaceImage(faces[r.key] ?? 0)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      names[r.key] ?? '?',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style.copyWith(fontSize: 24),
                    ),
                  ),
                  if ((gained?[r.key] ?? 0) > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Text(
                        '+${gained![r.key]}',
                        style: style.copyWith(fontSize: 20),
                      ),
                    ),
                  Text('${r.value}', style: style.copyWith(fontSize: 34)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
