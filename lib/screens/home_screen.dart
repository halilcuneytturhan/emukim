import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../feedback/sfx.dart';
import '../game/custom_questions.dart';
import '../game/offline_game.dart';
import '../game/questions.dart';
import '../game/rules.dart';
import '../theme/palette.dart';
import '../widgets/pixel.dart';
import '../widgets/surfaces.dart';
import '../widgets/ui.dart';
import 'offline_screens.dart';
import '../online/invite_links.dart';
import 'online_screens.dart';
import 'privacy_screen.dart';
import 'stats_screen.dart';

/// Ana kabuk: Oyna / Kurallar / Deste sekmeleri + yüzen hap menü.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  OfflineMatch? _saved;

  @override
  void initState() {
    super.initState();
    _checkSaved();
    InviteLinks.pendingCode.addListener(_onInvite);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onInvite());
  }

  @override
  void dispose() {
    InviteLinks.pendingCode.removeListener(_onInvite);
    super.dispose();
  }

  /// Davet bağlantısıyla açıldıysa katılma ekranına kod dolu olarak git.
  void _onInvite() {
    final code = InviteLinks.pendingCode.value;
    if (code == null || !mounted) return;
    InviteLinks.pendingCode.value = null;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => OnlineEntryScreen(initialCode: code)),
    );
  }

  Future<void> _checkSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final m = await OfflineMatch.restore(prefs);
    if (mounted) setState(() => _saved = m);
  }

  Future<void> _openOffline() async {
    final saved = _saved;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => saved != null
            ? OfflineGameScreen(match: saved)
            : const OfflineSetupScreen(),
      ),
    );
    _checkSaved();
  }

  void _openOnline() =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const OnlineEntryScreen()));

  Future<void> _discard() async {
    final prefs = await SharedPreferences.getInstance();
    await OfflineMatch.discard(prefs);
    _checkSaved();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _PlayTab(
        saved: _saved != null,
        onOnline: _openOnline,
        onOffline: _openOffline,
        onDiscard: _discard,
      ),
      const _RulesTab(),
      const _DeckTab(),
    ];
    return Scaffold(
      body: PaperBackground(
        child: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: IndexedStack(index: _tab, children: pages),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 14 + MediaQuery.paddingOf(context).bottom,
              child: Center(
                child: FloatingNavBar(
                  index: _tab,
                  items: const [
                    NavItem(Icons.home_rounded, 'Oyna'),
                    NavItem(Icons.people_alt_outlined, 'Online'),
                    NavItem(Icons.style_outlined, 'Deste'),
                    NavItem(Icons.help_outline_rounded, 'Kurallar'),
                  ],
                  onTap: (i) {
                    if (i == 1) {
                      _openOnline();
                    } else {
                      setState(() => _tab = i == 2 ? 2 : (i == 3 ? 1 : 0));
                    }
                  },
                  selected: _tab == 0 ? 0 : (_tab == 1 ? 3 : 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NavItem {
  const NavItem(this.icon, this.label);
  final IconData icon;
  final String label;
}

/// Beyaz, yüzen, yalnızca ikonlu alt menü. Seçili öğe açık gri hapla vurgulanır.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onTap,
    this.index = 0,
  });
  final List<NavItem> items;
  final int selected;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(36),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 30,
            offset: const Offset(0, 8),
          ),
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++)
            Semantics(
              button: true,
              selected: i == selected,
              label: items[i].label,
              child: Tooltip(
                message: items[i].label,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    width: 74,
                    height: 56,
                    decoration: BoxDecoration(
                      color: i == selected
                          ? const Color(0xFFE6E6EE)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Icon(
                      items[i].icon,
                      size: 30,
                      color: EmuColors.inkDark,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

const _tabBottomPad = EdgeInsets.fromLTRB(20, 18, 20, 120);

class _PlayTab extends StatelessWidget {
  const _PlayTab({
    required this.saved,
    required this.onOnline,
    required this.onOffline,
    required this.onDiscard,
  });
  final bool saved;
  final VoidCallback onOnline;
  final VoidCallback onOffline;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: _tabBottomPad,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const EmuLogo(size: 52),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TabLabel('Parti kart oyunu · 3–6 kişi'),
                        SizedBox(height: 3),
                        Text(
                          'Arkadaşlarını yazışmasından tanı.',
                          style: TextStyle(
                            fontSize: 15,
                            color: EmuColors.inkSoft,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: Fx.soundOn,
                    builder: (context, on, _) => IconButton(
                      tooltip: on ? 'Sesi kapat' : 'Sesi aç',
                      onPressed: () => Fx.setSound(!on),
                      icon: Icon(
                        on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                        color: EmuColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              CardFan(
                front: FolderCard(
                  color: EmuColors.purple,
                  tabLabel: 'Soru kartı',
                  child: Column(
                    children: [
                      const Spacer(),
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Bunu kim\nyazdı?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 40,
                            height: 1.02,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.2,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '5 tur · son tur Taklit',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < kRounds; i++)
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 5),
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(
                                  alpha: i == 0 ? 1 : 0.35,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 26),
              EmuButton(
                label: 'Online oyna',
                glyph: PixelGlyph.chat,
                onPressed: onOnline,
              ),
              const SizedBox(height: 14),
              EmuButton(
                label: saved
                    ? 'Tek telefonda: maça devam et'
                    : 'Tek telefonda oyna',
                glyph: PixelGlyph.phone,
                color: EmuColors.ink,
                onPressed: onOffline,
              ),
              if (saved)
                TextButton(
                  onPressed: onDiscard,
                  child: const Text(
                    'Kayıtlı maçı sil, yeni maç kur',
                    style: TextStyle(color: EmuColors.inkSoft),
                  ),
                ),
              const SizedBox(height: 30),
              const TabLabel('Bu turun havası'),
              const SizedBox(height: 6),
              const SectionTitle('Bir kart çek'),
              const SizedBox(height: 14),
              FolderCard(
                color: EmuColors.burgundy,
                tabLabel: 'Örnek durum',
                tabWidth: 170,
                child: Text(
                  kQuestions[DateTime.now().day % kQuestions.length],
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(height: 26),
              Material(
                color: EmuColors.night,
                borderRadius: BorderRadius.circular(28),
                child: InkWell(
                  borderRadius: BorderRadius.circular(28),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const StatsScreen()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 22, 18, 22),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Kim kimi ne kadar tanıyor?',
                            style: EmuText.tab(Colors.white, size: 16),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PrivacyScreen()),
                  ),
                  child: const Text(
                    'Gizlilik ve veriler',
                    style: TextStyle(
                      color: EmuColors.inkSoft,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RulesTab extends StatelessWidget {
  const _RulesTab();
  @override
  Widget build(BuildContext context) {
    Widget rule(
      Color c,
      String tab,
      PixelGlyph g,
      String title,
      String body, {
      bool gold = false,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: FolderCard(
        color: c,
        gold: gold,
        tabLabel: tab,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelIcon(
              g,
              size: 30,
              ink: gold ? EmuColors.inkDark : Colors.white,
              fill: gold ? EmuColors.goldLight : const Color(0x55FFFFFF),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(body, style: const TextStyle(height: 1.35, fontSize: 15)),
          ],
        ),
      ),
    );
    return SingleChildScrollView(
      padding: _tabBottomPad,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TabLabel('Nasıl oynanır'),
          const SizedBox(height: 6),
          const Text('Kurallar', style: EmuText.display),
          const SizedBox(height: 20),
          rule(
            EmuColors.purple,
            '1. Yaz',
            PixelGlyph.chat,
            'Herkes aynı kartı görür',
            'Durum kartına en fazla 120 karakterlik, tek cümlelik bir cevap yaz. Nasıl yazıyorsan öyle.',
          ),
          rule(
            EmuColors.midnight,
            '2. Eşleştir',
            PixelGlyph.envelope,
            'Kartlar karışık açılır',
            'Kendi cevabın dışındaki kartları isimlerle bire bir eşleştir. Bir isim iki kez kullanılmaz. Her doğru eşleşme 1 puan.',
          ),
          rule(
            EmuColors.emerald,
            '3. Aç',
            PixelGlyph.eye,
            'Kartlar döner',
            'Herkes tahminini kilitleyince gerçek yazarlar görünür: “Bunu kesin sen yazdın!”',
          ),
          rule(
            EmuColors.gold,
            '5. tur',
            PixelGlyph.mask,
            'Taklit turu',
            'Gizlice bir arkadaşının adı sana verilir; onun ağzından yaz. Gerçek yazarı bilen 1 puan alır. Biri cevabını taklit ettiğin kişiye yakıştırırsa sen 1 bonus alırsın.',
            gold: true,
          ),
          rule(
            EmuColors.rose,
            'Final',
            PixelGlyph.crown,
            'En yüksek toplam kazanır',
            'Eşitlikte ortak kazananlar ilan edilir. En çok kişiyi yanıltan cevap 9:16 kart olarak paylaşılabilir.',
          ),
        ],
      ),
    );
  }
}

class _DeckTab extends StatefulWidget {
  const _DeckTab();
  @override
  State<_DeckTab> createState() => _DeckTabState();
}

class _DeckTabState extends State<_DeckTab> {
  final _page = PageController(viewportFraction: 0.86);
  final _input = TextEditingController();
  int _i = 0;
  QCat? _cat;
  bool _mine = false;
  List<String> _custom = [];

  @override
  void initState() {
    super.initState();
    CustomQuestions.load().then((v) {
      if (mounted) setState(() => _custom = v);
    });
  }

  @override
  void dispose() {
    _page.dispose();
    _input.dispose();
    super.dispose();
  }

  List<Question> get _cards => [
    for (final q in kQuestionBank)
      if (_cat == null || q.cat == _cat) q,
  ];

  Future<void> _add() async {
    final t = _input.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _custom = [..._custom, t];
      _input.clear();
    });
    await CustomQuestions.save(_custom);
  }

  Future<void> _remove(int i) async {
    setState(() => _custom = [..._custom]..removeAt(i));
    await CustomQuestions.save(_custom);
  }

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    return SingleChildScrollView(
      padding: _tabBottomPad.copyWith(left: 0, right: 0),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: TabLabel('Durum kartları'),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Expanded(child: Text('Deste', style: EmuText.display)),
                if (!_mine && cards.isNotEmpty)
                  DotMatrixText(
                    '${(_i + 1).clamp(1, cards.length)}/${cards.length}',
                    dot: 3.6,
                    color: EmuColors.purple,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                _Pill(
                  label: 'Bizim kartlarımız (${_custom.length})',
                  selected: _mine,
                  onTap: () => setState(() => _mine = true),
                ),
                _Pill(
                  label: 'Tümü',
                  selected: !_mine && _cat == null,
                  onTap: () => setState(() {
                    _mine = false;
                    _cat = null;
                    _i = 0;
                  }),
                ),
                for (final c in QCat.values)
                  _Pill(
                    label: c.label,
                    selected: !_mine && _cat == c,
                    onTap: () => setState(() {
                      _mine = false;
                      _cat = c;
                      _i = 0;
                      if (_page.hasClients) _page.jumpToPage(0);
                    }),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (_mine)
            _mineSection()
          else ...[
            SizedBox(
              height: 320,
              child: PageView.builder(
                key: ValueKey(_cat),
                controller: _page,
                itemCount: cards.length,
                onPageChanged: (i) => setState(() => _i = i),
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Semantics(
                    label: 'Kart ${i + 1}: ${cards[i].text}',
                    child: FolderCard(
                      color:
                          EmuColors.cardCycle[i % EmuColors.cardCycle.length],
                      tabLabel: cards[i].cat.label,
                      tabWidth: 170,
                      tabAlignment: (i % 3) / 2,
                      elevation: 0.6,
                      child: Center(
                        child: Text(
                          cards[i].text,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Kaydırarak göz at. Maçta aynı kart iki kez çıkmaz.',
                textAlign: TextAlign.center,
                style: TextStyle(color: EmuColors.inkSoft),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _mineSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FolderCard(
            color: EmuColors.purple,
            tabLabel: 'Yeni kart',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Grubunuzun iç şakalarından bir durum yaz. Sonuna "Ne yazarsın?" eklemeyi unutma.',
                  style: TextStyle(height: 1.35),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _input,
                  maxLength: CustomQuestions.maxLength,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(color: EmuColors.ink),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Can yine "yoldayım" dedi ama hâlâ duşta…',
                  ),
                ),
                const SizedBox(height: 4),
                EmuButton(
                  label: 'Desteye ekle',
                  color: EmuColors.ink,
                  onPressed: _input.text.trim().isEmpty ? null : _add,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (_custom.isEmpty)
            const Text(
              'Henüz kendi kartınız yok. Eklediklerin tek telefon maçlarında desteye karışır.',
              textAlign: TextAlign.center,
              style: TextStyle(color: EmuColors.inkSoft),
            ),
          for (var i = 0; i < _custom.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
              decoration: BoxDecoration(
                color: EmuColors.surface,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: EmuColors.ink.withValues(alpha: 0.06),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _custom[i],
                      style: const TextStyle(height: 1.3),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Kartı sil',
                    onPressed: () => _remove(i),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: selected ? EmuColors.ink : EmuColors.surface,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected ? EmuColors.inkDark : EmuColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
