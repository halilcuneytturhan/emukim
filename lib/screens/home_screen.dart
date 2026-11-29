import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/offline_game.dart';
import '../theme/palette.dart';
import '../widgets/pixel.dart';
import '../widgets/surfaces.dart';
import '../widgets/ui.dart';
import 'offline_screens.dart';
import 'online_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  OfflineMatch? _saved;

  @override
  void initState() {
    super.initState();
    _checkSaved();
  }

  Future<void> _checkSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final m = await OfflineMatch.restore(prefs);
    if (mounted) setState(() => _saved = m);
  }

  Future<void> _openOffline() async {
    final saved = _saved;
    if (saved != null) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => OfflineGameScreen(match: saved)),
      );
    } else {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const OfflineSetupScreen()));
    }
    _checkSaved();
  }

  Future<void> _discard() async {
    final prefs = await SharedPreferences.getInstance();
    await OfflineMatch.discard(prefs);
    _checkSaved();
  }

  @override
  Widget build(BuildContext context) {
    return EmuPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          const Row(
            children: [
              PixelIcon(PixelGlyph.envelope, size: 30),
              SizedBox(width: 10),
              Expanded(child: TabLabel('Parti kart oyunu · 3–6 kişi')),
            ],
          ),
          const SizedBox(height: 8),
          const Text('EmuKim', style: EmuText.display),
          const SizedBox(height: 4),
          const Text(
            'Arkadaşlarını yazışma biçiminden tanıyor musun?',
            style: TextStyle(
              fontSize: 16,
              color: EmuColors.inkSoft,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: CardFan(
              front: FolderCard(
                color: EmuColors.purple,
                tabLabel: 'NO.01',
                tabAlignment: 0.32,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const PixelIcon(
                      PixelGlyph.chat,
                      size: 34,
                      fill: EmuColors.lavender,
                    ),
                    const Spacer(),
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Bunu kim\nyazdı?',
                        style: TextStyle(
                          fontSize: 38,
                          height: 1.0,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '5 TUR · SON TUR TAKLİT',
                      style: EmuText.tab(
                        Colors.white.withValues(alpha: 0.85),
                        size: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          EmuButton(
            label: 'Online oyna',
            glyph: PixelGlyph.chat,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const OnlineEntryScreen()),
            ),
          ),
          const SizedBox(height: 12),
          EmuButton(
            label: _saved != null
                ? 'Tek telefonda: maça devam et'
                : 'Tek telefonda oyna',
            glyph: PixelGlyph.phone,
            color: EmuColors.lavender,
            onPressed: _openOffline,
          ),
          if (_saved != null)
            TextButton(
              onPressed: _discard,
              child: const Text(
                'Kayıtlı maçı sil, yeni maç kur',
                style: TextStyle(color: EmuColors.inkSoft),
              ),
            ),
          const SizedBox(height: 12),
          const _HowTo(),
        ],
      ),
    );
  }
}

class _HowTo extends StatelessWidget {
  const _HowTo();
  @override
  Widget build(BuildContext context) {
    Widget row(PixelGlyph g, String t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          PixelIcon(g, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(t, style: const TextStyle(height: 1.3))),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TabLabel('Nasıl oynanır'),
        const SizedBox(height: 6),
        row(PixelGlyph.chat, 'Herkes aynı duruma tek cümlelik cevap yazar.'),
        row(
          PixelGlyph.envelope,
          'Cevaplar karışık açılır, kimin yazdığını tahmin edersin.',
        ),
        row(
          PixelGlyph.mask,
          'Son turda gizlice bir arkadaşının ağzından yazarsın.',
        ),
      ],
    );
  }
}
