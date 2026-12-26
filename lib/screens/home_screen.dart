import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../feedback/sfx.dart';
import '../game/offline_game.dart';
import '../game/rules.dart';
import '../online/invite_links.dart';
import '../theme/palette.dart';
import '../widgets/faces.dart';
import '../widgets/glyphs.dart';
import '../widgets/surfaces.dart';
import '../widgets/ui.dart';
import 'offline_screens.dart';
import 'online_screens.dart';
import 'privacy_screen.dart';

const _playersKey = 'emukim.players';

class _Person {
  _Person(this.face, this.name);
  int face;
  String name;

  /// İsim yazılmadıysa hayvanın adı geçerlidir.
  bool get unnamed => name == kFaceNames[face];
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

  /// İsmi olmayanlara sırayla ismini sorar, sonra oyunu başlatır.
  Future<void> _newGame() async {
    final waiting = _people.where((p) => p.unnamed).toList();
    for (final (i, p) in waiting.indexed) {
      final go = await _edit(
        p,
        title: '${_people.indexOf(p) + 1}. oyuncu',
        action: i + 1 < waiting.length ? 'Sıradaki' : 'Başla',
      );
      if (!mounted || go == null) return; // vazgeçti
      if (go == _NameSheet.skip) break;
    }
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

  /// İsim ve hayvan penceresi. [title] verilirse oyun başlangıcındaki sıralı
  /// sorudur: çıkarma yerine "İsimsiz oyna" bulunur.
  Future<String?> _edit(_Person p, {String? title, String? action}) async {
    final result = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _NameSheet(
        face: p.face,
        name: p.unnamed ? '' : p.name,
        title: title,
        action: action ?? 'Tamam',
        takenName: (n) => _taken(n, p),
        takenFaces: {
          for (final o in _people)
            if (o != p) o.face,
        },
        canRemove: title == null && _people.length > kMinPlayers,
      ),
    );
    if (result == null || !mounted) return null;
    final (face, name) = result;
    if (name == _NameSheet.skip) return name;
    setState(() {
      if (name == _NameSheet.remove) {
        _people.remove(p);
      } else {
        p.name = name.isEmpty ? kFaceNames[face] : name;
        p.face = face;
      }
    });
    _savePeople();
    return name;
  }

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    return EmuPage(
      fillMin: 300,
      header: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(54, 8, 54, 2),
            child: Center(
              child: SizedBox(
                height: (MediaQuery.sizeOf(context).height * 0.125).clamp(
                  62.0,
                  124.0,
                ),
                child: Semantics(
                  label: 'Bunu kim yazdı?',
                  image: true,
                  child: const ExcludeSemantics(child: _Title()),
                ),
              ),
            ),
          ),
          Positioned(
            left: 8,
            top: 4,
            child: ValueListenableBuilder<bool>(
              valueListenable: Fx.soundOn,
              builder: (context, on, _) => IconButton(
                tooltip: on ? 'Sesi kapat' : 'Sesi aç',
                onPressed: () => Fx.setSound(!on),
                icon: EmuIcon(
                  on ? Glyph.sound : Glyph.mute,
                  size: 23,
                  color: EmuColors.inkSoft,
                ),
              ),
            ),
          ),
          Positioned(
            right: 8,
            top: 4,
            child: IconButton(
              tooltip: 'Gizlilik ve veriler',
              onPressed: () => _open(const PrivacyScreen()),
              icon: const EmuIcon(
                Glyph.shield,
                size: 22,
                color: EmuColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmuButton(
            label: saved == null ? 'Oyna' : 'Devam et',
            onPressed: saved == null
                ? _newGame
                : () => _open(OfflineGameScreen(match: saved)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (saved != null) ...[
                Expanded(
                  child: EmuButton(
                    label: 'Yeni oyun',
                    secondary: true,
                    onPressed: _newGame,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: EmuButton(
                  label: saved == null ? 'Online oyna' : 'Online',
                  secondary: true,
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
              columns: _people.length > 4 ? 3 : 2,
              children: [
                for (final p in _people)
                  FaceTile(
                    face: p.face,
                    name: p.unnamed ? 'İsim yaz' : p.name,
                    unnamed: p.unnamed,
                    onTap: () => _edit(p),
                  ),
                if (_people.length < kMaxPlayers)
                  AddTile(label: 'Oyuncu ekle', onTap: _add),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Oyunun adı: "KİM" üç ayrı karta basılı.
class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    const word = TextStyle(
      fontFamily: kDisplay,
      fontWeight: FontWeight.w900,
      fontSize: 34,
      height: 1.2,
    );
    Widget card(String ch, Color color, double angle, double dy) =>
        Transform.translate(
          offset: Offset(0, dy),
          child: Transform.rotate(
            angle: angle,
            child: Container(
              width: 46,
              height: 64,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              alignment: Alignment.center,
              decoration: stockBox(radius: 5),
              child: Text(ch, style: word.copyWith(fontSize: 40, color: color)),
            ),
          ),
        );
    return FittedBox(
      child: MediaQuery.withNoTextScaling(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              const Text('Bunu', style: word),
              const SizedBox(width: 12),
              card('K', EmuColors.red, -0.09, 2),
              card('İ', EmuColors.inkDark, 0.03, -2),
              card('M', EmuColors.blue, 0.1, 2),
              const SizedBox(width: 12),
              const Text('yazdı?', style: word),
            ],
          ),
        ),
      ),
    );
  }
}

/// İsim yaz, hayvanını seç.
class _NameSheet extends StatefulWidget {
  const _NameSheet({
    required this.face,
    required this.name,
    required this.title,
    required this.action,
    required this.takenName,
    required this.takenFaces,
    required this.canRemove,
  });
  static const remove = '\u0000';
  static const skip = '\u0001';
  final int face;
  final String name;
  final String? title;
  final String action;
  final bool Function(String) takenName;
  final Set<int> takenFaces;
  final bool canRemove;
  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _c = TextEditingController(text: widget.name);
  late int _face = widget.face;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _pop(String name) => Navigator.pop(context, (_face, name));

  String get _name => _c.text.trim();

  /// Sıralı soruda isim şart (ya da "İsimsiz oyna").
  bool get _valid =>
      !widget.takenName(_name) && (widget.title == null || _name.isNotEmpty);

  void _ok() {
    if (_valid) _pop(_name);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  FaceAvatar(_face, size: 84),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.title != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 4, bottom: 6),
                            child: Text(
                              widget.title!,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: EmuColors.inkSoft,
                              ),
                            ),
                          ),
                        TextField(
                          controller: _c,
                          autofocus: true,
                          maxLength: 20,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: EmuColors.inkDark,
                          ),
                          onChanged: (_) => setState(() {}),
                          onEditingComplete: _ok,
                          decoration: InputDecoration(
                            hintText: 'İsmin',
                            counterText: '',
                            errorText: widget.takenName(_name)
                                ? 'Bu isim alınmış'
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FacePicker(
                value: _face,
                taken: widget.takenFaces,
                onChanged: (i) => setState(() => _face = i),
              ),
              const SizedBox(height: 14),
              EmuButton(label: widget.action, onPressed: _valid ? _ok : null),
              if (widget.canRemove || widget.title != null)
                TextButton(
                  onPressed: () => _pop(
                    widget.canRemove ? _NameSheet.remove : _NameSheet.skip,
                  ),
                  child: Text(
                    widget.canRemove ? 'Oyundan çıkar' : 'İsimsiz oyna',
                    style: const TextStyle(
                      fontSize: 16,
                      color: EmuColors.inkSoft,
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
