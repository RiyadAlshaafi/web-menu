-- Material stock (plan 014): each material can keep how much is in stock, in its own price unit
-- (kg, L, pieces). Null (the default) = not tracked. Purchases add what was received; every dish
-- sold takes its recipe amount × qty × (1 + the material's loss %) out; the owner counts what is
-- really there with count_material_stock, and the difference is kept so a loss % can be learned.
-- Stock may go below 0: the till keeps selling (recipe amounts are estimates) and the owner's
-- next count puts it right. Owner-only, like the other cost tables: cashier and waiter sessions
-- never read it. Every change is one row in cost_stock_moves.
--
-- Split bills: settle_part lowers a line's qty and inserts a copy for the part. The lowered qty
-- gives its materials back and the copy takes them again, so nothing is taken twice.
-- Stays out of café moves and full backups, like the other cost tables (owner's choice).
-- Undo with supabase/rollbacks/20261220120000_material_stock.down.sql.

-- ------------------------------------------------------------------ units

-- How many base units (g, ml, pieces) one unit is. Units of different families never convert.
create or replace function private.cost_unit_base(p_unit text)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select case p_unit
    when 'g' then 1
    when 'kg' then 1000
    when 'ml' then 1
    when 'l' then 1000
    when 'pc' then 1
  end::numeric;
$$;

revoke all on function private.cost_unit_base(text) from public;

-- ------------------------------------------------------------------ materials

alter table public.cost_materials
  add column if not exists stock_qty numeric(16, 4)
    constraint cost_materials_stock_qty_check check (stock_qty is null or stock_qty between -1000000000 and 1000000000),
  -- Lost while working (spills, test shots, trimming), as a % of the recipe amount.
  add column if not exists loss_percent numeric(5, 2) not null default 0
    constraint cost_materials_loss_percent_check check (loss_percent between 0 and 100),
  -- Show "low" at or below this amount. Null = low only at 0 or below.
  add column if not exists low_at numeric(16, 4)
    constraint cost_materials_low_at_check check (low_at is null or low_at between 0 and 1000000000);

-- Only the stock functions below change stock_qty. A till or the owner saving an older copy of a
-- material (an upsert) keeps today's amount; a new material starts untracked.
create or replace function private.cost_material_keep_stock()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user in ('anon', 'authenticated') then
    if tg_op = 'INSERT' then
      new.stock_qty := null;
    else
      new.stock_qty := old.stock_qty;
    end if;
  end if;
  return new;
end;
$$;

revoke all on function private.cost_material_keep_stock() from public;

create trigger cost_materials_keep_stock
  before insert or update on public.cost_materials
  for each row execute function private.cost_material_keep_stock();

-- ------------------------------------------------------------------ moves

create table public.cost_stock_moves (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants (id) on delete cascade,
  material_id uuid not null,
  -- sale: a dish sold; split: part of a line moved to a split bill (gives back);
  -- purchase: received, or a purchase corrected; count: the owner counted.
  kind text not null check (kind in ('sale', 'split', 'purchase', 'count')),
  -- Signed, in the material's price unit.
  change numeric(16, 4) not null,
  stock_after numeric(16, 4),
  order_line_id uuid,
  purchase_id uuid,
  -- For a count: what the app expected (null = tracking started) and what was counted.
  expected numeric(16, 4),
  counted numeric(16, 4),
  created_at timestamptz not null default clock_timestamp(),
  constraint cost_stock_moves_material_fk foreign key (material_id, restaurant_id)
    references public.cost_materials (id, restaurant_id) on delete cascade
);

create index cost_stock_moves_material_idx on public.cost_stock_moves (material_id, created_at);
create index cost_stock_moves_cafe_idx on public.cost_stock_moves (restaurant_id, created_at);
-- A sold line takes each material once, however often it is retried.
create unique index cost_stock_moves_one_sale_idx
  on public.cost_stock_moves (order_line_id, material_id) where kind = 'sale';
create index cost_stock_moves_purchase_idx on public.cost_stock_moves (purchase_id) where purchase_id is not null;

alter table public.cost_stock_moves enable row level security;
revoke all on public.cost_stock_moves from anon, authenticated;
grant select on public.cost_stock_moves to authenticated;

create policy cost_stock_moves_owner on public.cost_stock_moves
  for select to authenticated
  using (restaurant_id = (select private.current_restaurant_id()));

create policy cost_stock_moves_not_staff on public.cost_stock_moves as restrictive for all to anon, authenticated
  using ((select private.cashier_restaurant_id()) is null)
  with check ((select private.cashier_restaurant_id()) is null);

-- ------------------------------------------------------------------ sales

-- Takes (p_sign = -1) or gives back (p_sign = 1) the materials of p_qty of a dish.
create or replace function private.move_line_materials(
  p_line_id uuid, p_restaurant_id uuid, p_menu_item_id uuid, p_qty integer, p_kind text, p_sign integer
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
  used numeric;
  move_id uuid;
  stock_now numeric;
begin
  for r in
    select m.id as material_id, m.price_unit, m.loss_percent, l.unit,
           coalesce(l.amount, (l.amount_low + l.amount_high) / 2, l.amount_low, l.amount_high) as amount
    from public.cost_recipe_lines l
    join public.cost_materials m on m.id = l.material_id and m.restaurant_id = l.restaurant_id
    where l.menu_item_id = p_menu_item_id and l.restaurant_id = p_restaurant_id
      and m.stock_qty is not null
    order by m.id
    for update of m
  loop
    continue when r.amount is null;
    used := round(
      r.amount * private.cost_unit_base(r.unit) / private.cost_unit_base(r.price_unit)
        * p_qty * (1 + r.loss_percent / 100),
      4);
    continue when used is null or used <= 0;
    move_id := null;
    insert into public.cost_stock_moves (restaurant_id, material_id, kind, change, order_line_id)
    values (p_restaurant_id, r.material_id, p_kind, p_sign * used, p_line_id)
    on conflict (order_line_id, material_id) where kind = 'sale' do nothing
    returning id into move_id;
    continue when move_id is null;
    update public.cost_materials
      set stock_qty = least(greatest(stock_qty + p_sign * used, -1000000000), 1000000000)
      where id = r.material_id
      returning stock_qty into stock_now;
    update public.cost_stock_moves set stock_after = stock_now where id = move_id;
  end loop;
end;
$$;

revoke all on function private.move_line_materials(uuid, uuid, uuid, integer, text, integer) from public, anon, authenticated;

-- Runs as the owner: a cashier's or guest's order takes materials, though they cannot read them.
create or replace function private.take_material_stock()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.menu_item_id is null then
    return null;
  end if;
  if tg_op = 'INSERT' then
    if coalesce(new.qty, 0) > 0 then
      perform private.move_line_materials(new.id, new.restaurant_id, new.menu_item_id, new.qty, 'sale', -1);
    end if;
  elsif new.menu_item_id is not distinct from old.menu_item_id and coalesce(new.qty, 0) < coalesce(old.qty, 0) then
    perform private.move_line_materials(new.id, new.restaurant_id, new.menu_item_id,
                                        old.qty - greatest(coalesce(new.qty, 0), 0), 'split', 1);
  end if;
  return null;
end;
$$;

revoke all on function private.take_material_stock() from public, anon, authenticated;

create trigger take_material_stock after insert or update of qty on public.order_lines
  for each row execute function private.take_material_stock();

-- ------------------------------------------------------------------ purchases

-- What a purchase received, in its material's price unit.
create or replace function private.cost_purchase_received(
  p_pack_count numeric, p_pack_size numeric, p_pack_unit text, p_price_unit text
)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select round(p_pack_count * p_pack_size * private.cost_unit_base(p_pack_unit) / private.cost_unit_base(p_price_unit), 4);
$$;

revoke all on function private.cost_purchase_received(numeric, numeric, text, text) from public;

-- A purchase adds to a tracked material's stock. Correcting or deleting it changes the stock by
-- the difference, unless the owner has counted since (the count already says what is there).
create or replace function private.cost_purchase_stock()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  mat public.cost_materials%rowtype;
  first_added timestamptz;
  already numeric;
  target numeric;
  delta numeric;
begin
  -- Forget the old row first: deleted, or moved to another material.
  if tg_op = 'DELETE' or (tg_op = 'UPDATE' and new.material_id is distinct from old.material_id) then
    select * into mat from public.cost_materials where id = old.material_id for update;
    if found and mat.stock_qty is not null then
      select min(created_at), coalesce(sum(change), 0) into first_added, already
      from public.cost_stock_moves where purchase_id = old.id and material_id = old.material_id and kind = 'purchase';
      if first_added is not null and already <> 0 and not exists (
        select 1 from public.cost_stock_moves
        where material_id = old.material_id and kind = 'count' and created_at > first_added
      ) then
        update public.cost_materials set stock_qty = stock_qty - already where id = mat.id returning * into mat;
        insert into public.cost_stock_moves (restaurant_id, material_id, kind, change, stock_after, purchase_id)
        values (mat.restaurant_id, mat.id, 'purchase', -already, mat.stock_qty, old.id);
      end if;
    end if;
    if tg_op = 'DELETE' then
      return null;
    end if;
  end if;

  select * into mat from public.cost_materials where id = new.material_id for update;
  if not found or mat.stock_qty is null then
    return null;
  end if;
  target := private.cost_purchase_received(new.pack_count, new.pack_size, new.pack_unit, mat.price_unit);
  select min(created_at), coalesce(sum(change), 0) into first_added, already
  from public.cost_stock_moves where purchase_id = new.id and material_id = new.material_id and kind = 'purchase';
  if tg_op = 'UPDATE' and new.material_id is not distinct from old.material_id then
    -- Only a purchase that was added to the stock is corrected, and not after a later count.
    if first_added is null or exists (
      select 1 from public.cost_stock_moves
      where material_id = new.material_id and kind = 'count' and created_at > first_added
    ) then
      return null;
    end if;
  end if;
  delta := target - already;
  if delta = 0 then
    return null;
  end if;
  update public.cost_materials
    set stock_qty = least(greatest(stock_qty + delta, -1000000000), 1000000000)
    where id = mat.id returning * into mat;
  insert into public.cost_stock_moves (restaurant_id, material_id, kind, change, stock_after, purchase_id)
  values (mat.restaurant_id, mat.id, 'purchase', delta, mat.stock_qty, new.id);
  return null;
end;
$$;

revoke all on function private.cost_purchase_stock() from public, anon, authenticated;

create trigger cost_purchases_stock after insert or update or delete on public.cost_purchases
  for each row execute function private.cost_purchase_stock();

-- ------------------------------------------------------------------ counts

-- The owner says how much of a material is really there. Null stops tracking it. Returns what
-- the app expected and the difference (counted − expected; negative = lost).
create or replace function public.count_material_stock(p_material_id uuid, p_counted numeric)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := private.current_restaurant_id();
  mat public.cost_materials%rowtype;
  counted numeric := round(p_counted, 4);
begin
  if actor is null or private.cashier_restaurant_id() is not null then
    return jsonb_build_object('ok', false, 'error', 'not allowed');
  end if;
  if counted is not null and (counted < 0 or counted > 1000000000) then
    return jsonb_build_object('ok', false, 'error', 'bad amount');
  end if;
  select * into mat from public.cost_materials where id = p_material_id and restaurant_id = actor for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'not found');
  end if;
  if counted is null then
    update public.cost_materials set stock_qty = null where id = mat.id;
    return jsonb_build_object('ok', true, 'expected', mat.stock_qty, 'counted', null, 'difference', null);
  end if;
  update public.cost_materials set stock_qty = counted where id = mat.id;
  insert into public.cost_stock_moves (restaurant_id, material_id, kind, change, stock_after, expected, counted)
  values (actor, mat.id, 'count', counted - coalesce(mat.stock_qty, 0), counted, mat.stock_qty, counted);
  return jsonb_build_object(
    'ok', true,
    'expected', mat.stock_qty,
    'counted', counted,
    'difference', case when mat.stock_qty is null then null else counted - mat.stock_qty end
  );
end;
$$;

revoke all on function public.count_material_stock(uuid, numeric) from public, anon;
grant execute on function public.count_material_stock(uuid, numeric) to authenticated;

-- ------------------------------------------------------------------ moves and backups

-- Café moves and full backups list every table that holds café data; stock moves stay out, like
-- the other cost tables (20261203120000_material_costs.sql says why).
create or replace function private.cafe_move_inventory() returns void
language plpgsql set search_path='' as $$
declare unexpected text;
begin
 select string_agg(c.table_schema||'.'||c.table_name,',') into unexpected
 from information_schema.columns c
 where c.table_schema in ('public','private') and c.column_name='restaurant_id'
 and not (c.table_schema='public' and c.table_name=any(private.cafe_move_tables()||array['profiles','restaurant_setup','cashier_sessions','cashier_presence','table_claims','cost_materials','cost_recipe_lines','cost_purchases','cost_fixed_costs','cost_settings','cost_stock_moves']))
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
