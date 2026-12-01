import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/custom_questions.dart';
import '../game/questions.dart';
import '../game/rules.dart';
import '../online/invite_links.dart';
import '../online/moderation.dart';
import '../online/online_service.dart';
import '../theme/palette.dart';
import '../widgets/game_widgets.dart';
import '../widgets/pixel.dart';
import '../widgets/surfaces.dart';
import '../widgets/ui.dart';
import 'final_view.dart';

const _nickKey = 'emukim.nickname';
const _termsKey = 'emukim.online_terms_v1';

/// Online kullanım kuralları (App Store 1.2: uygunsuz içeriğe sıfır tolerans).
/// Tam metin: https://halilcuneytturhan.github.io/emukim/terms.html
const onlineTermsText =
    'Online oyunda yazdığın takma ad, cevaplar ve kartlar odadaki diğer '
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
          () =>
              _error = 'Sunucuya bağlanılamadı. İnternetini kontrol et.\n($e)',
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
        content: const SingleChildScrollView(child: Text(onlineTermsText)),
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
      showEmuSnack(context, 'Önce bir takma ad yaz.');
      return;
    }
    if (!await _ensureTerms()) return;
    setState(() => _busy = true);
    try {
      (await SharedPreferences.getInstance()).setString(_nickKey, _nickname);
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
      if (mounted) showEmuSnack(context, 'Bağlantı hatası: $e');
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
      header: TopBar(
        title: 'Online oyna',
        onClose: () => Navigator.of(context).pop(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Takma adın', style: EmuText.title),
          const SizedBox(height: 10),
          TextField(
            controller: _nick,
            maxLength: 20,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Örn. Ece',
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: EmuColors.burgundy)),
            TextButton(onPressed: _init, child: const Text('Tekrar dene')),
          ],
          if (_active != null) ...[
            const SizedBox(height: 16),
            EmuButton(
              label: 'Odana dön · ${_active!['code']}',
              glyph: PixelGlyph.envelope,
              color: EmuColors.emerald,
              busy: _busy,
              onPressed: () => _go((s) async => _active!['room_id'] as String),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            height: 190,
            child: FolderCard(
              color: EmuColors.purple,
              tabLabel: 'YENİ ODA',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Özel oda kur',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text('Arkadaşlarına 6 haneli kodu gönder.'),
                  const Spacer(),
                  EmuButton(
                    label: 'Oda kur',
                    color: EmuColors.lavender,
                    busy: _busy,
                    onPressed: _svc == null
                        ? null
                        : () => _go((s) => s.createRoom(_nickname)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FolderCard(
            color: EmuColors.midnight,
            tabLabel: 'KODLA KATIL',
            tabAlignment: 0.9,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  style: EmuText.tab(
                    EmuColors.ink,
                    size: 26,
                  ).copyWith(letterSpacing: 8),
                  decoration: InputDecoration(
                    hintText: '000000',
                    counterText: '',
                    suffixIcon: IconButton(
                      tooltip: 'Panodan yapıştır',
                      icon: const Icon(Icons.content_paste_rounded),
                      onPressed: _pasteCode,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                EmuButton(
                  label: 'Katıl',
                  color: EmuColors.rose,
                  busy: _busy,
                  onPressed: _svc == null || code.length != 6
                      ? null
                      : () => _go((s) => s.joinRoom(code, _nickname)),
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
      header: TopBar(title: 'Online oyna', onClose: onBack),
      bottom: EmuButton(
        label: 'Geri dön',
        color: EmuColors.ink,
        onPressed: onBack,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FolderCard(
            color: EmuColors.burgundy,
            tabLabel: 'YAPILANDIRMA',
            tabWidth: 150,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const PixelIcon(
                  PixelGlyph.lock,
                  size: 34,
                  fill: EmuColors.rose,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Online mod henüz bağlanmadı',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Bu sürüm bir Supabase projesine bağlı değil. Uygulamayı SUPABASE_URL ve '
                  'SUPABASE_ANON_KEY değerleriyle derleyince online odalar açılır.',
                  style: TextStyle(height: 1.35),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  'flutter run --dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=…',
                  style: EmuText.tab(Colors.white, size: 11),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'O zamana kadar tek telefonda oynayabilirsin; internet gerekmez.',
            style: TextStyle(color: EmuColors.inkSoft),
          ),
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
    if (mounted) setState(() {});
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
            'Ya da uygulamada Online oyna > Kodla katıl: ${s.code}',
        subject: 'EmuKim oda kodu',
      ),
    );
  }

  Future<void> _leave() async {
    final s = svc.state;
    if (s != null && s.status == 'lobby') {
      try {
        await svc.leave();
      } catch (_) {}
    }
    if (mounted) Navigator.of(context).pop();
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
    if (svc.removed && !_removedShown) {
      _removedShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showEmuSnack(context, 'Oda sahibi seni odadan çıkardı.');
        Navigator.of(context).pop();
      });
    }
    return PopScope(
      canPop: s == null || s.status != 'playing',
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
                    ? const CircularProgressIndicator(color: EmuColors.purple)
                    : Text(svc.error!, textAlign: TextAlign.center),
              ),
            ),
          )
        : _body(s);
  }

  Widget _status(String text, {int? seconds}) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        if (seconds != null) CountdownText(secondsLeft: seconds),
      ],
    ),
  );

  Widget _header(OnlineState s, String title) => TopBar(
    title: title,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (svc.error != null)
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Icon(
              Icons.wifi_off_rounded,
              color: EmuColors.burgundy,
              size: 20,
            ),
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
    icon: const Icon(Icons.flag_outlined, size: 20, color: EmuColors.ink),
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
    final roundTitle = s.isImitation
        ? 'Taklit turu'
        : 'Tur ${s.roundNo}/${s.roundCount}';
    switch (s.phase) {
      case 'lobby':
        return _lobby(s);
      case 'writing':
        if (s.myAnswer != null) {
          return _waiting(
            s,
            roundTitle,
            'Cevabın gönderildi',
            '${s.answersCount}/${s.playerCount} kişi hazır',
            PixelGlyph.envelope,
            preview: s.myAnswer,
          );
        }
        return AnswerComposer(
          key: ValueKey('w${s.roundNo}'),
          roundNo: s.roundNo,
          totalRounds: s.roundCount,
          question: s.question ?? '',
          imitationTargetName: s.myTarget == null ? null : s.names[s.myTarget],
          header: _header(s, roundTitle),
          busy: _busy,
          status: _status('${s.answersCount}/${s.playerCount} kişi hazır'),
          onSubmit: (t) => _do(() => svc.submitAnswer(t)),
        );
      case 'guessing':
        if (s.guessLocked) {
          return _waiting(
            s,
            roundTitle,
            'Tahminin kilitlendi',
            '${s.guessesCount}/${s.playerCount} kişi kilitledi',
            PixelGlyph.lock,
          );
        }
        return GuessBoard(
          key: ValueKey('g${s.roundNo}'),
          roundNo: s.roundNo,
          totalRounds: s.roundCount,
          question: s.question ?? '',
          cards: [
            for (final c in s.cards ?? const <MapEntry<String, String>>[])
              AnonCard(c.key, c.value),
          ],
          names: {
            for (final p in s.players)
              if (p.id != s.me) p.id: p.nickname,
          },
          header: _header(s, roundTitle),
          busy: _busy,
          status: _status('${s.guessesCount}/${s.playerCount} kişi kilitledi'),
          onLock: (g) => _do(() => svc.submitGuesses(g)),
        );
      case 'reveal':
        final r = s.reveals.where((e) => e.roundNo == s.roundNo).firstOrNull;
        final totals = {for (final p in s.players) p.id: p.score};
        return EmuPage(
          header: _header(s, 'Sonuçlar'),
          bottom: s.isHost
              ? EmuButton(
                  label: s.roundNo >= s.roundCount
                      ? 'Final skorları'
                      : 'Sonraki tur',
                  glyph: PixelGlyph.spark,
                  busy: _busy,
                  onPressed: () => _do(svc.nextRound),
                )
              : const Text(
                  'Oda sahibi devam ettirecek ya da süre dolunca otomatik geçilecek.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: EmuColors.inkSoft),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (r != null)
                RevealList(
                  result: r,
                  names: s.names,
                  question: s.question ?? '',
                  onFunny: (id) => _do(() => svc.voteFunny(id)),
                ),
              if (r != null && !r.skipped)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    s.myFunnyVote == null
                        ? 'Kartı çevir, en komiğine ⭐ ver. En çok oyu alan +1 alır.'
                        : 'Oyunu verdin. İstersen başka karta geçebilirsin.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: EmuColors.label,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ReactionBar(onReact: svc.react),
              const SizedBox(height: 8),
              ScoreTable(totals: totals, names: s.names, gained: r?.points),
            ],
          ),
        );
      case 'finished':
      default:
        return FinalView(
          results: s.reveals,
          names: s.names,
          onExit: () => Navigator.of(context).pop(),
          rematchLabel: 'Aynı odada tekrar oyna',
          onRematch: s.isHost ? () => _do(svc.rematch) : null,
        );
    }
  }

  Widget _waiting(
    OnlineState s,
    String title,
    String headline,
    String counter,
    PixelGlyph glyph, {
    String? preview,
  }) {
    return EmuPage(
      header: _header(s, title),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          SizedBox(
            height: 300,
            child: FolderCard(
              color: s.isImitation ? EmuColors.gold : EmuColors.emerald,
              gold: s.isImitation,
              tabLabel: 'BEKLENİYOR',
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PixelIcon(glyph, size: 54, fill: EmuColors.lavender),
                  const SizedBox(height: 16),
                  Text(
                    headline,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DotMatrixText(
                    counter.split(' ').first,
                    dot: 5,
                    color: s.isImitation ? EmuColors.inkDark : Colors.white,
                  ),
                  const SizedBox(height: 6),
                  Text(counter.split(' ').skip(1).join(' ')),
                  if (preview != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      '“$preview”',
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Herkes bitirince beklemeden ilerlenir. Süre dolarsa eksikler sayılmaz.',
            textAlign: TextAlign.center,
            style: TextStyle(color: EmuColors.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _roomOptions(OnlineState s) {
    final all = s.categories.isEmpty;
    final selected = {
      for (final c in QCat.values)
        if (all || s.categories.contains(c.code)) c,
    };
    void setCats(Set<QCat> next) {
      if (next.isEmpty) return;
      _do(
        () => svc.setOptions(
          s.roundCount,
          next.length == QCat.values.length
              ? <String>[]
              : [for (final c in next) c.code],
        ),
      );
    }

    Widget chip(String label, bool on, VoidCallback? onTap) => Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: on ? EmuColors.purple : EmuColors.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: on ? Colors.white : EmuColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TabLabel(s.isHost ? 'Maç ayarları' : 'Maç ayarları · oda sahibi seçer'),
        const SizedBox(height: 8),
        Wrap(
          children: [
            for (final r in kRoundOptions)
              chip(
                '$r tur',
                s.roundCount == r,
                s.isHost
                    ? () => _do(
                        () =>
                            svc.setOptions(r, all ? <String>[] : s.categories),
                      )
                    : null,
              ),
          ],
        ),
        Wrap(
          children: [
            for (final c in QCat.values)
              chip(
                c == QCat.gece ? '🌙 ${c.label}' : c.label,
                selected.contains(c),
                s.isHost
                    ? () => setCats(
                        selected.contains(c)
                            ? ({...selected}..remove(c))
                            : ({...selected, c}),
                      )
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (s.isHost)
          TextButton.icon(
            onPressed: () => _editCustom(s),
            icon: const Icon(Icons.edit_note_rounded, color: EmuColors.label),
            label: Text(
              'Kendi kartlarımız (${s.customQuestions.length})',
              style: const TextStyle(
                color: EmuColors.label,
                fontWeight: FontWeight.w800,
              ),
            ),
          )
        else if (s.customQuestions.isNotEmpty)
          Text(
            'Desteye ${s.customQuestions.length} kendi kart eklendi.',
            style: const TextStyle(color: EmuColors.inkSoft),
          ),
      ],
    );
  }

  Future<void> _editCustom(OnlineState s) async {
    final local = await CustomQuestions.load();
    if (!mounted) return;
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EmuColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _CustomEditor(initial: s.customQuestions, local: local),
    );
    if (result != null) await _do(() => svc.setCustom(result));
  }

  Widget _lobby(OnlineState s) {
    final me = s.players.where((p) => p.id == s.me).firstOrNull;
    final readyCount = s.players.where((p) => p.isReady).length;
    final canStart =
        s.isHost &&
        s.players.length >= kMinPlayers &&
        s.players.length <= kMaxPlayers &&
        readyCount == s.players.length;
    return EmuPage(
      header: TopBar(
        title: 'Lobi',
        onClose: _leave,
        trailing: _moderationButton(s),
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmuButton(
            label: me?.isReady == true ? 'Hazır değilim' : 'Hazırım',
            color: me?.isReady == true ? EmuColors.lavender : EmuColors.emerald,
            busy: _busy,
            onPressed: () => _do(() => svc.setReady(!(me?.isReady ?? false))),
          ),
          if (s.isHost) ...[
            const SizedBox(height: 10),
            EmuButton(
              label: canStart
                  ? 'Maçı başlat'
                  : 'Başlatmak için 3–6 hazır oyuncu',
              glyph: PixelGlyph.spark,
              busy: _busy,
              onPressed: canStart ? () => _do(svc.start) : null,
            ),
          ],
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FolderCard(
            color: EmuColors.purple,
            tabLabel: 'ODA KODU',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  child: DotMatrixText(
                    s.code,
                    dot: 7,
                    color: Colors.white,
                    offAlpha: 0.12,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: EmuButton(
                        label: 'Davet et',
                        glyph: PixelGlyph.envelope,
                        color: EmuColors.lavender,
                        onPressed: () => _invite(s),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: EmuColors.ink,
                      ),
                      tooltip: 'Kodu kopyala',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: s.code));
                        showEmuSnack(context, 'Kod kopyalandı');
                      },
                      icon: const Icon(Icons.copy_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _roomOptions(s),
          const SizedBox(height: 18),
          TabLabel(
            'Oyuncular · ${s.players.length}/$kMaxPlayers · $readyCount hazır',
          ),
          const SizedBox(height: 8),
          for (final p in s.players)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: EmuColors.surface,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: EmuColors.purple.withValues(alpha: 0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: p.online
                          ? EmuColors.emerald
                          : EmuColors.inkSoft.withValues(alpha: 0.4),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${p.nickname}${p.id == s.me ? ' (sen)' : ''}${p.id == s.hostId ? ' · oda sahibi' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    p.isReady ? 'HAZIR' : 'BEKLİYOR',
                    style: EmuText.tab(
                      p.isReady ? EmuColors.emerald : EmuColors.inkSoft,
                      size: 11,
                    ),
                  ),
                  if (s.isHost && p.id != s.me)
                    IconButton(
                      tooltip: '${p.nickname} adlı oyuncuyu çıkar',
                      onPressed: () => _confirmKick(p),
                      icon: const Icon(Icons.person_remove_outlined, size: 20),
                    ),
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
          Text(e.emoji, style: const TextStyle(fontSize: 38)),
          Text(
            e.from,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: EmuColors.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}

/// Odadakilere anlık emoji tepkisi gönderir.
class ReactionBar extends StatelessWidget {
  const ReactionBar({super.key, required this.onReact});
  final void Function(String emoji) onReact;
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: EmuColors.surface,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: EmuColors.ink.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final e in OnlineService.reactionEmojis)
            Semantics(
              button: true,
              label: 'Tepki: $e',
              child: InkResponse(
                radius: 26,
                onTap: () => onReact(e),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(e, style: const TextStyle(fontSize: 26)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Online odanın kendi kartlarını düzenleme sayfası.
class _CustomEditor extends StatefulWidget {
  const _CustomEditor({required this.initial, required this.local});
  final List<String> initial;
  final List<String> local;
  @override
  State<_CustomEditor> createState() => _CustomEditorState();
}

class _CustomEditorState extends State<_CustomEditor> {
  late final List<String> _list = [...widget.initial];
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _add(String t) {
    t = t.trim();
    if (t.length < 5 || _list.contains(t) || _list.length >= 30) return;
    setState(() => _list.add(t));
  }

  @override
  Widget build(BuildContext context) {
    final missing = widget.local.where((q) => !_list.contains(q)).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            children: [
              const TabLabel('Bu odanın kendi kartları'),
              const SizedBox(height: 6),
              const Text(
                'En çok 30 kart, her biri 5-160 karakter. Seçili kategorilerle birlikte desteye karışır.',
                style: TextStyle(color: EmuColors.inkSoft, height: 1.3),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _input,
                maxLength: 160,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Yeni durum kartı…',
                  suffixIcon: IconButton(
                    tooltip: 'Ekle',
                    icon: const Icon(Icons.add_circle_rounded),
                    onPressed: _input.text.trim().length < 5
                        ? null
                        : () {
                            _add(_input.text);
                            _input.clear();
                          },
                  ),
                ),
              ),
              if (missing.isNotEmpty)
                TextButton.icon(
                  onPressed: () => setState(() {
                    for (final q in missing) {
                      _add(q);
                    }
                  }),
                  icon: const Icon(Icons.download_rounded),
                  label: Text('Telefondaki ${missing.length} kartı ekle'),
                ),
              for (var i = 0; i < _list.length; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_list[i]),
                  trailing: IconButton(
                    tooltip: 'Kartı çıkar',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => _list.removeAt(i)),
                  ),
                ),
              const SizedBox(height: 10),
              EmuButton(
                label: 'Kaydet',
                onPressed: () => Navigator.of(context).pop(_list),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
