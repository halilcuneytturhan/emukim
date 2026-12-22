import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'questions.dart';
import 'rules.dart';

/// Tek telefonda oynanan maçın aşamaları.
enum OfflineStage {
  roundIntro, // herkese durum kartı
  handoffWrite, // "Telefonu X'e ver" (yazma)
  write,
  handoffGuess,
  guess,
  reveal, // masadakiler sonuçları birlikte izler
  finished,
}

class OfflinePlayer {
  OfflinePlayer(this.id, this.name, [this.face = 0]);
  final String id;
  final String name;

  /// Hayvan resminin sırası.
  final int face;
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'face': face};
  factory OfflinePlayer.fromJson(Map<String, dynamic> j) => OfflinePlayer(
    j['id'] as String,
    j['name'] as String,
    j['face'] as int? ?? int.parse((j['id'] as String).substring(1)),
  );
}

/// Yerel maç durumu. Her eylemden sonra diske yazılır; uygulama kapansa bile
/// kaldığı aşamadan sürer. Gizli ekranlar diske "devir ekranı" olarak döner.
/// Maç ayarları.
class MatchSettings {
  const MatchSettings({
    this.rounds = kRounds,
    this.categories = const {},
    this.customQuestions = const [],
    this.writeSeconds = 0,
    this.funnyVote = true,
  });

  final int rounds;

  /// Boşsa tüm kategoriler.
  final Set<QCat> categories;
  final List<String> customQuestions;

  /// 0 = süre sınırı yok.
  final int writeSeconds;
  final bool funnyVote;

  Map<String, dynamic> toJson() => {
    'rounds': rounds,
    'categories': categories.map((c) => c.code).toList(),
    'custom': customQuestions,
    'writeSeconds': writeSeconds,
    'funnyVote': funnyVote,
  };

  factory MatchSettings.fromJson(Map<String, dynamic>? j) => j == null
      ? const MatchSettings()
      : MatchSettings(
          rounds: j['rounds'] as int? ?? kRounds,
          categories: {
            for (final c in (j['categories'] as List? ?? const []))
              QCat.fromCode(c as String),
          },
          customQuestions: (j['custom'] as List? ?? const []).cast<String>(),
          writeSeconds: j['writeSeconds'] as int? ?? 0,
          funnyVote: j['funnyVote'] as bool? ?? true,
        );

  /// Seçili kategorilere ve kendi sorulara göre soru havuzu.
  /// Dönen kayıt: (kimlik, metin). Kendi sorularının kimliği negatiftir.
  List<(int, String)> pool() => [
    for (var i = 0; i < kQuestionBank.length; i++)
      if (categories.isEmpty || categories.contains(kQuestionBank[i].cat))
        (i, kQuestionBank[i].text),
    for (var i = 0; i < customQuestions.length; i++)
      if (customQuestions[i].trim().isNotEmpty)
        (-1 - i, customQuestions[i].trim()),
  ];
}

class OfflineMatch extends ChangeNotifier {
  OfflineMatch._({
    required this.players,
    required this.questionIds,
    required this.questionTexts,
    required this.targets,
    required this.settings,
    required this._rng,
  });

  static const storageKey = 'emukim.offline.v1';

  final List<OfflinePlayer> players;
  final List<int> questionIds;
  final List<String> questionTexts;
  final MatchSettings settings;
  final Map<String, String> targets; // Taklit turu: oyuncu -> taklit edeceği
  final Random _rng;

  int roundNo = 1;
  OfflineStage stage = OfflineStage.roundIntro;
  int turn = 0; // sıradaki oyuncunun indeksi (yazma/tahmin)
  List<int> order = []; // bu turdaki oyuncu sırası
  final Map<String, String> answers = {}; // yazar -> cevap
  final Map<String, String> cardIds = {}; // yazar -> kart kimliği
  final Map<String, Map<String, String>> guesses =
      {}; // tahminci -> kart -> yazar
  final List<RoundResult> results = [];
  SharedPreferences? _prefs;

  static OfflineMatch create(
    List<String> names, {
    List<int>? faces,
    Random? rng,
    SharedPreferences? prefs,
    MatchSettings settings = const MatchSettings(),
  }) {
    final r = rng ?? Random.secure();
    final pool = settings.pool()..shuffle(r);
    if (pool.length < settings.rounds) {
      throw ArgumentError('Seçili kategorilerde yeterli soru yok');
    }
    final picked = pool.take(settings.rounds).toList();
    if (names.length < kMinPlayers || names.length > kMaxPlayers) {
      throw ArgumentError('3-6 oyuncu gerekir');
    }
    final players = [
      for (var i = 0; i < names.length; i++)
        OfflinePlayer('p$i', names[i].trim(), faces?[i] ?? i),
    ];
    final m = OfflineMatch._(
      players: players,
      questionIds: [for (final q in picked) q.$1],
      questionTexts: [for (final q in picked) q.$2],
      settings: settings,
      targets: assignImitationTargets(players.map((p) => p.id).toList(), r),
      rng: r,
    ).._prefs = prefs;
    m._newOrder();
    m._save();
    return m;
  }

