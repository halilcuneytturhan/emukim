-- EmuKim: 0001-0006 migration'larının birleşimi. Yeni projede SQL Editor'a tek seferde yapıştırılır.

-- ================= 20261129000001_emukim_core.sql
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

-- ================= 20261129000002_emukim_questions.sql
-- Otomatik üretildi: python3 tool/gen_questions_sql.py
insert into public.questions (id, body) values
  (0, 'Gruba ''aşağıdayım'' yazdın ama hâlâ evdesin. Camdan baktıklarını söylediler. Ne yazarsın?'),
  (1, 'Arkadaşın ''beş dakikaya geliyorum'' dedi. Onu tanıyorsun. Gruba ne yazarsın?'),
  (2, 'Aile grubunda teyzen sabah 6''da ''Hayırlı cumalar'' gifi attı ve senden cevap bekliyor. Ne yazarsın?'),
  (3, 'Hocan sınavdan bir gün önce ''yarın sürpriz var'' diye mesaj attı. Sınıf grubuna ne yazarsın?'),
  (4, 'Patronun saat 23.40''ta ''Müsait misin?'' yazdı. Ne cevap verirsin?'),
  (5, 'Hoşlandığın kişi hikâyene sadece 🔥 attı. Ne yazarsın?'),
  (6, 'Kargocu ''adreste bulunamadı'' notu bırakmış ama bütün gün evdeydin. Müşteri hizmetlerine ne yazarsın?'),
  (7, 'Grupta herkes plan yaparken sen üç saattir sessizsin ve biri seni etiketledi. Ne yazarsın?'),
  (8, 'Annen ''bu akşam misafir var, erken gel'' yazdı ama sen zaten dışarıda yemek planı yaptın. Ne yazarsın?'),
  (9, 'Ev arkadaşın bulaşıkları yine lavaboda bırakmış. Ev grubuna ne yazarsın?'),
  (10, 'Yanlışlıkla eski sevgilinin fotoğrafını üç yıl öncesinden beğendin. Ona ne yazarsın?'),
  (11, 'Arkadaşın yeni saç kesimini attı ve açıkçası pek olmamış. Ne yazarsın?'),
  (12, 'Toplantıda kameran açık kalmış ve herkes kahvaltını izlemiş. Ekip grubuna ne yazarsın?'),
  (13, 'Doğum günü mesajını gece yarısı atmayı unuttun, saat öğleden sonra üç. Ne yazarsın?'),
  (14, 'Grup ödevinde kimse bir şey yapmamış, teslim yarın. Gruba ne yazarsın?'),
  (15, 'Babana WhatsApp''ta sesli mesaj atmayı öğrettin, ilk mesajı 4 dakika sürüyor. Ne cevap verirsin?'),
  (16, 'İlk buluşmada otuz dakika geç kalacağını fark ettin. Ne yazarsın?'),
  (17, 'Arkadaşın gece 3''te ''uyuyor musun'' yazdı. Ne cevap verirsin?'),
  (18, 'Siparişin bir saattir gelmiyor ve uygulamada kurye hâlâ restoranda görünüyor. Gruba ne yazarsın?'),
  (19, 'Kuzenin düğün davetiyesini sadece grup fotoğrafı olarak attı. Ne yazarsın?'),
  (20, 'İş arkadaşın mikrofonu açık unutmuş ve seni çekiştirirken duyuldu. Ona özelden ne yazarsın?'),
  (21, 'Grupta biri ''kim halı saha'' dedi, sen hiç top oynamadın. Ne yazarsın?'),
  (22, 'Otobüste telefonunun şarjı %2 ve buluşma yerini hâlâ bilmiyorsun. Son mesajın ne olur?'),
  (23, 'Komşun ''arabanızı benim yerime park etmişsiniz'' diye kapına not bıraktı. Apartman grubuna ne yazarsın?'),
  (24, 'Arkadaşın sana borcunu sekiz aydır ödemiyor ama dün tatil fotoğrafı paylaştı. Ne yazarsın?'),
  (25, 'Hoşlandığın kişi ''yarın ne yapıyorsun?'' diye sordu. Ne cevap verirsin?'),
  (26, 'Annen aile grubuna yanlışlıkla senin bebeklik fotoğrafını attı. Ne yazarsın?'),
  (27, 'Yöneticin ''cuma günü kısa bir görüşme yapalım'' yazdı ve konu belirtmedi. Ne cevap verirsin?'),
  (28, 'Arkadaşın ''sadece bir bira'' diyerek seni dışarı çağırıyor ve saat 22.00. Ne yazarsın?'),
  (29, 'Grup tatili için para toplanıyor ve senin bütçen yok. Gruba ne yazarsın?'),
  (30, 'Sınıf grubunda biri ödevin cevaplarını istedi, sen de bilmiyorsun. Ne yazarsın?'),
  (31, 'Sevgilin ''bir şey konuşmamız lazım'' yazdı ve çevrimdışı oldu. Ne yazarsın?'),
  (32, 'Alarmı kurmayı unuttun ve sınava on dakika kaldı. Arkadaşına ne yazarsın?'),
  (33, 'Teyzen ''kızım/oğlum evlilik ne zaman'' diye aile grubunda sordu. Ne yazarsın?'),
  (34, 'Arkadaşın en sevdiğin dizinin finalini spoiler''ladı. Ne yazarsın?'),
  (35, 'Ev sahibin kirayı yüzde elli artırmak istediğini yazdı. Ne cevap verirsin?'),
  (36, 'Arkadaş grubunda senin hariç herkesin gittiği bir buluşmanın fotoğrafı paylaşıldı. Ne yazarsın?'),
  (37, 'Kahve siparişinde ismini ''Cem'' yerine ''Çam'' yazmışlar. Fotoğrafını gruba atarken ne yazarsın?'),
  (38, 'Uzun zamandır görmediğin bir arkadaşın ''acil bir şey soracağım'' yazdı. Ne cevap verirsin?'),
  (39, 'Yeni işe başladın ve ekip grubunda ilk mesajını atman gerekiyor. Ne yazarsın?'),
  (40, 'Pazar sabahı komşunun matkap sesiyle uyandın. Apartman grubuna ne yazarsın?'),
  (41, 'Hocan ödevini ''bunu sen mi yazdın?'' notuyla geri gönderdi. Ne cevap verirsin?'),
  (42, 'Arkadaşın taşınmak için yardım istedi ve evi beşinci katta, asansörsüz. Ne yazarsın?'),
  (43, 'Flört uygulamasında eşleştiğin kişi ilk mesaj olarak sadece ''selam'' yazdı. Ne cevap verirsin?'),
  (44, 'Aile grubunda dedeni yanlışlıkla gruptan çıkardın. Ne yazarsın?'),
  (45, 'Yağmurda şemsiyesiz kaldın ve arkadaşın arabayla yakınlarda. Ona ne yazarsın?')
on conflict (id) do update set body = excluded.body;

-- ================= 20261129000003_emukim_v2.sql
-- EmuKim v2: kategoriler, 3/5/7 tur, "en komik" oylaması, oyuncu çıkarma,
-- aynı odada tekrar oyna. 0001 ve 0002'den sonra uygulanır.

-- ---------------------------------------------------------------- şema
alter table public.questions add column if not exists category text not null default 'arkadas';

