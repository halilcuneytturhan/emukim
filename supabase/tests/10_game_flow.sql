-- EmuKim sunucu testleri: oda akışı, gizlilik, Taklit dağıtımı, çift puan.
\set A '''aaaaaaaa-0000-0000-0000-000000000001'''
\set B '''bbbbbbbb-0000-0000-0000-000000000002'''
\set C '''cccccccc-0000-0000-0000-000000000003'''
\set D '''dddddddd-0000-0000-0000-000000000004'''
\set E '''eeeeeeee-0000-0000-0000-000000000005'''

create or replace function pg_temp.assert(cond boolean, msg text) returns void language plpgsql as $$
begin if cond is not true then raise exception 'TEST BAŞARISIZ: %', msg; end if; end $$;
create or replace function pg_temp.as_user(u text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', u, false); $$;
-- Bir ifadenin hata vermesini bekler
create or replace function pg_temp.expect_error(q text, msg text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'TEST BAŞARISIZ (hata bekleniyordu): %', msg;
end $$;

grant execute on all functions in schema pg_temp to authenticated;
set role authenticated;

-- 1) oda kur, katıl
select pg_temp.as_user(:A);
select (public.create_room('Ece') ->> 'room_id') as room, (public.create_room('x') is not null) as dummy \gset
-- ikinci oda (dummy) A'nın başka odası; asıl oda :room
select code from public.rooms where id = :'room' \gset
select pg_temp.as_user(:B); select public.join_room(:'code', 'Mert');
select pg_temp.as_user(:C); select public.join_room(:'code', 'Zeynep');
select pg_temp.as_user(:D); select public.join_room(:'code', 'Can');

-- yabancı E odayı göremez
select pg_temp.as_user(:E);
select pg_temp.assert((select count(*) from public.rooms where id = :'room') = 0, 'yabancı odayı görmemeli');
select pg_temp.assert((select count(*) from public.room_players where room_id = :'room') = 0, 'yabancı oyuncuları görmemeli');
select pg_temp.expect_error(format('select public.get_state(%L)', :'room'), 'yabancı get_state');

-- hazır olmadan başlatılamaz; host olmayan başlatamaz
select pg_temp.as_user(:A);
select pg_temp.expect_error(format('select public.start_match(%L)', :'room'), 'hazır olmadan başlama');
select pg_temp.as_user(:A); select public.set_ready(:'room', true);
select pg_temp.as_user(:B); select public.set_ready(:'room', true);
select pg_temp.as_user(:C); select public.set_ready(:'room', true);
select pg_temp.as_user(:D); select public.set_ready(:'room', true);
select pg_temp.expect_error(format('select public.start_match(%L)', :'room'), 'host olmayan başlatma');
select pg_temp.as_user(:A); select public.start_match(:'room');
select public.start_match(:'room'); -- çift dokunma: zararsız

-- başlamış maça yeni oyuncu alınmaz, eski oyuncu koltuğuna döner
select pg_temp.as_user(:E);
select pg_temp.expect_error(format('select public.join_room(%L, %L)', :'code', 'Yeni'), 'maç sonrası katılım');
select pg_temp.as_user(:C);
select pg_temp.assert((public.join_room(:'code', 'Zeynep') ->> 'rejoined')::boolean, 'yeniden bağlanma');
select pg_temp.assert((select seat from public.room_players where room_id = :'room' and user_id = :C) = 2, 'koltuk korunur');

-- 2) gizli tablolar istemciye tamamen kapalı
select pg_temp.expect_error('select * from public.answers', 'answers okunmamalı');
select pg_temp.expect_error('select * from public.guesses', 'guesses okunmamalı');
select pg_temp.expect_error('select * from public.imitation_targets', 'hedefler okunmamalı');
select pg_temp.expect_error('select * from public.room_questions', 'soru sırası okunmamalı');
select pg_temp.expect_error(format('update public.room_players set score = 99 where room_id = %L', :'room'), 'skor yazılamamalı');
select pg_temp.expect_error(format('select public._advance(%L, %L, 1)', :'room', 'writing'), 'iç fonksiyon çağrılamamalı');

