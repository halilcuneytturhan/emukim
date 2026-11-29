-- EmuKim online modu: tablolar, RLS ve sunucu fonksiyonları.
-- Tüm oyun durumu sunucuda tutulur. İstemciler yalnızca kendi odalarının
-- genel verilerini (oda, oyuncular, sayaçlar) doğrudan okuyabilir.
-- Gizli veriler (cevaplar, yazarlar, tahminler, taklit hedefleri) RLS ile
-- tamamen kapalıdır; yalnızca SECURITY DEFINER fonksiyonlar üzerinden,
-- izin verilen ölçüde açılır.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------- tablolar

create table public.questions (
  id int primary key,
  body text not null
);

create table public.rooms (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code ~ '^[0-9]{6}$'),
  host_id uuid not null,
  status text not null default 'lobby' check (status in ('lobby','playing','finished')),
  round_no int not null default 0,
  phase text not null default 'lobby'
    check (phase in ('lobby','writing','guessing','reveal','finished')),
  phase_ends_at timestamptz,
  question_id int references public.questions(id),
  is_imitation boolean not null default false,
  answers_count int not null default 0,
  guesses_count int not null default 0,
  player_count int not null default 0,
  state_version bigint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.room_players (
  room_id uuid not null references public.rooms(id) on delete cascade,
  user_id uuid not null,
  nickname text not null check (char_length(nickname) between 1 and 20),
  seat int not null,
  is_ready boolean not null default false,
  score int not null default 0,
  last_seen timestamptz not null default now(),
  joined_at timestamptz not null default now(),
  primary key (room_id, user_id),
  unique (room_id, seat)
);

-- Gizli: maç için seçilen soru sırası
create table public.room_questions (
  room_id uuid not null references public.rooms(id) on delete cascade,
  round_no int not null check (round_no between 1 and 5),
  question_id int not null references public.questions(id),
  primary key (room_id, round_no),
  unique (room_id, question_id)
);

-- Gizli: Taklit turu hedefleri
create table public.imitation_targets (
  room_id uuid not null references public.rooms(id) on delete cascade,
  player_id uuid not null,
  target_id uuid not null,
  primary key (room_id, player_id),
  unique (room_id, target_id),
  check (player_id <> target_id)
);

-- Gizli: cevaplar. card_id rastgele uuid'dir, sıra veya zaman bilgisi taşımaz.
create table public.answers (
  room_id uuid not null references public.rooms(id) on delete cascade,
  round_no int not null,
  author_id uuid not null,
  card_id uuid not null default gen_random_uuid() unique,
  body text not null check (char_length(body) between 1 and 120),
  primary key (room_id, round_no, author_id)
);

-- Gizli: tahminler (bir oyuncu tur başına bir kez kilitler)
create table public.guesses (
  room_id uuid not null references public.rooms(id) on delete cascade,
  round_no int not null,
  guesser_id uuid not null,
  card_id uuid not null references public.answers(card_id) on delete cascade,
  guessed_id uuid not null,
  primary key (room_id, round_no, guesser_id, card_id),
  unique (room_id, round_no, guesser_id, guessed_id)
);

create table public.guess_locks (
  room_id uuid not null references public.rooms(id) on delete cascade,
  round_no int not null,
  guesser_id uuid not null,
  primary key (room_id, round_no, guesser_id)
);

-- Açılmış tur sonuçları (yalnızca puanlamadan sonra yazılır).
-- Birincil anahtar, aynı turun iki kez puanlanmasını engeller.
create table public.round_reveals (
  room_id uuid not null references public.rooms(id) on delete cascade,
  round_no int not null,
  question_id int not null,
  is_imitation boolean not null,
  skipped boolean not null,
  data jsonb not null,
  points jsonb not null,
  created_at timestamptz not null default now(),
  primary key (room_id, round_no)
);

create index on public.room_players (user_id);

-- ---------------------------------------------------------------- RLS

alter table public.questions enable row level security;
alter table public.rooms enable row level security;
alter table public.room_players enable row level security;
alter table public.room_questions enable row level security;
alter table public.imitation_targets enable row level security;
alter table public.answers enable row level security;
alter table public.guesses enable row level security;
alter table public.guess_locks enable row level security;
alter table public.round_reveals enable row level security;

