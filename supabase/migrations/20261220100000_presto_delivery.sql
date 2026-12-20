-- Presto delivery sales.
--
-- Presto (a delivery app) takes a cut of every sale, so cafes sell on it at their own prices.
-- 1. Dishes get a Presto price (menu_items.presto_price; empty = the normal price, no discount).
-- 2. The cafe turns Presto on and sets the cut (restaurants.presto_enabled, presto_rate).
-- 3. A Presto sale is a takeout order with orders.channel = 'presto'. The line trigger prices it
--    from presto_price, so a till never sends its own prices.
-- 4. It is paid with the cafe's "Presto" payment type, made on the first Presto sale and left
--    disabled so no cashier picks it for a normal sale. Not cash: it stays out of the drawer.
-- 5. The sale keeps the cut it was sold at (payments.presto_rate), so a later change of the %
--    leaves old sales as they were. Commission = what was paid, less refunds, times the rate.
-- quick_takeout_receipt and sync_offline_takeout take p_channel (default null: a normal takeout),
-- so older tills keep calling them as before.

-- ------------------------------------------------------------------ columns
alter table public.menu_items add column if not exists presto_price numeric;
alter table public.menu_items drop constraint if exists menu_items_presto_price_check;
alter table public.menu_items add constraint menu_items_presto_price_check
  check (presto_price is null or presto_price >= 0);

alter table public.restaurants add column if not exists presto_enabled boolean not null default false;
alter table public.restaurants add column if not exists presto_rate numeric not null default 0;
-- A plain id, no foreign key: a link from restaurants to a cafe's own table would stop cafe moves
-- (cafe_move_inventory). presto_payment_type checks the type is still the cafe's before using it.
alter table public.restaurants add column if not exists presto_payment_type_id uuid;
alter table public.restaurants drop constraint if exists restaurants_presto_rate_check;
alter table public.restaurants add constraint restaurants_presto_rate_check
  check (presto_rate >= 0 and presto_rate < 1);

alter table public.orders add column if not exists channel text;
alter table public.orders drop constraint if exists orders_channel_check;
alter table public.orders add constraint orders_channel_check check (channel is null or channel = 'presto');

alter table public.payments add column if not exists presto_rate numeric;
alter table public.payments drop constraint if exists payments_presto_rate_check;
alter table public.payments add constraint payments_presto_rate_check
  check (presto_rate is null or (presto_rate >= 0 and presto_rate < 1));

