import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../ads/ads.dart';
import '../feedback/sfx.dart';
import '../game/questions.dart';
import '../widgets/confetti.dart';
import '../game/rules.dart';
import '../theme/palette.dart';
import '../widgets/faces.dart';
import '../widgets/game_widgets.dart';
import '../widgets/surfaces.dart';
import '../widgets/ui.dart';

String questionText(int id) =>
    (id >= 0 && id < kQuestions.length) ? kQuestions[id] : '';

class FinalView extends StatefulWidget {
  const FinalView({
    super.key,
    required this.results,
    required this.names,
    required this.onExit,
    this.questionOf,
    this.onRematch,
    this.onBonusRound,
    this.waitingNote,
    this.faces = const {},
  });
  final List<RoundResult> results;
  final Map<String, String> names;
  final VoidCallback onExit;
  final String Function(RoundResult r)? questionOf;
  final VoidCallback? onRematch;

  /// Ödüllü reklamla ek tur. Düğme yalnız reklam hazırsa görünür.
  final VoidCallback? onBonusRound;

  /// Yeni maçı başlatamayan oyuncuya düğme yerine gösterilen not.
  final String? waitingNote;
  final Map<String, int> faces;

  @override
  State<FinalView> createState() => _FinalViewState();
}

class _FinalViewState extends State<FinalView> {
  List<RoundResult> get results => widget.results;
  Map<String, String> get names => widget.names;
  VoidCallback get onExit => widget.onExit;
  String questionOf(RoundResult r) =>
      widget.questionOf?.call(r) ?? r.question ?? questionText(r.questionId);

  @override
  void initState() {
    super.initState();
    Fx.play(Sfx.win);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        _content(context),
        const Positioned.fill(child: Confetti()),
      ],
    );
  }

  Widget _content(BuildContext context) {
    final totals = totalScores(names.keys.toList(), results);
    final win = winners(totals);
    final rest = {
      for (final e in totals.entries)
        if (!win.contains(e.key)) e.key: e.value,
    };
    final fool = mostFoolingAnswer(results);
    return EmuPage(
      header: TopBar(
        onClose: onExit,
        trailing: fool == null
            ? null
            : IconButton(
                tooltip: 'En çok yanıltan cevabı paylaş',
                icon: const Icon(Icons.ios_share_rounded, color: EmuColors.ink),
                onPressed: () => showShareSheet(
                  context,
                  question: questionOf(fool.round),
                  answer: fool.card.text,
                  author: names[fool.card.authorId],
                ),
              ),
      ),
      fillMin: 330 + ScoreRows.rowHeight * rest.length,
      bottom: widget.onRematch == null
          ? (widget.waitingNote == null
                ? null
                : SizedBox(
                    height: 50,
                    child: AutoText(
                      widget.waitingNote!,
                      max: 17,
                      color: EmuColors.inkSoft,
                    ),
                  ))
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.onBonusRound != null)
                  ValueListenableBuilder<bool>(
                    valueListenable: Ads.instance.rewardedReady,
                    builder: (context, ready, _) => !ready
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: EmuButton(
                              label: 'Reklam izle, 1 tur daha',
                              icon: Icons.play_circle_fill_rounded,
                              secondary: true,
                              onPressed: widget.onBonusRound,
                            ),
                          ),
                  ),
                EmuButton(label: 'Tekrar oyna', onPressed: widget.onRematch),
              ],
            ),
      child: Column(
        children: [
          const SizedBox(height: 74, child: _CrownDrop()),
          SizedBox(
            height: 48,
            child: AutoText(
              win.length == 1 ? '${names[win.first]} kazandı!' : 'Berabere!',
              max: 32,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: FillGrid(
              children: [
                for (final id in win)
                  FaceTile(
                    face: widget.faces[id] ?? 0,
                    rays: true,
                    name: win.length == 1 ? null : names[id],
                    note: win.length == 1 ? null : '${totals[id]} puan',
                    badge: win.length == 1
                        ? Container(
                            padding: const EdgeInsets.fromLTRB(10, 5, 14, 5),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              color: const Color(0x80101830),
                            ),
                            child: StarPoints(totals[id] ?? 0, size: 28),
                          )
                        : null,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          if (rest.isNotEmpty)
            ScoreRows(totals: rest, names: names, faces: widget.faces),
        ],
      ),
    );
  }
}

/// Kazananın üstüne yumuşakça inen taç.
class _CrownDrop extends StatelessWidget {
  const _CrownDrop();
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 900),
    curve: Curves.easeOutBack,
    builder: (context, t, child) => Opacity(
      opacity: t.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, -36 * (1 - t)),
        child: child,
      ),
    ),
    child: const ClayImage.crown(),
  );
}

Future<void> showShareSheet(
  BuildContext context, {
  required String question,
  required String answer,
  String? author,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: EmuColors.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) =>
        _ShareSheet(question: question, answer: answer, author: author),
  );
}

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({
    required this.question,
    required this.answer,
    this.author,
  });
  final String question;
  final String answer;
  final String? author;
  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _key = GlobalKey();
  bool _withName = false;
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final boundary =
          _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(
        pixelRatio: 1080 / boundary.size.width,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/emukim_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: 'EmuKim · Bunu kim yazdı?',
        ),
      );
    } catch (e) {
      if (mounted) showEmuSnack(context, 'Paylaşılamadı: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: SizedBox(
                height: (h * 0.5).clamp(260, 520),
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: RepaintBoundary(
                    key: _key,
                    child: ShareCardImage(
                      question: widget.question,
                      answer: widget.answer,
                      author: _withName ? widget.author : null,
                    ),
                  ),
                ),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _withName,
              onChanged: widget.author == null
                  ? null
                  : (v) => setState(() => _withName = v),
              title: const Text('Gerçek ismi ekle'),
              subtitle: const Text(
                'Kapalıyken yalnızca soru ve cevap paylaşılır.',
              ),
            ),
            EmuButton(label: 'Paylaş', busy: _busy, onPressed: _share),
          ],
        ),
      ),
    );
  }
}

/// 9:16 paylaşım kartı (EmuKim tasarımı). Boyuttan bağımsız ölçeklenir.
class ShareCardImage extends StatelessWidget {
  const ShareCardImage({
    super.key,
    required this.question,
    required this.answer,
    this.author,
  });
  final String question;
  final String answer;
  final String? author;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      child: SizedBox(
        width: 360,
        height: 640,
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.noScaling),
          child: NightBackground(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 40, 28, 32),
              child: Column(
                children: [
                  const EmuLogo(size: 64),
                  const SizedBox(height: 26),
                  SizedBox(
                    height: 130,
                    child: AutoText(question, max: 20, min: 11),
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: AnswerBubble(
                      child: AutoText(
                        answer,
                        max: 34,
                        color: EmuColors.inkDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 44,
                    child: AutoText(
                      author ?? 'Bunu kim yazdı?',
                      max: 24,
                      color: EmuColors.play,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