alter table public.rooms
  add column if not exists round_count int not null default 5 check (round_count in (3, 5, 7)),
  add column if not exists categories text[];

alter table public.room_questions drop constraint if exists room_questions_round_no_check;
alter table public.room_questions add constraint room_questions_round_no_check
  check (round_no between 1 and 7);

alter table public.round_reveals
  add column if not exists funny_card_id uuid;

-- Gizli: kim hangi kartı en komik seçti
create table if not exists public.funny_votes (
  room_id uuid not null references public.rooms(id) on delete cascade,
  round_no int not null,
  voter_id uuid not null,
  card_id uuid not null,
  primary key (room_id, round_no, voter_id)
);
alter table public.funny_votes enable row level security;
revoke all on public.funny_votes from anon, authenticated;

-- ---------------------------------------------------------------- tur akışı
create or replace function public._start_round(p_room uuid, p_round int) returns void
language plpgsql as $$
declare v_q int; v_total int;
begin
  select question_id into v_q from public.room_questions
   where room_id = p_room and round_no = p_round;
  select round_count into v_total from public.rooms where id = p_room;
  update public.rooms set
    round_no = p_round,
    phase = 'writing',
    phase_ends_at = now() + make_interval(secs => public._writing_seconds()),
    question_id = v_q,
    is_imitation = (p_round = v_total),
    answers_count = 0,
    guesses_count = 0
  where id = p_room;
  perform public._bump(p_room);
end $$;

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
    if r.round_no >= r.round_count then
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

-- ---------------------------------------------------------------- ayarlar
-- Oda sahibi lobide tur sayısını ve kategorileri seçer (null/boş = hepsi).
create or replace function public.set_room_options(p_room uuid, p_round_count int, p_categories text[])
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v_pool int;
begin
  select * into r from public.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı' using errcode = 'P0002'; end if;
  if r.host_id <> v_uid then raise exception 'Ayarları yalnızca oda sahibi değiştirir' using errcode = '42501'; end if;
  if r.status <> 'lobby' then raise exception 'Maç başladı' using errcode = 'P0001'; end if;
  if p_round_count not in (3, 5, 7) then raise exception 'Tur sayısı 3, 5 ya da 7 olmalı' using errcode = '22023'; end if;
  select count(*) into v_pool from public.questions
   where coalesce(cardinality(p_categories), 0) = 0 or category = any(p_categories);
  if v_pool < p_round_count then raise exception 'Seçili kategorilerde yeterli kart yok' using errcode = '22023'; end if;
  update public.rooms set round_count = p_round_count,
    categories = case when coalesce(cardinality(p_categories), 0) = 0 then null else p_categories end
   where id = p_room;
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
  if r.status <> 'lobby' then return; end if;
  select count(*) filter (where is_ready), count(*) into v_ready, v_total
    from public.room_players where room_id = p_room;
  if v_total < 3 or v_total > 6 or v_ready <> v_total then
    raise exception '3-6 oyuncunun hepsi hazır olmalı' using errcode = 'P0001';
  end if;

  insert into public.room_questions (room_id, round_no, question_id)
  select p_room, row_number() over (), id
    from (select id from public.questions
           where r.categories is null or category = any(r.categories)
           order by random() limit r.round_count) q;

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

