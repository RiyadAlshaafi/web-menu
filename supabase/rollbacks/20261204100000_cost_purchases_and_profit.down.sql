-- Undoes 20261204100000_cost_purchases_and_profit.sql. Each material gets its latest purchase
-- back as its "last purchase"; older purchases, monthly costs and report settings are deleted.
-- cafe_move_inventory and cost_material_check go back to the versions from
-- 20261203120000_material_costs.sql.
drop function if exists public.admin_dish_sales_periods(date, date, date[]);

alter table public.cost_materials
  add column if not exists pack_count numeric(12, 3) check (pack_count > 0),
  add column if not exists pack_size numeric(12, 3) check (pack_size > 0),
  add column if not exists pack_unit text check (pack_unit is null or private.cost_unit_family(pack_unit) is not null),
  add column if not exists total_paid numeric(12, 3) check (total_paid >= 0);

do $$
begin
  if to_regclass('public.cost_purchases') is not null then
    update public.cost_materials m
    set pack_count = p.pack_count, pack_size = p.pack_size, pack_unit = p.pack_unit, total_paid = p.total_paid
    from (
      select distinct on (material_id) material_id, pack_count, pack_size, pack_unit, total_paid
      from public.cost_purchases
      order by material_id, purchased_on desc, created_at desc
    ) p
    where p.material_id = m.id;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'cost_materials_purchase_all_or_none') then
    alter table public.cost_materials add constraint cost_materials_purchase_all_or_none check (
      (pack_count is null and pack_size is null and pack_unit is null and total_paid is null)
      or (pack_count is not null and pack_size is not null and pack_unit is not null and total_paid is not null)
    );
  end if;
  if not exists (select 1 from pg_constraint where conname = 'cost_materials_pack_same_family') then
    alter table public.cost_materials add constraint cost_materials_pack_same_family check (
      pack_unit is null or private.cost_unit_family(pack_unit) = private.cost_unit_family(price_unit)
    );
  end if;
end $$;

drop table if exists public.cost_purchases;
drop table if exists public.cost_fixed_costs;
drop table if exists public.cost_settings;
drop function if exists private.cost_purchase_check();
drop function if exists private.cost_touch();

create or replace function private.cost_material_check()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE'
    and private.cost_unit_family(new.price_unit) is distinct from private.cost_unit_family(old.price_unit)
    and exists (select 1 from public.cost_recipe_lines l where l.material_id = new.id) then
    raise exception 'material is used in recipes; its unit type cannot change' using errcode = '23514';
  end if;
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function private.cost_material_check() from public;

create or replace function private.cafe_move_inventory() returns void
language plpgsql set search_path='' as $$
declare unexpected text;
begin
 select string_agg(c.table_schema||'.'||c.table_name,',') into unexpected
 from information_schema.columns c
 where c.table_schema in ('public','private') and c.column_name='restaurant_id'
 and not (c.table_schema='public' and c.table_name=any(private.cafe_move_tables()||array['profiles','restaurant_setup','cashier_sessions','cashier_presence','table_claims','cost_materials','cost_recipe_lines']))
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
