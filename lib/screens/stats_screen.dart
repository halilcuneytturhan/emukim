import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/history.dart';
import '../theme/palette.dart';
import '../widgets/pixel.dart';
import '../widgets/surfaces.dart';
import '../widgets/ui.dart';

/// Yerel istatistikler: kim kimi ne kadar tanıyor.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  MatchHistory? _h;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance()
        .then(MatchHistory.load)
        .then((h) => mounted ? setState(() => _h = h) : null);
  }

  String _cap(String s) => s.isEmpty
      ? s
      : s[0] == 'i'
      ? 'İ${s.substring(1)}'
      : s[0].toUpperCase() + s.substring(1);

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('İstatistikleri sil?'),
        content: const Text('Bu telefondaki tüm maç geçmişi silinir.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(MatchHistory.key);
    setState(() => _h = MatchHistory(0, {}));
  }

  @override
  Widget build(BuildContext context) {
    final h = _h;
    final stats = h?.stats ?? const <PairStat>[];
    return EmuPage(
      header: TopBar(
        title: 'İstatistikler',
        onClose: () => Navigator.of(context).pop(),
        trailing: stats.isEmpty
            ? null
            : IconButton(
                tooltip: 'Geçmişi sil',
                onPressed: _reset,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: EmuColors.ink,
                ),
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Kim kimi ne kadar tanıyor?'),
          const SizedBox(height: 16),
          FolderCard(
            color: EmuColors.night,
            tabLabel: 'Bu telefonda',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DotMatrixText(
                  (h?.matches ?? 0).toString().padLeft(2, '0'),
                  dot: 7,
                  color: Colors.white,
                ),
                const SizedBox(height: 10),
                Text(
                  'oynanmış maç',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (stats.isEmpty)
            const Text(
              'Bir maç bitirince burada kimin kimi ne kadar doğru bildiği görünecek.',
              textAlign: TextAlign.center,
              style: TextStyle(color: EmuColors.inkSoft),
            ),
          for (final s in stats)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: EmuColors.surface,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: EmuColors.ink.withValues(alpha: 0.06),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_cap(s.guesser)}  →  ${_cap(s.author)}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        '${s.correct}/${s.total} doğru',
                        style: EmuText.tab(EmuColors.label, size: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: s.rate,
                      minHeight: 8,
                      color: EmuColors.purple,
                      backgroundColor: EmuColors.paperDeep,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
