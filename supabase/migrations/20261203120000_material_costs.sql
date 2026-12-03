-- Cost Calculator v1: café materials with a purchase price, and recipe lines
-- (material amounts per serving of an existing menu item). Owner-only: cashier
-- and waiter sessions can never read or write material prices.
--
-- Stock counts, usage tracking and sales-report costs come later.
-- Ids are made by the app (UUID v4) and written with upsert, so a retried save
-- never creates a second row.

-- Unit families. Weight and volume never convert into each other.
create or replace function private.cost_unit_family(p_unit text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_unit
    when 'g' then 'mass'
    when 'kg' then 'mass'
    when 'ml' then 'volume'
    when 'l' then 'volume'
    when 'pc' then 'count'
  end;
$$;

revoke all on function private.cost_unit_family(text) from public;
-- Check constraints run as the writer, so the owner's role must be able to call it.
grant execute on function private.cost_unit_family(text) to authenticated;

create table public.cost_materials (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 80),
  -- The unit the price is shown per (LYD per kg, per L, per piece).
  price_unit text not null check (private.cost_unit_family(price_unit) is not null),
  -- Last purchase: pack_count × pack_size pack_unit for total_paid. All null = no price yet.
  pack_count numeric(12, 3) check (pack_count > 0),
  pack_size numeric(12, 3) check (pack_size > 0),
  pack_unit text check (pack_unit is null or private.cost_unit_family(pack_unit) is not null),
  total_paid numeric(12, 3) check (total_paid >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint cost_materials_purchase_all_or_none check (
    (pack_count is null and pack_size is null and pack_unit is null and total_paid is null)
    or (pack_count is not null and pack_size is not null and pack_unit is not null and total_paid is not null)
  ),
  constraint cost_materials_pack_same_family check (
    pack_unit is null or private.cost_unit_family(pack_unit) = private.cost_unit_family(price_unit)
  ),
  -- Lets recipe lines reference (id, restaurant_id) so a line can't point at another café's material.
  constraint cost_materials_id_cafe_key unique (id, restaurant_id)
);

create unique index cost_materials_cafe_name_idx
  on public.cost_materials (restaurant_id, lower(btrim(name)));

create table public.cost_recipe_lines (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants (id) on delete cascade,
  menu_item_id uuid not null references public.menu_items (id) on delete cascade,
  material_id uuid not null,
  -- Per serving. A null amount is saved as "missing" and the calculator says so.
  amount numeric(12, 3) check (amount > 0),
  amount_low numeric(12, 3) check (amount_low > 0),
  amount_high numeric(12, 3) check (amount_high > 0),
  unit text not null check (private.cost_unit_family(unit) is not null),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint cost_recipe_lines_material_fk foreign key (material_id, restaurant_id)
    references public.cost_materials (id, restaurant_id) on delete cascade,
  constraint cost_recipe_lines_one_per_material unique (menu_item_id, material_id),
  constraint cost_recipe_lines_low_le_amount check (amount_low is null or amount is null or amount_low <= amount),
  constraint cost_recipe_lines_amount_le_high check (amount_high is null or amount is null or amount <= amount_high),
  constraint cost_recipe_lines_low_le_high check (amount_low is null or amount_high is null or amount_low <= amount_high)
);

create index cost_recipe_lines_cafe_item_idx
  on public.cost_recipe_lines (restaurant_id, menu_item_id);
create index cost_recipe_lines_material_idx
  on public.cost_recipe_lines (material_id);

-- A recipe line's dish must belong to the same café, and its unit must match the material's family.
create or replace function private.cost_recipe_line_check()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  item_cafe uuid;
  material_unit text;
begin
  select restaurant_id into item_cafe from public.menu_items where id = new.menu_item_id;
  if item_cafe is distinct from new.restaurant_id then
    raise exception 'menu item belongs to another cafe' using errcode = '42501';
  end if;
  select price_unit into material_unit from public.cost_materials where id = new.material_id;
  if private.cost_unit_family(material_unit) is distinct from private.cost_unit_family(new.unit) then
    raise exception 'recipe unit does not match the material unit' using errcode = '23514';
  end if;
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function private.cost_recipe_line_check() from public;

create trigger cost_recipe_lines_check
  before insert or update on public.cost_recipe_lines
  for each row execute function private.cost_recipe_line_check();

-- Changing a material's unit family would orphan its recipe lines' units: refuse it while lines exist.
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

create trigger cost_materials_check
  before insert or update on public.cost_materials
  for each row execute function private.cost_material_check();

-- Access: the signed-in owner of the café only.
alter table public.cost_materials enable row level security;
alter table public.cost_recipe_lines enable row level security;

revoke all on public.cost_materials from anon;
revoke all on public.cost_recipe_lines from anon;
grant select, insert, update, delete on public.cost_materials to authenticated;
grant select, insert, update, delete on public.cost_recipe_lines to authenticated;

create policy cost_materials_owner on public.cost_materials
  for all to authenticated
  using (restaurant_id = (select private.current_restaurant_id()))
  with check (restaurant_id = (select private.current_restaurant_id()));

create policy cost_recipe_lines_owner on public.cost_recipe_lines
  for all to authenticated
  using (restaurant_id = (select private.current_restaurant_id()))
  with check (restaurant_id = (select private.current_restaurant_id()));

-- A request carrying a live till or waiter token (both are cashier_sessions rows) never sees
-- prices, even if an owner login is still remembered on the same till.
create policy cost_materials_not_staff on public.cost_materials as restrictive for all to anon, authenticated
  using ((select private.cashier_restaurant_id()) is null)
  with check ((select private.cashier_restaurant_id()) is null);

create policy cost_recipe_lines_not_staff on public.cost_recipe_lines as restrictive for all to anon, authenticated
  using ((select private.cashier_restaurant_id()) is null)
  with check ((select private.cashier_restaurant_id()) is null);

-- Café moves and full backups list every table that holds café data and stop on one they don't
-- know. v1 leaves the cost tables out of moves and backups on purpose: adding them to
-- private.cafe_move_tables() would make every full backup taken before this migration fail to
-- restore ("Backup table inventory mismatch"). Mark them reviewed; a move does not carry them.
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