-- 3) Taklit dağıtımı: herkes tam bir kez hedef, kimse kendisi değil
reset role;
select pg_temp.assert((select count(*) from public.imitation_targets where room_id = :'room') = 4, 'hedef sayısı');
select pg_temp.assert((select count(distinct target_id) from public.imitation_targets where room_id = :'room') = 4, 'herkes bir kez hedef');
select pg_temp.assert(not exists (select 1 from public.imitation_targets where player_id = target_id), 'kendini taklit yok');
select pg_temp.assert((select count(distinct question_id) from public.room_questions where room_id = :'room') = 5, 'soru tekrarı yok');
set role authenticated;

-- 4) Tur 1: yazma
select pg_temp.as_user(:A); select public.submit_answer(:'room', 1, 'A cevabı');
select public.submit_answer(:'room', 1, 'A cevabı'); -- tekrar gönderim
select pg_temp.as_user(:B); select public.submit_answer(:'room', 1, 'B cevabı');
select pg_temp.as_user(:C); select public.submit_answer(:'room', 1, 'C cevabı');
select pg_temp.expect_error(format('select public.submit_answer(%L, 1, %L)', :'room', repeat('x', 121)), '120 sınırı');
select pg_temp.as_user(:B);
select pg_temp.assert((public.get_state(:'room') -> 'room' ->> 'answers_count')::int = 3, 'sayaç 3/4');
select pg_temp.assert(public.get_state(:'room') -> 'cards' = 'null'::jsonb, 'yazma sırasında kart yok');
select pg_temp.assert(public.get_state(:'room')::text not like '%A cevabı%', 'B, A cevabını görmemeli');
select pg_temp.assert(public.get_state(:'room') -> 'my_target' = 'null'::jsonb, 'normal turda hedef yok');
select pg_temp.as_user(:D); select public.submit_answer(:'room', 1, 'D cevabı');
select pg_temp.assert(public.get_state(:'room') -> 'room' ->> 'phase' = 'guessing', 'herkes yazınca tahmine geç');

-- 5) Tahmin: kartlar anonim, kendi kartı yok
select pg_temp.as_user(:B);
select public.get_state(:'room') -> 'cards' as bcards \gset
select pg_temp.assert(jsonb_array_length(:'bcards'::jsonb) = 3, 'B 3 kart görür');
select pg_temp.assert(:'bcards' not like '%B cevabı%', 'kendi kartı yok');
select pg_temp.assert(not exists (select 1 from jsonb_array_elements(:'bcards'::jsonb) e
  where (select array_agg(k order by k) from jsonb_object_keys(e) k) <> array['card_id','text']), 'kartta yalnızca card_id ve text');

reset role;
select card_id as ca from public.answers where room_id = :'room' and round_no = 1 and author_id = :A \gset
select card_id as cb from public.answers where room_id = :'room' and round_no = 1 and author_id = :B \gset
select card_id as cc from public.answers where room_id = :'room' and round_no = 1 and author_id = :C \gset
select card_id as cd from public.answers where room_id = :'room' and round_no = 1 and author_id = :D \gset
set role authenticated;

-- geçersiz tahminler reddedilir
select pg_temp.as_user(:B);
select pg_temp.expect_error(format('select public.submit_guesses(%L, 1, %L::jsonb)', :'room',
  jsonb_build_array(jsonb_build_object('card_id', :'cb', 'author_id', :A))), 'kendi kartına tahmin');
select pg_temp.expect_error(format('select public.submit_guesses(%L, 1, %L::jsonb)', :'room',
  jsonb_build_array(jsonb_build_object('card_id', :'ca', 'author_id', :A), jsonb_build_object('card_id', :'cc', 'author_id', :A))), 'aynı isim iki kez');
select pg_temp.assert(not (public.get_state(:'room') ->> 'guess_locked')::boolean, 'hatalı tahmin kilitlemez');

