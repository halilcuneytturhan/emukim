import 'package:emukim/online/moderation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('küfürleri yakalar (büyük harf, leet, tekrarlı harf)', () {
    for (final t in [
      'siktir git',
      'SİKTİR',
      'amk ya',
      'orospu çocuğu',
      'or0spu',
      'yarrrak',
      'sen bir ibnesin',
      'what the fuck',
      'göt',
      's1kt1r',
    ]) {
      expect(Moderation.isOffensive(t), isTrue, reason: t);
    }
  });

  test('masum kelimelere takılmaz', () {
    for (final t in [
      'Annemi götürmem lazım',
      'sıkıldım ya',
      'sikildim valla',
      'Ambar kapısı açık',
      'eski sevgilim aradı',
      'yaram kanadı',
      'sıkıştırma beni',
      'sikistirma',
      'mal mısın',
      'Ak Parti',
      'Ece',
      'Patates',
      'gece 3te kokoreç',
    ]) {
      expect(Moderation.isOffensive(t), isFalse, reason: t);
    }
  });

  test('maskeleme yalnızca kötü kelimeyi örter', () {
    expect(Moderation.mask('hadi siktir git'), 'hadi ****** git');
    expect(Moderation.mask('merhaba dünya'), 'merhaba dünya');
  });

  test('engellenen oyuncu gizlenir', () async {
    await Moderation.unblockAll();
    expect(Moderation.nick('u1', 'Ece'), 'Ece');
    await Moderation.block('u1');
    expect(Moderation.nick('u1', 'Ece'), Moderation.blockedName);
    expect(Moderation.answer('selam', authorId: 'u1'), Moderation.blockedText);
    expect(Moderation.answer('selam', authorId: 'u2'), 'selam');
    await Moderation.unblockAll();
  });
}
