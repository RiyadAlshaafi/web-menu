-- Cafe moves and full backups stopped with "Unreviewed tenant tables: private.offline_table_rounds"
-- once 20261113220000_offline_table_rounds.sql added that table. It only remembers which offline
-- table rounds a till already uploaded (so a retry is not ordered twice); it is not cafe data to
-- move or back up, like the move and backup job tables. List it as reviewed.

create or replace function private.cafe_move_inventory() returns void
language plpgsql set search_path='' as $$
declare unexpected text;
begin
 select string_agg(c.table_schema||'.'||c.table_name,',') into unexpected
 from information_schema.columns c
 where c.table_schema in ('public','private') and c.column_name='restaurant_id'
 and not (c.table_schema='public' and c.table_name=any(private.cafe_move_tables()||array['profiles','restaurant_setup','cashier_sessions','cashier_presence','table_claims']))
 and not (c.table_schema='private' and c.table_name=any(array['cafe_routes','cafe_route_aliases','cafe_move_jobs','cafe_move_locks','cafe_move_devices','cafe_move_reservations','cafe_move_receipts','cafe_move_cancelled_jobs','cafe_backup_routes','cafe_backup_jobs','offline_table_rounds']));
 if unexpected is not null then raise exception 'Unreviewed tenant tables: %',unexpected; end if;
 select string_agg(distinct n.nspname||'.'||c.relname,',') into unexpected
 from pg_constraint f join pg_class c on c.oid=f.conrelid join pg_namespace n on n.oid=c.relnamespace
 where f.contype='f' and n.nspname in ('public','private')
 and f.confrelid in (select cl.oid from pg_class cl join pg_namespace ns on ns.oid=cl.relnamespace
   where ns.nspname='public' and (cl.relname='restaurants' or cl.relname=any(private.cafe_move_tables())))
 and not (n.nspname='private' and c.relname=any(array['cafe_routes','cafe_route_aliases','cafe_move_jobs','cafe_move_locks','cafe_move_devices','cafe_move_reservations','cafe_move_receipts','cafe_move_cancelled_jobs','cafe_backup_routes','cafe_backup_jobs','offline_table_rounds']))
 and not exists(select 1 from pg_attribute a where a.attrelid=c.oid and a.attname='restaurant_id' and not a.attisdropped);
 if unexpected is not null then raise exception 'Unreviewed indirect tenant tables: %',unexpected; end if;
end $$;

-- 20261115152941_separate_pos_qr_themes.sql copied each cafe's guest colors into qr_theme, so
-- blank slots got {"header":"","background":"","button":""} instead of the column default {}.
-- cafe_move_pristine compares a slot with the column defaults, so no blank slot could take a
-- moved cafe ("Destination slot contains cafe data"). An all-blank theme reads the same as {}
-- everywhere (every reader falls back to ''), so reset those to the default.
update public.restaurants r
set qr_theme = '{}'::jsonb
where qr_theme <> '{}'::jsonb
  and not exists (select 1 from jsonb_each_text(r.qr_theme) e where coalesce(e.value, '') <> '');