-- B: hepsi doğru (3 puan)
select public.submit_guesses(:'room', 1, jsonb_build_array(
  jsonb_build_object('card_id', :'ca', 'author_id', :A),
  jsonb_build_object('card_id', :'cc', 'author_id', :C),
  jsonb_build_object('card_id', :'cd', 'author_id', :D)));
-- B tekrar gönderir (çift dokunma): yok sayılır
select public.submit_guesses(:'room', 1, jsonb_build_array(
  jsonb_build_object('card_id', :'ca', 'author_id', :C)));
-- A: 1 doğru (B), C ve D ters
select pg_temp.as_user(:A);
select public.submit_guesses(:'room', 1, jsonb_build_array(
  jsonb_build_object('card_id', :'cb', 'author_id', :B),
  jsonb_build_object('card_id', :'cc', 'author_id', :D),
  jsonb_build_object('card_id', :'cd', 'author_id', :C)));
-- tahmin sırasında A, B'nin tahminlerini göremez
select pg_temp.assert((public.get_state(:'room') -> 'reveals') = '[]'::jsonb, 'sonuç öncesi reveal yok');
-- C: tahmin göndermez (bağlantısı koptu). D: kısmi, 1 doğru
select pg_temp.as_user(:D);
select public.submit_guesses(:'room', 1, jsonb_build_array(
  jsonb_build_object('card_id', :'ca', 'author_id', :A)));

-- süre dolmadan tick bir şey yapmaz
select pg_temp.assert(not public.tick(:'room'), 'süre dolmadan ilerleme yok');
reset role;
update public.rooms set phase_ends_at = now() - interval '1 second' where id = :'room';
set role authenticated;
-- iki cihaz aynı anda turu bitirir: yalnızca biri ilerletir
select pg_temp.as_user(:A); select pg_temp.assert(public.tick(:'room'), 'ilk tick ilerletir');
select pg_temp.as_user(:B); select pg_temp.assert(not public.tick(:'room'), 'ikinci tick bir şey yapmaz');
select pg_temp.assert(public.get_state(:'room') -> 'room' ->> 'phase' = 'reveal', 'sonuç aşaması');

reset role;
select pg_temp.assert((select score from public.room_players where room_id = :'room' and user_id = :B) = 3, 'B 3 puan');
select pg_temp.assert((select score from public.room_players where room_id = :'room' and user_id = :A) = 1, 'A 1 puan');
select pg_temp.assert((select score from public.room_players where room_id = :'room' and user_id = :C) = 0, 'C 0 puan');
select pg_temp.assert((select score from public.room_players where room_id = :'room' and user_id = :D) = 1, 'D 1 puan');
-- puanlamayı tekrar zorlamak skoru değiştirmez
select public._score_round(:'room');
select pg_temp.assert((select sum(score) from public.room_players where room_id = :'room') = 5, 'çift puan yok');
set role authenticated;

-- sonuçta gerçek yazarlar açılır
select pg_temp.as_user(:C);
select pg_temp.assert(public.get_state(:'room')::text like '%A cevabı%', 'sonuçta kartlar görünür');
select pg_temp.expect_error(format('select public.next_round(%L, 1)', :'room'), 'host olmayan devam');
select pg_temp.as_user(:A);
select pg_temp.assert(public.next_round(:'room', 1), 'host devam ettirir');
select pg_temp.assert(not public.next_round(:'room', 1), 'çift devam zararsız');

-- 6) Tur 2: yalnızca 1 cevap -> puansız geçilir
select public.submit_answer(:'room', 2, 'tek cevap');
reset role;
update public.rooms set phase_ends_at = now() - interval '1 second' where id = :'room';
set role authenticated;
select public.tick(:'room');
select pg_temp.assert(public.get_state(:'room') -> 'room' ->> 'phase' = 'reveal', 'tek cevapta doğrudan sonuç');
select pg_temp.assert((public.get_state(:'room') -> 'reveals' -> 1 ->> 'skipped')::boolean, 'tur puansız');

