-- v3: online kendi kartlar, zamanlayıcı, temizlik, verilerimi sil, kanal yetkisi
\set A '''a3000000-0000-0000-0000-000000000001'''
\set B '''b3000000-0000-0000-0000-000000000002'''
\set C '''c3000000-0000-0000-0000-000000000003'''
\set E '''e3000000-0000-0000-0000-000000000005'''

create or replace function pg_temp.assert(cond boolean, msg text) returns void language plpgsql as $$
begin if cond is not true then raise exception 'TEST BAŞARISIZ: %', msg; end if; end $$;
create or replace function pg_temp.as_user(u text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', u, false); $$;
create or replace function pg_temp.expect_error(q text, msg text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'TEST BAŞARISIZ (hata bekleniyordu): %', msg;
end $$;
grant execute on all functions in schema pg_temp to authenticated;
set role authenticated;

select pg_temp.as_user(:A);
select (public.create_room('Ece') ->> 'room_id') as room \gset
select code from public.rooms where id = :'room' \gset
select pg_temp.as_user(:B); select public.join_room(:'code', 'Mert');
select pg_temp.as_user(:C); select public.join_room(:'code', 'Zeynep');

-- kanal yetkisi: üye evet, yabancı ve bozuk konu hayır
select pg_temp.assert(public.can_use_room_topic('room:' || :'room'), 'üye kanala girer');
select pg_temp.as_user(:E);
select pg_temp.assert(not public.can_use_room_topic('room:' || :'room'), 'yabancı kanala giremez');
select pg_temp.assert(not public.can_use_room_topic('room:bozuk'), 'bozuk konu');
select pg_temp.assert(not public.can_use_room_topic('baska:' || :'room'), 'başka önek');

-- kendi kartlar: yalnızca host, doğrulama
select pg_temp.as_user(:B);
select pg_temp.expect_error(format('select public.set_room_custom(%L, array[%L])', :'room', 'Bizim kart?'), 'host olmayan');
select pg_temp.as_user(:A);
select pg_temp.expect_error(format('select public.set_room_custom(%L, array[%L])', :'room', 'kısa'), '5 karakter altı');
select public.set_room_custom(:'room', array['Can yine yoldayım dedi. Ne yazarsın?', 'Ece kahve döktü. Ne yazarsın?', 'Mert uyuyakaldı. Ne yazarsın?', '  ']);
select pg_temp.assert(jsonb_array_length(public.get_state(:'room') -> 'room' -> 'custom_questions') = 3, '3 kendi kart');
-- yalnızca kendi kartlar kalsın: olmayan kategori + 3 tur
reset role;
update public.rooms set categories = array['yok'], round_count = 3 where id = :'room';
set role authenticated;
select pg_temp.as_user(:A); select public.set_ready(:'room', true);
select pg_temp.as_user(:B); select public.set_ready(:'room', true);
select pg_temp.as_user(:C); select public.set_ready(:'room', true);
select pg_temp.as_user(:A); select public.start_match(:'room');
select pg_temp.assert(public.get_state(:'room') -> 'room' ->> 'question' like '%Ne yazarsın?', 'kendi kart soruldu');
reset role;
select pg_temp.assert((select count(*) from public.room_questions where room_id = :'room' and question_id is null) = 3, '3 kendi kart seçildi');
set role authenticated;

-- zamanlayıcı: kimse tick çağırmasa da sunucu ilerletir
select pg_temp.as_user(:A); select public.submit_answer(:'room', 1, 'a');
select pg_temp.as_user(:B); select public.submit_answer(:'room', 1, 'b');
reset role;
update public.rooms set phase_ends_at = now() - interval '5 seconds' where id = :'room';
select pg_temp.assert(public.emukim_sweep() = 1, 'sweep bir odayı ilerletti');
select pg_temp.assert((select phase from public.rooms where id = :'room') = 'guessing', 'tahmine geçti');
select pg_temp.assert(public.emukim_sweep() = 0, 'süre dolmadan ilerletmez');
update public.rooms set phase_ends_at = now() - interval '5 seconds' where id = :'room';
select public.emukim_sweep();
select pg_temp.assert((select question_body from public.round_reveals where room_id = :'room' and round_no = 1) like '%Ne yazarsın?', 'sonuçta soru metni');
set role authenticated;
select pg_temp.as_user(:B);
select pg_temp.assert(public.get_state(:'room') -> 'reveals' -> 0 ->> 'question' like '%Ne yazarsın?', 'istemciye soru metni');
-- istemci sweep çağıramaz
select pg_temp.expect_error('select public.emukim_sweep()', 'sweep yalnızca sunucu');

-- verilerimi sil: B tüm izleriyle gider, oda kalır
select public.delete_my_data();
select pg_temp.expect_error(format('select public.get_state(%L)', :'room'), 'silinen oyuncu odayı göremez');
reset role;
select pg_temp.assert(not exists (select 1 from public.room_players where user_id = :B), 'koltuk silindi');
select pg_temp.assert(not exists (select 1 from public.answers where author_id = :B), 'cevaplar silindi');
select pg_temp.assert((select data::text from public.round_reveals where room_id = :'room' and round_no = 1) not like '%' || replace(:B, '''', '') || '%', 'sonuçlardan temizlendi');
select pg_temp.assert((select player_count from public.rooms where id = :'room') = 2, 'oyuncu sayısı güncel');
set role authenticated;
-- host silinirse oda sahipliği devredilir; son kişi silinince oda gider
select pg_temp.as_user(:A); select public.delete_my_data();
reset role;
select pg_temp.assert((select host_id from public.rooms where id = :'room') = :C, 'sahiplik devredildi');
set role authenticated;
select pg_temp.as_user(:C); select public.delete_my_data();
reset role;
select pg_temp.assert(not exists (select 1 from public.rooms where id = :'room'), 'boş oda silindi');

-- eski oda temizliği
set role authenticated;
select pg_temp.as_user(:E);
select (public.create_room('Eski') ->> 'room_id') as old \gset
reset role;
update public.rooms set updated_at = now() - interval '2 days' where id = :'old';
select public.emukim_sweep();
select pg_temp.assert(not exists (select 1 from public.rooms where id = :'old'), '24 saatlik oda silindi');
