import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/rules.dart';
import '../online/online_service.dart';
import '../theme/palette.dart';
import '../widgets/game_widgets.dart';
import '../widgets/pixel.dart';
import '../widgets/surfaces.dart';
import '../widgets/ui.dart';
import 'final_view.dart';

const _nickKey = 'emukim.nickname';

class OnlineEntryScreen extends StatefulWidget {
  const OnlineEntryScreen({super.key});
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
            'Uygulamada Online oyna > Kodla katıl: ${s.code}',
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

  @override
  Widget build(BuildContext context) {
    final s = svc.state;
    return PopScope(
      canPop: s == null || s.status != 'playing',
      child: s == null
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
          : _body(s),
    );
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
      ],
    ),
  );

  Widget _body(OnlineState s) {
    final roundTitle = s.isImitation
        ? 'Taklit turu'
        : 'Tur ${s.roundNo}/$kRounds';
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
                  label: s.roundNo >= kRounds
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
                ),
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
                    color: s.isImitation ? EmuColors.ink : Colors.white,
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

  Widget _lobby(OnlineState s) {
    final me = s.players.where((p) => p.id == s.me).firstOrNull;
    final readyCount = s.players.where((p) => p.isReady).length;
    final canStart =
        s.isHost &&
        s.players.length >= kMinPlayers &&
        s.players.length <= kMaxPlayers &&
        readyCount == s.players.length;
    return EmuPage(
      header: TopBar(title: 'Lobi', onClose: _leave),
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
          TabLabel(
            'Oyuncular · ${s.players.length}/$kMaxPlayers · $readyCount hazır',
          ),
          const SizedBox(height: 8),
          for (final p in s.players)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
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
                ],
              ),
            ),
        ],
      ),
    );
  }
}