  // ------------------------------------------------------------ okuma
  String get question => questionTexts[roundNo - 1];
  int get totalRounds => questionTexts.length;
  bool get isImitation => isImitationRound(roundNo, settings.rounds);

  /// Maç başına bir ek tur (ödüllü reklamla) oynanabilir.
  bool get canAddBonusRound =>
      stage == OfflineStage.finished && totalRounds == settings.rounds;
  String questionOf(RoundResult r) => questionTexts[r.roundNo - 1];
  OfflinePlayer get currentPlayer => players[order[turn]];
  Map<String, String> get names => {for (final p in players) p.id: p.name};
  Map<String, int> get faces => {for (final p in players) p.id: p.face};
  Map<String, int> get totals =>
      totalScores(players.map((p) => p.id).toList(), results);
  RoundResult? get lastResult => results.isEmpty ? null : results.last;

  String? get currentTarget =>
      isImitation ? names[targets[currentPlayer.id]] : null;

  OfflinePlayer? get currentTargetPlayer => isImitation
      ? players.firstWhere((p) => p.id == targets[currentPlayer.id])
      : null;

  /// Sıradaki oyuncunun tahmin edeceği kartlar (kendi kartı hariç), sabit karışık sırada.
  List<MapEntry<String, String>> cardsFor(String playerId) {
    final list =
        answers.entries
            .where((e) => e.key != playerId)
            .map((e) => MapEntry(cardIds[e.key]!, e.value))
            .toList()
          ..sort((a, b) => a.key.compareTo(b.key));
    return list;
  }

  Map<String, String> namesFor(String playerId) => {
    for (final p in players)
      if (p.id != playerId) p.id: p.name,
  };

  // ------------------------------------------------------------ eylemler
  void startRound() {
    if (stage != OfflineStage.roundIntro) return;
    stage = OfflineStage.handoffWrite;
    turn = 0;
    _changed();
  }

  void ready() {
    if (stage == OfflineStage.handoffWrite) {
      stage = OfflineStage.write;
    } else if (stage == OfflineStage.handoffGuess) {
      stage = OfflineStage.guess;
    } else {
      return;
    }
    _changed();
  }

  /// Uygulama arka plana alınınca gizli ekranı kapat.
  void hideSecret() {
    if (stage == OfflineStage.write) {
      stage = OfflineStage.handoffWrite;
      _changed();
    } else if (stage == OfflineStage.guess) {
      stage = OfflineStage.handoffGuess;
      _changed();
    }
  }

  /// [timedOut]: süre doldu; boş cevap desteye eklenmez.
  void submitAnswer(String text, {bool timedOut = false}) {
    if (stage != OfflineStage.write) return;
    final t = text.trim();
    if ((t.isEmpty && !timedOut) || t.runes.length > kMaxAnswerLength) {
      throw ArgumentError('Cevap 1-$kMaxAnswerLength karakter olmalı');
    }
    final id = currentPlayer.id;
    if (t.isNotEmpty) {
      answers[id] = t;
      cardIds[id] = randomId(_rng);
    }
    if (turn + 1 < players.length) {
      turn++;
      stage = OfflineStage.handoffWrite;
    } else {
      _newOrder();
      turn = 0;
      stage = OfflineStage.handoffGuess;
    }
    _changed();
  }

  void submitGuess(Map<String, String> guess) {
    if (stage != OfflineStage.guess) return;
    final id = currentPlayer.id;
    final allowed = cardsFor(id).map((e) => e.key).toSet();
    final err = validateGuess(
      guesserId: id,
      guess: guess,
      allowedCards: allowed,
      playerIds: players.map((p) => p.id).toSet(),
    );
    if (err != null) throw ArgumentError(err);
    guesses[id] = Map.of(guess);
    if (turn + 1 < players.length) {
      turn++;
      stage = OfflineStage.handoffGuess;
    } else {
      results.add(
        scoreRound(
          roundNo: roundNo,
          questionId: questionIds[roundNo - 1],
          players: players.map((p) => p.id).toList(),
          answers: answers,
          cardIds: cardIds,
          guesses: guesses,
          targets: isImitation ? targets : null,
        ),
      );
      stage = OfflineStage.reveal;
    }
    _changed();
  }

