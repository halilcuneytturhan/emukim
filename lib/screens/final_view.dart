import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../feedback/sfx.dart';
import '../game/questions.dart';
import '../widgets/confetti.dart';
import '../game/rules.dart';
import '../theme/palette.dart';
import '../widgets/game_widgets.dart';
import '../widgets/pixel.dart';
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
    this.rematchLabel = 'Aynı ekiple tekrar oyna',
  });
  final List<RoundResult> results;
  final Map<String, String> names;
  final VoidCallback onExit;
  final String Function(RoundResult r)? questionOf;
  final VoidCallback? onRematch;
  final String rematchLabel;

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

  List<Widget> _awards() {
    final awards = computeAwards(names.keys.toList(), results);
    if (awards.isEmpty) return const [];
    const colors = [
      EmuColors.midnight,
      EmuColors.burgundy,
      EmuColors.emerald,
      EmuColors.rose,
    ];
    return [
      const TabLabel('Maçın rozetleri'),
      const SizedBox(height: 10),
      SizedBox(
        height: 200,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: awards.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, i) {
            final a = awards[i];
            return SizedBox(
              width: 200,
              child: FolderCard(
                color: colors[i % colors.length],
                showTab: false,
                elevation: 0.5,
                radius: 26,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DotMatrixText(
                      a.value.toString().padLeft(2, '0'),
                      dot: 3.4,
                      color: Colors.white,
                    ),
                    const Spacer(),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        a.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      a.winners.map((w) => names[w]).join(', '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      a.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  Widget _content(BuildContext context) {
    final totals = totalScores(names.keys.toList(), results);
    final win = winners(totals);
    final fool = mostFoolingAnswer(results);
    final winText = win.length == 1
        ? '${names[win.first]} kazandı!'
        : 'Ortak kazananlar: ${win.map((w) => names[w]).join(', ')}';
    return EmuPage(
      header: TopBar(title: 'Maç bitti', onClose: onExit),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.onRematch != null) ...[
            EmuButton(
              label: widget.rematchLabel,
              glyph: PixelGlyph.spark,
              onPressed: widget.onRematch,
            ),
            const SizedBox(height: 10),
          ],
          EmuButton(
            label: 'Ana ekrana dön',
            onPressed: onExit,
            color: EmuColors.ink,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const PixelIcon(
                PixelGlyph.crown,
                size: 34,
                fill: EmuColors.goldLight,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(winText, style: EmuText.title)),
            ],
          ),
          const SizedBox(height: 14),
          ScoreTable(totals: totals, names: names, highlight: win),
          const SizedBox(height: 22),
          ..._awards(),
          const SizedBox(height: 22),
          if (fool != null) ...[
            const TabLabel('En çok kişiyi yanıltan cevap'),
            const SizedBox(height: 10),
            FolderCard(
              color: fool.round.isImitation ? EmuColors.gold : EmuColors.rose,
              gold: fool.round.isImitation,
              tabLabel: '${fool.card.wrongCount} KİŞİ YANILDI',
              tabWidth: 160,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    questionOf(fool.round),
                    style: const TextStyle(fontSize: 13, height: 1.3),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '“${fool.card.text}”',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Yazan: ${names[fool.card.authorId]}',
                    style: EmuText.tab(EmuColors.ink),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            EmuButton(
              label: 'Bu cevabı paylaş',
              glyph: PixelGlyph.spark,
              color: EmuColors.midnight,
              onPressed: () => showShareSheet(
                context,
                question: questionOf(fool.round),
                answer: fool.card.text,
                author: names[fool.card.authorId],
                imitation: fool.round.isImitation,
              ),
            ),
          ] else
            const Text(
              'Bu maçta kimse yanılmadı. Birbirinizi çok iyi tanıyorsunuz!',
            ),
          const SizedBox(height: 20),
          const TabLabel('Diğer cevaplar'),
          const SizedBox(height: 6),
          for (final r in results)
            for (final c in r.cards)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '“${c.text}”',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('${names[c.authorId]} · Tur ${r.roundNo}'),
                trailing: IconButton(
                  tooltip: 'Paylaş',
                  icon: const Icon(Icons.ios_share_rounded),
                  onPressed: () => showShareSheet(
                    context,
                    question: questionOf(r),
                    answer: c.text,
                    author: names[c.authorId],
                    imitation: r.isImitation,
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

Future<void> showShareSheet(
  BuildContext context, {
  required String question,
  required String answer,
  String? author,
  bool imitation = false,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: EmuColors.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ShareSheet(
      question: question,
      answer: answer,
      author: author,
      imitation: imitation,
    ),
  );
}

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({
    required this.question,
    required this.answer,
    this.author,
    required this.imitation,
  });
  final String question;
  final String answer;
  final String? author;
  final bool imitation;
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
            const TabLabel('9:16 paylaşım görseli'),
            const SizedBox(height: 10),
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
                      imitation: widget.imitation,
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
            EmuButton(
              label: 'Paylaş',
              glyph: PixelGlyph.spark,
              busy: _busy,
              onPressed: _share,
            ),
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
    this.imitation = false,
  });
  final String question;
  final String answer;
  final String? author;
  final bool imitation;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      child: SizedBox(
        width: 360,
        height: 640,
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.noScaling),
          child: PaperBackground(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 34, 26, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      EmuLogo(size: 40),
                      SizedBox(width: 10),
                      Text(
                        'Bunu kim yazdı?',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: EmuColors.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned(
                          left: 18,
                          right: 18,
                          top: 0,
                          bottom: 30,
                          child: FolderCard(
                            color: EmuColors.rose,
                            tabLabel: 'NO.02',
                            tabAlignment: 0.95,
                            elevation: 0.3,
                          ),
                        ),
                        Positioned(
                          left: 9,
                          right: 9,
                          top: 14,
                          bottom: 16,
                          child: FolderCard(
                            color: EmuColors.midnight,
                            tabLabel: 'NO.03',
                            tabAlignment: 0.5,
                            elevation: 0.3,
                          ),
                        ),
                        Positioned.fill(
                          top: 30,
                          child: FolderCard(
                            color: imitation
                                ? EmuColors.gold
                                : EmuColors.purple,
                            gold: imitation,
                            tabLabel: imitation ? 'TAKLİT' : 'BUNU KİM YAZDI?',
                            tabWidth: 170,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  question,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    height: 1.35,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '“$answer”',
                                  style: const TextStyle(
                                    fontSize: 27,
                                    height: 1.2,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  author == null ? '— ???' : '— $author',
                                  style: EmuText.tab(
                                    imitation
                                        ? EmuColors.inkDark
                                        : Colors.white,
                                    size: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Arkadaşlarını yazışmasından tanıyor musun?',
                    style: EmuText.tab(EmuColors.inkSoft, size: 11),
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
