// ignore_for_file: invalid_use_of_visible_for_testing_member
// Mağaza ekran görüntülerini uygulamanın kendi ekranlarından çeker:
//   flutter test tool/magaza_goruntuleri_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emukim/feedback/sfx.dart';
import 'package:emukim/game/rules.dart';
import 'package:emukim/online/face_nick.dart';
import 'package:emukim/screens/final_view.dart';
import 'package:emukim/screens/home_screen.dart';
import 'package:emukim/screens/online_screens.dart';
import 'package:emukim/theme/palette.dart';
import 'package:emukim/widgets/faces.dart';
import 'package:emukim/widgets/game_widgets.dart';
import 'package:emukim/widgets/ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/online_screens_test.dart' show FakeService, room;

const sizes = {'iphone_6.9': Size(430, 932), 'iphone_6.3': Size(402, 874)};
const names = {'e': 'Ece', 'c': 'Can', 'd': 'Deniz', 'z': 'Zeynep'};
const faces = {'e': 0, 'c': 7, 'd': 2, 'z': 9};
const answer = 'roman mı yazıyorsun kral';

void main() {
  final key = GlobalKey();

  setUpAll(() async {
    Motion.enabled = false;
    for (final (family, files) in [
      ('Podkova', ['Podkova-500', 'Podkova-700']),
      ('Coustard', ['Coustard-Black']),
      ('Kalam', ['Kalam-Regular']),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(rootBundle.load('assets/fonts/$f.ttf'));
      }
      await loader.load();
    }
  });

  RoundResult result(Map<String, int> points) => RoundResult(
    roundNo: 1,
    questionId: 1,
    skipped: false,
    points: points,
    cards: [
      RevealCard(
        cardId: '1',
        text: answer,
        authorId: 'c',
        guesses: const {'e': 'c', 'd': 'c', 'z': 'd'},
      ),
    ],
  );

  final shots =
      <String, (Widget Function(), Future<void> Function(WidgetTester)?)>{
        '01_ana_ekran': (() => const HomeScreen(), null),
        '02_yazma': (
          () => AnswerComposer(
            question: "Arkadaşın üç saattir 'yazıyor...' ama mesaj gelmiyor. Ne yazarsın?",
            rounds: 3,
            onSubmit: (_) {},
          ),
          (t) => t.enterText(find.byType(TextField), answer),
        ),
        '03_tahmin': (
          () => GuessBoard(
            cards: const [
              AnonCard('1', answer),
              AnonCard('2', '-'),
              AnonCard('3', '-'),
            ],
            names: {...names}..remove('e'),
            faces: faces,
            onLock: (_) {},
          ),
          null,
        ),
        '04_kim_yazdi': (
          () => RevealStepper(
            result: result(const {'e': 1, 'd': 1}),
            names: names,
            faces: faces,
            totals: const {'e': 1, 'c': 0, 'd': 1, 'z': 0},
            header: TopBar(onClose: () {}),
            last: const SizedBox(),
          ),
          (t) => t.tap(find.text('Göster')),
        ),
        '05_taklit': (
          () => AnswerComposer(
            question: 'Kargocu gelmedi ama geldim diyor. Ne yazarsın?',
            round: 3,
            rounds: 3,
            targetName: 'Can',
            targetFace: 7,
            onSubmit: (_) {},
          ),
          (t) => t.enterText(
            find.byType(TextField),
            'abi kapıdaydım valla yoktun',
          ),
        ),
        '06_kazanan': (
          () => FinalView(
            results: [
              result(const {'c': 5, 'e': 4, 'z': 3, 'd': 2}),
            ],
            names: names,
            faces: faces,
            onExit: () {},
            onRematch: () {},
          ),
          null,
        ),
        '07_online': (
          () {
            final json = room('lobby');
            (json['room'] as Map)['code'] = '482915';
            const people = [
              (0, 'Ece'),
              (7, 'Can'),
              (2, 'Deniz'),
              (9, 'Zeynep'),
              (6, 'Ali'),
              (11, 'Elif'),
            ];
            for (final (i, (face, name)) in people.indexed) {
              ((json['players'] as List)[i] as Map)['nickname'] =
                  FaceNick.encode(face, name);
            }
            final svc = FakeService();
            WidgetsBinding.instance.addPostFrameCallback((_) => svc.push(json));
            return OnlineRoomScreen(service: svc, roomId: 'r');
          },
          null,
        ),
      };

  for (final device in sizes.entries) {
    for (final shot in shots.entries) {
      testWidgets('${device.key} ${shot.key}', (t) async {
        SharedPreferences.setMockInitialValues({
          'emukim.players': ['0|Ece', '7|Can', '2|Deniz', '9|Zeynep'],
        });
        // eklenti yok; açık ses simgesi görünsün diye çalma çağrıları yutulur
        Fx.soundOn.value = shot.key == '01_ana_ekran';
        t.view
          ..physicalSize = device.value * 3
          ..devicePixelRatio = 3
          ..padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3)
          ..viewPadding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
        addTearDown(t.view.reset);
        await t.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildEmuTheme(),
              home: Material(child: shot.value.$1()),
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 600));
        await shot.value.$2?.call(t);
        // konfeti ve girişler bitsin
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 500));
        }
        await t.runAsync(() async {
          precacheFaces(t.element(find.byType(Navigator).first));
          await Future<void>.delayed(const Duration(milliseconds: 600));
        });
        await t.pump();
        await t.runAsync(() async {
          final box =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await box.toImage(pixelRatio: 3);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('store_assets/${device.key}/${shot.key}.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        });
      });
    }
  }
}
