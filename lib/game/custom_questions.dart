import 'package:shared_preferences/shared_preferences.dart';

/// Grubun kendi yazdığı durum kartları (yalnızca bu telefonda saklanır).
abstract final class CustomQuestions {
  static const key = 'emukim.custom.v1';
  static const maxLength = 160;

  static Future<List<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(key) ?? <String>[];
  }

  static Future<void> save(List<String> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(key, [
      for (final q in list)
        if (q.trim().isNotEmpty) q.trim(),
    ]);
  }
}
