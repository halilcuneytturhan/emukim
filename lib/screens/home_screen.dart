import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../feedback/sfx.dart';
import '../game/offline_game.dart';
import '../game/rules.dart';
import '../online/invite_links.dart';
import '../theme/palette.dart';
import '../widgets/faces.dart';
import '../widgets/ui.dart';
import 'offline_screens.dart';
import 'online_screens.dart';
import 'privacy_screen.dart';

const _playersKey = 'emukim.players';

class _Person {
  _Person(this.face, this.name);
  final int face;
  String name;
}

/// Tek sayfa: oyuncuların kocaman resimleri ve OYNA.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<_Person> _people = _defaults();
  OfflineMatch? _saved;

  static List<_Person> _defaults() => [
    for (var i = 0; i < kMinPlayers; i++) _Person(i, kFaceNames[i]),
  ];

  @override
  void initState() {
    super.initState();
    _load();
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
    _open(OnlineEntryScreen(initialCode: code));
  }

  /// Oyuncuları ve yarım kalan maçı telefondan okur.
  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await OfflineMatch.restore(prefs);
    final people = <_Person>[];
    for (final s in prefs.getStringList(_playersKey) ?? const <String>[]) {
      final cut = s.indexOf('|');
      final face = int.tryParse(cut < 0 ? '' : s.substring(0, cut));
      if (face == null || face < 0 || face >= kFaceNames.length) continue;
      people.add(_Person(face, s.substring(cut + 1)));
    }
    if (!mounted) return;
    setState(() {
      _saved = saved;
      _people = people.length >= kMinPlayers && people.length <= kMaxPlayers
          ? people
          : _defaults();
    });
  }

  Future<void> _savePeople() async {
    final list = [for (final p in _people) '${p.face}|${p.name}'];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_playersKey, list);
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _load();
  }

  Future<void> _newGame() async {
    final prefs = await SharedPreferences.getInstance();
    final match = OfflineMatch.create(
      [for (final p in _people) p.name],
      faces: [for (final p in _people) p.face],
      prefs: prefs,
      settings: quickSettings,
    );
    if (mounted) await _open(OfflineGameScreen(match: match));
  }

  bool _taken(String name, [_Person? except]) => _people.any(
    (p) => p != except && p.name.toLowerCase() == name.toLowerCase(),
  );

  void _add() {
    final face = [
      for (var i = 0; i < kFaceNames.length; i++)
        if (!_people.any((p) => p.face == i)) i,
    ].first;
    var name = kFaceNames[face];
    for (var n = 2; _taken(name); n++) {
      name = '${kFaceNames[face]} $n';
    }
    Fx.play(Sfx.tap);
    setState(() => _people.add(_Person(face, name)));
    _savePeople();
  }

  Future<void> _edit(_Person p) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EmuColors.paper,
      builder: (_) => _NameSheet(
        face: p.face,
        name: p.name == kFaceNames[p.face] ? '' : p.name,
        taken: (n) => _taken(n, p),
        canRemove: _people.length > kMinPlayers,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (result == _NameSheet.remove) {
        _people.remove(p);
      } else if (result.isNotEmpty) {
        p.name = result;
      }
    });
    _savePeople();
  }

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    return EmuPage(
      fillMin: 300,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        child: Row(
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: Fx.soundOn,
              builder: (context, on, _) => IconButton(
                tooltip: on ? 'Sesi kapat' : 'Sesi aç',
                onPressed: () => Fx.setSound(!on),
                icon: Icon(
                  on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  color: EmuColors.inkSoft,
                ),
              ),
            ),
            const Expanded(
              child: SizedBox(
                height: 48,
                child: AutoText('Bunu kim yazdı?', max: 32),
              ),
            ),
            IconButton(
              tooltip: 'Gizlilik ve veriler',
              onPressed: () => _open(const PrivacyScreen()),
              icon: const Icon(Icons.shield_outlined, color: EmuColors.inkSoft),
            ),
          ],
        ),
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmuButton(
            label: saved == null ? 'OYNA' : 'DEVAM ET',
            big: true,
            color: EmuColors.play,
            onPressed: saved == null
                ? _newGame
                : () => _open(OfflineGameScreen(match: saved)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (saved != null) ...[
                Expanded(
                  child: EmuButton(
                    label: 'Yeni oyun',
                    color: EmuColors.surfaceHi,
                    onPressed: _newGame,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: EmuButton(
                  label: saved == null ? 'Online oyna' : 'Online',
                  color: EmuColors.surfaceHi,
                  onPressed: () => _open(const OnlineEntryScreen()),
                ),
              ),
            ],
          ),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: FillGrid(
              columns: 2,
              children: [
                for (final p in _people)
                  FaceTile(face: p.face, name: p.name, onTap: () => _edit(p)),
                if (_people.length < kMaxPlayers) _AddTile(onTap: _add),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const SizedBox(
            height: 26,
            child: AutoText(
              'İsmini yazmak için resmine dokun',
              max: 17,
              min: 11,
              color: EmuColors.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Oyuncu ekle',
    child: Material(
      color: EmuColors.surface,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: const FittedBox(
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Icon(Icons.add_rounded, color: EmuColors.ink),
          ),
        ),
      ),
    ),
  );
}

/// Resme dokununca: isim yaz ya da oyuncuyu çıkar.
class _NameSheet extends StatefulWidget {
  const _NameSheet({
    required this.face,
    required this.name,
    required this.taken,
    required this.canRemove,
  });
  static const remove = '\u0000';
  final int face;
  final String name;
  final bool Function(String) taken;
  final bool canRemove;
  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _c = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ok() {
    final t = _c.text.trim();
    if (!widget.taken(t)) Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) {
    final taken = widget.taken(_c.text.trim());
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 150,
                width: 170,
                child: FaceTile(face: widget.face),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _c,
                autofocus: true,
                maxLength: 20,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _ok(),
                decoration: InputDecoration(
                  hintText: 'İsmin',
                  counterText: '',
                  errorText: taken ? 'Bu isim alınmış' : null,
                ),
              ),
              const SizedBox(height: 14),
              EmuButton(
                label: 'Tamam',
                color: EmuColors.play,
                onPressed: taken ? null : _ok,
              ),
              if (widget.canRemove)
                TextButton(
                  onPressed: () => Navigator.pop(context, _NameSheet.remove),
                  child: const Text(
                    'Oyundan çıkar',
                    style: TextStyle(fontSize: 17, color: EmuColors.inkSoft),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
