-- Kurulum kontrolü: her satır "ok" olmalı.
select 'tablolar' as kontrol,
  case when count(*) = 3 then 'ok' else 'EKSIK' end as sonuc
  from information_schema.tables
 where table_schema = 'public' and table_name in ('rooms', 'room_players', 'reports')
union all
select 'kart sayisi', case when count(*) >= 150 then 'ok' else 'EKSIK: ' || count(*) end
  from public.questions
union all
select 'report_player', case when count(*) = 1 then 'ok' else 'EKSIK' end
  from pg_proc where proname = 'report_player'
union all
select 'realtime yayini', case when count(*) = 2 then 'ok' else 'EKSIK' end
  from pg_publication_tables
 where pubname = 'supabase_realtime' and tablename in ('rooms', 'room_players')
union all
select 'pg_cron (onerilir)', case when count(*) = 1 then 'ok' else 'yok: Integrations > Cron acip 0005 tekrar' end
  from pg_extension where extname = 'pg_cron';
