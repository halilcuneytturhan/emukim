import 'dart:math';

/// EmuKim kuralları: hem offline oyun hem de sunucu ile aynı mantık.
const int kMinPlayers = 3;
const int kMaxPlayers = 6;
const int kRounds = 5; // varsayılan
const List<int> kRoundOptions = [3, 5, 7];
const int kMaxAnswerLength = 120;

/// Son tur her zaman Taklit turudur.
bool isImitationRound(int roundNo, [int totalRounds = kRounds]) =>
    roundNo == totalRounds;

/// Her oyuncuya kendisi dışında bir hedef atar; herkes tam bir kez hedef olur.
/// Dönen map: oyuncu -> taklit edeceği oyuncu.
Map<String, String> assignImitationTargets(List<String> players, Random rng) {
  if (players.length < 2) {
    throw ArgumentError('Taklit için en az 2 oyuncu gerekir');
  }
  if (players.toSet().length != players.length) {
    throw ArgumentError('Oyuncu kimlikleri benzersiz olmalı');
  }
  while (true) {
    final shuffled = List<String>.of(players)..shuffle(rng);
    var ok = true;
    for (var i = 0; i < players.length; i++) {
      if (players[i] == shuffled[i]) {
        ok = false;
        break;
      }
    }
    if (ok) {
      return {for (var i = 0; i < players.length; i++) players[i]: shuffled[i]};
    }
  }
}

/// Maç için tekrarsız soru sırası seçer.
List<int> pickQuestions(int poolSize, int count, Random rng) {
  if (poolSize < count) throw ArgumentError('Soru havuzu yetersiz');
  final ids = List<int>.generate(poolSize, (i) => i)..shuffle(rng);
  return ids.take(count).toList();
}

class RevealCard {
  RevealCard({
    required this.cardId,
    required this.text,
    required this.authorId,
    this.imitatedId,
    required this.guesses,
  });

  final String cardId;
  final String text;
  final String authorId;
  final String? imitatedId;

  /// tahminci -> tahmin edilen yazar
  final Map<String, String> guesses;

  int get correctCount => guesses.values.where((g) => g == authorId).length;
  int get wrongCount => guesses.length - correctCount;
  int get bonus => imitatedId == null
      ? 0
      : guesses.values.where((g) => g == imitatedId).length;

  Map<String, dynamic> toJson() => {
    'card_id': cardId,
    'text': text,
    'author_id': authorId,
    'imitated_id': imitatedId,
    'guesses': guesses,
  };