-- Tur 3 ve 4: hızlı geçiş (cevap yok)
select public.next_round(:'room', 2);
reset role; update public.rooms set phase_ends_at = now() - interval '1 second' where id = :'room'; set role authenticated;
select public.tick(:'room'); select public.next_round(:'room', 3);
reset role; update public.rooms set phase_ends_at = now() - interval '1 second' where id = :'room'; set role authenticated;
select public.tick(:'room'); select public.next_round(:'room', 4);

-- 7) Tur 5: Taklit
select pg_temp.assert((public.get_state(:'room') -> 'room' ->> 'is_imitation')::boolean, 'son tur taklit');
reset role;
select target_id as ta from public.imitation_targets where room_id = :'room' and player_id = :A \gset
set role authenticated;
select pg_temp.as_user(:A);
select pg_temp.assert(public.get_state(:'room') ->> 'my_target' = :'ta', 'A kendi hedefini görür');
-- B, A'nın hedefini görmez (yalnızca kendi hedefi döner)
select pg_temp.as_user(:B);
select pg_temp.assert(public.get_state(:'room') ->> 'my_target' <> :'ta', 'B başkasının hedefini görmez');

select pg_temp.as_user(:A); select public.submit_answer(:'room', 5, 'taklit A');
select pg_temp.as_user(:B); select public.submit_answer(:'room', 5, 'taklit B');
select pg_temp.as_user(:C); select public.submit_answer(:'room', 5, 'taklit C');
select pg_temp.as_user(:D); select public.submit_answer(:'room', 5, 'taklit D');
select pg_temp.assert(public.get_state(:'room') -> 'room' ->> 'phase' = 'guessing', 'taklit tahmini');
reset role;
select card_id as ia from public.answers where room_id = :'room' and round_no = 5 and author_id = :A \gset
select sum(score) as before from public.room_players where room_id = :'room' \gset
set role authenticated;
-- A'nın kartını hedef kişiye yakıştıran her tahminci (hedef kendisi değilse) A'ya bonus verir.
-- Hedef olmayan iki oyuncu A'nın kartını hedefe yakıştırır.
select user_id as g1 from (select user_id from public.room_players where room_id = :'room'
  and user_id <> :A and user_id <> :'ta' order by seat limit 1) x \gset
select user_id as g2 from (select user_id from public.room_players where room_id = :'room'
  and user_id <> :A and user_id <> :'ta' order by seat offset 1 limit 1) x \gset
select pg_temp.as_user(:'g1');
select public.submit_guesses(:'room', 5, jsonb_build_array(jsonb_build_object('card_id', :'ia', 'author_id', :'ta')));
select pg_temp.as_user(:'g2');
select public.submit_guesses(:'room', 5, jsonb_build_array(jsonb_build_object('card_id', :'ia', 'author_id', :'ta')));
select pg_temp.as_user(:'ta');
select public.submit_guesses(:'room', 5, jsonb_build_array(jsonb_build_object('card_id', :'ia', 'author_id', :A)));
select pg_temp.as_user(:A);
select public.submit_guesses(:'room', 5, '[]'::jsonb);
select pg_temp.assert(public.get_state(:'room') -> 'room' ->> 'phase' = 'reveal', 'herkes kilitleyince sonuç');
reset role;
select pg_temp.assert((select score from public.room_players where room_id = :'room' and user_id = :A) = 1 + 2, 'A 2 bonus aldı');
select pg_temp.assert((select sum(score) from public.room_players where room_id = :'room') = :before + 3, 'toplam: 2 bonus + 1 doğru');
select pg_temp.assert((select data -> 0 ? 'imitated_id' from public.round_reveals where room_id = :'room' and round_no = 5), 'sonuçta taklit edilen');
set role authenticated;
select pg_temp.as_user(:A);
select public.next_round(:'room', 5);
select pg_temp.assert(public.get_state(:'room') -> 'room' ->> 'status' = 'finished', 'maç bitti');
select pg_temp.assert(jsonb_array_length(public.get_state(:'room') -> 'reveals') = 5, '5 tur sonucu');
select pg_temp.assert(public.get_state(:'room') -> 'my_target' = 'null'::jsonb, 'bitince hedef alanı boş');
