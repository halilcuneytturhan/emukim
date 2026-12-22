import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../game/rules.dart';
import 'face_nick.dart';
import 'moderation.dart';

/// Herkese açık yapılandırma: derlerken --dart-define ile verilir.
/// Yönetici (service_role) anahtarı ASLA uygulamaya konmaz.
abstract final class OnlineConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}

class OnlineInit {
  static bool _done = false;
  static Future<void> ensure() async {
    if (_done || !OnlineConfig.isConfigured) return;
    await Supabase.initialize(
      url: OnlineConfig.url,
      publishableKey: OnlineConfig.anonKey,
    );
    _done = true;
  }
}

class OnlinePlayer {
  OnlinePlayer.fromJson(Map<String, dynamic> j)
    : id = j['user_id'] as String,
      nickname = Moderation.nick(
        j['user_id'] as String,
        FaceNick.decode(j['nickname'] as String).$2,
      ),
      face = FaceNick.decode(j['nickname'] as String).$1,
      seat = j['seat'] as int,
      isReady = j['is_ready'] as bool,
      score = j['score'] as int,
      online = j['online'] as bool? ?? true;
  final String id;
  final String nickname;

  /// Seçtiği hayvan; eski sürümden katıldıysa null.
  final int? face;
  final int seat;
  final bool isReady;
  final int score;
  final bool online;
}

/// get_state RPC'sinin döndürdüğü, istemcinin görmeye yetkili olduğu durum.
class OnlineState {
  OnlineState.fromJson(Map<String, dynamic> j, {required DateTime receivedAt})
    : roomId = j['room']['id'] as String,
      code = j['room']['code'] as String,
      hostId = j['room']['host_id'] as String,
      status = j['room']['status'] as String,
      roundNo = j['room']['round_no'] as int,
      phase = j['room']['phase'] as String,
      question = _maskOpt(j['room']['question'] as String?),
      isImitation = j['room']['is_imitation'] as bool,
      roundCount = j['room']['round_count'] as int? ?? kRounds,
      categories = ((j['room']['categories'] as List?) ?? const [])
          .cast<String>(),
      myFunnyVote = j['my_funny_vote'] as String?,
      customQuestions = ((j['room']['custom_questions'] as List?) ?? const [])
          .cast<String>()
          .map(Moderation.mask)
          .toList(),
      answersCount = j['room']['answers_count'] as int,
      guessesCount = j['room']['guesses_count'] as int,
      playerCount = j['room']['player_count'] as int,
      version = (j['room']['state_version'] as num).toInt(),
      me = j['me'] as String,
      players = (j['players'] as List)
          .map((e) => OnlinePlayer.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      myAnswer = j['my_answer'] as String?,
      myTarget = j['my_target'] as String?,
      guessLocked = j['guess_locked'] as bool? ?? false,
      cards = (j['cards'] as List?)
          ?.map(
            (e) => MapEntry(
              (e as Map)['card_id'] as String,
              Moderation.mask(e['text'] as String),
            ),
          )
          .toList(),
      reveals = ((j['reveals'] as List?) ?? const [])
          .map(
            (e) => _clean(
              RoundResult.fromJson((e as Map).cast<String, dynamic>()),
            ),
          )
          .toList(),
      _endsAt = _parse(j['room']['phase_ends_at']),
      _skew =
          _parse(j['room']['server_now'])?.difference(receivedAt) ??
          Duration.zero;

  static String? _maskOpt(String? v) => v == null ? null : Moderation.mask(v);

  /// Sonuç kartlarında engellenen oyuncunun cevabını gizler, küfrü örter.
  static RoundResult _clean(RoundResult r) => RoundResult(
    roundNo: r.roundNo,
    questionId: r.questionId,
    cards: [
      for (final c in r.cards)
        RevealCard(
          cardId: c.cardId,
          text: Moderation.answer(c.text, authorId: c.authorId),
          authorId: c.authorId,
          imitatedId: c.imitatedId,
          guesses: c.guesses,
        ),
    ],
    points: r.points,
    skipped: r.skipped,
    isImitation: r.isImitation,
    funnyCardId: r.funnyCardId,
    question: _maskOpt(r.question),
  );

  static DateTime? _parse(Object? v) =>
      v == null ? null : DateTime.parse(v as String).toUtc();

  final String roomId, code, hostId, status, phase, me;
  final int roundNo, answersCount, guessesCount, playerCount, version;
  final String? question, myAnswer, myTarget, myFunnyVote;
  final int roundCount;
  final List<String> categories;
  final List<String> customQuestions;
  final bool isImitation, guessLocked;
  final List<OnlinePlayer> players;
  final List<MapEntry<String, String>>? cards;
  final List<RoundResult> reveals;
  final DateTime? _endsAt;
  final Duration _skew; // sunucu saati - cihaz saati

  bool get isHost => hostId == me;

  /// Herkesin hayvanı. Aynısını seçenlerden sonra gelene boştaki verilir.
  late final Map<String, int> faces = _faces();

  Map<String, int> _faces() {
    final out = <String, int>{};
    for (final p in players) {
      final f = p.face;
      if (f != null && !out.containsValue(f)) out[p.id] = f;
    }
    for (final p in players) {
      var f = 0;
      if (out.containsKey(p.id)) continue;
      while (out.containsValue(f)) {
        f++;
      }
      out[p.id] = f;
    }
    return out;
  }

  Map<String, String> get names => {for (final p in players) p.id: p.nickname};

  /// Sunucunun belirlediği bitiş zamanına kalan saniye.
  int? secondsLeft() {
    final e = _endsAt;
    if (e == null) return null;
    final serverNow = DateTime.now().toUtc().add(_skew);
    return (e.difference(serverNow).inMilliseconds / 1000).ceil();
  }
}

class OnlineException implements Exception {
  OnlineException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Supabase ile konuşan katman. Tüm yazma işlemleri sunucu fonksiyonlarıdır.
class OnlineService extends ChangeNotifier {
  OnlineService(this.client);
  final SupabaseClient client;

