import 'package:emukim/game/offline_game.dart';
import 'package:emukim/main.dart';
import 'package:emukim/screens/offline_screens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpApp(WidgetTester t, Size size) async {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(const EmuKimApp());
  await t.pumpAndSettle();
}

Future<void> tapText(WidgetTester t, String text) async {
  final f = find.text(text);
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

/// Oyna'ya basar, sorulan isimleri yazar.
Future<void> play(WidgetTester t, List<String> names) async {
  await tapText(t, 'Oyna');
  for (final (i, n) in names.indexed) {
    expect(find.text('${i + 1}. oyuncu'), findsOneWidget);
    await t.enterText(find.byType(TextField), n);
    await t.pumpAndSettle();
    await tapText(t, i + 1 < names.length ? 'Sıradaki' : 'Başla');
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('ana ekran: oyuncular ve OYNA (küçük telefon)', (t) async {
    await pumpApp(t, const Size(320, 568));
    expect(find.text('İsim yaz'), findsNWidgets(3));
    expect(find.text('Oyna'), findsOneWidget);
    expect(find.text('Online oyna'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('online: anahtar yoksa anlaşılır mesaj', (t) async {
    await pumpApp(t, const Size(360, 740));
    await tapText(t, 'Online oyna');
    expect(find.text('Online mod henüz bağlanmadı'), findsOneWidget);
  });

  testWidgets('isim yazılır, aynı isim alınamaz, oyuncu çıkarılır', (t) async {
    await pumpApp(t, const Size(360, 740));
    await tapText(t, 'İsim yaz');
    await t.enterText(find.byType(TextField), 'tilki');
    await t.pumpAndSettle();
    expect(find.text('Bu isim alınmış'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Ece');
    await t.pumpAndSettle();
    expect(find.text('Oyundan çıkar'), findsNothing, reason: 'en az 3 kişi');
    // başkasının hayvanı seçilemez, boştaki seçilir
    await t.tap(find.bySemanticsLabel('Tilki'), warnIfMissed: false);
    await t.tap(find.bySemanticsLabel('Kurbağa'));
    await t.pumpAndSettle();
    await tapText(t, 'Tamam');
    expect(find.text('Ece'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Oyuncu ekle'));
    await t.pumpAndSettle();
    await t.tap(find.text('İsim yaz').last);
    await t.pumpAndSettle();
    await tapText(t, 'Oyundan çıkar');
    expect(find.text('İsim yaz'), findsNWidgets(2));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('emukim.players'), [
      '3|Ece',
      '1|Tilki',
      '2|Panda',
    ]);
  });

  testWidgets('isimler bir kez sorulur; isimsiz de oynanır', (t) async {
    await pumpApp(t, const Size(360, 740));
    await play(t, ['Ece', 'Can', 'Deniz']);
    // ilk sıra rastgele birine gelir
    expect(
      find.textContaining(RegExp("^(Ece'ye|Can'a|Deniz'e) ver\$")),
      findsOneWidget,
    );
    await t.tap(find.byTooltip('Kapat'));
    await t.pumpAndSettle();
    await tapText(t, 'Çık');
    for (final n in ['Ece', 'Can', 'Deniz']) {
      expect(find.text(n), findsOneWidget);
    }
    await tapText(t, 'Yeni oyun');
    expect(find.text('Telefonu'), findsOneWidget);
  });

  testWidgets('yarım kalan oyuna devam edilir', (t) async {
    await pumpApp(t, const Size(320, 568));
    await tapText(t, 'Oyna');
    await tapText(t, 'İsimsiz oyna');
    await t.tap(find.byTooltip('Kapat'));
    await t.pumpAndSettle();
    await tapText(t, 'Çık');
    expect(find.text('Yeni oyun'), findsOneWidget);
    expect(t.takeException(), isNull);
    await tapText(t, 'Devam et');
    expect(find.textContaining('Telefonu'), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(360, 740)]) {
    testWidgets('OYNA ile baştan sona maç ($size)', (t) async {
      await pumpApp(t, size);
      await play(t, ['Ece', 'Can', 'Muhammed Abdurrahman']);
      OfflineMatch match() =>
          t.widget<OfflineGameScreen>(find.byType(OfflineGameScreen)).match;

      for (var round = 1; round <= kQuickRounds; round++) {
        for (var i = 0; i < 3; i++) {
          expect(find.textContaining('Telefonu'), findsOneWidget);
          await tapText(t, 'Benim!');
          expect(
            t.testTextInput.isVisible,
            isTrue,
            reason: 'klavye kendiliğinden açılır',
          );
          // klavye açık: alt kısım 260 pt kaplanır
          t.view.viewInsets = const FakeViewPadding(bottom: 260 * 3);
          await t.pumpAndSettle();
          expect(
            find.textContaining('gibi yaz!'),
            round == kQuickRounds ? findsOneWidget : findsNothing,
          );
          await t.enterText(
            find.byType(TextField),
            'Cevap numarası $i ${'uzun' * (i == 0 ? 25 : 1)}',
          );
          await t.pump();
          await tapText(t, 'Gönder');
          t.view.resetViewInsets();
          await t.pumpAndSettle();
        }

        for (var i = 0; i < 3; i++) {
          // gizli ekran açılmadan önce önceki cevaplar görünmez
          expect(find.textContaining('Cevap numarası'), findsNothing);
          await tapText(t, 'Benim!');
          final m = match();
          final others = m.namesFor(m.currentPlayer.id).values.toList();
          await tapText(t, others[0]);
          // yanlış dokunuş geri alınabilir
          await t.tap(find.byTooltip('Geri al'));
          await t.pumpAndSettle();
          await tapText(t, others[1]);
          await tapText(t, others[0]); // son dokunuş kendiliğinden gönderir
        }

        for (var i = 0; i < 3; i++) {
          await tapText(t, 'Göster');
          await tapText(t, i < 2 ? 'Sıradaki' : 'Puanlar');
        }
        expect(t.takeException(), isNull);
        await tapText(
          t,
          round == kQuickRounds ? 'Kim kazandı?' : 'Sonraki tur',
        );
      }
      expect(find.text('Tekrar oyna'), findsOneWidget);
      expect(find.textContaining(RegExp('kazandı!|Berabere!')), findsOneWidget);
      expect(t.takeException(), isNull);
      await tapText(t, 'Tekrar oyna');
      expect(find.textContaining('Telefonu'), findsOneWidget);
    });
  }
}