  factory RevealCard.fromJson(Map<String, dynamic> j) => RevealCard(
    cardId: j['card_id'] as String,
    text: j['text'] as String,
    authorId: j['author_id'] as String,
    imitatedId: j['imitated_id'] as String?,
    guesses: Map<String, String>.from(
      (j['guesses'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
  );
}

class RoundResult {
  RoundResult({
    required this.roundNo,
    required this.questionId,
    required this.cards,
    required this.points,
    required this.skipped,
    this.isImitation = false,
    this.funnyCardId,
    this.question,
  });

  /// Sunucudan gelen soru metni (online kendi kartlarda kimlik yoktur).
  final String? question;

  final int roundNo;
  final bool isImitation;

  /// Masanın "en komik" seçtiği kart (yazarı +1 puan alır).
  final String? funnyCardId;
  final int questionId;
  final List<RevealCard> cards;
  final Map<String, int> points;
  final bool skipped;

  Map<String, dynamic> toJson() => {
    'round_no': roundNo,
    'question_id': questionId,
    'cards': cards.map((c) => c.toJson()).toList(),
    'points': points,
    'skipped': skipped,
    'is_imitation': isImitation,
    'funny_card_id': funnyCardId,
  };

  factory RoundResult.fromJson(Map<String, dynamic> j) => RoundResult(
    roundNo: j['round_no'] as int,
    questionId: j['question_id'] as int? ?? -1,
    cards: ((j['cards'] as List?) ?? const [])
        .map((e) => RevealCard.fromJson((e as Map).cast<String, dynamic>()))
        .toList(),
    points: ((j['points'] as Map?) ?? const {}).map(
      (k, v) => MapEntry(k as String, (v as num).toInt()),
    ),
    skipped: j['skipped'] as bool? ?? false,
    isImitation: j['is_imitation'] as bool? ?? false,
    funnyCardId: j['funny_card_id'] as String?,
    question: j['question'] as String?,
  );

  /// En komik kart seçimini değiştirir; eski seçimin puanını geri alır.
  RoundResult withFunny(String? cardId) {
    final p = Map.of(points);
    final old = cards.where((c) => c.cardId == funnyCardId).firstOrNull;
    if (old != null) p[old.authorId] = (p[old.authorId] ?? 1) - 1;
    final neu = cards.where((c) => c.cardId == cardId).firstOrNull;
    if (neu != null) p[neu.authorId] = (p[neu.authorId] ?? 0) + 1;
    return RoundResult(
      roundNo: roundNo,
      questionId: questionId,
      cards: cards,
      points: p,
      skipped: skipped,
      isImitation: isImitation,
      funnyCardId: neu?.cardId,
      question: question,
    );
  }
}

/// Bir tahminin geçerli olup olmadığını denetler.
/// [guess]: kart -> tahmin edilen yazar.
String? validateGuess({
  required String guesserId,
  required Map<String, String> guess,
  required Set<String> allowedCards,
  required Set<String> playerIds,
}) {
  final used = <String>{};
  for (final e in guess.entries) {
    if (!allowedCards.contains(e.key)) return 'Geçersiz kart';
    if (e.value == guesserId) return 'Kendini seçemezsin';
    if (!playerIds.contains(e.value)) return 'Geçersiz oyuncu';
    if (!used.add(e.value)) return 'Bir isim iki kez kullanılamaz';
  }
  return null;
}

/// Turu puanlar. [answers]: yazar -> cevap metni (yalnızca gelen cevaplar).
/// [cardIds]: yazar -> kart kimliği. [guesses]: tahminci -> (kart -> yazar).
/// [targets]: yazar -> taklit edilen (yalnızca Taklit turunda).
RoundResult scoreRound({
  required int roundNo,
  required int questionId,
  required List<String> players,
  required Map<String, String> answers,
  required Map<String, String> cardIds,
  required Map<String, Map<String, String>> guesses,
  Map<String, String>? targets,
}) {
  final points = {for (final p in players) p: 0};
  if (answers.length < 2) {
    return RoundResult(
      roundNo: roundNo,
      questionId: questionId,
      cards: [
        for (final a in answers.entries)
          RevealCard(
            cardId: cardIds[a.key]!,
            text: a.value,
            authorId: a.key,
            imitatedId: targets?[a.key],
            guesses: const {},
          ),
      ],
      points: points,
      skipped: true,
      isImitation: targets != null,
    );
  }
  final cardAuthor = {for (final a in answers.keys) cardIds[a]!: a};
  final perCard = {for (final c in cardAuthor.keys) c: <String, String>{}};
  final players0 = players.toSet();

  for (final g in guesses.entries) {
    final guesser = g.key;
    final allowed = cardAuthor.entries
        .where((e) => e.value != guesser)
        .map((e) => e.key);
    final err = validateGuess(
      guesserId: guesser,
      guess: g.value,
      allowedCards: allowed.toSet(),
      playerIds: players0,
    );
    if (err != null) continue; // geçersiz tahmin puan almaz
    for (final e in g.value.entries) {
      final author = cardAuthor[e.key]!;
      perCard[e.key]![guesser] = e.value;
      if (e.value == author) {
        points[guesser] = points[guesser]! + 1;
      } else if (targets != null && targets[author] == e.value) {
        points[author] = points[author]! + 1;
      }
    }
  }

  final cards =
      cardAuthor.entries
          .map(
            (e) => RevealCard(
              cardId: e.key,
              text: answers[e.value]!,
              authorId: e.value,
              imitatedId: targets?[e.value],
              guesses: perCard[e.key]!,
            ),
          )
          .toList()
        ..sort((a, b) => a.cardId.compareTo(b.cardId));

  return RoundResult(
    roundNo: roundNo,
    questionId: questionId,
    cards: cards,
    points: points,
    skipped: false,
    isImitation: targets != null,
  );
}

Map<String, int> totalScores(List<String> players, List<RoundResult> rounds) {
  final t = {for (final p in players) p: 0};
  for (final r in rounds) {
    r.points.forEach((k, v) => t[k] = (t[k] ?? 0) + v);
  }
  return t;
}

List<String> winners(Map<String, int> totals) {
  if (totals.isEmpty) return const [];
  final best = totals.values.reduce(max);
  return totals.entries
      .where((e) => e.value == best)
      .map((e) => e.key)
      .toList();
}

class FoolingAnswer {
  FoolingAnswer(this.round, this.card);
  final RoundResult round;
  final RevealCard card;
}

/// En çok kişiyi yanıltan cevap (eşitlikte ilk bulunan).
FoolingAnswer? mostFoolingAnswer(List<RoundResult> rounds) {
  FoolingAnswer? best;
  for (final r in rounds) {
    if (r.skipped) continue;
    for (final c in r.cards) {
      if (c.wrongCount == 0) continue;
      if (best == null || c.wrongCount > best.card.wrongCount) {
        best = FoolingAnswer(r, c);
      }
    }
  }
  return best;
}

String randomId(Random rng) {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return List.generate(16, (_) => chars[rng.nextInt(chars.length)]).join();
}

/// Maç sonu ödülü.
class Award {
  const Award(this.title, this.description, this.winners, this.value);
  final String title;
  final String description;
  final List<String> winners;
  final int value;
}

List<String> _topOf(Map<String, int> m) {
  if (m.isEmpty) return const [];
  final best = m.values.reduce(max);
  if (best <= 0) return const [];
  return m.entries.where((e) => e.value == best).map((e) => e.key).toList();
}

/// Maç sonu ödüllerini hesaplar. Değeri 0 olan ödül verilmez.
List<Award> computeAwards(List<String> players, List<RoundResult> rounds) {
  final detective = {for (final p in players) p: 0};
  final fooler = {for (final p in players) p: 0};
  final giveaway = {for (final p in players) p: 0};
  final comedian = {for (final p in players) p: 0};
  for (final r in rounds) {
    if (r.skipped) continue;
    for (final c in r.cards) {
      for (final g in c.guesses.entries) {
        if (g.value == c.authorId) {
          detective[g.key] = (detective[g.key] ?? 0) + 1;
          giveaway[c.authorId] = (giveaway[c.authorId] ?? 0) + 1;
        } else {
          fooler[c.authorId] = (fooler[c.authorId] ?? 0) + 1;
        }
      }
      if (r.funnyCardId == c.cardId) {
        comedian[c.authorId] = (comedian[c.authorId] ?? 0) + 1;
      }
    }
  }
  Award? a(String t, String d, Map<String, int> m) {
    final w = _topOf(m);
    return w.isEmpty ? null : Award(t, d, w, m[w.first]!);
  }

  return [
    a('Dedektif', 'En çok yazarı doğru bilen', detective),
    a(
      'Herkesi kandıran',
      'Cevapları en çok yanlış kişiye yakıştırılan',
      fooler,
    ),
    a('Kendini ele veren', 'Cevapları en kolay tanınan', giveaway),
    a('Komedyen', 'En çok "en komik" seçilen', comedian),
  ].whereType<Award>().toList();
}
