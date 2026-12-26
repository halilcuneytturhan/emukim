import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../online/moderation.dart';
import '../online/online_service.dart';
import '../theme/palette.dart';
import '../widgets/legal_links.dart';
import '../widgets/surfaces.dart';
import '../widgets/ui.dart';

/// Bu telefonda tutulan anahtarlar (yalnızca EmuKim'in kendi verileri).
const kLocalDataKeys = [
  'emukim.players',
  'emukim.ads.matches',
  // eski sürümlerden kalanlar
  'emukim.custom.v1',
  'emukim.history.v1',
  'emukim.lastNames',
  'emukim.nickname',
  'emukim.face',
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
                style: TextStyle(color: EmuColors.alarm),
              ),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _deleteLocal() async {
    if (!await _confirm(
      'Bu telefondaki veriler silinsin mi?',
      'Kayıtlı oyun, oyuncu isimleri ve ayarlar silinir.',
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
      'Tüm odalardan çıkarılırsın; cevapların ve tahminlerin sunucudan silinir. Anonim hesabın da silinir.',
    )) {
      return;
    }
    setState(() => _busy = true);
    try {
      final svc = await OnlineService.connect();
      await svc.deleteMyData();
      if (mounted) showEmuSnack(context, 'Online verilerin silindi.');
    } catch (e) {
      if (mounted) {
        showEmuSnack(
          context,
          'Silinemedi. İnternetini kontrol edip tekrar dene.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget p(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(t, style: const TextStyle(height: 1.35, fontSize: 17)),
    );
    Widget h(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        t,
        style: const TextStyle(
          fontFamily: kDisplay,
          fontSize: 19,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
    return EmuPage(
      header: TopBar(
        title: 'Gizlilik ve veriler',
        onClose: () => Navigator.of(context).pop(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BigCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                h('Tek telefon'),
                p(
                  'Tek telefonda oynarken her şey yalnızca bu cihazda kalır: oyuncu isimleri, seçilen hayvanlar ve devam eden oyun. Bunlar internete gönderilmez.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          BigCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                h('Online'),
                p(
                  'Online oynarken e-posta ya da telefon numarası istenmez; anonim bir oturum açılır. Sunucuda takma adın, seçtiğin hayvan, odadaki cevapların ve tahminlerin tutulur.',
                ),
                p(
                  'Cevapların sonuç anına kadar diğer oyunculara gösterilmez. Odalar 24 saat hareketsiz kalınca otomatik silinir.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          BigCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                h('Reklamlar'),
                p(
                  'Maç bitince ara sıra Google AdMob reklamı çıkar; ek tur için reklam izlemek isteğe bağlıdır. Reklamlar kişiselleştirilmez, seni uygulamalar arasında izlemeyiz. Google, IP adresi ve cihaz bilgisi gibi verileri işleyebilir.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          EmuButton(
            label: 'Gizlilik politikası',
            onPressed: () => LegalLinks.open(context, LegalLinks.privacy),
          ),
          const SizedBox(height: 12),
          EmuButton(
            label: 'Kullanım koşulları',
            secondary: true,
            onPressed: () => LegalLinks.open(context, LegalLinks.terms),
          ),
          const SizedBox(height: 24),
          EmuButton(
            label: 'Bu telefondaki verileri sil',
            secondary: true,
            onPressed: _deleteLocal,
          ),
          const SizedBox(height: 12),
          EmuButton(
            label: 'Online verilerimi sil',
            secondary: true,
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
