import 'dart:math';

import 'package:emukim/game/questions.dart';
import 'package:emukim/game/rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Taklit dağıtımı', () {
    test('herkes tam bir kez taklit edilir, kimseye kendi adı çıkmaz', () {
      for (var n = kMinPlayers; n <= kMaxPlayers; n++) {
        final players = [for (var i = 0; i < n; i++) 'p$i'];
        for (var seed = 0; seed < 500; seed++) {
          final t = assignImitationTargets(players, Random(seed));
          expect(t.keys.toSet(), players.toSet());
          expect(
            t.values.toSet(),
            players.toSet(),
            reason: 'herkes bir kez hedef',
          );
          for (final e in t.entries) {
            expect(e.key, isNot(e.value));
          }
        }
      }
    });
  });

  test('soru havuzu: en az 40 özgün soru, maçta tekrar yok', () {
    expect(kQuestions.length, greaterThanOrEqualTo(40));
    expect(kQuestions.toSet().length, kQuestions.length);
    for (var seed = 0; seed < 200; seed++) {
      final q = pickQuestions(kQuestions.length, kRounds, Random(seed));
      expect(q.toSet().length, kRounds);
    }
  });

  final players = ['a', 'b', 'c', 'd'];
  final answers = {'a': 'A', 'b': 'B', 'c': 'C', 'd': 'D'};
  final cards = {'a': 'ka', 'b': 'kb', 'c': 'kc', 'd': 'kd'};

  test('normal tur: doğru bilinen her yazar için 1 puan', () {
    final r = scoreRound(
      roundNo: 1,
      questionId: 0,
      players: players,
      answers: answers,
      cardIds: cards,
      guesses: {
        'a': {'kb': 'b', 'kc': 'c', 'kd': 'd'}, // 3 doğru
        'b': {'ka': 'c', 'kc': 'a', 'kd': 'd'}, // 1 doğru
        'c': {'ka': 'a', 'kb': 'a'}, // aynı isim iki kez: geçersiz
      },
    );
    expect(r.points, {'a': 3, 'b': 1, 'c': 0, 'd': 0});
    expect(r.skipped, isFalse);
    final ka = r.cards.firstWhere((c) => c.cardId == 'ka');
    expect(ka.wrongCount, 1);
  });

  test('kendi kartına veya kendine tahmin puan getirmez', () {
    final r = scoreRound(
      roundNo: 1,
      questionId: 0,
      players: players,
      answers: answers,
      cardIds: cards,
      guesses: {
        'a': {'ka': 'b'},
        'b': {'ka': 'b'},
      },
    );
    expect(r.points.values.every((v) => v == 0), isTrue);
  });

  test(
    'Taklit turu: gerçek yazar +1, taklit edilene yakıştırma yazara bonus',
    () {
      final targets = {'a': 'b', 'b': 'c', 'c': 'd', 'd': 'a'};
      final r = scoreRound(
        roundNo: kImitationRound,
        questionId: 0,
        players: players,
        answers: answers,
        cardIds: cards,
        targets: targets,
        guesses: {
          'c': {'ka': 'b'}, // a'nın kartı, b taklit edildi -> a bonus
          'd': {
            'ka': 'b',
            'kb': 'c',
          }, // a bonus; b de bonus (b, c'yi taklit etti)
          'b': {'ka': 'a'}, // doğru: b +1
        },
      );
      expect(r.points['a'], 2);
      expect(r.points['b'], 1 + 1);
      final ka = r.cards.firstWhere((c) => c.cardId == 'ka');
      expect(ka.imitatedId, 'b');
      expect(ka.bonus, 2);
    },
  );

  test('ikiden az cevap: tur puansız', () {
    final r = scoreRound(
      roundNo: 2,
      questionId: 0,
      players: players,
      answers: {'a': 'A'},
      cardIds: {'a': 'ka'},
      guesses: {
        'b': {'ka': 'a'},
      },
    );
    expect(r.skipped, isTrue);
    expect(r.points.values.every((v) => v == 0), isTrue);
  });

  test('eşitlikte ortak kazananlar', () {
    expect(winners({'a': 3, 'b': 3, 'c': 1}), unorderedEquals(['a', 'b']));
  });

  test('en çok yanıltan cevap', () {
    final r = scoreRound(
      roundNo: 1,
      questionId: 0,
      players: players,
      answers: answers,
      cardIds: cards,
      guesses: {
        'a': {'kb': 'c', 'kc': 'b'},
        'b': {'kc': 'a'},
        'd': {'kc': 'a', 'kb': 'b'},
      },
    );
    final f = mostFoolingAnswer([r])!;
    expect(f.card.authorId, 'c');
    expect(f.card.wrongCount, 3);
  });
}
