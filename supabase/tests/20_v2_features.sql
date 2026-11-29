-- v2: kategoriler, 3 tur, en komik oylaması, çıkarma, tekrar oyna
\set A '''a2000000-0000-0000-0000-000000000001'''
\set B '''b2000000-0000-0000-0000-000000000002'''
\set C '''c2000000-0000-0000-0000-000000000003'''
\set D '''d2000000-0000-0000-0000-000000000004'''

create or replace function pg_temp.assert(cond boolean, msg text) returns void language plpgsql as $$
begin if cond is not true then raise exception 'TEST BAŞARISIZ: %', msg; end if; end $$;
create or replace function pg_temp.as_user(u text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', u, false); $$;
create or replace function pg_temp.expect_error(q text, msg text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'TEST BAŞARISIZ (hata bekleniyordu): %', msg;
end $$;
create or replace function pg_temp.expire(p uuid) returns void language sql as $$
  update public.rooms set phase_ends_at = now() - interval '1 second' where id = p; $$;
grant execute on all functions in schema pg_temp to authenticated;

reset role;
select pg_temp.assert((select count(*) from public.questions) >= 150, '150 kart');
select pg_temp.assert((select count(*) from public.questions where category = 'gece') >= 10, 'gece paketi');
set role authenticated;

select pg_temp.as_user(:A);
select (public.create_room('Ece') ->> 'room_id') as room \gset
select code from public.rooms where id = :'room' \gset
select pg_temp.as_user(:B); select public.join_room(:'code', 'Mert');
select pg_temp.as_user(:C); select public.join_room(:'code', 'Zeynep');
select pg_temp.as_user(:D); select public.join_room(:'code', 'Can');

-- ayarlar: yalnızca oda sahibi, geçerli değerler
select pg_temp.expect_error(format('select public.set_room_options(%L, 3, null)', :'room'), 'host olmayan ayar');
select pg_temp.as_user(:A);
select pg_temp.expect_error(format('select public.set_room_options(%L, 4, null)', :'room'), '4 tur geçersiz');
select public.set_room_options(:'room', 3, array['gece']);
select pg_temp.assert((public.get_state(:'room') -> 'room' ->> 'round_count')::int = 3, 'round_count 3');

-- oyuncu çıkarma (lobide, yalnızca host)
select pg_temp.as_user(:B);
select pg_temp.expect_error(format('select public.kick_player(%L, %L)', :'room', :D), 'host olmayan çıkarma');
select pg_temp.as_user(:A);
select public.kick_player(:'room', :D);
select pg_temp.as_user(:D);
select pg_temp.expect_error(format('select public.get_state(%L)', :'room'), 'çıkarılan oyuncu odayı göremez');
select public.join_room(:'code', 'Can'); -- lobide geri katılabilir

select pg_temp.as_user(:A); select public.set_ready(:'room', true);
select pg_temp.as_user(:B); select public.set_ready(:'room', true);
select pg_temp.as_user(:C); select public.set_ready(:'room', true);
select pg_temp.as_user(:D); select public.set_ready(:'room', true);
select pg_temp.as_user(:A); select public.start_match(:'room');

reset role;
select pg_temp.assert((select count(*) from public.room_questions where room_id = :'room') = 3, '3 soru');
select pg_temp.assert(not exists (select 1 from public.room_questions rq join public.questions q on q.id = rq.question_id
  where rq.room_id = :'room' and q.category <> 'gece'), 'yalnızca gece kartları');
set role authenticated;
select pg_temp.as_user(:A);
select pg_temp.assert(not (public.get_state(:'room') -> 'room' ->> 'is_imitation')::boolean, 'tur 1 normal');

-- Tur 1: herkes yazar, kimse tahmin etmez -> sonuç
select pg_temp.as_user(:A); select public.submit_answer(:'room', 1, 'a1');
select pg_temp.as_user(:B); select public.submit_answer(:'room', 1, 'b1');
select pg_temp.as_user(:C); select public.submit_answer(:'room', 1, 'c1');
select pg_temp.as_user(:D); select public.submit_answer(:'room', 1, 'd1');
reset role; select pg_temp.expire(:'room'); set role authenticated;
select public.tick(:'room');
select pg_temp.assert(public.get_state(:'room') -> 'room' ->> 'phase' = 'reveal', 'sonuç');

reset role;
select card_id as ca from public.answers where room_id = :'room' and round_no = 1 and author_id = :A \gset
select card_id as cb from public.answers where room_id = :'room' and round_no = 1 and author_id = :B \gset
set role authenticated;

-- en komik: kendi kartına oy yok
select pg_temp.as_user(:A);
select pg_temp.expect_error(format('select public.vote_funny(%L, 1, %L)', :'room', :'ca'), 'kendi kartı');
-- B ve C, A'nın kartını seçer -> A +1
select pg_temp.as_user(:B); select public.vote_funny(:'room', 1, :'ca');
select pg_temp.as_user(:C); select public.vote_funny(:'room', 1, :'ca');
select public.vote_funny(:'room', 1, :'ca'); -- tekrar: değişmez
reset role;
select pg_temp.assert((select score from public.room_players where room_id = :'room' and user_id = :A) = 1, 'A komik +1');
select pg_temp.assert((select (points ->> :A)::int from public.round_reveals where room_id = :'room' and round_no = 1) = 1, 'points güncel');
set role authenticated;
-- C ve A, B'nin kartına geçer: B 2 oy, A 1 oy -> puan A'dan B'ye
select pg_temp.as_user(:C); select public.vote_funny(:'room', 1, :'cb');
select pg_temp.as_user(:A); select public.vote_funny(:'room', 1, :'cb');
reset role;
select pg_temp.assert((select score from public.room_players where room_id = :'room' and user_id = :A) = 0, 'A puanı geri alındı');
select pg_temp.assert((select score from public.room_players where room_id = :'room' and user_id = :B) = 1, 'B komik +1');
set role authenticated;
-- D, A'nın kartına: B 2, A 2 -> eşitlik, kimse
select pg_temp.as_user(:D); select public.vote_funny(:'room', 1, :'ca');
reset role;
select pg_temp.assert((select score from public.room_players where room_id = :'room' and user_id = :B) = 0, 'eşitlikte puan yok');
select pg_temp.assert((select sum(score) from public.room_players where room_id = :'room') = 0, 'toplam 0');
set role authenticated;
-- oylar gizli: get_state yalnızca kendi oyunu döndürür
select pg_temp.as_user(:D);
select pg_temp.assert(public.get_state(:'room') ->> 'my_funny_vote' = :'ca', 'kendi oyu');
select pg_temp.assert(public.get_state(:'room')::text not like '%voter%', 'kimin oy verdiği yok');

-- turlar 2-3; 3. tur Taklit
select pg_temp.as_user(:A); select public.next_round(:'room', 1);
select pg_temp.expect_error(format('select public.vote_funny(%L, 1, %L)', :'room', :'ca'), 'oylama kapandı');
reset role; select pg_temp.expire(:'room'); set role authenticated;
select public.tick(:'room'); select public.next_round(:'room', 2);
select pg_temp.assert((public.get_state(:'room') -> 'room' ->> 'is_imitation')::boolean, '3 turda son tur taklit');
reset role; select pg_temp.expire(:'room'); set role authenticated;
select public.tick(:'room');
select pg_temp.expect_error(format('select public.rematch(%L)', :'room'), 'bitmeden tekrar oyna');
select public.next_round(:'room', 3);
select pg_temp.assert(public.get_state(:'room') -> 'room' ->> 'status' = 'finished', '3 turda bitti');

-- tekrar oyna
select pg_temp.as_user(:B);
select pg_temp.expect_error(format('select public.rematch(%L)', :'room'), 'host olmayan tekrar');
select pg_temp.as_user(:A); select public.rematch(:'room'); select public.rematch(:'room');
select pg_temp.assert(public.get_state(:'room') -> 'room' ->> 'status' = 'lobby', 'lobiye döndü');
select pg_temp.assert(public.get_state(:'room') -> 'reveals' = '[]'::jsonb, 'sonuçlar temiz');
reset role;
select pg_temp.assert((select count(*) from public.room_players where room_id = :'room') = 4, 'oyuncular kaldı');
select pg_temp.assert(not exists (select 1 from public.room_players where room_id = :'room' and (score <> 0 or is_ready)), 'skor/hazır sıfır');
select pg_temp.assert(not exists (select 1 from public.answers where room_id = :'room'), 'cevaplar silindi');
select pg_temp.assert((select round_count from public.rooms where id = :'room') = 3, 'ayarlar korundu');
