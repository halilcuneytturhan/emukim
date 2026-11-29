import 'dart:async';

import 'package:flutter/foundation.dart';

import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../feedback/sfx.dart';
import '../game/rules.dart';
import '../theme/palette.dart';
import 'pixel.dart';
import 'surfaces.dart';
import 'ui.dart';

Color roundColor(int roundNo, [int total = kRounds]) =>
    isImitationRound(roundNo, total)
    ? EmuColors.gold
    : EmuColors.cardCycle[(roundNo - 1) % EmuColors.cardCycle.length];

/// Durum kartı.
class QuestionCard extends StatelessWidget {
  const QuestionCard({
    super.key,
    required this.roundNo,
    this.totalRounds = kRounds,
    required this.question,
    this.footer,
  });

  final int roundNo;
  final int totalRounds;
  final String question;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final imitation = isImitationRound(roundNo, totalRounds);
    return FolderCard(
      color: roundColor(roundNo, totalRounds),
      gold: imitation,
      tabLabel: imitation ? 'TAKLİT TURU' : 'TUR $roundNo/$totalRounds',
      tabAlignment: imitation ? 0.9 : ((roundNo - 1) / 4).clamp(0.0, 1.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          PixelIcon(
            imitation ? PixelGlyph.mask : PixelGlyph.chat,
            size: 30,
            fill: imitation ? EmuColors.goldLight : EmuColors.lavender,
          ),
          const SizedBox(height: 14),
          Text(
            question,
            style: const TextStyle(
              fontSize: 21,
              height: 1.3,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (footer != null) ...[const SizedBox(height: 14), footer!],
        ],
      ),
    );
  }
}

/// Cevap yazma alanı (120 karakter, klavye açıkken kaydırılabilir).
class AnswerComposer extends StatefulWidget {
  const AnswerComposer({
    super.key,
    required this.roundNo,
    this.totalRounds = kRounds,
    required this.question,
    required this.onSubmit,
    this.imitationTargetName,
    this.initial,
    this.busy = false,
    this.status,
    this.header,
    this.submitLabel = 'Cevabı gönder',
    this.timeLimit = 0,
    this.onTimeout,
  });

  /// Saniye; 0 ise süre sınırı yok. Süre dolunca yazılan metinle [onTimeout].
  final int timeLimit;
  final ValueChanged<String>? onTimeout;
  final int roundNo;
  final int totalRounds;
  final String question;
  final String? imitationTargetName;
  final String? initial;
  final bool busy;
  final Widget? status;
  final Widget? header;
  final String submitLabel;
  final ValueChanged<String> onSubmit;

  @override
  State<AnswerComposer> createState() => _AnswerComposerState();
}

class _AnswerComposerState extends State<AnswerComposer> {
  late final TextEditingController _c = TextEditingController(
    text: widget.initial ?? '',
  );
  Timer? _timer;
  late int _left = widget.timeLimit;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    if (widget.timeLimit > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() => _left--);
        if (_left <= 0) {
          t.cancel();
          if (!_sent) {
            _sent = true;
            widget.onTimeout?.call(_c.text.trim());
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _c.text.trim();
    return EmuPage(
      header: widget.timeLimit > 0
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?widget.header,
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (_left / widget.timeLimit).clamp(0.0, 1.0),
                            minHeight: 6,
                            color: _left <= 10
                                ? EmuColors.coral
                                : EmuColors.lavender,
                            backgroundColor: EmuColors.paperDeep,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      CountdownText(secondsLeft: _left),
                    ],
                  ),
                ),
              ],
            )
          : widget.header,
      bottom: EmuButton(
        label: widget.submitLabel,
        glyph: PixelGlyph.envelope,
        busy: widget.busy,
        onPressed: text.isEmpty
            ? null
            : () {
                if (_sent) return;
                Fx.play(Sfx.lock);
                widget.onSubmit(text);
              },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          QuestionCard(
            roundNo: widget.roundNo,
            totalRounds: widget.totalRounds,
            question: widget.question,
          ),
          if (widget.imitationTargetName != null) ...[
            const SizedBox(height: 14),
            _SecretTarget(name: widget.imitationTargetName!),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _c,
            maxLength: kMaxAnswerLength,
            maxLines: 4,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [
              LengthLimitingTextInputFormatter(kMaxAnswerLength),
            ],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 18, height: 1.35),
            decoration: InputDecoration(
              hintText: widget.imitationTargetName != null
                  ? '${widget.imitationTargetName} olsa ne yazardı?'
                  : 'Tek cümle, nasıl yazıyorsan öyle…',
            ),
          ),
          ?widget.status,
        ],
      ),
    );
  }
}