create or replace function public.is_room_member(p_room uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.room_players
    where room_id = p_room and user_id = auth.uid()
  );
$$;

create policy "sorular herkese açık" on public.questions
  for select to authenticated using (true);
create policy "oda üyeleri odayı görür" on public.rooms
  for select to authenticated using (public.is_room_member(id));
create policy "oda üyeleri oyuncuları görür" on public.room_players
  for select to authenticated using (public.is_room_member(room_id));
create policy "oda üyeleri açılmış sonuçları görür" on public.round_reveals
  for select to authenticated using (public.is_room_member(room_id));
-- room_questions, imitation_targets, answers, guesses, guess_locks:
-- hiçbir politika yok => istemciler okuyamaz/yazamaz.

revoke all on public.room_questions, public.imitation_targets, public.answers,
  public.guesses, public.guess_locks from anon, authenticated;
revoke insert, update, delete on public.rooms, public.room_players,
  public.round_reveals, public.questions from anon, authenticated;
grant select on public.rooms, public.room_players, public.round_reveals,
  public.questions to authenticated;

-- ---------------------------------------------------------------- yardımcılar

create or replace function public._require_uid() returns uuid
language plpgsql stable as $$
declare v uuid := auth.uid();
begin
  if v is null then raise exception 'Oturum gerekli' using errcode = '28000'; end if;
  return v;
end $$;

create or replace function public._bump(p_room uuid) returns void
language sql as $$
  update public.rooms set state_version = state_version + 1, updated_at = now()
  where id = p_room;
$$;

create or replace function public._clean_nick(p text) returns text
language plpgsql immutable as $$
declare v text := btrim(regexp_replace(coalesce(p,''), '\s+', ' ', 'g'));
begin
  if char_length(v) < 1 or char_length(v) > 20 then
    raise exception 'Takma ad 1-20 karakter olmalı' using errcode = '22023';
  end if;
  return v;
end $$;

-- Süreler (saniye)
create or replace function public._writing_seconds() returns int language sql immutable as $$ select 90 $$;
create or replace function public._guessing_seconds() returns int language sql immutable as $$ select 75 $$;
create or replace function public._reveal_seconds() returns int language sql immutable as $$ select 40 $$;

-- Yeni tur başlatır (oda kilitliyken çağrılır).
create or replace function public._start_round(p_room uuid, p_round int) returns void
language plpgsql as $$
declare v_q int;
begin
  select question_id into v_q from public.room_questions
   where room_id = p_room and round_no = p_round;
  update public.rooms set
    round_no = p_round,
    phase = 'writing',
    phase_ends_at = now() + make_interval(secs => public._writing_seconds()),
    question_id = v_q,
    is_imitation = (p_round = 5),
    answers_count = 0,
    guesses_count = 0
  where id = p_room;
  perform public._bump(p_room);
end $$;

-- Turu puanlar ve sonuçları yazar. Oda satırı FOR UPDATE ile kilitliyken
-- çağrılır; round_reveals birincil anahtarı ikinci puanlamayı engeller.
create or replace function public._score_round(p_room uuid) returns void
language plpgsql as $$
declare
  r public.rooms;
  v_cards jsonb;
  v_points jsonb;
  v_count int;
  v_inserted int;
