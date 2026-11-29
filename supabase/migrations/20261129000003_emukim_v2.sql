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
