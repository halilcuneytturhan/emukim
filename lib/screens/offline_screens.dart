import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/offline_game.dart';
import '../game/custom_questions.dart';
import '../game/history.dart';
import '../game/questions.dart';
import '../game/rules.dart';
import '../theme/palette.dart';
import '../widgets/game_widgets.dart';
import '../widgets/pixel.dart';
import '../widgets/ui.dart';
import 'final_view.dart';

class OfflineSetupScreen extends StatefulWidget {
  const OfflineSetupScreen({super.key});
  @override
  State<OfflineSetupScreen> createState() => _OfflineSetupScreenState();
}

const _lastNamesKey = 'emukim.lastNames';

class _OfflineSetupScreenState extends State<OfflineSetupScreen> {
  final List<TextEditingController> _names = List.generate(
    3,
    (_) => TextEditingController(),
  );

  @override
  void initState() {
    super.initState();
    _loadLast();
  }

  /// Önceki maçın oyuncularını otomatik doldur.
  Future<void> _loadLast() async {
    final custom = await CustomQuestions.load();
    if (mounted) setState(() => _custom = custom);
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getStringList(_lastNamesKey) ?? const [];
    if (last.length < kMinPlayers || !mounted) return;
    if (_names.any((c) => c.text.isNotEmpty)) return;
    setState(() {
      while (_names.length < last.length) {
        _names.add(TextEditingController());
      }
      for (var i = 0; i < last.length && i < kMaxPlayers; i++) {
        _names[i].text = last[i];
      }
    });
  }

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _clean => _names.map((c) => c.text.trim()).toList();

  String? get _error {
    final n = _clean;
    if (n.any((e) => e.isEmpty)) return null;
    final lower = n.map((e) => e.toLowerCase()).toSet();
    if (lower.length != n.length) return 'Her oyuncunun adı farklı olmalı.';
    return null;
  }

  bool get _valid =>
      _clean.every((e) => e.isNotEmpty) &&
      _error == null &&
      _names.length >= kMinPlayers;

  int _rounds = kRounds;
  final Set<QCat> _cats = {...QCat.values}..remove(QCat.gece);
  bool _useCustom = true;
  bool _timer = false;
  bool _funny = true;
  List<String> _custom = const [];

  MatchSettings get _settings => MatchSettings(
    rounds: _rounds,
    categories: _cats.length == QCat.values.length ? const {} : {..._cats},
    customQuestions: _useCustom ? _custom : const [],
    writeSeconds: _timer ? 60 : 0,
    funnyVote: _funny,
  );

  int get _poolSize => _settings.pool().length;