  OnlineState? state;
  RealtimeChannel? _channel;
  Timer? _poll;
  bool _refreshing = false;
  bool _again = false;

  /// Oda her açılıp kapandığında artar; eski odanın geç gelen cevapları
  /// böylece yok sayılır.
  int _session = 0;
  String? error;

  /// Odadan çıkarıldıysa true (oda sahibi tarafından).
  bool removed = false;

  /// Gelen emoji tepkileri (gönderen takma adı, emoji).
  final StreamController<(String, String)> reactions =
      StreamController.broadcast();

  static Future<OnlineService> connect() async {
    await OnlineInit.ensure();
    await Moderation.load();
    final client = Supabase.instance.client;
    if (client.auth.currentSession == null) {
      await client.auth.signInAnonymously();
    }
    return OnlineService(client);
  }

  Future<T> _rpc<T>(String fn, [Map<String, dynamic>? params]) async {
    try {
      return await client.rpc(fn, params: params) as T;
    } on PostgrestException catch (e) {
      throw OnlineException(e.message);
    }
  }

  Future<Map<String, dynamic>?> activeRoom() async {
    final r = await _rpc<dynamic>('my_active_room');
    return r == null ? null : (r as Map).cast<String, dynamic>();
  }

  static void _guard(String text) {
    if (Moderation.isOffensive(text)) {
      throw OnlineException(Moderation.offensiveMessage);
    }
  }

  Future<String> createRoom(
    String nickname, {
    required int rounds,
    required List<String> categories,
  }) async {
    _guard(nickname);
    final r = await _rpc<Map<String, dynamic>>('create_room', {
      'p_nickname': nickname,
    });
    final roomId = r['room_id'] as String;
    try {
      // Ayar ekranı yok: herkes aynı kısa maçı oynar.
      await _rpc<dynamic>('set_room_options', {
        'p_room': roomId,
        'p_round_count': rounds,
        'p_categories': categories,
      });
    } catch (_) {
      // oda kuruldu; sunucunun varsayılan ayarlarıyla da oynanır
    }
    return roomId;
  }

  Future<String> joinRoom(String code, String nickname) async {
    _guard(nickname);
    final r = await _rpc<Map<String, dynamic>>('join_room', {
      'p_code': code,
      'p_nickname': nickname,
    });
    return r['room_id'] as String;
  }

  Future<void> open(String roomId) async {
    final session = _newSession();
    await _subscribe(roomId, session);
    await refresh(roomId);
    if (session != _session) return; // bu arada kapandı
    // Realtime kaçırılırsa veya süre dolarsa diye düşük sıklıkta yoklama + tick
    _poll?.cancel();
    _poll = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _heartbeat(roomId),
    );
  }

  int _newSession() {
    _refreshing = false;
    _again = false;
    return ++_session;
  }

