import 'package:emukim/ads/ads.dart';
import 'package:emukim/game/offline_game.dart';
import 'package:emukim/screens/offline_screens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Biten bir maç (ekran açmadan, kurallarla oynanır).
OfflineMatch finishedMatch(SharedPreferences prefs) {
  final m = OfflineMatch.create(
    ['Ece', 'Can', 'Deniz'],
    prefs: prefs,
    settings: quickSettings,
  );
  while (m.stage != OfflineStage.finished) {
    playRound(m);
    m.nextRound();
  }
  return m;
}

void playRound(OfflineMatch m) {
  m.startRound();
  for (var i = 0; i < m.players.length; i++) {
    m.ready();
    m.submitAnswer('cevap $i');
  }
  for (var i = 0; i < m.players.length; i++) {
    m.ready();
    final id = m.currentPlayer.id;
    m.submitGuess({
      for (final (n, c) in m.cardsFor(id).indexed)
        c.key: m.namesFor(id).keys.elementAt(n),
    });
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    Ads.fakeRewarded = null;
    Ads.fakeInterstitial = null;
    Ads.instance.rewardedReady.value = false;
  });

  test('geçiş reklamı iki bitmiş maçta bir çıkar', () async {
    var shown = 0;
    Ads.fakeInterstitial = () => shown++;
    final seen = <int>[];
    for (var i = 0; i < 5; i++) {
      await Ads.instance.matchFinished();
      seen.add(shown);
    }
    expect(seen, [0, 1, 1, 2, 2]);
  });

  test(
    'ek tur: yeni soru, taklit değil, puanlar sürer, maçta bir kez',
    () async {
      final m = finishedMatch(await SharedPreferences.getInstance());
      expect(m.canAddBonusRound, isTrue);
      final before = m.totals;
      m.addBonusRound();
      expect(m.roundNo, 4);
      expect(m.totalRounds, 4);
      expect(m.isImitation, isFalse);
      expect(m.questionIds.toSet(), hasLength(4));
      expect(m.totals, before);
      playRound(m);
      expect(m.results.last.isImitation, isFalse);
      m.nextRound();
      expect(m.stage, OfflineStage.finished);
      expect(m.results, hasLength(4));
      expect(m.canAddBonusRound, isFalse);
      m.addBonusRound();
      expect(m.totalRounds, 4);
    },
  );

  test('ek tur yarıda kalırsa kaldığı yerden sürer', () async {
    final prefs = await SharedPreferences.getInstance();
    finishedMatch(prefs)
      ..addBonusRound()
      ..startRound();
    final r = (await OfflineMatch.restore(prefs))!;
    expect((r.roundNo, r.totalRounds, r.isImitation), (4, 4, false));
    expect(r.question, isNotEmpty);
  });

  for (final size in const [Size(320, 568), Size(390, 844)]) {
    testWidgets('sonuç ekranında ödüllü reklam düğmesi ($size)', (t) async {
      t.view.physicalSize = size * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final m = finishedMatch(await SharedPreferences.getInstance());
      await t.pumpWidget(MaterialApp(home: OfflineGameScreen(match: m)));
      await t.pumpAndSettle();
      final offer = find.text('Reklam izle, 1 tur daha');
      expect(offer, findsNothing, reason: 'reklam hazır değilken görünmez');

      Ads.instance.rewardedReady.value = true;
      await t.pumpAndSettle();
      expect(offer, findsOneWidget);
      expect(t.takeException(), isNull);

      // yarıda kapatılan reklam tur vermez
      Ads.fakeRewarded = () async => false;
      await t.tap(offer);
      await t.pumpAndSettle();
      expect(m.stage, OfflineStage.finished);

      Ads.fakeRewarded = () async => true;
      await t.tap(offer);
      await t.pumpAndSettle();
      expect(m.stage, OfflineStage.handoffWrite);
      expect(find.text('Benim!'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
