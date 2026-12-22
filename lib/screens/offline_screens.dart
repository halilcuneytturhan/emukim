import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ads/ads.dart';
import '../game/offline_game.dart';
import '../game/questions.dart';
import '../theme/palette.dart';
import '../widgets/game_widgets.dart';
import '../widgets/ui.dart';
import 'final_view.dart';

/// Ayar ekranı yok: herkes aynı kısa maçı oynar.
const kQuickRounds = 3;
final kQuickCategories = {...QCat.values}..remove(QCat.gece);

MatchSettings get quickSettings => MatchSettings(
  rounds: kQuickRounds,
  categories: kQuickCategories,
  funnyVote: false,
);

class OfflineGameScreen extends StatefulWidget {
  const OfflineGameScreen({super.key, required this.match});
  final OfflineMatch match;
  @override
  State<OfflineGameScreen> createState() => _OfflineGameScreenState();
}

class _OfflineGameScreenState extends State<OfflineGameScreen>
    with WidgetsBindingObserver {
  OfflineMatch get m => widget.match;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    m.startRound(); // giriş ekranı yok, doğrudan oyna
    m.addListener(_onChange);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    m.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() => setState(() {});

  bool _leaving = false;

  /// Sonuç ekranından ayrılırken, sırası geldiyse geçiş reklamı. Ödüllü reklam
  /// izlenen maçta ikinci bir reklam çıkmaz.
  Future<void> _finishAd() async {
    if (m.totalRounds == quickSettings.rounds) {
      await Ads.instance.matchFinished();
    }
  }

  Future<void> _exitFinished() async {
    if (_leaving) return;
    _leaving = true;
    await _finishAd();
    if (mounted) Navigator.of(context).pop();
  }

  /// Ödüllü reklam sonuna kadar izlenirse maça bir tur eklenir.
  Future<void> _bonusRound() async {
    if (_leaving) return;
    _leaving = true;
    final earned = await Ads.instance.watchRewarded();
    _leaving = false;
    if (!mounted) return;
    if (!earned) {
      showEmuSnack(context, 'Ek tur için reklamı sonuna kadar izle.');
      return;
    }
    m.addBonusRound();
    m.startRound();
  }

  /// Aynı oyuncularla yeni maç (sorular ve taklit hedefleri yeniden çekilir).
  Future<void> _rematch() async {
    if (_leaving) return;
    _leaving = true;
    await _finishAd();
    final prefs = await SharedPreferences.getInstance();
    final next = OfflineMatch.create(
      [for (final p in m.players) p.name],
      faces: [for (final p in m.players) p.face],
      prefs: prefs,
      settings: quickSettings,
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => OfflineGameScreen(match: next)),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) m.hideSecret();
  }

  Future<void> _menu() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Oyundan çık?'),
        content: const Text('Sonra kaldığın yerden devam edersin.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Çık'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    // Geri tuşu önceki oyuncunun ekranına dönmez; yalnızca çıkış menüsünü açar.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (m.stage == OfflineStage.finished) {
          _exitFinished();
        } else if (m.stage != OfflineStage.write &&
            m.stage != OfflineStage.guess) {
          _menu();
        }
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: KeyedSubtree(
          key: ValueKey('${m.roundNo}-${m.stage}-${m.turn}'),
          child: _body(),
        ),
      ),
    );
  }

  Widget _body() {
    switch (m.stage) {
      case OfflineStage.roundIntro: // yalnızca bir an; startRound hemen geçer
        return const Scaffold(backgroundColor: EmuColors.paper);
      case OfflineStage.handoffWrite:
      case OfflineStage.handoffGuess:
        return HandoffView(
          name: m.currentPlayer.name,
          face: m.currentPlayer.face,
          onReady: m.ready,
          onMenu: _menu,
        );
      case OfflineStage.write:
        final target = m.currentTargetPlayer;
        return AnswerComposer(
          key: ValueKey('write-${m.currentPlayer.id}'),
          question: m.question,
          round: m.roundNo,
          rounds: m.totalRounds,
          targetName: target?.name,
          targetFace: target?.face ?? 0,
          onSubmit: m.submitAnswer,
        );
      case OfflineStage.guess:
        final p = m.currentPlayer;
        return GuessBoard(
          key: ValueKey('guess-${p.id}'),
          cards: m.cardsFor(p.id).map((e) => AnonCard(e.key, e.value)).toList(),
          names: m.namesFor(p.id),
          faces: m.faces,
          onLock: m.submitGuess,
        );
      case OfflineStage.reveal:
        return RevealStepper(
          result: m.lastResult!,
          names: m.names,
          faces: m.faces,
          totals: m.totals,
          header: TopBar(onClose: _menu),
          last: EmuButton(
            label: m.roundNo >= m.totalRounds ? 'Kim kazandı?' : 'Sonraki tur',
            onPressed: () {
              m.nextRound();
              m.startRound();
            },
          ),
        );
      case OfflineStage.finished:
        return FinalView(
          results: m.results,
          names: m.names,
          faces: m.faces,
          questionOf: m.questionOf,
          onExit: _exitFinished,
          onRematch: _rematch,
          onBonusRound: m.canAddBonusRound ? _bonusRound : null,
        );
    }
  }
}
