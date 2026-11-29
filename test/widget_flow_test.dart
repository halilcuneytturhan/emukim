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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('ana ekran: marka, deste ve iki oyun seçeneği (küçük telefon)', (
    t,
  ) async {
    await pumpApp(t, const Size(320, 568));
    expect(find.bySemanticsLabel('EmuKim'), findsOneWidget);
    expect(find.text('Bunu kim\nyazdı?'), findsOneWidget);
    expect(find.text('Online oyna'), findsOneWidget);
    expect(find.text('Tek telefonda oyna'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('online: anahtar yoksa anlaşılır yapılandırma mesajı', (t) async {
    await pumpApp(t, const Size(360, 740));
    await tapText(t, 'Online oyna');
    expect(find.text('Online mod henüz bağlanmadı'), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(360, 740)]) {
    testWidgets('tek telefonda bir tur ($size)', (t) async {
      await pumpApp(t, size);
      await tapText(t, 'Tek telefonda oyna');
      final fields = find.byType(TextField);
      const names = ['Ece', 'Mert', 'Zeynep'];
      for (var i = 0; i < 3; i++) {
        await t.enterText(fields.at(i), names[i]);
      }
      await t.pump();
      await tapText(t, 'Maçı başlat');
      expect(find.text('Herkes bu kartı görsün'), findsOneWidget);
      await tapText(t, 'Cevapları topla');

      for (var i = 0; i < 3; i++) {
        expect(find.textContaining('Telefonu '), findsOneWidget);
        await tapText(t, 'Hazırım');
        // klavye açık: alt kısım 260 pt kaplanır
        t.view.viewInsets = FakeViewPadding(bottom: 260 * 3);
        await t.pumpAndSettle();
        await t.enterText(
          find.byType(TextField),
          'Cevap numarası $i ${'uzun' * (i == 0 ? 25 : 1)}',
        );
        await t.pump();
        await tapText(t, 'Cevabı gönder');
        t.view.resetViewInsets();
        await t.pumpAndSettle();
      }

      for (var i = 0; i < 3; i++) {
        expect(find.textContaining('Telefonu '), findsOneWidget);
        // gizli ekran açılmadan önce önceki cevaplar görünmez
        expect(find.textContaining('Cevap numarası'), findsNothing);
        await tapText(t, 'Hazırım');
        // iki kart, iki isim: sırayla eşleştir
        final state = t.state<State<OfflineGameScreen>>(
          find.byType(OfflineGameScreen),
        );
        final m = state.widget.match;
        final me = m.currentPlayer.id;
        final others = m.namesFor(me).values.toList();
        await tapText(t, others[0]);
        await tapText(t, others[1]);
        await tapText(t, 'Tahmini kilitle');
      }
      expect(find.text('Tur 1 sonuçları'), findsOneWidget);
      // kartlar kapalı gelir; tek tek dokununca ya da hepsini birden açınca döner
      expect(find.text('GERÇEK YAZAR'), findsNothing);
      await tapText(t, 'Çevirmek için dokun');
      expect(find.text('GERÇEK YAZAR'), findsOneWidget);
      await tapText(t, 'Hepsini birden aç');
      expect(find.text('GERÇEK YAZAR'), findsNWidgets(3));
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.text('Sonraki tur'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
