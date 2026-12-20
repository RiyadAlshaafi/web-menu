-- Undoes 20261220120000_material_stock.sql. Every material's stock amount, loss % and stock
-- history is deleted; purchases, recipes and sales are not touched. cafe_move_inventory goes back
-- to the version from 20261204100000_cost_purchases_and_profit.sql.
drop trigger if exists take_material_stock on public.order_lines;
drop trigger if exists cost_purchases_stock on public.cost_purchases;
drop trigger if exists cost_materials_keep_stock on public.cost_materials;
drop function if exists public.count_material_stock(uuid, numeric);
drop function if exists private.take_material_stock();
drop function if exists private.move_line_materials(uuid, uuid, uuid, integer, text, integer);
drop function if exists private.cost_purchase_stock();
drop function if exists private.cost_purchase_received(numeric, numeric, text, text);
drop function if exists private.cost_material_keep_stock();
drop table if exists public.cost_stock_moves;
drop function if exists private.cost_unit_base(text);

alter table if exists public.cost_materials
  drop column if exists stock_qty,
  drop column if exists loss_percent,
  drop column if exists low_at;

create or replace function private.cafe_move_inventory() returns void
language plpgsql set search_path='' as $$
declare unexpected text;
begin
 select string_agg(c.table_schema||'.'||c.table_name,',') into unexpected
 from information_schema.columns c
 where c.table_schema in ('public','private') and c.column_name='restaurant_id'
 and not (c.table_schema='public' and c.table_name=any(private.cafe_move_tables()||array['profiles','restaurant_setup','cashier_sessions','cashier_presence','table_claims','cost_materials','cost_recipe_lines','cost_purchases','cost_fixed_costs','cost_settings']))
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