-- ------------------------------------------------------------------ the Presto payment type
-- The cafe's Presto payment type, made the first time it is needed. A type the owner already
-- named "Presto" (two types can't share a name) is taken over and switched off instead.
create or replace function private.presto_payment_type(p_rid uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  tid uuid;
begin
  select presto_payment_type_id into tid from public.restaurants where id = p_rid for update;
  if tid is not null and exists (select 1 from public.payment_types where id = tid and restaurant_id = p_rid) then
    return tid;
  end if;
  select id into tid from public.payment_types
  where restaurant_id = p_rid and not archived and lower(btrim(name_en)) = 'presto'
  order by created_at limit 1;
  if tid is not null then
    update public.payment_types set enabled = false where id = tid;
  else
    insert into public.payment_types (restaurant_id, name_en, name_ar, enabled, sort_order)
    values (p_rid, 'Presto', 'بريستو', false, 900)
    returning id into tid;
  end if;
  update public.restaurants set presto_payment_type_id = tid where id = p_rid;
  return tid;
end;
$$;
revoke all on function private.presto_payment_type(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ line prices
-- As in 20261019120000_offline_sync_trust_server.sql, plus the Presto price on a Presto order.
create or replace function private.stamp_order_line()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  item public.menu_items%rowtype;
  parent public.orders%rowtype;
  extra numeric;
begin
  select * into parent from public.orders where id = new.order_id;
  if not found then
    raise exception 'order not found';
  end if;
  new.restaurant_id := parent.restaurant_id;
  if current_setting('app.offline_sync', true) = 'on' then
    if new.menu_item_id is not null then
      select * into item from public.menu_items where id = new.menu_item_id;
      if not found then
        new.menu_item_id := null;
      elsif item.restaurant_id <> parent.restaurant_id then
        raise exception 'menu item is not on this restaurant menu';
      end if;
    end if;
    if new.menu_item_id is null then
      -- The dish is gone from the menu: keep the till's snapshot, checking only its shape and size.
      if jsonb_typeof(new.choices) is distinct from 'array' or jsonb_array_length(new.choices) > 40 then
        new.choices := '[]'::jsonb;
      end if;
      new.list_unit_price := coalesce(new.list_unit_price, new.unit_price);
      return new;
    end if;
    -- A dish still on the menu is priced below, exactly like an online sale.
  end if;
  if new.menu_item_id is null then
    if private.is_guest() and current_setting('dev.import', true) is distinct from 'on' then
      raise exception 'guests can only order items from the menu';
    end if;
    new.choices := '[]'::jsonb;
    new.list_unit_price := coalesce(new.list_unit_price, new.unit_price);
    return new;
  end if;
  select * into item from public.menu_items where id = new.menu_item_id;
  if not found or item.restaurant_id <> parent.restaurant_id then
    raise exception 'menu item is not on this restaurant menu';
  end if;
  new.name := coalesce(nullif(item.name_en, ''), item.name_it);
  new.choices := private.dish_choices(item.options, null, new.choices);
  extra := private.choices_extra(new.choices);
  if parent.channel = 'presto' then
    -- Presto has its own price and no dish discount.
    new.list_unit_price := coalesce(item.presto_price, item.price) + extra;
    new.unit_price := new.list_unit_price;
    return new;
  end if;
  new.list_unit_price := item.price + extra;
  new.unit_price := private.menu_sale_price(item.id) + extra;
  return new;
end;
$$;

-- ------------------------------------------------------------------ online takeout
-- As in 20261203100000_shared_receipt_sequence.sql, plus p_channel.
drop function if exists public.quick_takeout_receipt(jsonb, uuid, uuid, uuid);

CREATE OR REPLACE FUNCTION public.quick_takeout_receipt(
  p_lines jsonb,
  p_payment_type_id uuid DEFAULT NULL::uuid,
  p_client_id uuid DEFAULT NULL::uuid,
  p_reissue_of uuid DEFAULT NULL::uuid,
  p_channel text DEFAULT NULL::text
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  rid uuid := private.cashier_restaurant_id();
  admin_rid uuid := private.current_restaurant_id();
  actor uuid := coalesce(rid, admin_rid);
  ord public.orders%rowtype;
  src public.payments%rowtype;
  src_order public.orders%rowtype;
  done public.payments%rowtype;
  due numeric;
  shift public.shifts%rowtype;
  cid uuid;
  type_id uuid;
  yymm text;
  today text := to_char(now() at time zone 'Africa/Tripoli', 'YYMMDD');
  shift_n integer;
  month_n integer;
  shift_label text;
  month_label text;
  assigned jsonb;
  line_count integer := 0;
  channel text := case when p_channel = 'presto' then 'presto' end;
  rate numeric;
  presto_on boolean;
begin
  perform private.require_till();
  if actor is null then
    return jsonb_build_object('ok', false, 'error', 'sign in as a cashier first');
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then
    return jsonb_build_object('ok', false, 'error', 'cart is empty');
  end if;
  -- A retry of a sale whose reply was lost returns the first sale instead of charging twice.
  if p_client_id is not null then
    perform pg_advisory_xact_lock(hashtext('offline_upload:' || p_client_id::text));
    select * into done from public.payments where client_id = p_client_id and restaurant_id = actor;
    if found then
      return jsonb_build_object('ok', true, 'duplicate', true, 'order_id', done.order_id, 'total_due', done.total_due,
        'year_month', done.year_month, 'shift_order_number', done.shift_order_number,
        'monthly_order_number', done.monthly_order_number);
    end if;
  end if;
  if channel = 'presto' then
    select presto_enabled, presto_rate into presto_on, rate from public.restaurants where id = actor;
    if not coalesce(presto_on, false) then
      return jsonb_build_object('ok', false, 'error', 'presto is off');
    end if;
    if p_reissue_of is not null then
      return jsonb_build_object('ok', false, 'error', 'cannot reissue');
    end if;
  end if;
  -- Re-ringing a sale voided today keeps its order number.
  if p_reissue_of is not null then
    select * into src from public.payments
    where (id = p_reissue_of or client_id = p_reissue_of) and restaurant_id = actor
    for update;
    if not found or src.voided_at is null or src.presto_rate is not null then
      return jsonb_build_object('ok', false, 'error', 'cannot reissue');
    end if;
    if exists (select 1 from public.payments where reissue_of = src.id) then
      return jsonb_build_object('ok', false, 'error', 'already reissued');
    end if;
    select * into src_order from public.orders where id = src.order_id;
    if src_order.shift_order_number is null or src_order.number_day is distinct from today then
      return jsonb_build_object('ok', false, 'error', 'cannot reissue');
    end if;
  end if;
  if channel = 'presto' then
    type_id := private.presto_payment_type(actor);
  else
    type_id := p_payment_type_id;
    if type_id is not null and not exists (select 1 from public.payment_types where id = type_id and restaurant_id = actor) then
      type_id := null;
    end if;
  end if;
  insert into public.orders (restaurant_id, table_id, status, service_type, payment_type_id, client_id,
                             year_month, shift_order_number, number_day, channel)
  values (actor, null, 'served', 'takeout', type_id, p_client_id,
          src_order.year_month, src_order.shift_order_number, src_order.number_day, channel)
  returning * into ord;
  insert into public.order_lines (order_id, restaurant_id, menu_item_id, name, qty, unit_price, round, choices)
  select ord.id, actor, item.id, coalesce(nullif(item.name_en, ''), item.name_it), x.qty, 0, 1,
         private.dish_choices(item.options, x."on", null)
  from jsonb_to_recordset(p_lines) as x(menu_item_id uuid, qty integer, "on" jsonb)
  join public.menu_items item on item.id = x.menu_item_id
  where item.restaurant_id = actor and item.available and not item.sold_out and x.qty > 0;
  get diagnostics line_count = row_count;
  if line_count = 0 then
    delete from public.orders where id = ord.id;
    return jsonb_build_object('ok', false, 'error', 'cart is empty');
  end if;
  select round(coalesce(sum(qty * unit_price), 0), 2) into due from public.order_lines where order_id = ord.id;
  cid := coalesce(
    (select cashier_id from public.cashier_sessions s
      where s.token_hash = encode(extensions.digest(coalesce(private.header('x-cashier-token'), ''), 'sha256'), 'hex')
        and s.expires_at > now()
      limit 1),
    (select id from public.cashiers where restaurant_id = actor order by created_at limit 1)
  );
  if cid is null then
    delete from public.order_lines where order_id = ord.id;
    delete from public.orders where id = ord.id;
    return jsonb_build_object('ok', false, 'error', 'sign in as a cashier first');
  end if;
  select * into shift from public.shifts
  where cashier_id = cid and restaurant_id = actor and closed_at is null
  order by opened_at desc limit 1;
  if not found then
    insert into public.shifts (restaurant_id, cashier_id, opening_cash) values (actor, cid, 0) returning * into shift;
  end if;
  -- Keeps a re-rung order's number (it is today's); otherwise takes the next one.
  assigned := public.assign_shift_order_number(ord.id);
  if coalesce(assigned->>'ok', 'false') <> 'true' then
    return assigned;
  end if;
  select * into ord from public.orders where id = ord.id;
  yymm := to_char(now() at time zone 'Africa/Tripoli', 'YYMM');
  shift_n := ord.shift_order_number;
  shift_label := coalesce(ord.year_month, yymm)
    || case when length(shift_n::text) >= 3 then shift_n::text else lpad(shift_n::text, 3, '0') end;
  insert into public.order_number_counters as counters (restaurant_id, scope, last_value)
  values (actor, 'month:' || yymm, 1)
  on conflict (restaurant_id, scope) do update set last_value = counters.last_value + 1
  returning last_value into month_n;
  month_label := yymm || case when length(month_n::text) >= 3 then month_n::text else lpad(month_n::text, 3, '0') end;
  insert into public.payments (
    restaurant_id, order_id, table_id, total_due, cash_received, change_due, cashier_id, shift_id, payment_type_id,
    year_month, shift_order_number, monthly_order_number, shift_display_number, monthly_display_number,
    client_id, reissue_of, presto_rate
  ) values (
    actor, ord.id, null, due, due, 0, cid, shift.id, type_id, yymm, shift_n, month_n, shift_label, month_label,
    p_client_id, src.id, case when channel = 'presto' then coalesce(rate, 0) end
  );
  update public.orders set status = 'paid', payment_type_id = type_id, service_type = 'takeout' where id = ord.id;
  update public.shifts set cash_sales = cash_sales + due, transaction_count = transaction_count + 1 where id = shift.id;
  return jsonb_build_object('ok', true, 'order_id', ord.id, 'total_due', due, 'year_month', yymm,
    'shift_order_number', shift_n, 'monthly_order_number', month_n);
end;
$function$
;

revoke all on function public.quick_takeout_receipt(jsonb, uuid, uuid, uuid, text) from public;
grant execute on function public.quick_takeout_receipt(jsonb, uuid, uuid, uuid, text) to anon, authenticated;

-- ------------------------------------------------------------------ offline takeout upload
-- As in 20261028100000_waiter_devices.sql, plus p_channel. A Presto sale made offline uploads
-- even if Presto was turned off since: the sale happened. It takes the cafe's rate now. A cafe
-- that never used Presto refuses one.
drop function if exists public.sync_offline_takeout(uuid, uuid, uuid, jsonb, uuid, timestamptz, text, integer, text, integer);

CREATE OR REPLACE FUNCTION public.sync_offline_takeout(
  p_client_id uuid,
  p_cashier_id uuid,
  p_shift_id uuid,
  p_lines jsonb,
  p_payment_type_id uuid,
  p_paid_at timestamp with time zone,
  p_year_month text,
  p_monthly_no integer,
  p_day_key text,
  p_day_no integer,
  p_channel text DEFAULT NULL::text
)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  rid uuid := private.cashier_restaurant_id();
  cid uuid := private.session_cashier_id();
  ord public.orders%rowtype;
  shift public.shifts%rowtype;
  due numeric := 0;
  type_id uuid := p_payment_type_id;
  line_count integer := 0;
  reserved_at timestamptz;
  paid_at timestamptz;
  m_label text;
  d_label text;
  channel text := case when p_channel = 'presto' then 'presto' end;
  rate numeric;
begin
  perform private.require_till();
  if rid is null or cid is null then
    return jsonb_build_object('ok', false, 'error', 'session expired, sign in again');
  end if;
  -- A retry that overlaps a slow first upload waits here, then sees the first one as a duplicate.
  perform pg_advisory_xact_lock(hashtext('offline_upload:' || p_client_id::text));
  if exists (select 1 from public.payments where client_id = p_client_id and restaurant_id = rid) then
    return jsonb_build_object('ok', true, 'duplicate', true);
  end if;
  if p_cashier_id is distinct from cid then
    return jsonb_build_object('ok', false, 'error', 'offline work belongs to another cashier');
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then
    return jsonb_build_object('ok', false, 'error', 'cart is empty');
  end if;
  select min(b.created_at) into reserved_at
  from public.receipt_blocks b
  where b.restaurant_id = rid and b.year_month = p_year_month
    and p_monthly_no between b.first_no and b.last_no;
  if reserved_at is null then
    return jsonb_build_object('ok', false, 'error', 'receipt number was not reserved');
  end if;
  if p_day_no is not null and not exists (
    select 1 from public.receipt_blocks b
    where b.restaurant_id = rid and b.day_key = p_day_key
      and p_day_no between b.day_first and b.day_last
  ) then
    return jsonb_build_object('ok', false, 'error', 'order number was not reserved');
  end if;
  if channel = 'presto' then
    if not exists (
      select 1 from public.restaurants
      where id = rid and (presto_enabled or presto_payment_type_id is not null)
    ) then
      return jsonb_build_object('ok', false, 'error', 'presto is off');
    end if;
    select presto_rate into rate from public.restaurants where id = rid;
    type_id := private.presto_payment_type(rid);
  elsif type_id is not null and not exists (
    select 1 from public.payment_types where id = type_id and restaurant_id = rid
  ) then
    type_id := null;
  end if;
  -- The sale happened after its number was reserved and not after this upload.
  paid_at := least(greatest(coalesce(p_paid_at, now()), reserved_at), now());

  shift := private.offline_shift(rid, cid, p_shift_id, paid_at);

  perform set_config('app.offline_sync', 'on', true);
  insert into public.orders (restaurant_id, table_id, status, service_type, payment_type_id, cashier_id,
                             created_at, client_id, year_month, shift_order_number, number_day, channel)
  values (rid, null, 'served', 'takeout', type_id, cid, paid_at, p_client_id,
          p_year_month, p_day_no, case when p_day_no is null then null else p_day_key end, channel)
  returning * into ord;

  insert into public.order_lines (order_id, restaurant_id, menu_item_id, name, qty, unit_price, list_unit_price, round, choices)
  select ord.id, rid, nullif(x.menu_item_id, '')::uuid, coalesce(nullif(x.name, ''), 'Item'), x.qty,
         round(greatest(coalesce(x.unit_price, 0), 0), 2), round(greatest(coalesce(x.list_unit_price, x.unit_price, 0), 0), 2), 1,
         coalesce(x.choices, '[]'::jsonb)
  from jsonb_to_recordset(p_lines)
    as x(menu_item_id text, name text, qty integer, unit_price numeric, list_unit_price numeric, choices jsonb)
  where x.qty > 0 and x.qty <= 1000;
  get diagnostics line_count = row_count;
  if line_count = 0 then
    raise exception 'cart is empty';
  end if;
  perform set_config('app.offline_sync', 'off', true);
  select round(coalesce(sum(qty * unit_price), 0), 2) into due from public.order_lines where order_id = ord.id;

  m_label := p_year_month
    || case when length(p_monthly_no::text) >= 3 then p_monthly_no::text else lpad(p_monthly_no::text, 3, '0') end;
  d_label := case when p_day_no is null then null
    else p_year_month || case when length(p_day_no::text) >= 3 then p_day_no::text else lpad(p_day_no::text, 3, '0') end
  end;

  insert into public.payments (
    restaurant_id, order_id, table_id, total_due, cash_received, change_due, cashier_id, shift_id, payment_type_id,
    paid_at, year_month, shift_order_number, monthly_order_number, shift_display_number, monthly_display_number,
    client_id, synced_offline, synced_at, presto_rate
  ) values (
    rid, ord.id, null, due, due, 0, cid, shift.id, type_id,
    paid_at, p_year_month, p_day_no, p_monthly_no, d_label, m_label,
    p_client_id, true, now(), case when channel = 'presto' then coalesce(rate, 0) end
  );
  update public.orders set status = 'paid' where id = ord.id;
  update public.shifts set cash_sales = cash_sales + due, transaction_count = transaction_count + 1 where id = shift.id;
  return jsonb_build_object('ok', true, 'order_id', ord.id, 'shift_id', shift.id, 'total_due', due);
end;
$function$
;

revoke execute on function public.sync_offline_takeout(uuid, uuid, uuid, jsonb, uuid, timestamptz, text, integer, text, integer, text) from public, anon, authenticated;
grant execute on function public.sync_offline_takeout(uuid, uuid, uuid, jsonb, uuid, timestamptz, text, integer, text, integer, text) to anon, authenticated;

-- ------------------------------------------------------------------ admin report: Presto sales
-- The Presto sales of the admin's report range (Tripoli days, like admin_sales_report): how many,
-- what they took after refunds, and Presto's cut, each sale at the rate it was sold at.
create or replace function public.admin_presto_report(p_from date, p_to date)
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
  v_count integer;
  v_total numeric;
  v_cut numeric;
begin
  if v_rid is null then
    return jsonb_build_object('ok', false, 'error', 'not allowed');
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 366 then
    return jsonb_build_object('ok', false, 'error', 'bad range');
  end if;
  v_start := p_from::timestamp at time zone 'Africa/Tripoli';
  v_end := (p_to + 1)::timestamp at time zone 'Africa/Tripoli';
  select count(*),
         coalesce(sum(p.total_due - p.refunded_total), 0),
         coalesce(sum(round((p.total_due - p.refunded_total) * p.presto_rate, 2)), 0)
    into v_count, v_total, v_cut
  from public.payments p
  where p.restaurant_id = v_rid and p.paid_at >= v_start and p.paid_at < v_end
    and p.voided_at is null and p.presto_rate is not null;
  return jsonb_build_object('ok', true, 'count', v_count, 'total', v_total, 'commission', v_cut);
end;
$$;

revoke all on function public.admin_presto_report(date, date) from public, anon;
grant execute on function public.admin_presto_report(date, date) to authenticated;

-- ------------------------------------------------------------------ payment method changes
-- As in 20261028100000_waiter_devices.sql, plus: a Presto sale keeps its Presto type.
CREATE OR REPLACE FUNCTION public.change_payment_type(p_payment_id uuid, p_type_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  rid uuid := private.cashier_restaurant_id();
  admin_rid uuid := private.current_restaurant_id();
  actor uuid := coalesce(rid, admin_rid);
  pay public.payments%rowtype;
  actor_name text;
  actor_role text;
begin
  perform private.require_till();
  if actor is null then
    return jsonb_build_object('ok', false, 'error', 'sign in first');
  end if;
  select * into pay from public.payments where id = p_payment_id and restaurant_id = actor;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'payment not found');
  end if;
  if not exists (
    select 1 from public.payment_types where id = p_type_id and restaurant_id = actor
  ) then
    return jsonb_build_object('ok', false, 'error', 'unknown payment type');
  end if;
  if pay.payment_type_id is not distinct from p_type_id then
    return jsonb_build_object('ok', true);
  end if;
  -- Presto pays for its own sales: a Presto sale keeps its type, and no other sale takes it.
  if pay.presto_rate is not null or exists (
    select 1 from public.restaurants where id = actor and presto_payment_type_id = p_type_id
  ) then
    return jsonb_build_object('ok', false, 'error', 'presto sale');
  end if;
  if rid is not null then
    actor_role := 'cashier';
    select c.name into actor_name
    from public.cashiers c
    join public.cashier_sessions s on s.cashier_id = c.id
    where s.token_hash = encode(extensions.digest(coalesce(private.header('x-cashier-token'), ''), 'sha256'), 'hex')
    limit 1;
  else
    actor_role := 'admin';
    actor_name := coalesce(auth.jwt() ->> 'email', 'Admin');
  end if;
  insert into public.payment_method_changes (
    restaurant_id, payment_id, old_type_id, new_type_id, actor_name, actor_role
  ) values (
    actor, pay.id, pay.payment_type_id, p_type_id, coalesce(actor_name, actor_role), actor_role
  );
  update public.payments set payment_type_id = p_type_id where id = pay.id;
  return jsonb_build_object('ok', true);
end;
$function$
;
