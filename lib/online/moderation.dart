import 'package:shared_preferences/shared_preferences.dart';

/// Online moddaki kullanıcı içeriği için istemci tarafı denetim
/// (App Store kuralı 1.2): uygunsuz ifade filtresi ve engellenen oyuncular.
/// Şikâyetler sunucuya gider (OnlineService.report, migration 0006).
abstract final class Moderation {
  static const offensiveMessage =
      'Bu metinde uygunsuz bir ifade var. Lütfen değiştir.';
  static const blockedName = 'Engellenen oyuncu';
  static const blockedText = '(engellediğin oyuncunun cevabı gizlendi)';

  // Kelimenin başında geçerse yakalananlar (tekrarlı harfler tek harfe
  // indirildikten sonra karşılaştırılır: "yarrak" -> "yarak").
  static const _prefixes = [
    'amcık',
    'amcik',
    'amına',
    'amina',
    'aminak',
    'amınak',
    'amını',
    'amini',
    'orospu',
    'orosbu',
    'oruspu',
    'siktir',
    'siker',
    'sikey',
    'sikim',
    'sikik',
    'siksin',
    'sikiş',
    'sikerim',
    'sokuk',
    'yarak',
    'yarag',
    'taşak',
    'tasak',
    'götver',
    'gotver',
    'götlek',
    'gotlek',
    'götünü',
    'gotunu',
    'ibne',
    'ipne',
    'pezevenk',
    'pezeveng',
    'kahpe',
    'kaltak',
    'fahişe',
    'fahise',
    'gavat',
    'yavşak',
    'yavsak',
    'şerefsiz',
    'serefsiz',
    'dalyarak',
    'sürtük',
    'surtuk',
    'kancık',
    'kancik',
    'puşt',
    'pust',
    'kevaşe',
    'kevase',
    'gerizekal',
    'piçkurusu',
    'fuck',
    'motherfuck',
    'shit',
    'bitch',
    'cunt',
    'pussy',
    'nigger',
    'nigga',
    'whore',
    'slut',
    'faggot',
    'retard',
  ];

  // Yalnızca kelimenin tamamıysa yakalananlar (başka kelimelerin içinde
  // masum geçtikleri için: "götürmek", "sikke", "ambar"...).
  static const _exact = {
    'am',
    'amk',
    'amq',
    'aq',
    'mk',
    'oç',
    'oc',
    'sik',
    'sg',
    'göt',
    'got',
    'piç',
    'pic',
    'sikko',
    'dick',
    'cock',
    'gerizekalı',
    'gerizekali',
  };

  static final _word = RegExp(r'[\p{L}\p{N}@$]+', unicode: true);
  static final _collapse = RegExp(r'(.)\1+');

  static String _lower(String s) =>
      s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  static String _norm(String token) {
    var t = _lower(token);
    const leet = {
      '0': 'o',
      '1': 'i',
      '3': 'e',
      '4': 'a',
      '5': 's',
      '7': 't',
      '@': 'a',
      r'$': 's',
    };
    leet.forEach((k, v) => t = t.replaceAll(k, v));
    return t.replaceAllMapped(_collapse, (m) => m[1]!);
  }

  static final _prefixesNorm = [for (final p in _prefixes) _norm(p)];
  static final _exactNorm = {for (final e in _exact) _norm(e)};

  static bool _bad(String token) {
    final n = _norm(token);
    if (n.isEmpty) return false;
    if (_exactNorm.contains(n)) return true;
    return _prefixesNorm.any(n.startsWith);
  }

  /// Metinde uygunsuz bir kelime var mı?
  static bool isOffensive(String text) =>
      _word.allMatches(text).any((m) => _bad(m[0]!));

  /// Uygunsuz kelimeleri aynı uzunlukta yıldızla örter.
  static String mask(String text) => text.replaceAllMapped(
    _word,
    (m) => _bad(m[0]!) ? '*' * m[0]!.length : m[0]!,
  );

  // ---- Engellenen oyuncular (yalnızca bu cihazda) ----

  static const _blockKey = 'emukim.blocked_users';
  static final Set<String> _blocked = {};

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _blocked
        ..clear()
        ..addAll(p.getStringList(_blockKey) ?? const []);
    } catch (_) {}
  }

  static bool isBlocked(String userId) => _blocked.contains(userId);

  static Future<void> block(String userId) async {
    _blocked.add(userId);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_blockKey, _blocked.toList());
    } catch (_) {}
  }

  static Future<void> unblockAll() async {
    _blocked.clear();
    try {
      (await SharedPreferences.getInstance()).remove(_blockKey);
    } catch (_) {}
  }

  /// Ekranda gösterilecek takma ad.
  static String nick(String userId, String nickname) =>
      isBlocked(userId) ? blockedName : mask(nickname);

  /// Ekranda gösterilecek cevap metni (yazar biliniyorsa).
  static String answer(String text, {String? authorId}) =>
      authorId != null && isBlocked(authorId) ? blockedText : mask(text);
}
