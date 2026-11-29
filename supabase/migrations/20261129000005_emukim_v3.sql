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
