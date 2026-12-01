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
