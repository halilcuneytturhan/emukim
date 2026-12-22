import 'dart:math';

import 'package:emukim/widgets/legal_links.dart';
import 'package:emukim/game/offline_game.dart';
import 'package:emukim/game/questions.dart';
import 'package:emukim/game/rules.dart';
import 'package:emukim/main.dart';
import 'package:emukim/feedback/sfx.dart';
import 'package:emukim/online/invite_links.dart';
import 'package:emukim/screens/final_view.dart';
import 'package:emukim/screens/privacy_screen.dart';
import 'package:emukim/screens/splash_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('deste: 150+ benzersiz kart, her kategoride en az 10', () {
    expect(kQuestionBank.length, greaterThanOrEqualTo(150));
    expect(kQuestions.toSet().length, kQuestions.length);
    for (final c in QCat.values) {
      expect(
        kQuestionBank.where((q) => q.cat == c).length,
        greaterThanOrEqualTo(10),
        reason: c.label,
      );
    }
  });

  test('3 turluk maç: son tur Taklit, sorular seçili kategoriden', () {
    final m = OfflineMatch.create(
      ['A', 'B', 'C'],
      rng: Random(1),
      settings: const MatchSettings(rounds: 3, categories: {QCat.gece}),
    );
    final gece = {
      for (final q in kQuestionBank)
        if (q.cat == QCat.gece) q.text,
    };
    expect(m.questionTexts.length, 3);
    expect(m.questionTexts.every(gece.contains), isTrue);
    expect(isImitationRound(3, m.totalRounds), isTrue);
    expect(isImitationRound(3), isFalse, reason: 'varsayılan 5 tur');
  });

  test('kendi kartlarımız desteye karışır', () {
    final m = OfflineMatch.create(
      ['A', 'B', 'C'],
      rng: Random(2),
      settings: const MatchSettings(
        rounds: 3,
        categories: {QCat.okul},
        customQuestions: [
          'X1 ne yazarsın?',
          'X2 ne yazarsın?',
          'X3 ne yazarsın?',
        ],
      ),
    );
    final pool = m.settings.pool();
    expect(pool.where((p) => p.$1 < 0).length, 3);
    expect(
      () => OfflineMatch.create(
        ['A', 'B', 'C'],
        settings: const MatchSettings(
          rounds: 7,
          categories: {QCat.gece},
          customQuestions: [],
        ),
      ),
      returnsNormally,
      reason: 'gece paketi 7 tura yeter',
    );
  });

  test('süre dolunca boş cevap desteye eklenmez', () {
    final m = OfflineMatch.create(['A', 'B', 'C'], rng: Random(3));
    m.startRound();
    m.ready();
    m.submitAnswer('', timedOut: true);
    expect(m.answers, isEmpty);
    expect(m.stage, OfflineStage.handoffWrite);
    expect(
      () {
        m.ready();
        m.submitAnswer('');
      },
      throwsArgumentError,
      reason: 'süre dolmadan boş cevap olmaz',
    );
  });

  test(
    'en komik oyu: +1, değiştirince geri alınır, ikinci dokunuş kaldırır',
    () {
      final m = OfflineMatch.create(['A', 'B', 'C'], rng: Random(4));
      m.startRound();
      for (var i = 0; i < 3; i++) {
        m.ready();
        m.submitAnswer('c$i');
      }
      for (var i = 0; i < 3; i++) {
        m.ready();
        m.submitGuess({});
      }
      final r = m.lastResult!;
      final c0 = r.cards[0], c1 = r.cards[1];
      m.setFunny(c0.cardId);
      expect(m.totals[c0.authorId], 1);
      m.setFunny(c1.cardId);
      expect(m.totals[c0.authorId], 0);
      expect(m.totals[c1.authorId], 1);
      m.setFunny(c1.cardId);
      expect(m.totals.values.every((v) => v == 0), isTrue);
    },
  );

  testWidgets('büyük yazı boyutu (1.3x) ve küçük ekranda taşma yok', (t) async {
    t.view.physicalSize = const Size(320, 568) * 3;
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue =
        1.6; // uygulama 1.3'te sınırlar
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(const EmuKimApp());
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    // altı oyuncuyla da sığar
    for (var i = 0; i < 3; i++) {
      await t.tap(find.bySemanticsLabel('Oyuncu ekle'));
      await t.pumpAndSettle();
    }
    expect(t.takeException(), isNull);
    expect(find.text('İsim yaz'), findsNWidgets(6));
    expect(find.bySemanticsLabel('Oyuncu ekle'), findsNothing);
    await t.tap(find.text('Oyna'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.ensureVisible(find.text('İsimsiz oyna'));
    await t.pumpAndSettle();
    await t.tap(find.text('İsimsiz oyna'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.tap(find.text('Benim!'));
    t.view.viewInsets = const FakeViewPadding(bottom: 260 * 3);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'açılış: logo ve slogan, sonra ana ekran; dokununca hemen geçer',
    (t) async {
      await t.pumpWidget(const EmuKimApp());
      await t.pump(const Duration(milliseconds: 1200));
      expect(find.bySemanticsLabel('EmuKim'), findsWidgets);
      expect(find.text('K'), findsOneWidget);
      expect(find.text('Online oyna'), findsNothing);
      await t.tap(find.byType(SplashScreen));
      await t.pumpAndSettle();
      expect(find.text('Online oyna'), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
    },
  );

  test('davet bağlantısından oda kodu', () {
    expect(InviteLinks.codeFrom(Uri.parse('emukim://katil/123456')), '123456');
    expect(
      InviteLinks.codeFrom(Uri.parse('emukim://katil?kod=654321')),
      '654321',
    );
    expect(InviteLinks.codeFrom(Uri.parse('emukim://katil/12345')), isNull);
    expect(InviteLinks.codeFrom(Uri.parse('https://katil/123456')), isNull);
    expect(InviteLinks.linkFor('000123'), 'emukim://katil/000123');
  });

  testWidgets(
    'online maç sonu: soru metni sunucudan gelir (kendi kart dahil)',
    (t) async {
      Fx.soundOn.value = false;
      final r = RoundResult.fromJson({
        'round_no': 1,
        'question_id': null,
        'question': 'Bizim özel kartımız: ne yazarsın?',
        'is_imitation': false,
        'skipped': false,
        'cards': [
          {
            'card_id': 'k1',
            'text': 'kesin Can',
            'author_id': 'a',
            'guesses': {'b': 'c'},
          },
          {
            'card_id': 'k2',
            'text': 'Ece yazmıştır',
            'author_id': 'b',
            'guesses': {'a': 'b'},
          },
        ],
        'points': {'a': 1},
      });
      t.view.physicalSize = const Size(390, 844) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: FinalView(
            results: [r],
            names: const {'a': 'Ece', 'b': 'Mert', 'c': 'Can'},
            onExit: () {},
          ),
        ),
      );
      await t.pump(const Duration(seconds: 5));
      expect(t.takeException(), isNull);
      expect(find.textContaining('Ece kazandı'), findsOneWidget);
      await t.tap(find.byTooltip('En çok yanıltan cevabı paylaş'));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Bizim özel kartımız: ne yazarsın?'), findsOneWidget);
    },
  );

  testWidgets('gizlilik: telefondaki veriler silinir', (t) async {
    SharedPreferences.setMockInitialValues({
      'emukim.history.v1': '{}',
      'emukim.custom.v1': <String>['x'],
      'baska.uygulama': 'kalsın',
    });
    await t.pumpWidget(const MaterialApp(home: PrivacyScreen()));
    final delete = find.text('Bu telefondaki verileri sil');
    await t.ensureVisible(delete); // reklam kutusu düğmeyi aşağı itti
    await t.tap(delete);
    await t.pumpAndSettle();
    await t.tap(find.text('Sil'));
    await t.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('emukim.history.v1'), isNull);
    expect(prefs.getStringList('emukim.custom.v1'), isNull);
    expect(prefs.getString('baska.uygulama'), 'kalsın');
  });

  testWidgets('gizlilik politikası ve koşullar uygulamadan açılır', (t) async {
    final opened = <Uri>[];
    LegalLinks.fakeOpen = (u) async {
      opened.add(u);
      return true;
    };
    addTearDown(() => LegalLinks.fakeOpen = null);
    await t.pumpWidget(const MaterialApp(home: PrivacyScreen()));
    for (final label in ['Gizlilik politikası', 'Kullanım koşulları']) {
      await t.ensureVisible(find.text(label));
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }
    expect(opened, [LegalLinks.privacy, LegalLinks.terms]);
  });
}
