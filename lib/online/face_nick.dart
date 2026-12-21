/// Online'da seçilen hayvan, takma adın başında emoji olarak taşınır
/// ("🦊 Ece"): sunucuda ek alan gerekmez, eski sürümlerde de düzgün görünür.
abstract final class FaceNick {
  /// kFaceNames ile aynı sırada.
  static const emojis = [
    '🐱', '🦊', '🐼', '🐸', '🐰', '🐻', //
    '🐶', '🦁', '🐨', '🐧', '🐵', '🦉',
  ];

  /// Sunucu sınırı 20; emoji ve boşluk 2 karakter.
  static const maxLength = 18;

  static String encode(int face, String name) => '${emojis[face]} $name';

  static (int?, String) decode(String nick) {
    final i = emojis.indexWhere((e) => nick.startsWith('$e '));
    if (i < 0) return (null, nick);
    final name = nick.substring(emojis[i].length + 1).trim();
    return name.isEmpty ? (null, nick) : (i, name);
  }
}