begin
  select * into r from public.rooms where id = p_room;
  select count(*) into v_count from public.answers
   where room_id = p_room and round_no = r.round_no;

  with pts as (
    select p.user_id,
      -- doğru tahminler
      (select count(*) from public.guesses g
         join public.answers a on a.card_id = g.card_id
        where g.room_id = p_room and g.round_no = r.round_no
          and g.guesser_id = p.user_id and g.guessed_id = a.author_id)
      +
      -- Taklit bonusu: başkası bu oyuncunun cevabını taklit edilen kişiye yakıştırdı
      (case when r.is_imitation then
        (select count(*) from public.guesses g
           join public.answers a on a.card_id = g.card_id
           join public.imitation_targets t on t.room_id = p_room and t.player_id = a.author_id
          where g.room_id = p_room and g.round_no = r.round_no
            and a.author_id = p.user_id and g.guessed_id = t.target_id)
       else 0 end) as pts
    from public.room_players p where p.room_id = p_room
  )
  select coalesce(jsonb_object_agg(user_id::text, case when v_count < 2 then 0 else pts end), '{}'::jsonb)
    into v_points from pts;

  select coalesce(jsonb_agg(jsonb_build_object(
      'card_id', a.card_id,
      'text', a.body,
      'author_id', a.author_id,
      'imitated_id', t.target_id,
      'guesses', coalesce((
        select jsonb_object_agg(g.guesser_id::text, g.guessed_id::text)
          from public.guesses g where g.card_id = a.card_id), '{}'::jsonb)
    ) order by a.card_id), '[]'::jsonb)
    into v_cards
    from public.answers a
    left join public.imitation_targets t
      on r.is_imitation and t.room_id = p_room and t.player_id = a.author_id
   where a.room_id = p_room and a.round_no = r.round_no;

  insert into public.round_reveals (room_id, round_no, question_id, is_imitation, skipped, data, points)
  values (p_room, r.round_no, r.question_id, r.is_imitation, v_count < 2, v_cards, v_points)
  on conflict do nothing;
  get diagnostics v_inserted = row_count;

  if v_inserted = 1 then
    update public.room_players p
       set score = score + coalesce((v_points ->> p.user_id::text)::int, 0)
     where p.room_id = p_room;
  end if;
end $$;

-- Aşamayı ilerletir. p_expected_phase/p_expected_round eşleşmezse hiçbir şey
-- yapmaz (çift dokunma ve eşzamanlı çağrılar için idempotent).
create or replace function public._advance(p_room uuid, p_expected_phase text, p_expected_round int)
returns boolean language plpgsql as $$
declare r public.rooms; v_answers int;
begin
  select * into r from public.rooms where id = p_room for update;
  if not found or r.phase <> p_expected_phase or r.round_no <> p_expected_round then
    return false;
  end if;

  if r.phase = 'writing' then
    select count(*) into v_answers from public.answers
     where room_id = p_room and round_no = r.round_no;
    if v_answers < 2 then
      -- Turu puansız geç: doğrudan sonuç ekranına
      perform public._score_round(p_room);
      update public.rooms set phase = 'reveal',
        phase_ends_at = now() + make_interval(secs => public._reveal_seconds())
       where id = p_room;
    else
      update public.rooms set phase = 'guessing', guesses_count = 0,
        phase_ends_at = now() + make_interval(secs => public._guessing_seconds())
       where id = p_room;
    end if;
  elsif r.phase = 'guessing' then
    perform public._score_round(p_room);
    update public.rooms set phase = 'reveal',
      phase_ends_at = now() + make_interval(secs => public._reveal_seconds())
     where id = p_room;
  elsif r.phase = 'reveal' then
    if r.round_no >= 5 then
      update public.rooms set phase = 'finished', status = 'finished', phase_ends_at = null
       where id = p_room;
    else
      perform public._start_round(p_room, r.round_no + 1);
    end if;
  else
    return false;
  end if;
  perform public._bump(p_room);
  return true;
end $$;

-- ---------------------------------------------------------------- RPC'ler