-- ---------------------------------------------------------------- en komik
-- Sonuç aşamasında her oyuncu bir kart seçer (kendi kartı hariç, değiştirilebilir).
-- En çok oyu alan kartın yazarı +1 alır; eşitlikte puan verilmez.
create or replace function public.vote_funny(p_room uuid, p_round int, p_card uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v_author uuid;
  v_old uuid; v_new uuid; v_old_author uuid; v_new_author uuid; v_top int;
begin
  if not public.is_room_member(p_room) then raise exception 'Odada değilsin' using errcode = '42501'; end if;
  select * into r from public.rooms where id = p_room for update;
  if r.phase <> 'reveal' or r.round_no <> p_round then
    raise exception 'Oylama kapandı' using errcode = 'P0001';
  end if;
  select author_id into v_author from public.answers
   where card_id = p_card and room_id = p_room and round_no = p_round;
  if v_author is null then raise exception 'Geçersiz kart' using errcode = '22023'; end if;
  if v_author = v_uid then raise exception 'Kendi kartına oy veremezsin' using errcode = '22023'; end if;
  if (select skipped from public.round_reveals where room_id = p_room and round_no = p_round) then
    raise exception 'Bu tur puansız' using errcode = 'P0001';
  end if;

  insert into public.funny_votes (room_id, round_no, voter_id, card_id)
  values (p_room, p_round, v_uid, p_card)
  on conflict (room_id, round_no, voter_id) do update set card_id = excluded.card_id;

  select funny_card_id into v_old from public.round_reveals
   where room_id = p_room and round_no = p_round;
  -- tek bir lider varsa o kart; eşitlikte kimse
  select count(*) filter (where rk = 1), min(card_id::text) filter (where rk = 1)
    into v_top, v_new
    from (select card_id, rank() over (order by count(*) desc) rk
            from public.funny_votes where room_id = p_room and round_no = p_round
           group by card_id) t;
  if v_top <> 1 then v_new := null; end if;

  if v_new is distinct from v_old then
    if v_old is not null then
      select author_id into v_old_author from public.answers where card_id = v_old;
      update public.room_players set score = score - 1 where room_id = p_room and user_id = v_old_author;
      update public.round_reveals set points = jsonb_set(points, array[v_old_author::text],
        to_jsonb(coalesce((points ->> v_old_author::text)::int, 0) - 1))
       where room_id = p_room and round_no = p_round;
    end if;
    if v_new is not null then
      select author_id into v_new_author from public.answers where card_id = v_new;
      update public.room_players set score = score + 1 where room_id = p_room and user_id = v_new_author;
      update public.round_reveals set points = jsonb_set(points, array[v_new_author::text],
        to_jsonb(coalesce((points ->> v_new_author::text)::int, 0) + 1))
       where room_id = p_room and round_no = p_round;
    end if;
    update public.round_reveals set funny_card_id = v_new where room_id = p_room and round_no = p_round;
  end if;
  perform public._bump(p_room);
end $$;

-- ---------------------------------------------------------------- oda yönetimi
create or replace function public.kick_player(p_room uuid, p_user uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms;
begin
  select * into r from public.rooms where id = p_room for update;
  if not found or r.host_id <> v_uid then raise exception 'Yalnızca oda sahibi' using errcode = '42501'; end if;
  if r.status <> 'lobby' then raise exception 'Maç sırasında oyuncu çıkarılamaz' using errcode = 'P0001'; end if;
  if p_user = v_uid then raise exception 'Kendini çıkaramazsın' using errcode = '22023'; end if;
  delete from public.room_players where room_id = p_room and user_id = p_user;
  update public.rooms set player_count = (select count(*) from public.room_players where room_id = p_room)
   where id = p_room;
  perform public._bump(p_room);
end $$;

-- Maç bitince oda sahibi aynı odayı lobiye döndürür; skorlar ve gizli veriler silinir.
create or replace function public.rematch(p_room uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms;
begin
  select * into r from public.rooms where id = p_room for update;
  if not found or r.host_id <> v_uid then raise exception 'Yalnızca oda sahibi' using errcode = '42501'; end if;
  if r.status = 'lobby' then return; end if;            -- çift dokunma
  if r.status <> 'finished' then raise exception 'Maç bitmedi' using errcode = 'P0001'; end if;
  delete from public.funny_votes where room_id = p_room;
  delete from public.guesses where room_id = p_room;
  delete from public.guess_locks where room_id = p_room;
  delete from public.answers where room_id = p_room;
  delete from public.round_reveals where room_id = p_room;
  delete from public.imitation_targets where room_id = p_room;
  delete from public.room_questions where room_id = p_room;
  update public.room_players set score = 0, is_ready = false where room_id = p_room;
  update public.rooms set status = 'lobby', phase = 'lobby', round_no = 0, phase_ends_at = null,
    question_id = null, is_imitation = false, answers_count = 0, guesses_count = 0
   where id = p_room;
  perform public._bump(p_room);
end $$;

-- ---------------------------------------------------------------- durum
create or replace function public.get_state(p_room uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v jsonb;
begin
  if not public.is_room_member(p_room) then raise exception 'Odada değilsin' using errcode = '42501'; end if;
  select * into r from public.rooms where id = p_room;
  v := jsonb_build_object(
    'room', jsonb_build_object(
      'id', r.id, 'code', r.code, 'host_id', r.host_id, 'status', r.status,
      'round_no', r.round_no, 'round_count', r.round_count, 'categories', r.categories,
      'phase', r.phase, 'phase_ends_at', r.phase_ends_at,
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
    'my_funny_vote', (select card_id from public.funny_votes
      where room_id = p_room and round_no = r.round_no and voter_id = v_uid),
    'cards', case when r.phase = 'guessing' then
      (select coalesce(jsonb_agg(jsonb_build_object('card_id', card_id, 'text', body)
         order by card_id), '[]') from public.answers
        where room_id = p_room and round_no = r.round_no and author_id <> v_uid)
      end,
    'reveals', (select coalesce(jsonb_agg(jsonb_build_object(
        'round_no', round_no, 'question_id', question_id, 'is_imitation', is_imitation,
        'skipped', skipped, 'cards', data, 'points', points,
        'funny_card_id', funny_card_id) order by round_no), '[]')
      from public.round_reveals where room_id = p_room)
  );
  return v;
end $$;

revoke execute on all functions in schema public from public, anon;
grant execute on function public.create_room(text), public.join_room(text, text),
  public.leave_room(uuid), public.set_ready(uuid, boolean), public.start_match(uuid),
  public.submit_answer(uuid, int, text), public.submit_guesses(uuid, int, jsonb),
  public.tick(uuid), public.next_round(uuid, int), public.get_state(uuid),
  public.my_active_room(), public.is_room_member(uuid),
  public.set_room_options(uuid, int, text[]), public.vote_funny(uuid, int, uuid),
  public.kick_player(uuid, uuid), public.rematch(uuid)
  to authenticated;

-- ================= 20261129000004_emukim_questions_v2.sql
-- Otomatik üretildi: python3 tool/gen_questions_sql.py
insert into public.questions (id, body, category) values
  (0, 'Gruba ''aşağıdayım'' yazdın ama hâlâ evdesin. Camdan baktıklarını söylediler. Ne yazarsın?', 'arkadas'),
  (1, 'Arkadaşın ''beş dakikaya geliyorum'' dedi. Onu tanıyorsun. Gruba ne yazarsın?', 'arkadas'),
  (2, 'Aile grubunda teyzen sabah 6''da ''Hayırlı cumalar'' gifi attı ve senden cevap bekliyor. Ne yazarsın?', 'aile'),
  (3, 'Hocan sınavdan bir gün önce ''yarın sürpriz var'' diye mesaj attı. Sınıf grubuna ne yazarsın?', 'okul'),
  (4, 'Patronun saat 23.40''ta ''Müsait misin?'' yazdı. Ne cevap verirsin?', 'is'),
  (5, 'Hoşlandığın kişi hikâyene sadece 🔥 attı. Ne yazarsın?', 'flort'),
  (6, 'Kargocu ''adreste bulunamadı'' notu bırakmış ama bütün gün evdeydin. Müşteri hizmetlerine ne yazarsın?', 'gunluk'),
  (7, 'Grupta herkes plan yaparken sen üç saattir sessizsin ve biri seni etiketledi. Ne yazarsın?', 'arkadas'),
  (8, 'Annen ''bu akşam misafir var, erken gel'' yazdı ama sen zaten dışarıda yemek planı yaptın. Ne yazarsın?', 'aile'),
  (9, 'Ev arkadaşın bulaşıkları yine lavaboda bırakmış. Ev grubuna ne yazarsın?', 'gunluk'),
  (10, 'Yanlışlıkla eski sevgilinin fotoğrafını üç yıl öncesinden beğendin. Ona ne yazarsın?', 'flort'),
  (11, 'Arkadaşın yeni saç kesimini attı ve açıkçası pek olmamış. Ne yazarsın?', 'arkadas'),
  (12, 'Toplantıda kameran açık kalmış ve herkes kahvaltını izlemiş. Ekip grubuna ne yazarsın?', 'is'),
  (13, 'Doğum günü mesajını gece yarısı atmayı unuttun, saat öğleden sonra üç. Ne yazarsın?', 'arkadas'),
  (14, 'Grup ödevinde kimse bir şey yapmamış, teslim yarın. Gruba ne yazarsın?', 'okul'),
  (15, 'Babana WhatsApp''ta sesli mesaj atmayı öğrettin, ilk mesajı 4 dakika sürüyor. Ne cevap verirsin?', 'aile'),
  (16, 'İlk buluşmada otuz dakika geç kalacağını fark ettin. Ne yazarsın?', 'flort'),
  (17, 'Arkadaşın gece 3''te ''uyuyor musun'' yazdı. Ne cevap verirsin?', 'gece'),
  (18, 'Siparişin bir saattir gelmiyor ve uygulamada kurye hâlâ restoranda görünüyor. Gruba ne yazarsın?', 'gunluk'),
  (19, 'Kuzenin düğün davetiyesini sadece grup fotoğrafı olarak attı. Ne yazarsın?', 'aile'),
  (20, 'İş arkadaşın mikrofonu açık unutmuş ve seni çekiştirirken duyuldu. Ona özelden ne yazarsın?', 'is'),
  (21, 'Grupta biri ''kim halı saha'' dedi, sen hiç top oynamadın. Ne yazarsın?', 'arkadas'),
  (22, 'Otobüste telefonunun şarjı %2 ve buluşma yerini hâlâ bilmiyorsun. Son mesajın ne olur?', 'gunluk'),
  (23, 'Komşun ''arabanızı benim yerime park etmişsiniz'' diye kapına not bıraktı. Apartman grubuna ne yazarsın?', 'gunluk'),
  (24, 'Arkadaşın sana borcunu sekiz aydır ödemiyor ama dün tatil fotoğrafı paylaştı. Ne yazarsın?', 'arkadas'),
  (25, 'Hoşlandığın kişi ''yarın ne yapıyorsun?'' diye sordu. Ne cevap verirsin?', 'flort'),
  (26, 'Annen aile grubuna yanlışlıkla senin bebeklik fotoğrafını attı. Ne yazarsın?', 'aile'),
  (27, 'Yöneticin ''cuma günü kısa bir görüşme yapalım'' yazdı ve konu belirtmedi. Ne cevap verirsin?', 'is'),
  (28, 'Arkadaşın ''sadece bir bira'' diyerek seni dışarı çağırıyor ve saat 22.00. Ne yazarsın?', 'gece'),
  (29, 'Grup tatili için para toplanıyor ve senin bütçen yok. Gruba ne yazarsın?', 'arkadas'),
  (30, 'Sınıf grubunda biri ödevin cevaplarını istedi, sen de bilmiyorsun. Ne yazarsın?', 'okul'),
  (31, 'Sevgilin ''bir şey konuşmamız lazım'' yazdı ve çevrimdışı oldu. Ne yazarsın?', 'flort'),
  (32, 'Alarmı kurmayı unuttun ve sınava on dakika kaldı. Arkadaşına ne yazarsın?', 'okul'),
  (33, 'Teyzen ''evlilik ne zaman'' diye aile grubunda sordu. Ne yazarsın?', 'aile'),
  (34, 'Arkadaşın en sevdiğin dizinin finalini spoiler''ladı. Ne yazarsın?', 'arkadas'),
  (35, 'Ev sahibin kirayı yüzde elli artırmak istediğini yazdı. Ne cevap verirsin?', 'gunluk'),
  (36, 'Arkadaş grubunda senin hariç herkesin gittiği bir buluşmanın fotoğrafı paylaşıldı. Ne yazarsın?', 'arkadas'),
  (37, 'Kahve siparişinde ismini ''Cem'' yerine ''Çam'' yazmışlar. Fotoğrafını gruba atarken ne yazarsın?', 'gunluk'),
  (38, 'Uzun zamandır görmediğin bir arkadaşın ''acil bir şey soracağım'' yazdı. Ne cevap verirsin?', 'arkadas'),
  (39, 'Yeni işe başladın ve ekip grubunda ilk mesajını atman gerekiyor. Ne yazarsın?', 'is'),
  (40, 'Pazar sabahı komşunun matkap sesiyle uyandın. Apartman grubuna ne yazarsın?', 'gunluk'),
  (41, 'Hocan ödevini ''bunu sen mi yazdın?'' notuyla geri gönderdi. Ne cevap verirsin?', 'okul'),
  (42, 'Arkadaşın taşınmak için yardım istedi ve evi beşinci katta, asansörsüz. Ne yazarsın?', 'arkadas'),
  (43, 'Flört uygulamasında eşleştiğin kişi ilk mesaj olarak sadece ''selam'' yazdı. Ne cevap verirsin?', 'flort'),
  (44, 'Aile grubunda dedeni yanlışlıkla gruptan çıkardın. Ne yazarsın?', 'aile'),
  (45, 'Yağmurda şemsiyesiz kaldın ve arkadaşın arabayla yakınlarda. Ona ne yazarsın?', 'gunluk'),
  (46, 'Grupta biri ''bu akşam ne yapıyoruz'' diye sordu ve kimse cevap vermiyor. Ne yazarsın?', 'arkadas'),
  (47, 'Arkadaşın bin kişilik konserden sadece bulanık bir video attı. Ne yazarsın?', 'arkadas'),
  (48, 'Grup fotoğrafında herkes güzel çıkmış, sen gözlerin kapalı. Ne yazarsın?', 'arkadas'),
  (49, 'Arkadaşın ''sana bir sır vereceğim ama kimseye söyleme'' yazdı ve yazmayı bıraktı. Ne yazarsın?', 'arkadas'),
  (50, 'Grubun adını biri ''Emeklilik Planı'' yaptı. Ne yazarsın?', 'arkadas'),
  (51, 'Arkadaşın yine ''ben bu sefer kesin spora başlıyorum'' dedi. Ne cevap verirsin?', 'arkadas'),
  (52, 'Restoranda hesap geldi ve herkes birden telefonuyla meşgul. Gruba ne yazarsın?', 'arkadas'),
  (53, 'Arkadaşın attığın uzun mesaja sadece ''hmm'' dedi. Ne yazarsın?', 'arkadas'),
  (54, 'Arkadaşın üç saattir ''yazıyor…'' görünüyor ama mesaj gelmiyor. Ne yazarsın?', 'arkadas'),
  (55, 'Grup tatil planında herkes farklı şehir önerdi ve oylama berabere kaldı. Ne yazarsın?', 'arkadas'),
  (56, 'Arkadaşın yeni sevgilisini gruba ilk kez ekledi. İlk mesajın ne olur?', 'arkadas'),
  (57, 'Arkadaşın ''beni tanıyorsun, asla geç kalmam'' dedi ve kırk dakika geçti. Ne yazarsın?', 'arkadas'),
  (58, 'Sunum sırası sende ve bilgisayar açılmıyor. Sınıf grubuna ne yazarsın?', 'okul'),
  (59, 'Hoca derse gelmedi ve sınıf yarım saattir bekliyor. Gruba ne yazarsın?', 'okul'),
  (60, 'Sınav sonuçları açıklandı ve herkes notunu paylaşıyor. Sen ne yazarsın?', 'okul'),
  (61, 'Yurtta odadaki arkadaşın gece 2''de gitar çalıyor. Ona ne yazarsın?', 'okul'),
  (62, 'Kütüphanede yer tutmak için bıraktığın çantanın yerinde başka biri oturuyor. Gruba ne yazarsın?', 'okul'),
  (63, 'Bütün dönem derse gitmedin ve finalden bir gün önce not istiyorsun. Ne yazarsın?', 'okul'),
  (64, 'Okulun sınıf grubunda biri ''yarın ders var mı?'' diye beşinci kez sordu. Ne yazarsın?', 'okul'),
  (65, 'Hoca e-postana ''Sevgili öğrencim, ekte ödeviniz yok'' diye cevap verdi. Ne yazarsın?', 'okul'),
  (66, 'Mezuniyet fotoğrafı için herkes kıyafet konuşuyor ve senin hiçbir fikrin yok. Ne yazarsın?', 'okul'),
  (67, 'Staj başvurusuna ''neden sizi seçelim'' sorusu geldi ve tek cümle hakkın var. Ne yazarsın?', 'okul'),
  (68, 'Kantinde son tost kaldı ve iki kişi istiyorsunuz. Ona ne yazarsın?', 'okul'),
  (69, 'Ders arasında hocanın slaytında senin adın yanlış yazılmış. Gruba ne yazarsın?', 'okul'),
  (70, 'Pazartesi sabahı 8.59''da ''günaydın ekip, hafta harika geçsin!'' mesajı geldi. Ne cevap verirsin?', 'is'),
  (71, 'Toplantı daveti ''kısa bir senkron'' diyor ve iki saat sürecek. Ne yazarsın?', 'is'),
  (72, 'İzindesin ve iş grubunda adın geçti. Ne yazarsın?', 'is'),
  (73, 'Müşteri e-postasına yanlışlıkla ''Sevgilim'' diye başladın ve gönderdin. Ne yazarsın?', 'is'),
  (74, 'Mutfakta yoğurdun yine kaybolmuş. Ofis grubuna ne yazarsın?', 'is'),
  (75, 'Zam görüşmesi için yöneticine tek cümlelik bir mesaj atacaksın. Ne yazarsın?', 'is'),
  (76, 'Uzaktan çalışırken internetin kesildi ve toplantıdan düştün. Ne yazarsın?', 'is'),
  (77, 'İş arkadaşın emekli oluyor ve kart imzalanıyor. Karta ne yazarsın?', 'is'),
  (78, 'Yöneticin sunumundaki yazım hatasını herkesin önünde fark etti. Ona ne yazarsın?', 'is'),
  (79, 'Cuma 17.55''te ''acil bir şey çıktı'' diye mesaj geldi. Ne cevap verirsin?', 'is'),
  (80, 'Mesai arkadaşın her toplantıda ''buna bir de şöyle bakalım'' diyor. Ona özelden ne yazarsın?', 'is'),
  (81, 'Ekip yemeğinde kimin ne yiyeceği oylanıyor ve sen diyettesin. Ne yazarsın?', 'is'),
  (82, 'Annen sana ''neredesin'' diye üç kez aradı ve şimdi ''tamam'' yazdı. Ne yazarsın?', 'aile'),
  (83, 'Babam aile grubuna ''telefonum bozuldu'' diye telefonundan yazdı. Ne cevap verirsin?', 'aile'),
  (84, 'Bayramda el öpmeye gidemeyeceksin ve teyzene haber vermen gerekiyor. Ne yazarsın?', 'aile'),
  (85, 'Kardeşin senin kıyafetini izinsiz giyip fotoğraf paylaşmış. Ona ne yazarsın?', 'aile'),
  (86, 'Aile grubunda dayın bir haberin doğru olduğunu iddia ediyor ve haber sahte. Ne yazarsın?', 'aile'),
  (87, 'Annen ''yemek yaptım, gel'' yazdı ama sen yeni yemek yedin. Ne cevap verirsin?', 'aile'),
  (88, 'Babaannen sana ''çok zayıflamışsın'' mesajı attı. Ne cevap verirsin?', 'aile'),
  (89, 'Aile grubunda kimin evinde toplanılacağı konuşuluyor ve sırayı sana getirdiler. Ne yazarsın?', 'aile'),
  (90, 'Kuzenin seni aile grubunda bebek fotoğrafınla etiketledi. Ne yazarsın?', 'aile'),
  (91, 'Annen ''bu kız/oğlan kim?'' diye senin fotoğrafını ekran görüntüsüyle attı. Ne yazarsın?', 'aile'),
  (92, 'Babana bilgisayarın neden yavaş olduğunu telefonla anlatmaya çalışıyorsun. Mesajın ne olur?', 'aile'),
  (93, 'Aile tatili planında herkes aynı otelde kalmak istiyor, sen değil. Ne yazarsın?', 'aile'),
  (94, 'İlk buluşmadan sonra ''nasıldı'' diye ilk mesajı atman gerekiyor. Ne yazarsın?', 'flort'),
  (95, 'Hoşlandığın kişi mesajını ''görüldü'' bıraktı ve hikâye paylaştı. Ne yazarsın?', 'flort'),
  (96, 'Sevgilin ''beni ne kadar seviyorsun'' diye sordu. Tek cümle hakkın var. Ne yazarsın?', 'flort'),
  (97, 'Yanlışlıkla sevgiline atacağın mesajı annene attın. Annene ne yazarsın?', 'flort'),
  (98, 'Eski sevgilin ''nasılsın, uzun zaman oldu'' yazdı. Ne cevap verirsin?', 'flort'),
  (99, 'Hoşlandığın kişi ''film önerin var mı?'' diye sordu. Ne yazarsın?', 'flort'),
  (100, 'Buluşma yerinde bekliyorsun ve karşı taraf ''park yeri arıyorum'' dedi. Kırk dakika oldu. Ne yazarsın?', 'flort'),
  (101, 'Sevgilinle yıl dönümünüzü unuttun ve o hatırlattı. Ne yazarsın?', 'flort'),
  (102, 'Flört uygulamasında profilinde ''kendini üç kelimeyle anlat'' soruyor. Ne yazarsın?', 'flort'),
  (103, 'Hoşlandığın kişi arkadaşlarıyla fotoğraf attı ve ''hangimiz daha güzel'' diye sordu. Ne yazarsın?', 'flort'),
  (104, 'Sevgilin ''bu akşam ne yiyelim'' dedi ve her öneriyi reddetti. Ne yazarsın?', 'flort'),
  (105, 'Hoşlandığın kişiye yanlışlıkla sesli mesajda kendi kendine konuşmanı gönderdin. Ne yazarsın?', 'flort'),
  (106, 'Market kasasında kartın reddedildi ve arkanda uzun bir kuyruk var. Gruba ne yazarsın?', 'gunluk'),
  (107, 'Asansörde komşunla mahsur kaldın ve telefon çekiyor. Gruba ne yazarsın?', 'gunluk'),
  (108, 'Kuaför ''biraz kısa olmuş ama yakışmış'' dedi. Arkadaşına ne yazarsın?', 'gunluk'),
  (109, 'Ev anahtarını içeride unuttun ve kapı kapandı. Ev arkadaşına ne yazarsın?', 'gunluk'),
  (110, 'Otobüste uyuyakaldın ve son durakta uyandın. Gruba ne yazarsın?', 'gunluk'),
  (111, 'Taksici navigasyonu dinlemiyor ve fiyat iki katına çıktı. Gruba ne yazarsın?', 'gunluk'),
  (112, 'Beyaz tişörtüne kahve döktün ve on dakika sonra sunumun var. Ne yazarsın?', 'gunluk'),
  (113, 'Telefonun suya düştü ve pirinç kasesinde. Arkadaşının telefonundan ne yazarsın?', 'gunluk'),
  (114, 'İnternet faturası iki katı gelmiş. Müşteri hizmetlerine ne yazarsın?', 'gunluk'),
  (115, 'Yolda karşına çıkan kişiye el salladın ama sana değilmiş. Gruba ne yazarsın?', 'gunluk'),
  (116, 'Online sipariş ettiğin kazak bebek bedeninde geldi. Gruba ne yazarsın?', 'gunluk'),
  (117, 'Bisiklet yolunda yürürken biri sana zil çaldı. Gruba ne yazarsın?', 'gunluk'),
  (118, 'Saat 02.00 ve eve dönüş için kimse taksi paylaşmak istemiyor. Gruba ne yazarsın?', 'gece'),
  (119, 'Sabaha karşı eski sevgiline yazmak üzeresin. Arkadaşın telefonunu aldı. Ona ne yazarsın?', 'gece'),
  (120, 'Gece yarısı acıktın ve tek açık yer kokoreççi. Gruba ne yazarsın?', 'gece'),
  (121, 'Partide çalan şarkıyı DJ''e değiştirtmek istiyorsun. Notuna ne yazarsın?', 'gece'),
  (122, 'Sabah 9''da toplantın var ve saat 4''te hâlâ dışarıdasın. Kendine ne yazarsın?', 'gece'),
  (123, 'Arkadaşın karaokede üçüncü kez aynı şarkıyı istedi. Ona ne yazarsın?', 'gece'),
  (124, 'Gece dışarıdan dönünce annenin ''uyumadım, bekliyorum'' mesajını gördün. Ne yazarsın?', 'gece'),
  (125, 'Arkadaşın sabaha karşı gruba ''sizi çok seviyorum'' yazdı. Ne cevap verirsin?', 'gece'),
  (126, 'Mekanda biri seni tanıdık sandı ve on dakikadır konuşuyor. Gruba ne yazarsın?', 'gece'),
  (127, 'Sabah uyanınca gece attığın mesajları gördün. Gruba ne yazarsın?', 'gece'),
  (128, 'Gece 1''de ''son bir mekan'' teklifi geldi. Ne yazarsın?', 'gece'),
  (129, 'Parti bitti ve ev sahibi ''kimse gitmesin'' diyor. Gruba ne yazarsın?', 'gece'),
  (130, 'Arkadaşın astroloji yüzünden seninle konuşmayacağını söyledi. Ne yazarsın?', 'arkadas'),
  (131, 'Grupta herkes yeni telefonunu övüyor ve seninki beş yaşında. Ne yazarsın?', 'arkadas'),
  (132, 'Arkadaşın ''bana dürüst ol'' dedi ve yazdığı şiiri attı. Ne yazarsın?', 'arkadas'),
  (133, 'Okul grubunda öğretmen yanlışlıkla kendi tatil fotoğrafını attı. Ne yazarsın?', 'okul'),
  (134, 'İş yerinde doğum günün unutuldu ve herkes başka birini kutluyor. Ne yazarsın?', 'is'),
  (135, 'Annen ''telefonu kapatma, şarjın bitmesin'' diye on dakikadır konuşuyor. Ne yazarsın?', 'aile'),
  (136, 'Hoşlandığın kişi ''ne zaman müsaitsin'' diye sordu ve takvimin bomboş. Ne yazarsın?', 'flort'),
  (137, 'Spor salonunda ilk günün ve makinenin nasıl çalıştığını bilmiyorsun. Arkadaşına ne yazarsın?', 'gunluk'),
  (138, 'Bakkal sana ''en son ne zaman geldin, unuttum seni'' dedi. Gruba ne yazarsın?', 'gunluk'),
  (139, 'Saat 03.30 ve buzdolabında sadece turşu kaldı. Gruba ne yazarsın?', 'gece'),
  (140, 'Arkadaşın ''kim gelmek ister'' diye sordu ama davet ettiği yer düğün. Ne yazarsın?', 'arkadas'),
  (141, 'Grupta bir yıl önceki utanç verici fotoğrafın ''anı'' olarak paylaşıldı. Ne yazarsın?', 'arkadas'),
  (142, 'Sınavda yanındaki kişi kopya istediğini işaret ediyor. Çıkınca ona ne yazarsın?', 'okul'),
  (143, 'Proje grubunda biri son gün ''ben de katkı sağlayayım'' dedi. Ne yazarsın?', 'okul'),
  (144, 'Toplantıda ''herkesin fikrini alalım'' denildi ve söz sana geldi, dinlemiyordun. Ne yazarsın?', 'is'),
  (145, 'Kuzenin aile grubunda ''kim bana borç verebilir'' diye sordu. Ne yazarsın?', 'aile'),
  (146, 'Sevgilin telefonunda kendi adının ''Patates'' olarak kayıtlı olduğunu gördü. Ne yazarsın?', 'flort'),
  (147, 'Apartman yöneticisi aidatı yüzde yüz artırdığını grupta duyurdu. Ne yazarsın?', 'gunluk'),
  (148, 'Kargo takip uygulaması paketin ''Almanya''da'' olduğunu söylüyor. Gruba ne yazarsın?', 'gunluk'),
  (149, 'Sabaha karşı arkadaşın ''ben artık yeni bir insanım'' diye gruba yazdı. Ne cevap verirsin?', 'gece')
on conflict (id) do update set body = excluded.body, category = excluded.category;

-- ================= 20261129000005_emukim_v3.sql
-- EmuKim v3: online kendi kartlar, sunucu zamanlayıcısı ve eski oda temizliği,
-- "verilerimi sil", Realtime kanalını yalnızca oda üyelerine açma.
-- 0001-0004'ten sonra uygulanır.

-- ---------------------------------------------------------------- kendi kartlar
alter table public.rooms
  add column if not exists question_body text,
  add column if not exists custom_questions text[] not null default '{}';

alter table public.room_questions alter column question_id drop not null;
alter table public.room_questions add column if not exists body text;
update public.room_questions rq set body = q.body
  from public.questions q where q.id = rq.question_id and rq.body is null;

alter table public.round_reveals alter column question_id drop not null;
alter table public.round_reveals add column if not exists question_body text;

-- Sonuç satırına o turun soru metnini yazar (kendi kartlarda kimlik yoktur).
create or replace function public._reveal_question_body() returns trigger
language plpgsql as $$
begin
  if new.question_body is null then
    select question_body into new.question_body from public.rooms where id = new.room_id;
  end if;
  return new;
end $$;
drop trigger if exists round_reveals_question_body on public.round_reveals;
create trigger round_reveals_question_body before insert on public.round_reveals
  for each row execute function public._reveal_question_body();

create or replace function public._start_round(p_room uuid, p_round int) returns void
language plpgsql as $$
declare v_q int; v_body text; v_total int;
begin
  select question_id, body into v_q, v_body from public.room_questions
   where room_id = p_room and round_no = p_round;
  select round_count into v_total from public.rooms where id = p_room;
  update public.rooms set
    round_no = p_round,
    phase = 'writing',
    phase_ends_at = now() + make_interval(secs => public._writing_seconds()),
    question_id = v_q,
    question_body = v_body,
    is_imitation = (p_round = v_total),
    answers_count = 0,
    guesses_count = 0
  where id = p_room;
  perform public._bump(p_room);
end $$;

-- Oda sahibi lobide grubun kendi kartlarını ekler (en çok 30, her biri 5-160 karakter).
create or replace function public.set_room_custom(p_room uuid, p_list text[])
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v_clean text[];
begin
  select * into r from public.rooms where id = p_room for update;
  if not found or r.host_id <> v_uid then raise exception 'Yalnızca oda sahibi' using errcode = '42501'; end if;
  if r.status <> 'lobby' then raise exception 'Maç başladı' using errcode = 'P0001'; end if;
  select coalesce(array_agg(distinct btrim(t.v)), '{}') into v_clean
    from unnest(coalesce(p_list, '{}')) as t(v) where btrim(t.v) <> '';
  if cardinality(v_clean) > 30 then raise exception 'En çok 30 kart' using errcode = '22023'; end if;
  if exists (select 1 from unnest(v_clean) as t(v) where char_length(t.v) not between 5 and 160) then
    raise exception 'Her kart 5-160 karakter olmalı' using errcode = '22023';
  end if;
  update public.rooms set custom_questions = v_clean where id = p_room;
  perform public._bump(p_room);
end $$;

create or replace function public.start_match(p_room uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v_ready int; v_total int;
  v_players uuid[]; v_n int; i int; v_pool int;
begin
  select * into r from public.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı' using errcode = 'P0002'; end if;
  if r.host_id <> v_uid then raise exception 'Maçı yalnızca oda sahibi başlatır' using errcode = '42501'; end if;
  if r.status <> 'lobby' then return; end if;
  select count(*) filter (where is_ready), count(*) into v_ready, v_total
    from public.room_players where room_id = p_room;
  if v_total < 3 or v_total > 6 or v_ready <> v_total then
    raise exception '3-6 oyuncunun hepsi hazır olmalı' using errcode = 'P0001';
  end if;

  with pool as (
    select id as qid, body from public.questions
     where r.categories is null or category = any(r.categories)
    union all
    select null::int, t.v from unnest(r.custom_questions) as t(v)
  )
  insert into public.room_questions (room_id, round_no, question_id, body)
  select p_room, row_number() over (), qid, body
    from (select qid, body from pool order by random() limit r.round_count) q;
  get diagnostics v_pool = row_count;
  if v_pool < r.round_count then
    raise exception 'Seçili kategorilerde yeterli kart yok' using errcode = 'P0001';
  end if;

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

-- Ayar kontrolü kendi kartları da sayar.
create or replace function public.set_room_options(p_room uuid, p_round_count int, p_categories text[])
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v_pool int;
begin
  select * into r from public.rooms where id = p_room for update;
  if not found then raise exception 'Oda bulunamadı' using errcode = 'P0002'; end if;
  if r.host_id <> v_uid then raise exception 'Ayarları yalnızca oda sahibi değiştirir' using errcode = '42501'; end if;
  if r.status <> 'lobby' then raise exception 'Maç başladı' using errcode = 'P0001'; end if;
  if p_round_count not in (3, 5, 7) then raise exception 'Tur sayısı 3, 5 ya da 7 olmalı' using errcode = '22023'; end if;
  select count(*) + cardinality(r.custom_questions) into v_pool from public.questions
   where coalesce(cardinality(p_categories), 0) = 0 or category = any(p_categories);
  if v_pool < p_round_count then raise exception 'Seçili kategorilerde yeterli kart yok' using errcode = '22023'; end if;
  update public.rooms set round_count = p_round_count,
    categories = case when coalesce(cardinality(p_categories), 0) = 0 then null else p_categories end
   where id = p_room;
  perform public._bump(p_room);
end $$;

create or replace function public.rematch(p_room uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms;
begin
  select * into r from public.rooms where id = p_room for update;
  if not found or r.host_id <> v_uid then raise exception 'Yalnızca oda sahibi' using errcode = '42501'; end if;
  if r.status = 'lobby' then return; end if;
  if r.status <> 'finished' then raise exception 'Maç bitmedi' using errcode = 'P0001'; end if;
  delete from public.funny_votes where room_id = p_room;
  delete from public.guesses where room_id = p_room;
  delete from public.guess_locks where room_id = p_room;
  delete from public.answers where room_id = p_room;
  delete from public.round_reveals where room_id = p_room;
  delete from public.imitation_targets where room_id = p_room;
  delete from public.room_questions where room_id = p_room;
  update public.room_players set score = 0, is_ready = false where room_id = p_room;
  update public.rooms set status = 'lobby', phase = 'lobby', round_no = 0, phase_ends_at = null,
    question_id = null, question_body = null, is_imitation = false,
    answers_count = 0, guesses_count = 0
   where id = p_room;
  perform public._bump(p_room);
end $$;

-- ---------------------------------------------------------------- durum
create or replace function public.get_state(p_room uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); r public.rooms; v jsonb;
begin
  if not public.is_room_member(p_room) then raise exception 'Odada değilsin' using errcode = '42501'; end if;
  select * into r from public.rooms where id = p_room;
  v := jsonb_build_object(
    'room', jsonb_build_object(
      'id', r.id, 'code', r.code, 'host_id', r.host_id, 'status', r.status,
      'round_no', r.round_no, 'round_count', r.round_count, 'categories', r.categories,
      'custom_questions', r.custom_questions,
      'phase', r.phase, 'phase_ends_at', r.phase_ends_at,
      'server_now', now(), 'question_id', r.question_id,
      'question', r.question_body,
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
    'my_funny_vote', (select card_id from public.funny_votes
      where room_id = p_room and round_no = r.round_no and voter_id = v_uid),
    'cards', case when r.phase = 'guessing' then
      (select coalesce(jsonb_agg(jsonb_build_object('card_id', card_id, 'text', body)
         order by card_id), '[]') from public.answers
        where room_id = p_room and round_no = r.round_no and author_id <> v_uid)
      end,
    'reveals', (select coalesce(jsonb_agg(jsonb_build_object(
        'round_no', round_no, 'question_id', question_id, 'question', question_body,
        'is_imitation', is_imitation, 'skipped', skipped, 'cards', data, 'points', points,
        'funny_card_id', funny_card_id) order by round_no), '[]')
      from public.round_reveals where room_id = p_room)
  );
  return v;
end $$;

-- ---------------------------------------------------------------- verilerimi sil
-- Çağıranı tüm odalardan çıkarır, cevaplarını/tahminlerini/oylarını siler,
-- açılmış sonuçlardan kartlarını ve tahminlerini temizler, anonim hesabı siler.
create or replace function public.delete_my_data()
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public._require_uid(); v_room uuid; v_next uuid;
begin
  for v_room in select room_id from public.room_players where user_id = v_uid loop
    perform 1 from public.rooms where id = v_room for update;
    update public.round_reveals set data = coalesce((
        select jsonb_agg(jsonb_set(c, '{guesses}', coalesce(c -> 'guesses', '{}'::jsonb) - v_uid::text))
          from jsonb_array_elements(data) c
         where c ->> 'author_id' <> v_uid::text), '[]'::jsonb),
      points = points - v_uid::text
     where room_id = v_room;
    delete from public.funny_votes where room_id = v_room and voter_id = v_uid;
    delete from public.guesses where room_id = v_room and guesser_id = v_uid;
    delete from public.guess_locks where room_id = v_room and guesser_id = v_uid;
    delete from public.answers where room_id = v_room and author_id = v_uid;
    delete from public.imitation_targets where room_id = v_room and (player_id = v_uid or target_id = v_uid);
    delete from public.room_players where room_id = v_room and user_id = v_uid;
    if not exists (select 1 from public.room_players where room_id = v_room) then
      delete from public.rooms where id = v_room;
    else
      select user_id into v_next from public.room_players where room_id = v_room order by seat limit 1;
      update public.rooms set
        host_id = case when host_id = v_uid then v_next else host_id end,
        player_count = (select count(*) from public.room_players where room_id = v_room)
       where id = v_room;
      perform public._bump(v_room);
    end if;
  end loop;
  -- Anonim kimliği de sil (yalnızca Supabase'de auth.users vardır).
  if to_regclass('auth.users') is not null then
    execute 'delete from auth.users where id = $1' using v_uid;
  end if;
end $$;

-- ---------------------------------------------------------------- zamanlayıcı ve temizlik
-- Süresi dolan aşamaları ilerletir (odada açık uygulama kalmasa bile) ve
-- 24 saattir hareketsiz odaları siler. pg_cron varsa 10 saniyede bir çalışır.
create or replace function public.emukim_sweep()
returns int language plpgsql security definer set search_path = public as $$
declare r record; v_n int := 0;
begin
  for r in select id, phase, round_no from public.rooms
            where status = 'playing' and phase in ('writing','guessing','reveal')
              and phase_ends_at < now() - interval '1 second'
  loop
    if public._advance(r.id, r.phase, r.round_no) then v_n := v_n + 1; end if;
  end loop;
  delete from public.rooms where updated_at < now() - interval '24 hours';
  return v_n;
end $$;

do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    begin
      perform cron.unschedule('emukim-sweep');
    exception when others then null;
    end;
    begin
      perform cron.schedule('emukim-sweep', '10 seconds', 'select public.emukim_sweep()');
    exception when others then
      -- eski pg_cron saniye desteklemez: dakikada bir
      perform cron.schedule('emukim-sweep', '* * * * *', 'select public.emukim_sweep()');
    end;
  else
    raise notice 'pg_cron yok: aşamaları oyuncuların uygulamaları ilerletir. Dashboard > Integrations > Cron ile açıp bu migration''ı yeniden uygulayabilirsiniz.';
  end if;
end $$;

-- ---------------------------------------------------------------- Realtime yetkisi
-- Uygulama "room:<oda>" kanalına özel (private) katılır. Yalnızca oda üyeleri
-- bu kanalda yayın alıp gönderebilir (emoji tepkileri).
create or replace function public.can_use_room_topic(p_topic text)
returns boolean language plpgsql stable security definer set search_path = public as $$
begin
  if p_topic is null or p_topic not like 'room:%' then return false; end if;
  return public.is_room_member(substr(p_topic, 6)::uuid);
exception when others then
  return false;
end $$;

do $$
begin
  if to_regclass('realtime.messages') is not null then
    execute 'drop policy if exists "emukim oda üyeleri dinler" on realtime.messages';
    execute 'drop policy if exists "emukim oda üyeleri gönderir" on realtime.messages';
    execute $p$create policy "emukim oda üyeleri dinler" on realtime.messages
      for select to authenticated using (public.can_use_room_topic(realtime.topic()))$p$;
    execute $p$create policy "emukim oda üyeleri gönderir" on realtime.messages
      for insert to authenticated with check (public.can_use_room_topic(realtime.topic()))$p$;
  end if;
end $$;

revoke execute on all functions in schema public from public, anon;
grant execute on function public.create_room(text), public.join_room(text, text),
  public.leave_room(uuid), public.set_ready(uuid, boolean), public.start_match(uuid),
  public.submit_answer(uuid, int, text), public.submit_guesses(uuid, int, jsonb),
  public.tick(uuid), public.next_round(uuid, int), public.get_state(uuid),
  public.my_active_room(), public.is_room_member(uuid),
  public.set_room_options(uuid, int, text[]), public.vote_funny(uuid, int, uuid),
  public.kick_player(uuid, uuid), public.rematch(uuid),
  public.set_room_custom(uuid, text[]), public.delete_my_data(),
  public.can_use_room_topic(text)
  to authenticated;

-- ================= 20261201000006_emukim_reports.sql
-- EmuKim v4: oyuncu şikâyeti (App Store kuralı 1.2, kullanıcı içeriği).
-- 0001-0005'ten sonra uygulanır.
--
-- Şikâyetler yalnızca Dashboard'dan (service_role) okunur: tabloda RLS açık,
-- istemciye hiçbir politika verilmez. İstemci yalnızca report_player RPC'sini
-- çağırabilir. Kayıt, şikâyet anındaki takma adı ve o oyuncunun odadaki
-- cevaplarını kopyalar; oda 24 saat sonra silinse bile incelenebilir.
-- Kayıtlar 90 gün sonra silinir.
--
-- İnceleme: Table Editor > reports (en yeniler: order by created_at desc).
-- Uygunsuz içerik 24 saat içinde incelenir; gerekirse o kullanıcının
-- verileri delete_user_content ile silinir (aşağıda, yalnız service_role).

create table if not exists public.reports (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  room_id uuid,
  room_code text,
  reporter_id uuid not null,
  reported_id uuid not null,
  reason text not null check (char_length(reason) between 1 and 40),
  nickname text,
  answers text[] not null default '{}',
  status text not null default 'open' check (status in ('open', 'reviewed', 'actioned'))
);
alter table public.reports enable row level security;
create index if not exists reports_created_idx on public.reports (created_at desc);
create index if not exists reports_reporter_idx on public.reports (reporter_id, created_at);

create or replace function public.report_player(p_room uuid, p_user uuid, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := public._require_uid();
  v_reason text := left(btrim(coalesce(p_reason, '')), 40);
  v_code text;
begin
  if not public.is_room_member(p_room) then
    raise exception 'Odada değilsin' using errcode = '42501';
  end if;
  if p_user = v_uid then
    raise exception 'Kendini şikâyet edemezsin' using errcode = '22023';
  end if;
  if v_reason = '' then v_reason := 'Uygunsuz içerik'; end if;
  -- kötüye kullanım sınırı: kişi başı günde 30 şikâyet
  if (select count(*) from public.reports
       where reporter_id = v_uid and created_at > now() - interval '1 day') >= 30 then
    raise exception 'Çok fazla şikâyet gönderdin, sonra tekrar dene' using errcode = 'P0001';
  end if;

  select code into v_code from public.rooms where id = p_room;
  insert into public.reports (room_id, room_code, reporter_id, reported_id, reason, nickname, answers)
  values (
    p_room, v_code, v_uid, p_user, v_reason,
    (select nickname from public.room_players where room_id = p_room and user_id = p_user),
    coalesce((select array_agg(body order by round_no) from public.answers
               where room_id = p_room and author_id = p_user), '{}')
  );

  delete from public.reports where created_at < now() - interval '90 days';
end $$;

-- Yönetici: şikâyet haklı çıkarsa o kullanıcının tüm odalardaki cevaplarını
-- ve oyuncu kayıtlarını siler. Yalnızca service_role (SQL Editor) çalıştırır:
--   select public.delete_user_content('<reported_id>');
create or replace function public.delete_user_content(p_user uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_room uuid;
begin
  for v_room in select room_id from public.room_players where user_id = p_user loop
    update public.round_reveals set data = coalesce((
        select jsonb_agg(c) from jsonb_array_elements(data) c
         where c ->> 'author_id' <> p_user::text), '[]'::jsonb)
     where room_id = v_room;
    delete from public.answers where room_id = v_room and author_id = p_user;
    delete from public.room_players where room_id = v_room and user_id = p_user;
    update public.rooms set player_count = (select count(*) from public.room_players where room_id = v_room)
     where id = v_room;
    perform public._bump(v_room);
  end loop;
  update public.reports set status = 'actioned' where reported_id = p_user;
end $$;

-- "Verilerimi sil": kişinin gönderdiği şikâyetler de silinir.
-- (Hakkında yapılan şikâyetler inceleme için 90 gün saklanır.)
create or replace function public._delete_my_reports() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from public.reports where reporter_id = old.id;
  return old;
end $$;
do $$ begin
  if to_regclass('auth.users') is not null then
    drop trigger if exists emukim_delete_my_reports on auth.users;
    create trigger emukim_delete_my_reports before delete on auth.users
      for each row execute function public._delete_my_reports();
  end if;
end $$;

revoke execute on function public.report_player(uuid, uuid, text) from public, anon;
revoke execute on function public.delete_user_content(uuid) from public, anon, authenticated;
revoke execute on function public._delete_my_reports() from public, anon, authenticated;
grant execute on function public.report_player(uuid, uuid, text) to authenticated;