class _SecretTarget extends StatelessWidget {
  const _SecretTarget({required this.name});
  final String name;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EmuColors.night,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const PixelIcon(
            PixelGlyph.mask,
            size: 30,
            ink: EmuColors.goldLight,
            fill: EmuColors.gold,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Gizli görev: bu cevabı '),
                  TextSpan(
                    text: name,
                    style: const TextStyle(
                      color: EmuColors.goldLight,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const TextSpan(text: ' yazıyormuş gibi yaz.'),
                ],
              ),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                height: 1.3,
              ),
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

/// Kaydırılabilir deste + isim eşleştirme.
class GuessBoard extends StatefulWidget {
  const GuessBoard({
    super.key,
    required this.roundNo,
    this.totalRounds = kRounds,
    required this.question,
    required this.cards,
    required this.names,
    required this.onLock,
    this.header,
    this.status,
    this.busy = false,
  });

  final int roundNo;
  final int totalRounds;
  final String question;
  final List<AnonCard> cards;

  /// oyuncu kimliği -> isim (tahmin eden hariç)
  final Map<String, String> names;
  final ValueChanged<Map<String, String>> onLock;
  final Widget? header;
  final Widget? status;
  final bool busy;

  @override
  State<GuessBoard> createState() => _GuessBoardState();
}

class _GuessBoardState extends State<GuessBoard>
    with SingleTickerProviderStateMixin {
  final Map<String, String> _guess = {};
  int _index = 0;
  double _drag = 0;
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  Animation<double>? _settleAnim;

  @override
  void initState() {
    super.initState();
    _settle.addListener(() {
      if (_settleAnim != null) setState(() => _drag = _settleAnim!.value);
    });
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _go(int delta) {
    if (widget.cards.isEmpty) return;
    setState(() {
      _index = (_index + delta) % widget.cards.length;
      if (_index < 0) _index += widget.cards.length;
      _drag = 0;
    });
  }

  void _onDragEnd(DragEndDetails d, double width) {
    final v = d.primaryVelocity ?? 0;
    if (_drag.abs() > width * 0.25 || v.abs() > 600) {
      HapticFeedback.selectionClick();
      _go(_drag < 0 || v < -600 ? 1 : -1);
    } else {
      _settleAnim = Tween(
        begin: _drag,
        end: 0.0,
      ).animate(CurvedAnimation(parent: _settle, curve: Curves.easeOut));
      _settle.forward(from: 0);
    }
  }

  void _assign(String cardId, String playerId) {
    Fx.play(Sfx.tap);
    setState(() {
      if (_guess[cardId] == playerId) {
        _guess.remove(cardId);
      } else {
        _guess.removeWhere((k, v) => v == playerId);
        _guess[cardId] = playerId;
        if (_guess.length < widget.cards.length) {
          // sıradaki eşleşmemiş karta geç
          for (var i = 1; i <= widget.cards.length; i++) {
            final j = (_index + i) % widget.cards.length;
            if (!_guess.containsKey(widget.cards[j].id)) {
              _index = j;
              break;
            }
          }
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    final imitation = isImitationRound(widget.roundNo, widget.totalRounds);
    final done = _guess.length == min(cards.length, widget.names.length);
    final current = cards.isEmpty ? null : cards[_index];

    return EmuPage(
      header: widget.header,
      bottom: EmuButton(
        label: done
            ? 'Tahmini kilitle'
            : 'Eşleştir: ${_guess.length}/${cards.length}',
        glyph: PixelGlyph.lock,
        busy: widget.busy,
        onPressed: done || cards.isEmpty
            ? () {
                Fx.play(Sfx.lock);
                widget.onLock(Map.of(_guess));
              }
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            imitation ? 'Bu cevabı gerçekte kim yazdı?' : 'Bunu kim yazdı?',
            style: EmuText.title,
          ),
          const SizedBox(height: 4),
          Text(
            widget.question,
            style: const TextStyle(color: EmuColors.inkSoft, height: 1.3),
          ),
          const SizedBox(height: 14),
          if (cards.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Text(
                'Tahmin edecek kart yok. Kilitleyip devam et.',
                textAlign: TextAlign.center,
              ),
            )
          else
            LayoutBuilder(
              builder: (context, c) {
                final width = c.maxWidth;
                return GestureDetector(
                  onHorizontalDragUpdate: (d) =>
                      setState(() => _drag += d.delta.dx),
                  onHorizontalDragEnd: (d) => _onDragEnd(d, width),
                  child: SizedBox(
                    height: 290,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // arkadaki kartlar: yalnızca renkli sekmeler görünür
                        for (var k = min(3, cards.length - 1); k >= 1; k--)
                          Positioned(
                            left: 10.0 * k,
                            right: 10.0 * k,
                            top: 39.0 - 13.0 * k,
                            bottom: 40.0 + 6.0 * k,
                            child: Transform.translate(
                              offset: Offset.zero,
                              child: FolderCard(
                                color:
                                    EmuColors.cardCycle[(_index +
                                            k +
                                            widget.roundNo) %
                                        EmuColors.cardCycle.length],
                                gold: imitation && k == 1,
                                tabAlignment: [0.1, 0.5, 0.9][(_index + k) % 3],
                                tabLabel:
                                    'NO.${((_index + k) % cards.length + 1).toString().padLeft(2, '0')}',
                                elevation: 0.3,
                              ),
                            ),
                          ),
                        Positioned.fill(
                          top: 40,
                          child: Transform.translate(
                            offset: Offset(_drag, 0),
                            child: Transform.rotate(
                              angle: _drag / width * 0.18,
                              child: _AnswerFace(
                                key: ValueKey(current!.id),
                                text: current.text,
                                color: imitation
                                    ? EmuColors.gold
                                    : roundColor(
                                        widget.roundNo,
                                        widget.totalRounds,
                                      ),
                                gold: imitation,
                                number: _index + 1,
                                total: cards.length,
                                assigned: widget.names[_guess[current.id]],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 10),
          if (cards.length > 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: () => _go(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                  tooltip: 'Önceki kart',
                ),
                for (var i = 0; i < cards.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _index = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _index ? 22 : 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: _guess.containsKey(cards[i].id)
                            ? EmuColors.purple
                            : EmuColors.lavender,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                IconButton(
                  onPressed: () => _go(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                  tooltip: 'Sonraki kart',
                ),
              ],
            ),
          if (current != null) ...[
            const SizedBox(height: 6),
            const TabLabel('Bu kart kimin?'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in widget.names.entries)
                  _NameChip(
                    name: e.value,
                    selected: _guess[current.id] == e.key,
                    usedElsewhere: _guess.entries.any(
                      (g) => g.value == e.key && g.key != current.id,
                    ),
                    onTap: () => _assign(current.id, e.key),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Bir isim yalnızca bir karta verilebilir. Başka karttaki ismi seçersen oradan alınır.',
              style: TextStyle(fontSize: 12, color: EmuColors.inkSoft),
            ),
            if (cards.length > 1) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  const Expanded(child: TabLabel('Eşleştirmelerin')),
                  if (_guess.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(() {
                        _guess.clear();
                        _index = 0;
                      }),
                      child: const Text(
                        'Sıfırla',
                        style: TextStyle(
                          color: EmuColors.label,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              for (var i = 0; i < cards.length; i++)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() => _index = i),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: i == _index
                            ? EmuColors.lavenderSoft
                            : EmuColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: EmuColors.ink.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Text(
                            '${i + 1}',
                            style: EmuText.tab(EmuColors.label, size: 14),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              cards[i].text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: EmuColors.inkSoft),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            widget.names[_guess[cards[i].id]] ?? '—',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _guess.containsKey(cards[i].id)
                                  ? EmuColors.ink
                                  : EmuColors.inkSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ],
          ?widget.status,
        ],
      ),
    );
  }
}

class _AnswerFace extends StatelessWidget {
  const _AnswerFace({
    super.key,
    required this.text,
    required this.color,
    required this.gold,
    required this.number,
    required this.total,
    this.assigned,
  });

  final String text;
  final Color color;
  final bool gold;
  final int number;
  final int total;
  final String? assigned;

  @override
  Widget build(BuildContext context) {
    return FolderCard(
      color: color,
      gold: gold,
      tabLabel: 'KART $number/$total',
      tabAlignment: 0.06,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Text(
                  '“$text”',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              const PixelIcon(PixelGlyph.chat, size: 18, fill: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  assigned == null ? 'Kaydır, isim seç' : 'Tahmin: $assigned',
                  style: EmuText.tab(
                    gold ? EmuColors.inkDark : EmuColors.onCard(color),
                    size: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NameChip extends StatelessWidget {
  const _NameChip({
    required this.name,
    required this.selected,
    required this.usedElsewhere,
    required this.onTap,
  });
  final String name;
  final bool selected;
  final bool usedElsewhere;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? EmuColors.purple
                : usedElsewhere
                ? EmuColors.paperDeep
                : EmuColors.surface,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              if (selected)
                BoxShadow(
                  color: EmuColors.purple.withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
            ],
          ),
          child: Text(
            name,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: selected
                  ? Colors.white
                  : usedElsewhere
                  ? EmuColors.inkSoft
                  : EmuColors.ink,
              decoration: usedElsewhere && !selected
                  ? TextDecoration.lineThrough
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Sonuç kartı: dönerek gerçek yazarı gösterir.
class FlipRevealCard extends StatefulWidget {
  const FlipRevealCard({
    super.key,
    required this.card,
    required this.names,
    required this.roundNo,
    this.totalRounds = kRounds,
    this.delay,
    this.revealAll,
    this.funny = false,
    this.onFunny,
  });

  final bool funny;
  final VoidCallback? onFunny;

  final RevealCard card;
  final Map<String, String> names;
  final int roundNo;
  final int totalRounds;

  /// null ise kart dokununca döner (masada tek tek açmak için).
  final Duration? delay;
  final ValueListenable<bool>? revealAll;

  @override
  State<FlipRevealCard> createState() => _FlipRevealCardState();
}

class _FlipRevealCardState extends State<FlipRevealCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  @override
  void initState() {
    super.initState();
    final d = widget.delay;
    if (d != null) {
      Future.delayed(d, () {
        if (mounted) _c.forward();
      });
    }
    widget.revealAll?.addListener(_onAll);
    if (widget.revealAll?.value == true) _c.value = 1;
  }

  void _onAll() {
    if (widget.revealAll!.value && mounted) _flip();
  }

  void _flip() {
    if (_c.isAnimating || _c.value == 1) return;
    Fx.play(Sfx.flip);
    _c.forward();
  }

  @override
  void dispose() {
    widget.revealAll?.removeListener(_onAll);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _flip,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_c.value);
          final angle = t * pi;
          final showBack = angle > pi / 2;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(angle),
            child: showBack
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(pi),
                    child: _back(),
                  )
                : _front(),
          );
        },
      ),
    );
  }

  Widget _front() {
    final imitation = isImitationRound(widget.roundNo, widget.totalRounds);
    return FolderCard(
      color: roundColor(widget.roundNo, widget.totalRounds),
      gold: imitation,
      tabLabel: 'Kimin?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '“${widget.card.text}”',
            style: const TextStyle(
              fontSize: 19,
              height: 1.3,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.touch_app_rounded, size: 18),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Çevirmek için dokun',
                  overflow: TextOverflow.ellipsis,
                  style: EmuText.tab(
                    imitation ? EmuColors.inkDark : Colors.white,
                    size: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _back() {
    final c = widget.card;
    final imitation = c.imitatedId != null;
    final author = widget.names[c.authorId] ?? '?';
    final correct = c.guesses.entries
        .where((e) => e.value == c.authorId)
        .map((e) => widget.names[e.key] ?? '?')
        .toList();
    final fooled = c.guesses.entries
        .where((e) => e.value != c.authorId)
        .map((e) => '${widget.names[e.key]}: ${widget.names[e.value]} sandı')
        .toList();
    return FolderCard(
      color: imitation ? EmuColors.gold : EmuColors.night,
      gold: imitation,
      tabLabel: author.toUpperCase(),
      tabAlignment: 0.06,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '“${c.text}”',
            style: TextStyle(
              fontSize: 17,
              height: 1.3,
              fontWeight: FontWeight.w800,
              color: imitation ? EmuColors.inkDark : Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          _kv(imitation, 'Gerçek yazar', author),
          if (imitation)
            _kv(imitation, 'Taklit edilen', widget.names[c.imitatedId] ?? '?'),
          if (imitation)
            _kv(
              imitation,
              'Taklit bonusu',
              c.bonus == 0 ? 'yok' : '+${c.bonus}',
            ),
          _kv(
            imitation,
            'Bilenler',
            correct.isEmpty ? 'kimse' : correct.join(', '),
          ),
          if (fooled.isNotEmpty)
            _kv(imitation, 'Yanılanlar', fooled.join(' · ')),
          if (widget.onFunny != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.onFunny,
                style: TextButton.styleFrom(
                  backgroundColor: widget.funny
                      ? EmuColors.gold
                      : Colors.white.withValues(alpha: 0.12),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                icon: Icon(
                  widget.funny ? Icons.star_rounded : Icons.star_border_rounded,
                  color: widget.funny || imitation
                      ? EmuColors.ink
                      : Colors.white,
                ),
                label: Text(
                  widget.funny ? 'En komik! +1' : 'En komik bu',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: widget.funny || imitation
                        ? EmuColors.ink
                        : Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _kv(bool light, String k, String v) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(
            k.toUpperCase(),
            style: EmuText.tab(
              light ? EmuColors.goldDeep : Colors.white70,
              size: 11,
            ),
          ),
        ),
        Expanded(
          child: Text(
            v,
            style: TextStyle(
              color: light ? EmuColors.inkDark : Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class RevealList extends StatefulWidget {
  const RevealList({
    super.key,
    required this.result,
    required this.names,
    required this.question,
    this.onFunny,
  });
  final RoundResult result;
  final Map<String, String> names;
  final String question;

  /// Verilirse kartların arkasında "En komik bu" düğmesi çıkar.
  final ValueChanged<String>? onFunny;

  @override
  State<RevealList> createState() => _RevealListState();
}

class _RevealListState extends State<RevealList> {
  final _all = ValueNotifier(false);
  RoundResult get result => widget.result;
  Map<String, String> get names => widget.names;
  String get question => widget.question;

  @override
  void dispose() {
    _all.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          result.isImitation
              ? 'Taklit turu sonuçları'
              : 'Tur ${result.roundNo} sonuçları',
          style: EmuText.title,
        ),
        const SizedBox(height: 4),
        Text(
          question,
          style: const TextStyle(color: EmuColors.inkSoft, height: 1.3),
        ),
        const SizedBox(height: 6),
        const Text(
          'Kartları masada tek tek çevirin. Önce tahmin edin, sonra açın!',
          style: TextStyle(color: EmuColors.label, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        if (result.skipped)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'İkiden az cevap geldi, bu tur puansız geçildi.',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        for (var i = 0; i < result.cards.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FlipRevealCard(
              card: result.cards[i],
              names: names,
              roundNo: result.roundNo,
              totalRounds: result.isImitation ? result.roundNo : 99,
              revealAll: _all,
              funny: result.funnyCardId == result.cards[i].cardId,
              onFunny: widget.onFunny == null || result.skipped
                  ? null
                  : () => widget.onFunny!(result.cards[i].cardId),
            ),
          ),
        if (result.cards.length > 1)
          ValueListenableBuilder(
            valueListenable: _all,
            builder: (context, all, _) => all
                ? const SizedBox.shrink()
                : Center(
                    child: TextButton.icon(
                      onPressed: () => _all.value = true,
                      icon: const Icon(
                        Icons.flip_rounded,
                        color: EmuColors.label,
                      ),
                      label: const Text(
                        'Hepsini birden aç',
                        style: TextStyle(
                          color: EmuColors.label,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
          ),
      ],
    );
  }
}

/// Skor tablosu: nokta matrisli rakamlar.
class ScoreTable extends StatelessWidget {
  const ScoreTable({
    super.key,
    required this.totals,
    required this.names,
    this.gained,
    this.highlight = const [],
  });
  final Map<String, int> totals;
  final Map<String, String> names;
  final Map<String, int>? gained;
  final List<String> highlight;

  @override
  Widget build(BuildContext context) {
    final rows = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return FolderCard(
      color: EmuColors.night,
      tabLabel: 'SKOR',
      tabAlignment: 0.85,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  if (highlight.contains(r.key))
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: PixelIcon(
                        PixelGlyph.crown,
                        size: 20,
                        fill: EmuColors.goldLight,
                      ),
                    )
                  else
                    const SizedBox(width: 28),
                  Expanded(
                    child: Text(
                      names[r.key] ?? '?',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (gained != null && (gained![r.key] ?? 0) > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: DotMatrixText(
                        '+${gained![r.key]}',
                        dot: 2.6,
                        color: const Color(0xFF6FE0A8),
                      ),
                    ),
                  DotMatrixText(
                    r.value.toString().padLeft(2, '0'),
                    dot: 4,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
