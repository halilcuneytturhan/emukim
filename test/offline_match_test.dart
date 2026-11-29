import 'dart:convert';
import 'dart:math';

import 'package:emukim/game/offline_game.dart';
import 'package:emukim/game/rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Herkesin gerçek yazarları bildiği bir tahmin üretir.
  Map<String, String> perfectGuess(OfflineMatch m, String me) {
    final byCard = {for (final e in m.cardIds.entries) e.value: e.key};
    return {for (final c in m.cardsFor(me)) c.key: byCard[c.key]!};
  }

  test('tek telefonda 5 turluk maç baştan sona biter', () async {
    final prefs = await SharedPreferences.getInstance();
    final m = OfflineMatch.create(
      ['Ece', 'Mert', 'Zeynep', 'Can'],
      rng: Random(1),
      prefs: prefs,
    );
    for (var round = 1; round <= kRounds; round++) {
      expect(m.stage, OfflineStage.roundIntro);
      m.startRound();
      for (var i = 0; i < 4; i++) {
        expect(m.stage, OfflineStage.handoffWrite);
        m.ready();
        expect(m.stage, OfflineStage.write);
        if (m.isImitation) {
          expect(m.currentTarget, isNot(m.currentPlayer.name));
        }
        m.submitAnswer('cevap ${m.currentPlayer.name} $round');
      }
      for (var i = 0; i < 4; i++) {
        expect(m.stage, OfflineStage.handoffGuess);
        m.ready();
        final me = m.currentPlayer.id;
        expect(m.cardsFor(me).length, 3, reason: 'kendi kartı listede yok');
        expect(m.namesFor(me).containsKey(me), isFalse);
        m.submitGuess(perfectGuess(m, me));
      }
      expect(m.stage, OfflineStage.reveal);
      // çift dokunma: reveal'da tekrar tahmin/cevap etkisiz
      m.submitGuess({});
      m.submitAnswer('x');
      m.nextRound();
    }
    expect(m.stage, OfflineStage.finished);
    expect(m.results.length, kRounds);
    // herkes her turda 3 doğru bildi
    expect(m.totals.values.toSet(), {3 * kRounds});
    expect(winners(m.totals).length, 4);
    expect(
      prefs.getString(OfflineMatch.storageKey),
      isNull,
      reason: 'biten maç silinir',
    );
  });

  test('kayıt gizli ekranı açık bırakmaz; kaldığı yerden sürer', () async {
    final prefs = await SharedPreferences.getInstance();
    final m = OfflineMatch.create(
      ['Ece', 'Mert', 'Zeynep'],
      rng: Random(2),
      prefs: prefs,
    );
    m.startRound();
    m.ready();
    m.submitAnswer('ilk cevap');
    m.ready(); // ikinci oyuncunun yazma ekranı açık
    expect(m.stage, OfflineStage.write);
    final saved = jsonDecode(
      prefs.getString(OfflineMatch.storageKey)!,
    ) as Map<String, dynamic>;
    expect(saved['stage'], 'handoffWrite');

    final restored = (await OfflineMatch.restore(prefs))!;
    expect(restored.stage, OfflineStage.handoffWrite);
    expect(restored.turn, 1);
    expect(restored.answers.length, 1);
  });

  test('arka plana alınınca gizli ekran kapanır', () {
    final m = OfflineMatch.create(['Ece', 'Mert', 'Zeynep'], rng: Random(3));
    m.startRound();
    m.ready();
    m.hideSecret();
    expect(m.stage, OfflineStage.handoffWrite);
  });

  test('aynı ismi iki karta veren tahmin reddedilir', () {
    final m = OfflineMatch.create(['Ece', 'Mert', 'Zeynep'], rng: Random(4));
    m.startRound();
    for (var i = 0; i < 3; i++) {
      m.ready();
      m.submitAnswer('c$i');
    }
    m.ready();
    final me = m.currentPlayer.id;
    final cards = m.cardsFor(me);
    final other = m.namesFor(me).keys.first;
    expect(
      () => m.submitGuess({cards[0].key: other, cards[1].key: other}),
      throwsArgumentError,
    );
    expect(m.stage, OfflineStage.guess);
  });
}
