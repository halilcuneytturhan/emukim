import 'package:emukim/feedback/sfx.dart';
import 'package:emukim/online/face_nick.dart';
import 'package:emukim/online/online_service.dart';
import 'package:emukim/screens/online_screens.dart';
import 'package:emukim/theme/palette.dart';
import 'package:emukim/widgets/faces.dart';
import 'package:emukim/widgets/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Sunucuya bağlanmayan servis: durumu test verir, çağrıları kaydeder.
class FakeService extends OnlineService {
  FakeService()
    : super(
        SupabaseClient(
          'http://localhost',
          'test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );
  final calls = <String>[];
  Map<String, String>? sent;

  void push(Map<String, dynamic> json) {
    state = OnlineState.fromJson(json, receivedAt: DateTime.now().toUtc());
    notifyListeners();
  }

  @override
  Future<void> open(String roomId) async {}
  @override
  void close() {}
  @override
  Future<void> setReady(bool ready) async => calls.add('ready');
  @override
  Future<void> start() async => calls.add('start');
  @override
  Future<void> nextRound() async => calls.add('next');
  @override
  Future<void> submitGuesses(Map<String, String> g) async => sent = g;
  @override
  Future<void> submitAnswer(String text) async => calls.add('answer:$text');
  @override
  Future<void> leave() async => calls.add('leave');
}

Map<String, dynamic> room(
  String phase, {
  int players = 6,
  bool ready = true,
  Map<String, dynamic> extra = const {},
}) => {
  'room': {
    'id': 'r',
    'code': '123456',
    'host_id': 'u0',
    'status': phase == 'lobby' ? 'lobby' : 'playing',
    'round_no': 1,
    'round_count': 3,
    'phase': phase,
    'question': 'Kargocu gelmedi ama geldim diyor. Ne yazarsın?',
    'is_imitation': false,
    'answers_count': 2,
    'guesses_count': 1,
    'player_count': players,
    'state_version': 1,
  },
  'me': 'u0',
  'players': [
    for (var i = 0; i < players; i++)
      {
        'user_id': 'u$i',
        'nickname': 'Oyuncu $i',
        'seat': i,
        'is_ready': ready,
        'score': i,
      },
  ],
  ...extra,
};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Fx.soundOn.value = false;
  });

  Future<FakeService> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(320, 568) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final svc = FakeService();
    await t.pumpWidget(
      MaterialApp(
        theme: buildEmuTheme(),
        home: OnlineRoomScreen(service: svc, roomId: 'r'),
      ),
    );
    return svc;
  }

  Future<void> settle(WidgetTester t) async {
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    expect(t.takeException(), isNull);
  }

  test('hayvan takma adın başında taşınır, çakışınca boştaki verilir', () {
    final nick = FaceNick.encode(6, 'Ece');
    expect(nick, '🐶 Ece');
    expect(FaceNick.decode(nick), (6, 'Ece'));
    expect(FaceNick.decode('Ece'), (null, 'Ece'));
    expect(FaceNick.emojis.length, kFaceNames.length);
    for (final e in FaceNick.emojis) {
      expect(e.runes.length, 1, reason: 'sunucu sınırı 20 karakter');
    }
    final json = room('lobby', players: 4);
    final players = json['players'] as List;
    for (final (i, n) in ['🐶 Ece', '🐶 Can', 'Deniz', '🐱 Ali'].indexed) {
      (players[i] as Map)['nickname'] = n;
    }
    final s = OnlineState.fromJson(json, receivedAt: DateTime.now().toUtc());
    expect(s.names.values, ['Ece', 'Can', 'Deniz', 'Ali']);
    expect(s.faces, {'u0': 6, 'u1': 1, 'u2': 2, 'u3': 0});
  });

  testWidgets('hayvan seçici: yerleşmeden değişen seçim görünür olur', (
    t,
  ) async {
    Widget app(int v) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            child: FacePicker(value: v, onChanged: (_) {}),
          ),
        ),
      ),
    );
    await t.pumpWidget(app(0), phase: EnginePhase.build);
    await t.pumpWidget(app(9));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.bySemanticsLabel('Penguen'), findsOneWidget);
  });

  test('odadan çıkarılan oyuncu sonraki odaya girebilir', () {
    final svc = OnlineService(
      SupabaseClient(
        'http://localhost',
        'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      ),
    )..removed = true;
    svc.close();
    expect(svc.removed, isFalse);
  });

  testWidgets('maçtan çıkılabilir, önce sorulur', (t) async {
    final svc = await pump(t);
    svc.push(room('guessing', extra: {'guess_locked': true}));
    await settle(t);
    await t.tap(find.byTooltip('Kapat'));
    await settle(t);
    expect(find.text('Oyundan çık?'), findsOneWidget);
    await t.tap(find.text('Vazgeç'));
    await settle(t);
    expect(find.text('1/6 hazır'), findsOneWidget);
    await t.tap(find.byTooltip('Kapat'));
    await settle(t);
    await t.tap(find.text('Çık'));
    await settle(t);
    expect(find.byType(OnlineRoomScreen), findsNothing);
  });

  testWidgets('lobide hazır olmayan kişi ismiyle beklenir', (t) async {
    final svc = await pump(t);
    final json = room('lobby', players: 3);
    ((json['players'] as List)[2] as Map)['is_ready'] = false;
    svc.push(json);
    await settle(t);
    expect(find.text('Oyuncu 2 bekleniyor'), findsOneWidget);
    expect(find.text('En az 3 kişi'), findsNothing);
  });

  testWidgets('lobide geri tuşu da odadan çıkarır', (t) async {
    final svc = await pump(t);
    svc.push(room('lobby'));
    await settle(t);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(svc.calls, contains('leave'));
  });

  testWidgets('atılınca açık pencereyle birlikte oda da kapanır', (t) async {
    final svc = FakeService();
    await t.pumpWidget(
      MaterialApp(
        theme: buildEmuTheme(),
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => Navigator.of(c).push(
              MaterialPageRoute<void>(
                builder: (_) => OnlineRoomScreen(service: svc, roomId: 'r'),
              ),
            ),
            child: const Text('gir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('gir'));
    await settle(t);
    svc.push(room('lobby'));
    await settle(t);
    await t.tap(find.byTooltip('Oyuncuyu şikâyet et veya engelle'));
    await settle(t);
    svc
      ..removed = true
      ..push(room('lobby'));
    await settle(t);
    await settle(t);
    expect(find.byType(OnlineRoomScreen), findsNothing);
    expect(find.text('gir'), findsOneWidget);
  });

  testWidgets('beraberlikte dar kutuda isimler okunur', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 112,
            height: 150,
            child: FaceTile(face: 0, name: 'Muhammed', note: '12 puan'),
          ),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    expect(t.getRect(find.text('Muhammed')).width, greaterThan(50));
  });

  testWidgets('emojili uzun metin oyunun saydığı sınırda kesilir', (t) async {
    final c = TextEditingController();
    addTearDown(c.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: Material(
          child: TextField(
            controller: c,
            inputFormatters: const [MaxRunes(12)],
          ),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), '👨‍👩‍👧👨‍👩‍👧👨‍👩‍👧');
    expect(c.text, '👨‍👩‍👧👨‍👩‍👧');
  });

  testWidgets('süre biterken yazılan cevap bir kez gönderilir', (t) async {
    final svc = await pump(t);
    void left(int seconds) {
      final json = room('writing');
      (json['room'] as Map)['phase_ends_at'] = DateTime.now()
          .toUtc()
          .add(Duration(seconds: seconds))
          .toIso8601String();
      svc.push(json);
    }

    left(40);
    await settle(t);
    await t.enterText(find.byType(TextField), 'yoldayım');
    await settle(t);
    expect(svc.calls, isEmpty);
    left(1);
    await settle(t);
    left(1);
    await settle(t);
    expect(svc.calls, ['answer:yoldayım']);
  });

  testWidgets('lobi: kendiliğinden hazır olunur, 3 kişiyle başlar', (t) async {
    final svc = await pump(t);
    svc.push(room('lobby', players: 2, ready: false));
    await settle(t);
    expect(svc.calls, ['ready']);
    expect(find.text('En az 3 kişi'), findsOneWidget);
    svc.push(room('lobby'));
    await settle(t);
    await t.tap(find.text('Başla'));
    await settle(t);
    expect(svc.calls.last, 'start');
    expect(find.byTooltip('Oyuncuyu şikâyet et veya engelle'), findsOneWidget);
  });

  testWidgets('yazma, bekleme, tahmin (6 kişi, küçük telefon)', (t) async {
    final svc = await pump(t);
    svc.push(room('writing'));
    await settle(t);
    expect(find.text('Gönder'), findsOneWidget);
    svc.push(room('writing', extra: {'my_answer': 'x'}));
    await settle(t);
    expect(find.text('2/6 hazır'), findsOneWidget);
    svc.push(
      room(
        'guessing',
        extra: {
          'cards': [
            for (var i = 1; i < 6; i++) {'card_id': 'c$i', 'text': 'cevap $i'},
          ],
        },
      ),
    );
    await settle(t);
    for (var i = 1; i < 6; i++) {
      await t.ensureVisible(find.text('Oyuncu $i'));
      await t.tap(find.text('Oyuncu $i'));
      await settle(t);
    }
    expect(svc.sent, {for (var i = 1; i < 6; i++) 'c$i': 'u$i'});
  });

  testWidgets('sonuç: yazar kendiliğinden açılır, sonra puanlar', (t) async {
    final svc = await pump(t);
    svc.push(
      room(
        'reveal',
        extra: {
          'reveals': [
            {
              'round_no': 1,
              'cards': [
                {
                  'card_id': 'c1',
                  'text': 'geldim ya',
                  'author_id': 'u1',
                  'guesses': {
                    for (final i in [0, 2, 3, 4, 5]) 'u$i': 'u1',
                  },
                },
              ],
              'points': {'u0': 1},
            },
          ],
        },
      ),
    );
    await settle(t);
    await t.pump(const Duration(seconds: 1));
    await settle(t);
    expect(find.text('Oyuncu 1'), findsOneWidget);
    await t.tap(find.text('Puanlar'));
    await settle(t);
    await t.tap(find.text('Sonraki tur'));
    await settle(t);
    expect(svc.calls.last, 'next');
  });
}
