import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ads/ads.dart';
import '../game/rules.dart';
import '../online/face_nick.dart';
import '../online/invite_links.dart';
import '../online/moderation.dart';
import '../online/online_service.dart';
import '../theme/palette.dart';
import '../widgets/game_widgets.dart';
import '../widgets/faces.dart';
import '../widgets/glyphs.dart';
import '../widgets/legal_links.dart';
import '../widgets/surfaces.dart';
import '../widgets/ui.dart';
import 'final_view.dart';
import 'offline_screens.dart' show kQuickCategories, kQuickRounds;

const _nickKey = 'emukim.nickname';
const _faceKey = 'emukim.face';
const _termsKey = 'emukim.online_terms_v1';

/// Online kullanım kuralları (App Store 1.2: uygunsuz içeriğe sıfır tolerans).
/// Tam metin: https://halilcuneytturhan.github.io/emukim/terms.html
const onlineTermsText =
    'Online oyunda yazdığın takma ad ve cevaplar odadaki diğer '
    'oyunculara gösterilir. Katılarak şu kurallara uymayı kabul edersin:\n\n'
    '• Küfür, hakaret, nefret söylemi, ayrımcılık, cinsel içerik, taciz, '
    'tehdit ve yasa dışı içerik yasaktır. Uygunsuz içeriğe ve kötü niyetli '
    'kullanıcılara sıfır tolerans gösterilir.\n'
    '• Kendinin ya da başkasının telefon numarası, adresi gibi kişisel '
    'bilgilerini yazma.\n'
    '• Uygunsuz içerik filtrelenir. Rahatsız olduğun bir oyuncuyu bayrak '
    'simgesinden şikâyet edebilir veya engelleyebilirsin. Şikâyetler 24 saat '
    'içinde incelenir; kuralı çiğneyenlerin içeriği silinir ve erişimleri '
    'engellenir.\n'
    '• Oda sahibi lobide oyuncuları odadan çıkarabilir.';

class OnlineEntryScreen extends StatefulWidget {
  const OnlineEntryScreen({super.key, this.initialCode});

  /// Davet bağlantısından gelen oda kodu.
  final String? initialCode;
  @override
  State<OnlineEntryScreen> createState() => _OnlineEntryScreenState();
}

class _OnlineEntryScreenState extends State<OnlineEntryScreen> {
  final _nick = TextEditingController();
  final _code = TextEditingController();
  OnlineService? _svc;
  Map<String, dynamic>? _active;
  int _face = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _nick.text = prefs.getString(_nickKey) ?? '';
    final face = prefs.getInt(_faceKey) ?? Random().nextInt(kFaceNames.length);
    if (mounted) setState(() => _face = face % kFaceNames.length);
    if (widget.initialCode != null) _code.text = widget.initialCode!;
    if (!OnlineConfig.isConfigured) {
      setState(() {});
      return;
    }
    setState(() => _busy = true);
    try {
      final svc = await OnlineService.connect();
      final active = await svc.activeRoom();
      if (!mounted) return;
      setState(() {
        _svc = svc;
        _active = active;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = 'Sunucuya bağlanılamadı. İnternetini kontrol et.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _nick.dispose();
    _code.dispose();
    super.dispose();
  }

  String get _nickname => _nick.text.trim();

  /// İlk online girişte kullanım kurallarını bir kez onaylatır.
  Future<bool> _ensureTerms() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_termsKey) ?? false) return true;
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: const Text('Online oyun kuralları'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(onlineTermsText),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => LegalLinks.open(c, LegalLinks.terms),
                child: const Text('Kullanım koşullarının tamamı'),
              ),
              TextButton(
                onPressed: () => LegalLinks.open(c, LegalLinks.privacy),
                child: const Text('Gizlilik politikası'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Kabul ediyorum'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    await prefs.setBool(_termsKey, true);
    return true;
  }

  /// Davet mesajının tamamı yapıştırılsa bile içindeki 6 haneli kodu bulur.
  Future<void> _pasteCode() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final m = RegExp(r'(?<!\d)\d{6}(?!\d)').firstMatch(data?.text ?? '');
    if (m == null) {
      if (mounted) showEmuSnack(context, 'Panoda 6 haneli oda kodu yok.');
      return;
    }
    setState(() => _code.text = m.group(0)!);
  }