  /// Masanın seçtiği en komik cevap (aynı karta tekrar dokununca kaldırılır).
  void setFunny(String? cardId) {
    if (stage != OfflineStage.reveal || !settings.funnyVote) return;
    final r = results.removeLast();
    results.add(r.withFunny(r.funnyCardId == cardId ? null : cardId));
    _changed();
  }

  void nextRound() {
    if (stage != OfflineStage.reveal) return;
    if (roundNo >= totalRounds) {
      stage = OfflineStage.finished;
    } else {
      _advance();
    }
    _changed();
  }

  void _advance() {
    roundNo++;
    answers.clear();
    cardIds.clear();
    guesses.clear();
    _newOrder();
    turn = 0;
    stage = OfflineStage.roundIntro;
  }

  /// Biten maça, puanlar sürerken yeni sorulu bir tur ekler (taklit değildir).
  void addBonusRound() {
    if (!canAddBonusRound) return;
    final pool = settings.pool()
      ..removeWhere((q) => questionIds.contains(q.$1))
      ..shuffle(_rng);
    if (pool.isEmpty) return;
    questionIds.add(pool.first.$1);
    questionTexts.add(pool.first.$2);
    _advance();
    _changed();
  }

  void _newOrder() {
    order = List.generate(players.length, (i) => i)..shuffle(_rng);
  }

  void _changed() {
    _save();
    notifyListeners();
  }

  // ------------------------------------------------------------ kalıcılık
  Map<String, dynamic> toJson() => {
    'players': players.map((p) => p.toJson()).toList(),
    'questionIds': questionIds,
    'questionTexts': questionTexts,
    'settings': settings.toJson(),
    'targets': targets,
    'roundNo': roundNo,
    // gizli aşamalar devir ekranı olarak saklanır
    'stage':
        (stage == OfflineStage.write
                ? OfflineStage.handoffWrite
                : stage == OfflineStage.guess
                ? OfflineStage.handoffGuess
                : stage)
            .name,
    'turn': turn,
    'order': order,
    'answers': answers,
    'cardIds': cardIds,
    'guesses': guesses,
    'results': results.map((r) => r.toJson()).toList(),
  };

  static OfflineMatch fromJson(
    Map<String, dynamic> j, {
    Random? rng,
    SharedPreferences? prefs,
  }) {
    final m = OfflineMatch._(
      players: (j['players'] as List)
          .map(
            (e) => OfflinePlayer.fromJson((e as Map).cast<String, dynamic>()),
          )
          .toList(),
      questionIds: (j['questionIds'] as List).cast<int>(),
      questionTexts:
          (j['questionTexts'] as List?)?.cast<String>() ??
          [for (final i in (j['questionIds'] as List)) kQuestions[i as int]],
      settings: MatchSettings.fromJson(
        (j['settings'] as Map?)?.cast<String, dynamic>(),
      ),
      targets: Map<String, String>.from(j['targets'] as Map),
      rng: rng ?? Random.secure(),
    ).._prefs = prefs;
    m.roundNo = j['roundNo'] as int;
    m.stage = OfflineStage.values.byName(j['stage'] as String);
    m.turn = j['turn'] as int;
    m.order = (j['order'] as List).cast<int>();
    m.answers.addAll(Map<String, String>.from(j['answers'] as Map));
    m.cardIds.addAll(Map<String, String>.from(j['cardIds'] as Map));
    (j['guesses'] as Map).forEach(
      (k, v) => m.guesses[k as String] = Map<String, String>.from(v as Map),
    );
    m.results.addAll(
      (j['results'] as List).map(
        (e) => RoundResult.fromJson((e as Map).cast<String, dynamic>()),
      ),
    );
    return m;
  }

  void _save() {
    final p = _prefs;
    if (p == null) return;
    if (stage == OfflineStage.finished) {
      p.remove(storageKey);
    } else {
      p.setString(storageKey, jsonEncode(toJson()));
    }
  }

  static Future<OfflineMatch?> restore(SharedPreferences prefs) async {
    final raw = prefs.getString(storageKey);
    if (raw == null) return null;
    try {
      return fromJson(jsonDecode(raw) as Map<String, dynamic>, prefs: prefs);
    } catch (_) {
      await prefs.remove(storageKey);
      return null;
    }
  }

  static Future<void> discard(SharedPreferences prefs) =>
      prefs.remove(storageKey);
}
