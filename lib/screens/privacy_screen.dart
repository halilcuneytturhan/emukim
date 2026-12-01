import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../online/moderation.dart';
import '../online/online_service.dart';
import '../theme/palette.dart';
import '../widgets/surfaces.dart';
import '../widgets/ui.dart';

/// Bu telefonda tutulan anahtarlar (yalnızca EmuKim'in kendi verileri).
const kLocalDataKeys = [
  'emukim.custom.v1',
  'emukim.history.v1',
  'emukim.lastNames',
  'emukim.nickname',
  'emukim.offline.v1',
  'emukim.sound',
  'emukim.blocked_users',
  'emukim.online_terms_v1',
];

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});
  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  bool _busy = false;

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Vazgeç'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text(
                'Sil',
                style: TextStyle(color: EmuColors.burgundy),
              ),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _deleteLocal() async {
    if (!await _confirm(
      'Bu telefondaki veriler silinsin mi?',
      'Kayıtlı maç, istatistikler, kendi kartlarınız, oyuncu isimleri ve ayarlar silinir.',
    )) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    for (final k in kLocalDataKeys) {
      await prefs.remove(k);
    }
    await Moderation.unblockAll();
    if (mounted) {
      showEmuSnack(context, 'Bu telefondaki EmuKim verileri silindi.');
    }
  }

  Future<void> _deleteOnline() async {
    if (!await _confirm(
      'Online verilerin silinsin mi?',
      'Tüm odalardan çıkarılırsın; cevapların, tahminlerin ve oyların sunucudan silinir. Anonim hesabın da silinir.',
    )) {
      return;
    }
    setState(() => _busy = true);
    try {
      final svc = await OnlineService.connect();
      await svc.deleteMyData();
      if (mounted) showEmuSnack(context, 'Online verilerin silindi.');
    } catch (e) {
      if (mounted) showEmuSnack(context, 'Silinemedi: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget p(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(t, style: const TextStyle(height: 1.4, fontSize: 15)),
    );
    return EmuPage(
      header: TopBar(
        title: 'Gizlilik ve veriler',
        onClose: () => Navigator.of(context).pop(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Neyi, nerede tutuyoruz?'),
          const SizedBox(height: 14),
          FolderCard(
            color: EmuColors.emerald,
            tabLabel: 'Tek telefon',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                p(
                  'Tek telefonda oynarken her şey yalnızca bu cihazda kalır: oyuncu isimleri, devam eden maç, istatistikler ve kendi kartlarınız. İnternete hiçbir şey gönderilmez.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FolderCard(
            color: EmuColors.midnight,
            tabLabel: 'Online',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                p(
                  'Online oynarken e-posta ya da telefon numarası istenmez; anonim bir oturum açılır. Sunucuda takma adın, odadaki cevapların, tahminlerin ve oyların tutulur.',
                ),
                p(
                  'Cevapların sonuç anına kadar diğer oyunculara gösterilmez. Odalar 24 saat hareketsiz kalınca otomatik silinir.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          EmuButton(
            label: 'Bu telefondaki verileri sil',
            color: EmuColors.ink,
            onPressed: _deleteLocal,
          ),
          const SizedBox(height: 12),
          EmuButton(
            label: 'Online verilerimi sil',
            color: EmuColors.burgundy,
            busy: _busy,
            onPressed: OnlineConfig.isConfigured ? _deleteOnline : null,
          ),
          if (!OnlineConfig.isConfigured)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Bu sürüm sunucuya bağlı değil; online veri yok.',
                textAlign: TextAlign.center,
                style: TextStyle(color: EmuColors.inkSoft),
              ),
            ),
        ],
      ),
    );
  }
}