create or replace function public.create_room(p_nickname text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare v_uid uuid := public._require_uid(); v_code text; v_room uuid; v_try int := 0;
begin
  loop
    v_code := lpad((floor(random() * 1000000))::int::text, 6, '0');
    begin
      insert into public.rooms (code, host_id, player_count) values (v_code, v_uid, 1)
      returning id into v_room;
      exit;
    exception when unique_violation then
      v_try := v_try + 1;
      if v_try > 20 then raise exception 'Oda kodu üretilemedi'; end if;
    end;
  end loop;
  insert into public.room_players (room_id, user_id, nickname, seat)
  values (v_room, v_uid, public._clean_nick(p_nickname), 0);
  return jsonb_build_object('room_id', v_room, 'code', v_code);
end $$;

create or replace function public.join_room(p_code text, p_nickname text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v_seat int; v_count int;
begin
  select * into r from public.rooms where code = btrim(p_code) for update;
  if not found then raise exception 'Oda bulunamadı' using errcode = 'P0002'; end if;

  if exists (select 1 from public.room_players where room_id = r.id and user_id = v_uid) then
    -- Aynı oturumla geri dönüş: koltuk korunur
    update public.room_players set last_seen = now() where room_id = r.id and user_id = v_uid;
    return jsonb_build_object('room_id', r.id, 'code', r.code, 'rejoined', true);
  end if;

  if r.status <> 'lobby' then
    raise exception 'Maç başladı, yeni oyuncu alınmıyor' using errcode = 'P0001';
  end if;
  select count(*) into v_count from public.room_players where room_id = r.id;
  if v_count >= 6 then raise exception 'Oda dolu' using errcode = 'P0001'; end if;

  select min(s) into v_seat from generate_series(0, 5) s
   where s not in (select seat from public.room_players where room_id = r.id);
  insert into public.room_players (room_id, user_id, nickname, seat)
  values (r.id, v_uid, public._clean_nick(p_nickname), v_seat);
  update public.rooms set player_count = v_count + 1 where id = r.id;
  perform public._bump(r.id);
  return jsonb_build_object('room_id', r.id, 'code', r.code, 'rejoined', false);
end $$;

create or replace function public.leave_room(p_room uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v_next uuid;
begin
  select * into r from public.rooms where id = p_room for update;
  if not found or r.status <> 'lobby' then return; end if; -- maç içinde koltuk korunur
  delete from public.room_players where room_id = p_room and user_id = v_uid;
  if r.host_id = v_uid then
    select user_id into v_next from public.room_players where room_id = p_room order by seat limit 1;
    if v_next is null then delete from public.rooms where id = p_room; return; end if;
    update public.rooms set host_id = v_next where id = p_room;
  end if;
  update public.rooms set player_count = (select count(*) from public.room_players where room_id = p_room)
   where id = p_room;
  perform public._bump(p_room);
end $$;

create or replace function public.set_ready(p_room uuid, p_ready boolean)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid();
begin
  update public.room_players set is_ready = p_ready, last_seen = now()
   where room_id = p_room and user_id = v_uid
     and exists (select 1 from public.rooms where id = p_room and status = 'lobby');
  if not found then raise exception 'Odada değilsin ya da maç başladı' using errcode = '42501'; end if;
  perform public._bump(p_room);
end $$;

create or replace function public.start_match(p_room uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v_ready int; v_total int;
  v_players uuid[]; v_n int; i int;
begin
  select * into r from public.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı' using errcode = 'P0002'; end if;
  if r.host_id <> v_uid then raise exception 'Maçı yalnızca oda sahibi başlatır' using errcode = '42501'; end if;
  if r.status <> 'lobby' then return; end if; -- çift dokunma
  select count(*) filter (where is_ready), count(*) into v_ready, v_total
    from public.room_players where room_id = p_room;
  if v_total < 3 or v_total > 6 or v_ready <> v_total then
    raise exception '3-6 oyuncunun hepsi hazır olmalı' using errcode = 'P0001';
  end if;

  insert into public.room_questions (room_id, round_no, question_id)
  select p_room, row_number() over (), id
    from (select id from public.questions order by random() limit 5) q;

  -- Taklit hedefleri: karıştırılmış sırada herkes bir sonrakini taklit eder
  -- (tek döngü => herkes tam bir kez hedef olur, kimse kendini almaz)
  select array_agg(user_id order by random()) into v_players
    from public.room_players where room_id = p_room;
  v_n := array_length(v_players, 1);
  for i in 1..v_n loop
    insert into public.imitation_targets (room_id, player_id, target_id)
    values (p_room, v_players[i], v_players[(i % v_n) + 1]);
  end loop;

  update public.rooms set status = 'playing', player_count = v_total where id = p_room;
  perform public._start_round(p_room, 1);
end $$;

create or replace function public.submit_answer(p_room uuid, p_round int, p_text text)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v_body text; v_n int;
begin
  if not public.is_room_member(p_room) then raise exception 'Odada değilsin' using errcode = '42501'; end if;
  v_body := btrim(coalesce(p_text, ''));
  if char_length(v_body) < 1 or char_length(v_body) > 120 then
    raise exception 'Cevap 1-120 karakter olmalı' using errcode = '22023';
  end if;
  select * into r from public.rooms where id = p_room for update;
  if r.phase <> 'writing' or r.round_no <> p_round or now() > r.phase_ends_at then
    raise exception 'Yazma süresi bitti' using errcode = 'P0001';
  end if;
  insert into public.answers (room_id, round_no, author_id, body)
  values (p_room, p_round, v_uid, v_body)
  on conflict (room_id, round_no, author_id) do update set body = excluded.body;
  select count(*) into v_n from public.answers where room_id = p_room and round_no = p_round;
  update public.rooms set answers_count = v_n where id = p_room;
  update public.room_players set last_seen = now() where room_id = p_room and user_id = v_uid;
  perform public._bump(p_room);
  if v_n >= r.player_count then
    perform public._advance(p_room, 'writing', p_round);
  end if;
end $$;

-- p_guesses: [{"card_id": "...", "author_id": "..."}]
create or replace function public.submit_guesses(p_room uuid, p_round int, p_guesses jsonb)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v_n int; e jsonb;
  v_card uuid; v_author uuid; v_real uuid;
begin
  if not public.is_room_member(p_room) then raise exception 'Odada değilsin' using errcode = '42501'; end if;
  select * into r from public.rooms where id = p_room for update;
  if r.phase <> 'guessing' or r.round_no <> p_round or now() > r.phase_ends_at then
    raise exception 'Tahmin süresi bitti' using errcode = 'P0001';
  end if;
  -- Çift gönderim: ilk kilit geçerlidir
  insert into public.guess_locks (room_id, round_no, guesser_id) values (p_room, p_round, v_uid)
  on conflict do nothing;
  if not found then return; end if;

  for e in select * from jsonb_array_elements(coalesce(p_guesses, '[]'::jsonb)) loop
    v_card := (e ->> 'card_id')::uuid;
    v_author := (e ->> 'author_id')::uuid;
    select author_id into v_real from public.answers
     where card_id = v_card and room_id = p_room and round_no = p_round;
    if v_real is null then raise exception 'Geçersiz kart' using errcode = '22023'; end if;
    if v_real = v_uid then raise exception 'Kendi cevabını tahmin edemezsin' using errcode = '22023'; end if;
    if v_author = v_uid then raise exception 'Kendini seçemezsin' using errcode = '22023'; end if;
    if not exists (select 1 from public.room_players where room_id = p_room and user_id = v_author) then
      raise exception 'Geçersiz oyuncu' using errcode = '22023';
    end if;
    begin
      insert into public.guesses (room_id, round_no, guesser_id, card_id, guessed_id)
      values (p_room, p_round, v_uid, v_card, v_author);
    exception when unique_violation then
      raise exception 'Bir isim veya kart iki kez kullanılamaz' using errcode = '22023';
    end;
  end loop;

  select count(*) into v_n from public.guess_locks where room_id = p_room and round_no = p_round;
  update public.rooms set guesses_count = v_n where id = p_room;
  update public.room_players set last_seen = now() where room_id = p_room and user_id = v_uid;
  perform public._bump(p_room);
  if v_n >= r.player_count then
    perform public._advance(p_room, 'guessing', p_round);
  end if;
end $$;

-- Süre dolduysa aşamayı ilerletir. Herhangi bir oyuncu çağırabilir;
-- oda sahibinin cihazı sunucu değildir.
create or replace function public.tick(p_room uuid)
returns boolean language plpgsql security definer set search_path = public as $$
declare r public.rooms;
begin
  if not public.is_room_member(p_room) then raise exception 'Odada değilsin' using errcode = '42501'; end if;
  update public.room_players set last_seen = now() where room_id = p_room and user_id = auth.uid();
  select * into r from public.rooms where id = p_room;
  if r.phase in ('writing','guessing','reveal') and now() >= r.phase_ends_at then
    return public._advance(p_room, r.phase, r.round_no);
  end if;
  return false;
end $$;

-- Sonuç ekranında oda sahibi beklemeden sonraki tura geçebilir.
create or replace function public.next_round(p_room uuid, p_round int)
returns boolean language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms;
begin
  select * into r from public.rooms where id = p_room;
  if r.host_id <> v_uid then raise exception 'Yalnızca oda sahibi' using errcode = '42501'; end if;
  return public._advance(p_room, 'reveal', p_round);
end $$;

-- Çağıranın görmeye yetkili olduğu güncel durum. Gizli bilgiler:
--  * Taklit hedefi yalnızca kendi hedefi
--  * Tahmin aşamasında kartlar: yazar/sıra/zaman bilgisi olmadan, kendi kartı hariç
--  * Kendi tahminleri; başkalarının tahminleri ancak sonuçta
create or replace function public.get_state(p_room uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v jsonb;
begin
  if not public.is_room_member(p_room) then raise exception 'Odada değilsin' using errcode = '42501'; end if;
  select * into r from public.rooms where id = p_room;
  v := jsonb_build_object(
    'room', jsonb_build_object(
      'id', r.id, 'code', r.code, 'host_id', r.host_id, 'status', r.status,
      'round_no', r.round_no, 'phase', r.phase, 'phase_ends_at', r.phase_ends_at,
      'server_now', now(), 'question_id', r.question_id,
      'question', (select body from public.questions where id = r.question_id),
      'is_imitation', r.is_imitation, 'answers_count', r.answers_count,
      'guesses_count', r.guesses_count, 'player_count', r.player_count,
      'state_version', r.state_version),
    'me', v_uid,
    'players', (select coalesce(jsonb_agg(jsonb_build_object(
        'user_id', user_id, 'nickname', nickname, 'seat', seat, 'is_ready', is_ready,
        'score', score, 'online', last_seen > now() - interval '45 seconds') order by seat), '[]')
      from public.room_players where room_id = p_room),
    'my_answer', (select body from public.answers
      where room_id = p_room and round_no = r.round_no and author_id = v_uid),
    'my_target', case when r.is_imitation and r.phase in ('writing','guessing') then
      (select target_id from public.imitation_targets where room_id = p_room and player_id = v_uid)
      end,
    'guess_locked', exists (select 1 from public.guess_locks
      where room_id = p_room and round_no = r.round_no and guesser_id = v_uid),
    'cards', case when r.phase = 'guessing' then
      (select coalesce(jsonb_agg(jsonb_build_object('card_id', card_id, 'text', body)
         order by card_id), '[]') from public.answers
        where room_id = p_room and round_no = r.round_no and author_id <> v_uid)
      end,
    'reveals', (select coalesce(jsonb_agg(jsonb_build_object(
        'round_no', round_no, 'question_id', question_id, 'is_imitation', is_imitation,
        'skipped', skipped, 'cards', data, 'points', points) order by round_no), '[]')
      from public.round_reveals where room_id = p_room)
  );
  return v;
end $$;

-- Uygulamayı açan oyuncunun devam eden odasını bulur (yeniden bağlanma).
create or replace function public.my_active_room()
returns jsonb language sql security definer set search_path = public as $$
  select jsonb_build_object('room_id', r.id, 'code', r.code, 'status', r.status)
    from public.room_players p join public.rooms r on r.id = p.room_id
   where p.user_id = auth.uid() and r.status <> 'finished'
     and r.updated_at > now() - interval '6 hours'
   order by r.updated_at desc limit 1;
$$;

revoke execute on all functions in schema public from public, anon;
grant execute on function public.create_room(text), public.join_room(text, text),
  public.leave_room(uuid), public.set_ready(uuid, boolean), public.start_match(uuid),
  public.submit_answer(uuid, int, text), public.submit_guesses(uuid, int, jsonb),
  public.tick(uuid), public.next_round(uuid, int), public.get_state(uuid),
  public.my_active_room(), public.is_room_member(uuid)
  to authenticated;

-- ---------------------------------------------------------------- Realtime
-- Yalnızca genel tablolar yayınlanır; Realtime RLS'e uyar.
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.rooms, public.room_players;
  end if;
end $$;