  Future<void> _start() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_lastNamesKey, _clean);
    final match = OfflineMatch.create(
      _clean,
      prefs: prefs,
      settings: _settings,
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => OfflineGameScreen(match: match)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return EmuPage(
      header: TopBar(
        title: 'Tek telefonda oyna',
        onClose: () => Navigator.of(context).pop(),
      ),
      bottom: EmuButton(
        label: 'Maçı başlat',
        glyph: PixelGlyph.spark,
        onPressed: _valid && _poolSize >= _rounds ? _start : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Kimler oynuyor?', style: EmuText.title),
          const SizedBox(height: 6),
          const Text(
            '3–6 kişi. Telefon her cevaptan önce sıradaki kişiye geçer.',
            style: TextStyle(color: EmuColors.inkSoft),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < _names.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 44,
                    decoration: BoxDecoration(
                      color:
                          EmuColors.cardCycle[i % EmuColors.cardCycle.length],
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _names[i],
                      maxLength: 20,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: i == _names.length - 1
                          ? TextInputAction.done
                          : TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: '${i + 1}. oyuncunun adı',
                        counterText: '',
                      ),
                    ),
                  ),
                  if (_names.length > kMinPlayers)
                    IconButton(
                      tooltip: 'Oyuncuyu çıkar',
                      onPressed: () =>
                          setState(() => _names.removeAt(i).dispose()),
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                    ),
                ],
              ),
            ),
          if (_names.length < kMaxPlayers)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () =>
                    setState(() => _names.add(TextEditingController())),
                icon: const Icon(Icons.add_rounded, color: EmuColors.purple),
                label: const Text(
                  'Oyuncu ekle',
                  style: TextStyle(
                    color: EmuColors.purple,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          if (_error != null)
            Text(
              _error!,
              style: const TextStyle(
                color: EmuColors.burgundy,
                fontWeight: FontWeight.w700,
              ),
            ),
          const SizedBox(height: 26),
          const TabLabel('Maç ayarları'),
          const SizedBox(height: 10),
          const Text(
            'Tur sayısı',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final r in kRoundOptions)
                _Choice(
                  label: '$r tur',
                  selected: _rounds == r,
                  onTap: () => setState(() => _rounds = r),
                ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Son tur her zaman Taklit turudur.',
            style: TextStyle(fontSize: 12, color: EmuColors.inkSoft),
          ),
          const SizedBox(height: 16),
          const Text(
            'Kategoriler',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in QCat.values)
                _Choice(
                  label: c == QCat.gece ? '🌙 ${c.label}' : c.label,
                  selected: _cats.contains(c),
                  onTap: () => setState(() {
                    if (!_cats.remove(c)) _cats.add(c);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _poolSize < _rounds
                ? 'Bu seçimle yeterli kart yok. Kategori ekle.'
                : '$_poolSize kart arasından seçilecek.',
            style: TextStyle(
              fontSize: 12,
              color: _poolSize < _rounds ? EmuColors.coral : EmuColors.inkSoft,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _useCustom && _custom.isNotEmpty,
            onChanged: _custom.isEmpty
                ? null
                : (v) => setState(() => _useCustom = v),
            title: Text('Kendi kartlarımızı kat (${_custom.length})'),
            subtitle: const Text(
              'Alt menüdeki Deste sekmesinden kart yazabilirsin.',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _timer,
            onChanged: (v) => setState(() => _timer = v),
            title: const Text('Yazma süresi: 60 saniye'),
            subtitle: const Text(
              'Süre dolunca yazılan gönderilir; boşsa kart eklenmez.',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _funny,
            onChanged: (v) => setState(() => _funny = v),
            title: const Text('En komik cevap oylaması'),
            subtitle: const Text(
              'Her turda masa bir kartı seçer, yazarı +1 alır.',
            ),
          ),
        ],
      ),
    );
  }
}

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
    m.addListener(_onChange);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    m.removeListener(_onChange);
    super.dispose();
  }

  bool _recorded = false;

  void _onChange() {
    if (m.stage == OfflineStage.finished && !_recorded) {
      _recorded = true;
      MatchHistory.record(m.names, m.results);
    }
    setState(() {});
  }

  /// Aynı oyuncular ve ayarlarla yeni maç (Taklit hedefleri ve sorular yeniden çekilir).
  Future<void> _rematch() async {
    final prefs = await SharedPreferences.getInstance();
    final next = OfflineMatch.create(
      m.players.map((p) => p.name).toList(),
      prefs: prefs,
      settings: m.settings,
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
        title: const Text('Maçtan çık?'),
        content: const Text('Maç kaydedilir, ana ekrandan devam edebilirsin.'),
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
          Navigator.of(context).pop();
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
    final menu = IconButton(
      tooltip: 'Menü',
      onPressed: _menu,
      icon: const Icon(Icons.more_horiz_rounded, color: EmuColors.ink),
    );
    switch (m.stage) {
      case OfflineStage.roundIntro:
        return EmuPage(
          header: TopBar(
            title: 'Tur ${m.roundNo}/${m.totalRounds}',
            trailing: menu,
          ),
          bottom: EmuButton(
            label: 'Cevapları topla',
            glyph: PixelGlyph.phone,
            onPressed: m.startRound,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                m.isImitation ? 'Son tur: Taklit!' : 'Herkes bu kartı görsün',
                style: EmuText.title,
              ),
              const SizedBox(height: 6),
              Text(
                m.isImitation
                    ? 'Herkese gizlice bir arkadaşının adı verilecek. Cevabını onun ağzından yaz. Biri cevabını o kişiye yakıştırırsa bonus puan senin.'
                    : 'Telefon sırayla elden ele dolaşacak. Herkes en fazla 120 karakterlik bir cevap yazar.',
                style: const TextStyle(color: EmuColors.inkSoft, height: 1.35),
              ),
              const SizedBox(height: 16),
              QuestionCard(
                roundNo: m.roundNo,
                totalRounds: m.totalRounds,
                question: m.question,
              ),
              const SizedBox(height: 16),
              ScoreTable(totals: m.totals, names: m.names),
            ],
          ),
        );
      case OfflineStage.handoffWrite:
        return HandoffView(
          name: m.currentPlayer.name,
          subtitle: m.isImitation
              ? 'Gizli taklit görevin seni bekliyor.'
              : 'Sıra sende: cevabını yaz.',
          color: m.isImitation ? EmuColors.burgundy : EmuColors.midnight,
          onReady: m.ready,
          onMenu: _menu,
          step: m.turn + 1,
          total: m.players.length,
        );
      case OfflineStage.write:
        return AnswerComposer(
          key: ValueKey('write-${m.currentPlayer.id}'),
          roundNo: m.roundNo,
          totalRounds: m.totalRounds,
          question: m.question,
          imitationTargetName: m.currentTarget,
          timeLimit: m.settings.writeSeconds,
          onTimeout: (t) => m.submitAnswer(t, timedOut: true),
          header: TopBar(
            title:
                '${m.currentPlayer.name} yazıyor · ${m.turn + 1}/${m.players.length}',
          ),
          onSubmit: m.submitAnswer,
        );
      case OfflineStage.handoffGuess:
        return HandoffView(
          name: m.currentPlayer.name,
          subtitle: 'Tahmin sırası sende. Kartları isimlerle eşleştir.',
          color: EmuColors.emerald,
          onReady: m.ready,
          onMenu: _menu,
          step: m.turn + 1,
          total: m.players.length,
        );
      case OfflineStage.guess:
        final p = m.currentPlayer;
        return GuessBoard(
          key: ValueKey('guess-${p.id}'),
          roundNo: m.roundNo,
          totalRounds: m.totalRounds,
          question: m.question,
          cards: m.cardsFor(p.id).map((e) => AnonCard(e.key, e.value)).toList(),
          names: m.namesFor(p.id),
          header: TopBar(
            title:
                '${p.name} tahmin ediyor · ${m.turn + 1}/${m.players.length}',
          ),
          onLock: (g) {
            try {
              m.submitGuess(g);
            } on ArgumentError catch (e) {
              showEmuSnack(context, '${e.message}');
            }
          },
        );
      case OfflineStage.reveal:
        final r = m.lastResult!;
        return EmuPage(
          header: TopBar(title: 'Herkes baksın', trailing: menu),
          bottom: EmuButton(
            label: m.roundNo >= m.totalRounds
                ? 'Final skorları'
                : 'Sonraki tur',
            glyph: PixelGlyph.spark,
            onPressed: m.nextRound,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RevealList(
                result: r,
                names: m.names,
                question: m.question,
                onFunny: m.settings.funnyVote ? m.setFunny : null,
              ),
              const SizedBox(height: 8),
              ScoreTable(totals: m.totals, names: m.names, gained: r.points),
            ],
          ),
        );
      case OfflineStage.finished:
        return FinalView(
          results: m.results,
          names: m.names,
          questionOf: m.questionOf,
          onExit: () => Navigator.of(context).pop(),
          onRematch: _rematch,
        );
    }
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? EmuColors.purple : EmuColors.surface,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: (selected ? EmuColors.purple : EmuColors.ink).withValues(
                  alpha: selected ? 0.3 : 0.06,
                ),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : EmuColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
