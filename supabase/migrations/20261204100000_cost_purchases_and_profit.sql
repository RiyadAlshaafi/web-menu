-- Profit report: every purchase of a material is kept with its date (prices change over the
-- year), monthly costs paid outside the till (rent, electricity, wages, Tawla, other), which
-- till expense types count as business costs, and dishes sold split into price periods.
-- Owner-only, like 20261203120000_material_costs.sql: cashier and waiter sessions never read
-- or write any of it.
--
-- The single "last purchase" on cost_materials becomes the first row of cost_purchases, dated
-- the day the material was added, and its columns go away.
-- Ids are made by the app (UUID v4) and written with upsert, so a retried save never makes a
-- second row. Undo with supabase/rollbacks/20261204100000_cost_purchases_and_profit.down.sql.

-- ------------------------------------------------------------------ purchases

create table public.cost_purchases (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants (id) on delete cascade,
  material_id uuid not null,
  -- The Tripoli day the material was bought. A sale uses the last purchase on or before its day.
  purchased_on date not null,
  pack_count numeric(12, 3) not null check (pack_count > 0),
  pack_size numeric(12, 3) not null check (pack_size > 0),
  pack_unit text not null check (private.cost_unit_family(pack_unit) is not null),
  total_paid numeric(12, 3) not null check (total_paid >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint cost_purchases_material_fk foreign key (material_id, restaurant_id)
    references public.cost_materials (id, restaurant_id) on delete cascade
);

create index cost_purchases_material_day_idx on public.cost_purchases (material_id, purchased_on);
create index cost_purchases_cafe_idx on public.cost_purchases (restaurant_id);

-- A purchase is in the material's unit family: kilos for a gram-priced material, never litres.
create or replace function private.cost_purchase_check()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  material_unit text;
begin
  select price_unit into material_unit from public.cost_materials where id = new.material_id;
  if private.cost_unit_family(material_unit) is distinct from private.cost_unit_family(new.pack_unit) then
    raise exception 'purchase unit does not match the material unit' using errcode = '23514';
  end if;
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function private.cost_purchase_check() from public;

create trigger cost_purchases_check
  before insert or update on public.cost_purchases
  for each row execute function private.cost_purchase_check();

-- The material's last purchase becomes its first dated purchase.
insert into public.cost_purchases (restaurant_id, material_id, purchased_on, pack_count, pack_size, pack_unit, total_paid, created_at)
select restaurant_id, id, (created_at at time zone 'Africa/Tripoli')::date, pack_count, pack_size, pack_unit, total_paid, created_at
from public.cost_materials
where pack_count is not null and pack_size is not null and pack_unit is not null and total_paid is not null;

alter table public.cost_materials
  drop constraint if exists cost_materials_purchase_all_or_none,
  drop constraint if exists cost_materials_pack_same_family,
  drop column if exists pack_count,
  drop column if exists pack_size,
  drop column if exists pack_unit,
  drop column if exists total_paid;

-- A material with recipe lines or purchases keeps its unit family (weight, volume or pieces).
create or replace function private.cost_material_check()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE'
    and private.cost_unit_family(new.price_unit) is distinct from private.cost_unit_family(old.price_unit)
    and (exists (select 1 from public.cost_recipe_lines l where l.material_id = new.id)
      or exists (select 1 from public.cost_purchases p where p.material_id = new.id)) then
    raise exception 'material is used in recipes or purchases; its unit type cannot change' using errcode = '23514';
  end if;
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function private.cost_material_check() from public;

-- ------------------------------------------------------------------ monthly costs

-- A cost paid every month outside the till. A change of amount ends the old row the month
-- before and starts a new one, so past months keep what was paid then.
create table public.cost_fixed_costs (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 80),
  kind text not null default 'other' check (kind in ('rent', 'electricity', 'wages', 'tawla', 'other')),
  monthly_amount numeric(12, 3) not null check (monthly_amount >= 0),
  -- First and last month it is paid (the 1st of each); no last month = still paid.
  starts_on date not null check (extract(day from starts_on) = 1),
  ends_on date check (ends_on is null or (extract(day from ends_on) = 1 and ends_on >= starts_on)),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index cost_fixed_costs_cafe_idx on public.cost_fixed_costs (restaurant_id);

create or replace function private.cost_touch()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function private.cost_touch() from public;

create trigger cost_fixed_costs_touch
  before insert or update on public.cost_fixed_costs
  for each row execute function private.cost_touch();

-- ------------------------------------------------------------------ settings

-- Till expense types left out of the profit report (keys as admin_sales_report's type_key:
-- an expense category id, or 'cafe' / 'withdrawal' for old rows). No row: the app leaves out
-- cash withdrawals only.
create table public.cost_settings (
  restaurant_id uuid primary key references public.restaurants (id) on delete cascade,
  excluded_expense_keys text[] not null default '{}' check (cardinality(excluded_expense_keys) <= 200),
  updated_at timestamptz not null default now()
);

create trigger cost_settings_touch
  before insert or update on public.cost_settings
  for each row execute function private.cost_touch();

-- ------------------------------------------------------------------ access

alter table public.cost_purchases enable row level security;
alter table public.cost_fixed_costs enable row level security;
alter table public.cost_settings enable row level security;

revoke all on public.cost_purchases from anon;
revoke all on public.cost_fixed_costs from anon;
revoke all on public.cost_settings from anon;
grant select, insert, update, delete on public.cost_purchases to authenticated;
grant select, insert, update, delete on public.cost_fixed_costs to authenticated;
grant select, insert, update, delete on public.cost_settings to authenticated;

create policy cost_purchases_owner on public.cost_purchases
  for all to authenticated
  using (restaurant_id = (select private.current_restaurant_id()))
  with check (restaurant_id = (select private.current_restaurant_id()));

create policy cost_fixed_costs_owner on public.cost_fixed_costs
  for all to authenticated
  using (restaurant_id = (select private.current_restaurant_id()))
  with check (restaurant_id = (select private.current_restaurant_id()));

create policy cost_settings_owner on public.cost_settings
  for all to authenticated
  using (restaurant_id = (select private.current_restaurant_id()))
  with check (restaurant_id = (select private.current_restaurant_id()));

-- A request carrying a live till or waiter token never sees costs, even with an owner login.
create policy cost_purchases_not_staff on public.cost_purchases as restrictive for all to anon, authenticated
  using ((select private.cashier_restaurant_id()) is null)
  with check ((select private.cashier_restaurant_id()) is null);

create policy cost_fixed_costs_not_staff on public.cost_fixed_costs as restrictive for all to anon, authenticated
  using ((select private.cashier_restaurant_id()) is null)
  with check ((select private.cashier_restaurant_id()) is null);

create policy cost_settings_not_staff on public.cost_settings as restrictive for all to anon, authenticated
  using ((select private.cashier_restaurant_id()) is null)
  with check ((select private.cashier_restaurant_id()) is null);

-- ------------------------------------------------------------------ dishes sold per price period

-- Dishes sold from p_from to p_to (Tripoli days, both included), split into periods that start
-- on p_from and on each day of p_breaks inside the range (month starts and purchase days, so a
-- material has one price in each period). An order has one payment and counts on its Tripoli
-- day; a dish given back counts against that payment's period. The same rules as
-- admin_dish_sales otherwise.
create or replace function public.admin_dish_sales_periods(p_from date, p_to date, p_breaks date[])
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_rid uuid := private.current_restaurant_id();
  v_start timestamptz;
  v_end timestamptz;
begin
  if v_rid is null then
    return jsonb_build_object('ok', false, 'error', 'not allowed');
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 366
    or coalesce(cardinality(p_breaks), 0) > 400 then
    return jsonb_build_object('ok', false, 'error', 'bad range');
  end if;
  v_start := p_from::timestamp at time zone 'Africa/Tripoli';
  v_end := (p_to + 1)::timestamp at time zone 'Africa/Tripoli';

  return (
    with starts as (
      select p_from as day
      union
      select b from unnest(coalesce(p_breaks, '{}'::date[])) b where b > p_from and b <= p_to
    ),
    periods as (
      select day as starts_on, coalesce(lead(day) over (order by day) - 1, p_to) as ends_on
      from starts
    ),
    sold as (
      select p.order_id, (p.paid_at at time zone 'Africa/Tripoli')::date as day
      from public.payments p
      where p.restaurant_id = v_rid and p.voided_at is null and p.paid_at >= v_start and p.paid_at < v_end
    ),
    sold_lines as (
      select s.day, l.menu_item_id, l.name, l.qty, l.qty * l.unit_price as total
      from public.order_lines l
      join sold s on s.order_id = l.order_id
      where l.restaurant_id = v_rid
      union all
      select (p.paid_at at time zone 'Africa/Tripoli')::date, (r->>'menu_item_id')::uuid, r->>'name',
             -(r->>'qty')::int, -(r->>'amount')::numeric
      from public.payments p
      cross join lateral jsonb_array_elements(p.refunds) r
      where p.restaurant_id = v_rid and p.voided_at is null and p.paid_at >= v_start and p.paid_at < v_end
    ),
    dishes as (
      select pr.starts_on, sl.menu_item_id, max(sl.name) as name, sum(sl.qty) as qty, sum(sl.total) as total
      from sold_lines sl
      join periods pr on sl.day between pr.starts_on and pr.ends_on
      group by pr.starts_on, sl.menu_item_id, case when sl.menu_item_id is null then sl.name end
      having sum(sl.qty) > 0
    )
    select jsonb_build_object(
      'ok', true,
      'periods', coalesce((
        select jsonb_agg(jsonb_build_object(
          'from', pr.starts_on,
          'to', pr.ends_on,
          'dishes', coalesce((
            select jsonb_agg(jsonb_build_object('id', d.menu_item_id, 'name', d.name, 'qty', d.qty, 'total', d.total)
                             order by d.qty desc, d.total desc)
            from dishes d
            where d.starts_on = pr.starts_on
          ), '[]'::jsonb)
        ) order by pr.starts_on)
        from periods pr
      ), '[]'::jsonb)
    )
  );
end;
$$;

revoke all on function public.admin_dish_sales_periods(date, date, date[]) from public, anon;
grant execute on function public.admin_dish_sales_periods(date, date, date[]) to authenticated;

-- ------------------------------------------------------------------ café moves

-- Like the v1 cost tables, these are left out of café moves and full backups on purpose
-- (adding them to private.cafe_move_tables() would break restoring older backups): mark them
-- reviewed.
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
