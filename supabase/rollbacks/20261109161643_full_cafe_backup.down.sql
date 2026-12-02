-- Do not remove maintenance recovery while an operation is paused.
do $$ begin
 if exists(select 1 from private.cafe_backup_jobs where stage not in ('completed','cancelled'))
  or exists(select 1 from private.cafe_backup_routes where phase in ('paused','unpaused')) then
  raise exception 'Finish or cancel full backup/restore jobs before rollback';
 end if;
end $$;
create or replace function private.table_for_slug(p_qr_slug text)
returns public.dining_tables
language sql
stable
security definer
set search_path = ''
as $$
  select t.*
  from public.dining_tables t
  join public.restaurants r on r.id = t.restaurant_id
  where t.qr_slug = nullif(btrim(coalesce(p_qr_slug, '')), '')
    and not t.archived
    and r.suspended_at is null
  limit 1;
$$;
create or replace function private.cafe_move_row_guard() returns trigger
language plpgsql security definer set search_path='' as $$
declare old_id uuid; new_id uuid;
begin
 if tg_table_schema='storage' then
  if tg_op<>'INSERT' and old.bucket_id='menu-images' and split_part(old.name,'/',1)~'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then old_id:=split_part(old.name,'/',1)::uuid; end if;
  if tg_op<>'DELETE' and new.bucket_id='menu-images' and split_part(new.name,'/',1)~'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then new_id:=split_part(new.name,'/',1)::uuid; end if;
 elsif tg_table_name='restaurants' then
  if tg_op<>'INSERT' then old_id:=old.id; end if;
  if tg_op<>'DELETE' then new_id:=new.id; end if;
 else
  if tg_op<>'INSERT' then old_id:=old.restaurant_id; end if;
  if tg_op<>'DELETE' then new_id:=new.restaurant_id; end if;
 end if;
 perform private.cafe_move_guard_one(old_id,case when tg_table_schema='storage' then 'storage.objects' else tg_table_name end);
 if new_id is distinct from old_id then perform private.cafe_move_guard_one(new_id,case when tg_table_schema='storage' then 'storage.objects' else tg_table_name end); end if;
 return case when tg_op='DELETE' then old else new end;
end $$;
create or replace function private.cafe_move_inventory() returns void
language plpgsql set search_path='' as $$
declare unexpected text;
begin
 select string_agg(c.table_schema||'.'||c.table_name,',') into unexpected
 from information_schema.columns c
 where c.table_schema in ('public','private') and c.column_name='restaurant_id'
 and not (c.table_schema='public' and c.table_name=any(private.cafe_move_tables()||array['profiles','restaurant_setup','cashier_sessions','cashier_presence','table_claims']))
 and not (c.table_schema='private' and c.table_name=any(array['cafe_routes','cafe_route_aliases','cafe_move_jobs','cafe_move_locks','cafe_move_devices','cafe_move_reservations','cafe_move_receipts','cafe_move_cancelled_jobs']));
 if unexpected is not null then raise exception 'Unreviewed tenant tables: %',unexpected; end if;
 select string_agg(distinct n.nspname||'.'||c.relname,',') into unexpected
 from pg_constraint f join pg_class c on c.oid=f.conrelid join pg_namespace n on n.oid=c.relnamespace
 where f.contype='f' and n.nspname in ('public','private')
 and f.confrelid in (select cl.oid from pg_class cl join pg_namespace ns on ns.oid=cl.relnamespace
   where ns.nspname='public' and (cl.relname='restaurants' or cl.relname=any(private.cafe_move_tables())))
 and not (n.nspname='private' and c.relname=any(array['cafe_routes','cafe_route_aliases','cafe_move_jobs','cafe_move_locks','cafe_move_devices','cafe_move_reservations','cafe_move_receipts','cafe_move_cancelled_jobs']))
 and not exists(select 1 from pg_attribute a where a.attrelid=c.oid and a.attname='restaurant_id' and not a.attisdropped);
 if unexpected is not null then raise exception 'Unreviewed indirect tenant tables: %',unexpected; end if;
end $$;
do $$ declare f record; begin
 for f in select p.oid::regprocedure as name from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname in ('public','private') and p.proname like 'cafe_backup_%'
 loop execute format('drop function if exists %s cascade',f.name); end loop;
end $$;
drop table private.cafe_backup_jobs,private.cafe_backup_routes;
