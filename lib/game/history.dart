import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'rules.dart';

/// Yerel kişi istatistikleri: "Ece, Mert'i 8 tahminde 6 kez bildi".
/// İsimler küçük harfe çevrilerek eşleştirilir; veri yalnızca bu telefonda.
class PairStat {
  PairStat(this.guesser, this.author, this.correct, this.total);
  final String guesser;
  final String author;
  final int correct;
  final int total;
  double get rate => total == 0 ? 0 : correct / total;
}

class MatchHistory {
  MatchHistory(this.matches, this.pairs);

  static const key = 'emukim.history.v1';

  int matches;

  /// "tahminci|yazar" -> [doğru, toplam]
  final Map<String, List<int>> pairs;

  static String _norm(String n) => n.trim().toLowerCase();

  static Future<MatchHistory> load(SharedPreferences prefs) async {
    final raw = prefs.getString(key);
    if (raw == null) return MatchHistory(0, {});
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return MatchHistory(
        j['matches'] as int? ?? 0,
        (j['pairs'] as Map).map(
          (k, v) => MapEntry(k as String, (v as List).cast<int>().toList()),
        ),
      );
    } catch (_) {
      return MatchHistory(0, {});
    }
  }

  /// Bir maçın tahminlerini istatistiğe ekler.
  void addMatch(Map<String, String> names, List<RoundResult> rounds) {
    matches++;
    for (final r in rounds) {
      if (r.skipped) continue;
      for (final c in r.cards) {
        final author = names[c.authorId];
        if (author == null) continue;
        for (final g in c.guesses.entries) {
          final guesser = names[g.key];
          if (guesser == null) continue;
          final k = '${_norm(guesser)}|${_norm(author)}';
          final v = pairs.putIfAbsent(k, () => [0, 0]);
          if (g.value == c.authorId) v[0]++;
          v[1]++;
        }
      }
    }
  }

  Future<void> save(SharedPreferences prefs) =>
      prefs.setString(key, jsonEncode({'matches': matches, 'pairs': pairs}));

  List<PairStat> get stats {
    final list = [
      for (final e in pairs.entries)
        PairStat(
          e.key.split('|')[0],
          e.key.split('|')[1],
          e.value[0],
          e.value[1],
        ),
    ];
    list.sort((a, b) {
      final c = b.rate.compareTo(a.rate);
      return c != 0 ? c : b.total.compareTo(a.total);
    });
    return list;
  }

  static Future<void> record(
    Map<String, String> names,
    List<RoundResult> rounds,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final h = await load(prefs);
    h.addMatch(names, rounds);
    await h.save(prefs);
  }
}