  Future<void> _subscribe(String roomId, int session) async {
    final old = _channel;
    _channel = null;
    await old?.unsubscribe();
    if (session != _session) return;
    _channel = client
        .channel(
          'room:$roomId',
          // özel kanal: yalnızca oda üyeleri dinler/gönderir (RLS, migration 0005)
          opts: const RealtimeChannelConfig(private: true),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'rooms',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: roomId,
          ),
          callback: (_) => refresh(roomId),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'room_players',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'room_id',
            value: roomId,
          ),
          callback: (_) => refresh(roomId),
        )
        .onBroadcast(
          event: 'react',
          callback: (p) {
            final e = p['emoji'] as String?;
            if (e != null && _reactionEmojis.contains(e)) {
              reactions.add((Moderation.mask(p['from'] as String? ?? ''), e));
            }
          },
        )
        .subscribe();
  }

  Future<void> _heartbeat(String roomId) async {
    final s = state;
    final session = _session;
    try {
      // tick: çevrimiçi işaretini yeniler, süre dolduysa aşamayı sunucuda ilerletir
      final advanced = await _rpc<dynamic>('tick', {'p_room': roomId});
      if (session != _session) return;
      if (advanced == true || s == null || s.status != 'finished') {
        await refresh(roomId);
      }
    } catch (_) {
      /* bağlantı yoksa sessizce tekrar dener */
    }
  }

  Future<void> refresh(String roomId) async {
    if (_refreshing) {
      _again = true;
      return;
    }
    _refreshing = true;
    final session = _session;
    try {
      do {
        _again = false;
        final t = DateTime.now().toUtc();
        final j = await _rpc<Map<String, dynamic>>('get_state', {
          'p_room': roomId,
        });
        if (session != _session) return;
        final next = OnlineState.fromJson(j, receivedAt: t);
        state = next;
        error = null;
        notifyListeners();
      } while (_again);
    } on OnlineException catch (e) {
      if (session != _session) return;
      if (state != null && e.message.contains('Odada değilsin')) {
        removed = true;
        _poll?.cancel();
      }
      error = e.message;
      notifyListeners();
    } catch (e) {
      if (session != _session) return;
      error = 'Bağlantı kurulamadı. İnternetini kontrol et.';
      notifyListeners();
    } finally {
      if (session == _session) _refreshing = false;
    }
  }

  Future<void> setReady(bool ready) => _act('set_ready', {'p_ready': ready});
  Future<void> start() => _act('start_match', {});
  Future<void> leave() async {
    final room = state?.roomId;
    if (room == null) return;
    // çıktıktan sonra gelen "odada değilsin" atılma sayılmasın
    close();
    await _rpc<dynamic>('leave_room', {'p_room': room});
  }

  Future<void> submitAnswer(String text) async {
    _guard(text);
    await _act('submit_answer', {'p_round': state!.roundNo, 'p_text': text});
  }

  Future<void> submitGuesses(Map<String, String> g) => _act('submit_guesses', {
    'p_round': state!.roundNo,
    'p_guesses': [
      for (final e in g.entries) {'card_id': e.key, 'author_id': e.value},
    ],
  });
  Future<void> nextRound() => _act('next_round', {'p_round': state!.roundNo});
  Future<void> tick() => _act('tick', {});
  Future<void> kick(String userId) => _act('kick_player', {'p_user': userId});
  Future<void> rematch() => _act('rematch', {});

  /// Oyuncuyu şikâyet eder. Sunucu, o oyuncunun bu odadaki takma adını ve
  /// cevaplarını şikâyet kaydına kopyalar (incelemek için).
  Future<void> report(String userId, String reason) async {
    final room = state?.roomId;
    if (room == null) return;
    await _rpc<dynamic>('report_player', {
      'p_room': room,
      'p_user': userId,
      'p_reason': reason,
    });
  }

  /// Sunucudaki tüm izlerimi siler ve anonim oturumu kapatır.
  Future<void> deleteMyData() async {
    close();
    await _rpc<dynamic>('delete_my_data');
    await client.auth.signOut();
  }

  static const _reactionEmojis = ['😂', '😱', '🫣', '🔥', '👏', '🤔'];
  static List<String> get reactionEmojis => _reactionEmojis;

  /// Emoji tepkisi: veritabanına yazılmaz, yalnızca odadakilere yayınlanır.
  Future<void> react(String emoji) async {
    final s = state;
    final ch = _channel;
    if (s == null || ch == null || !_reactionEmojis.contains(emoji)) return;
    final me = s.names[s.me] ?? '';
    reactions.add((me, emoji));
    await ch.sendBroadcastMessage(
      event: 'react',
      payload: {'emoji': emoji, 'from': me},
    );
  }

  Future<void> _act(String fn, Map<String, dynamic> params) async {
    final room = state?.roomId;
    if (room == null) return;
    final session = _session;
    await _rpc<dynamic>(fn, {'p_room': room, ...params});
    if (session == _session) await refresh(room);
  }

  /// Oda ekranından çıkınca aboneliği kapatır (servis tekrar kullanılabilir).
  void close() {
    _newSession();
    _poll?.cancel();
    _poll = null;
    _channel?.unsubscribe();
    _channel = null;
    state = null;
    // aynı servis sonraki odada da kullanılır
    removed = false;
    error = null;
  }

  @override
  void dispose() {
    close();
    super.dispose();
  }
}
