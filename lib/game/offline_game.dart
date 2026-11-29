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
  OfflinePlayer(this.id, this.name);
  final String id;
  final String name;
  Map<String, dynamic> toJson() => {'id': id, 'name': name};
  factory OfflinePlayer.fromJson(Map<String, dynamic> j) =>
      OfflinePlayer(j['id'] as String, j['name'] as String);
}

/// Yerel maç durumu. Her eylemden sonra diske yazılır; uygulama kapansa bile
/// kaldığı aşamadan sürer. Gizli ekranlar diske "devir ekranı" olarak döner.
class OfflineMatch extends ChangeNotifier {
  OfflineMatch._({
    required this.players,
    required this.questionIds,
    required this.targets,
    required this._rng,
  });

  static const storageKey = 'emukim.offline.v1';

  final List<OfflinePlayer> players;
  final List<int> questionIds;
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
    Random? rng,
    SharedPreferences? prefs,
  }) {
    final r = rng ?? Random.secure();
    if (names.length < kMinPlayers || names.length > kMaxPlayers) {
      throw ArgumentError('3-6 oyuncu gerekir');
    }
    final players = [
      for (var i = 0; i < names.length; i++)
        OfflinePlayer('p$i', names[i].trim()),
    ];
    final m = OfflineMatch._(
      players: players,
      questionIds: pickQuestions(kQuestions.length, kRounds, r),
      targets: assignImitationTargets(players.map((p) => p.id).toList(), r),
      rng: r,
    ).._prefs = prefs;
    m._newOrder();
    m._save();
    return m;
  }

  // ------------------------------------------------------------ okuma
  String get question => kQuestions[questionIds[roundNo - 1]];
  bool get isImitation => isImitationRound(roundNo);
  OfflinePlayer get currentPlayer => players[order[turn]];
  Map<String, String> get names => {for (final p in players) p.id: p.name};
  Map<String, int> get totals =>
      totalScores(players.map((p) => p.id).toList(), results);
  RoundResult? get lastResult => results.isEmpty ? null : results.last;

  String? get currentTarget =>
      isImitation ? names[targets[currentPlayer.id]] : null;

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

  void submitAnswer(String text) {
    if (stage != OfflineStage.write) return;
    final t = text.trim();
    if (t.isEmpty || t.length > kMaxAnswerLength) {
      throw ArgumentError('Cevap 1-$kMaxAnswerLength karakter olmalı');
    }
    final id = currentPlayer.id;
    answers[id] = t;
    cardIds[id] = randomId(_rng);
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

  void nextRound() {
    if (stage != OfflineStage.reveal) return;
    if (roundNo >= kRounds) {
      stage = OfflineStage.finished;
    } else {
      roundNo++;
      answers.clear();
      cardIds.clear();
      guesses.clear();
      _newOrder();
      turn = 0;
      stage = OfflineStage.roundIntro;
    }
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