  Future<void> _go(Future<String> Function(OnlineService) action) async {
    final svc = _svc;
    if (svc == null) return;
    if (_nickname.isEmpty) {
      showEmuSnack(context, 'Önce takma adını yaz.');
      return;
    }
    if (!await _ensureTerms()) return;
    setState(() => _busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_nickKey, _nickname);
      await prefs.setInt(_faceKey, _face);
      final roomId = await action(svc);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OnlineRoomScreen(service: svc, roomId: roomId),
        ),
      );
      if (!mounted) return;
      final active = await svc.activeRoom();
      if (mounted) setState(() => _active = active);
    } on OnlineException catch (e) {
      if (mounted) showEmuSnack(context, e.message);
    } catch (e) {
      if (mounted) showEmuSnack(context, 'Bağlantı hatası, tekrar dene.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!OnlineConfig.isConfigured) {
      return _NotConfigured(onBack: () => Navigator.of(context).pop());
    }
    final code = _code.text.replaceAll(RegExp(r'\D'), '');
    return EmuPage(
      header: TopBar(onClose: () => Navigator.of(context).pop()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BigCard(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    FaceAvatar(_face, size: 84),
                    const SizedBox(width: 14),
                    Expanded(
                      child: TextField(
                        controller: _nick,
                        maxLength: FaceNick.maxLength,
                        inputFormatters: const [MaxRunes(FaceNick.maxLength)],
                        textCapitalization: TextCapitalization.words,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: EmuColors.inkDark,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Takma adın',
                          counterText: '',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FacePicker(
                  value: _face,
                  onChanged: (i) => setState(() => _face = i),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: EmuColors.alarm)),
            TextButton(onPressed: _init, child: const Text('Tekrar dene')),
          ],
          const SizedBox(height: 14),
          if (_active != null) ...[
            EmuButton(
              label: 'Odana dön',
              busy: _busy,
              onPressed: () => _go((s) async => _active!['room_id'] as String),
            ),
            const SizedBox(height: 14),
          ],
          EmuButton(
            label: 'Oda kur',
            busy: _busy,
            onPressed: _svc == null
                ? null
                : () => _go(
                    (s) => s.createRoom(
                      FaceNick.encode(_face, _nickname),
                      rounds: kQuickRounds,
                      categories: [for (final c in kQuickCategories) c.code],
                    ),
                  ),
          ),
          const SizedBox(height: 14),
          BigCard(
            child: Column(
              children: [
                TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    fontFamily: kDisplay,
                    fontSize: 27,
                    letterSpacing: 6,
                    fontWeight: FontWeight.w900,
                    color: EmuColors.inkDark,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Oda kodu',
                    hintStyle: const TextStyle(
                      fontSize: 20,
                      letterSpacing: 0,
                      fontFamily: 'Podkova',
                      fontWeight: FontWeight.w500,
                      color: EmuColors.pencil,
                    ),
                    counterText: '',
                    // yazı ortada kalsın diye iki yanda eşit boşluk
                    prefixIcon: const SizedBox(width: 48),
                    suffixIcon: IconButton(
                      tooltip: 'Panodan yapıştır',
                      icon: const EmuIcon(
                        Glyph.paste,
                        size: 21,
                        color: EmuColors.pencil,
                      ),
                      onPressed: _pasteCode,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                EmuButton(
                  label: 'Katıl',
                  busy: _busy,
                  onPressed: _svc == null || code.length != 6
                      ? null
                      : () => _go(
                          (s) => s.joinRoom(
                            code,
                            FaceNick.encode(_face, _nickname),
                          ),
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

class _NotConfigured extends StatelessWidget {
  const _NotConfigured({required this.onBack});
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) {
    return EmuPage(
      header: TopBar(onClose: onBack),
      fillMin: 300,
      bottom: EmuButton(label: 'Geri dön', onPressed: onBack),
      child: const Column(
        children: [
          Expanded(flex: 3, child: FaceTile(face: 2)),
          SizedBox(height: 12),
          Expanded(child: AutoText('Online mod henüz bağlanmadı')),
        ],
      ),
    );
  }
}

class OnlineRoomScreen extends StatefulWidget {
  const OnlineRoomScreen({
    super.key,
    required this.service,
    required this.roomId,
  });
  final OnlineService service;
  final String roomId;
  @override
  State<OnlineRoomScreen> createState() => _OnlineRoomScreenState();
}

class _OnlineRoomScreenState extends State<OnlineRoomScreen>
    with WidgetsBindingObserver {
  OnlineService get svc => widget.service;
  Timer? _clock;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    svc.addListener(_changed);
    svc.open(widget.roomId);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    svc.removeListener(_changed);
    _clock?.cancel();
    _reactSub?.cancel();
    svc.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // Geri gelince güncel durumu veritabanından al
    if (s == AppLifecycleState.resumed) svc.open(widget.roomId);
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    _autoReady();
  }

  DateTime? _readyTriedAt;

  /// "Hazırım" düğmesi yok: lobide olan herkes hazırdır.
  Future<void> _autoReady() async {
    final s = svc.state;
    if (s == null || s.phase != 'lobby') return;
    final me = s.players.where((p) => p.id == s.me).firstOrNull;
    if (me == null || me.isReady) return;
    final now = DateTime.now();
    final last = _readyTriedAt;
    if (last != null && now.difference(last).inSeconds < 3) return;
    _readyTriedAt = now;
    try {
      await svc.setReady(true);
    } catch (_) {
      // bağlantı yok; sıradaki yenilemede tekrar denenir
    }
  }

  Future<void> _do(Future<void> Function() f) async {
    if (_busy) return; // çift dokunma
    setState(() => _busy = true);
    try {
      await f();
    } on OnlineException catch (e) {
      if (mounted) showEmuSnack(context, e.message);
    } catch (e) {
      if (mounted) showEmuSnack(context, 'Bağlantı hatası, tekrar dene.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _invite(OnlineState s) async {
    await SharePlus.instance.share(
      ShareParams(
        text:
            'EmuKim\'de bana katıl! "Bunu kim yazdı?"\n'
            'Bağlantı: ${InviteLinks.linkFor(s.code)}\n'
            'Ya da uygulamada Online oyna\'ya bas, oda kodunu yaz: ${s.code}',
        subject: 'EmuKim oda kodu',
      ),
    );
  }

  bool _leaving = false;

  Future<void> _leave() async {
    if (_leaving) return; // çift dokunma
    _leaving = true;
    final s = svc.state;
    if (s != null && s.status == 'lobby') {
      try {
        await svc.leave().timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
    if (mounted) _closeScreen();
  }

  /// Üstünde açık pencere kaldıysa onlarla birlikte kapatır.
  void _closeScreen() {
    final route = ModalRoute.of(context);
    final nav = Navigator.of(context);
    if (route == null || !route.isActive) return;
    nav.popUntil((r) => r == route);
    nav.pop();
  }

  /// Maç sürerken çıkış: koltuk korunur, girişteki "Odana dön" ile dönülür.
  Future<void> _exitMatch() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Oyundan çık?'),
        content: const Text(
          'Maç sensiz sürer. Bitmeden Online oyna > Odana dön ile '
          'geri gelebilirsin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Çık'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  Future<void> _confirmKick(OnlinePlayer p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${p.nickname} çıkarılsın mı?'),
        content: const Text('Kodla tekrar katılabilir.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Çıkar'),
          ),
        ],
      ),
    );
    if (ok == true) _do(() => svc.kick(p.id));
  }

  StreamSubscription<(String, String)>? _reactSub;
  final List<_FloatingEmoji> _floating = [];
  int _emojiSeq = 0;

  void _onReaction((String, String) r) {
    final id = _emojiSeq++;
    setState(() => _floating.add(_FloatingEmoji(id, r.$2, r.$1)));
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _floating.removeWhere((e) => e.id == id));
    });
  }

  bool _removedShown = false;

  @override
  Widget build(BuildContext context) {
    final s = svc.state;
    _reactSub ??= svc.reactions.stream.listen(_onReaction);
    if (svc.removed && !_removedShown && !_leaving) {
      _removedShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showEmuSnack(context, 'Oda sahibi seni odadan çıkardı.');
        _closeScreen();
      });
    }
    return PopScope(
      canPop: s == null || s.status == 'finished',
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        s?.status == 'lobby' ? _leave() : _exitMatch();
      },
      child: Stack(
        children: [
          _page(s),
          for (final e in _floating)
            Positioned(
              key: ValueKey(e.id),
              right: 24.0 + (e.id % 4) * 34,
              bottom: 120,
              child: IgnorePointer(child: _EmojiBubble(e)),
            ),
        ],
      ),
    );
  }

  Widget _page(OnlineState? s) {
    return s == null
        ? EmuPage(
            header: TopBar(
              title: 'Oda',
              onClose: () => Navigator.of(context).pop(),
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 80),
              child: Center(
                child: svc.error == null
                    ? const CircularProgressIndicator(color: EmuColors.ink)
                    : Text(svc.error!, textAlign: TextAlign.center),
              ),
            ),
          )
        : _body(s);
  }

  Widget _header(OnlineState s) => TopBar(
    onClose: _exitMatch,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (svc.error != null)
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: EmuIcon(Glyph.offline, color: EmuColors.alarm, size: 20),
          ),
        if (s.secondsLeft() != null && s.phase != 'finished')
          CountdownText(secondsLeft: s.secondsLeft()!),
        _moderationButton(s),
      ],
    ),
  );

  Widget _moderationButton(OnlineState s) => IconButton(
    tooltip: 'Oyuncuyu şikâyet et veya engelle',
    onPressed: () => _moderationSheet(s),
    icon: const EmuIcon(Glyph.flag, size: 19, color: EmuColors.ink),
  );

  /// Odadaki oyunculardan birini şikâyet etme / engelleme listesi.
  Future<void> _moderationSheet(OnlineState s) async {
    final others = s.players.where((p) => p.id != s.me).toList();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            const Text(
              'Uygunsuz bir takma ad ya da cevap mı gördün? '
              'Oyuncuyu şikâyet et; 24 saat içinde inceleriz. '
              'Engellediğin oyuncunun adı ve cevapları sana gösterilmez.',
            ),
            const SizedBox(height: 8),
            if (others.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Odada başka oyuncu yok.'),
              ),
            for (final p in others)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.nickname),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () {
                        Navigator.pop(c);
                        _report(p);
                      },
                      child: const Text('Şikâyet et'),
                    ),
                    if (!Moderation.isBlocked(p.id))
                      TextButton(
                        onPressed: () {
                          Navigator.pop(c);
                          _block(p);
                        },
                        child: const Text('Engelle'),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static const _reportReasons = [
    'Küfür veya hakaret',
    'Cinsel içerik',
    'Nefret söylemi veya ayrımcılık',
    'Taciz veya zorbalık',
    'Kişisel bilgi paylaşımı',
    'Diğer uygunsuz içerik',
  ];

  Future<void> _report(OnlinePlayer p) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text('${p.nickname} neden şikâyet ediliyor?'),
        children: [
          for (final r in _reportReasons)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, r),
              child: Text(r),
            ),
        ],
      ),
    );
    if (reason == null || !mounted) return;
    await _do(() async {
      await svc.report(p.id, reason);
      if (!mounted) return;
      final block = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Şikâyetin alındı'),
          content: Text(
            'Teşekkürler, 24 saat içinde inceleyeceğiz. '
            '${p.nickname} adlı oyuncuyu engellemek ister misin?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Hayır'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Engelle'),
            ),
          ],
        ),
      );
      if (block == true) await _applyBlock(p);
    });
  }

  Future<void> _block(OnlinePlayer p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${p.nickname} engellensin mi?'),
        content: const Text(
          'Bu oyuncunun adı ve cevapları sana gösterilmez. '
          'Oda sahibiysen onu lobide odadan da çıkarabilirsin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Engelle'),
          ),
        ],
      ),
    );
    if (ok == true) await _applyBlock(p);
  }

  Future<void> _applyBlock(OnlinePlayer p) async {
    await Moderation.block(p.id);
    await svc.refresh(widget.roomId);
    if (mounted) showEmuSnack(context, 'Oyuncu engellendi.');
  }

  Widget _body(OnlineState s) {
    switch (s.phase) {
      case 'lobby':
        return _lobby(s);
      case 'writing':
        if (s.myAnswer != null) return _waiting(s, s.answersCount);
        return AnswerComposer(
          key: ValueKey('w${s.roundNo}'),
          question: s.question ?? '',
          round: s.roundNo,
          rounds: s.roundCount,
          targetName: s.myTarget == null ? null : s.names[s.myTarget],
          targetFace: s.faces[s.myTarget] ?? 0,
          header: _header(s),
          busy: _busy,
          secondsLeft: s.secondsLeft(),
          onSubmit: (t) => _do(() => svc.submitAnswer(t)),
        );
      case 'guessing':
        if (s.guessLocked) return _waiting(s, s.guessesCount);
        return GuessBoard(
          key: ValueKey('g${s.roundNo}'),
          cards: [
            for (final c in s.cards ?? const <MapEntry<String, String>>[])
              AnonCard(c.key, c.value),
          ],
          names: {
            for (final p in s.players)
              if (p.id != s.me) p.id: p.nickname,
          },
          faces: s.faces,
          header: _header(s),
          busy: _busy,
          onLock: (g) => _do(() => svc.submitGuesses(g)),
        );
      case 'reveal':
        final r = s.reveals.where((e) => e.roundNo == s.roundNo).firstOrNull;
        if (r == null) return _waiting(s, s.guessesCount);
        return RevealStepper(
          key: ValueKey('r${s.roundNo}'),
          result: r,
          names: s.names,
          faces: s.faces,
          totals: {for (final p in s.players) p.id: p.score},
          header: _header(s),
          autoShow: true,
          extra: ReactionBar(onReact: svc.react),
          last: s.isHost
              ? EmuButton(
                  label: s.roundNo >= s.roundCount
                      ? 'Kim kazandı?'
                      : 'Sonraki tur',
                  busy: _busy,
                  onPressed: () => _do(svc.nextRound),
                )
              : const SizedBox(
                  height: 50,
                  child: AutoText(
                    'Birazdan devam…',
                    max: 19,
                    color: EmuColors.inkSoft,
                  ),
                ),
        );
      case 'finished':
      default:
        return FinalView(
          results: s.reveals,
          names: s.names,
          faces: s.faces,
          onExit: () {
            Navigator.of(context).pop();
            Ads.instance.matchFinished(); // yeni maç bekleyenleri kesmez
          },
          onRematch: s.isHost ? () => _do(svc.rematch) : null,
          waitingNote: s.isHost
              ? null
              : 'Yeni maçı ${s.names[s.hostId] ?? 'oda sahibi'} başlatabilir',
        );
    }
  }

  Widget _waiting(OnlineState s, int done) => EmuPage(
    header: _header(s),
    fillMin: 260,
    child: Column(
      children: [
        Expanded(
          flex: 3,
          child: FillGrid(
            children: [
              for (final p in s.players)
                FaceTile(
                  face: s.faces[p.id] ?? 0,
                  name: p.nickname,
                  dim: !p.online,
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: BigCard(child: AutoText('$done/${s.playerCount} hazır')),
        ),
      ],
    ),
  );

  Widget _lobby(OnlineState s) {
    final enough = s.players.length >= kMinPlayers;
    // önceki maçtan sonra uygulamayı kapatan biri hazır görünmez
    final missing = s.players.where((p) => !p.isReady).firstOrNull;
    final canStart = enough && missing == null;
    return EmuPage(
      header: TopBar(onClose: _leave, trailing: _moderationButton(s)),
      fillMin: 430,
      bottom: s.isHost
          ? EmuButton(
              label: !enough
                  ? 'En az 3 kişi'
                  : missing == null
                  ? 'Başla'
                  : '${missing.nickname} bekleniyor',
              busy: _busy,
              onPressed: canStart ? () => _do(svc.start) : null,
            )
          : SizedBox(
              height: 60,
              child: AutoText(
                enough ? 'Birazdan başlıyor…' : 'Arkadaşlar bekleniyor…',
                max: 19,
                color: EmuColors.inkSoft,
              ),
            ),
      child: Column(
        children: [
          BigCard(
            child: Column(
              children: [
                Semantics(
                  button: true,
                  label: 'Kodu kopyala',
                  child: GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: s.code));
                      showEmuSnack(context, 'Kod kopyalandı');
                    },
                    child: FittedBox(
                      child: Text(
                        s.code,
                        style: const TextStyle(
                          fontFamily: kDisplay,
                          fontSize: 48,
                          height: 1.2,
                          letterSpacing: 6,
                          fontWeight: FontWeight.w900,
                          color: EmuColors.red,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                EmuButton(
                  label: 'Arkadaşını çağır',
                  secondary: true,
                  onPressed: () => _invite(s),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: FillGrid(
              children: [
                for (final p in s.players)
                  FaceTile(
                    face: s.faces[p.id] ?? 0,
                    name: p.nickname,
                    note: p.id == s.me ? 'sen' : null,
                    dim: !p.online,
                    badge: s.isHost && p.id != s.me
                        ? IconButton(
                            tooltip: '${p.nickname} adlı oyuncuyu çıkar',
                            onPressed: () => _confirmKick(p),
                            iconSize: 15,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints.tightFor(
                              width: 28,
                              height: 28,
                            ),
                            padding: EdgeInsets.zero,
                            style: IconButton.styleFrom(
                              backgroundColor: EmuColors.stock,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            icon: const EmuIcon(
                              Glyph.close,
                              size: 14,
                              color: EmuColors.red,
                            ),
                          )
                        : null,
                  ),
                if (s.players.length < kMaxPlayers)
                  AddTile(label: 'Çağır', onTap: () => _invite(s)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingEmoji {
  _FloatingEmoji(this.id, this.emoji, this.from);
  final int id;
  final String emoji;
  final String from;
}

class _EmojiBubble extends StatelessWidget {
  const _EmojiBubble(this.e);
  final _FloatingEmoji e;
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 2100),
      builder: (context, t, child) => Opacity(
        opacity: t < 0.75 ? 1 : (1 - (t - 0.75) * 4).clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, -260 * t), child: child),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ReactionStamp(e.emoji, size: 26),
          Text(
            e.from,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: EmuColors.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tepkiler ekranda damga olarak görünür. Kanaldan giden değer değişmedi;
/// eski sürümle aynı odada oynanabilir.
const _stamps = {
  '😂': ('HAHA', EmuColors.red),
  '😱': ('OHA', EmuColors.blue),
  '🫣': ('EYVAH', EmuColors.plum),
  '🔥': ('YANDIK', EmuColors.ochre),
  '👏': ('BRAVO', EmuColors.green),
  '🤔': ('HMM', EmuColors.inkDark),
};

class ReactionStamp extends StatelessWidget {
  const ReactionStamp(this.emoji, {super.key, this.size = 15});
  final String emoji;
  final double size;
  @override
  Widget build(BuildContext context) {
    final (word, color) = _stamps[emoji] ?? (emoji, EmuColors.inkDark);
    return Transform.rotate(
      angle: -0.07,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: size * .4),
        decoration: BoxDecoration(
          color: EmuColors.stock,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: color, width: size * .13),
        ),
        child: Text(
          word,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontFamily: kDisplay,
            fontWeight: FontWeight.w900,
            fontSize: size,
            height: 1.5,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// Odadakilere anlık tepki damgası basar.
class ReactionBar extends StatelessWidget {
  const ReactionBar({super.key, required this.onReact});
  final void Function(String emoji) onReact;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 60,
    child: Row(
      children: [
        for (final e in OnlineService.reactionEmojis)
          Expanded(
            child: Semantics(
              button: true,
              label: 'Tepki: ${_stamps[e]?.$1 ?? e}',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onReact(e),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ReactionStamp(e),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
