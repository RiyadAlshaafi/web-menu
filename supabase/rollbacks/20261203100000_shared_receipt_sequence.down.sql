-- Undoes 20261203100000_shared_receipt_sequence.sql: the receipt functions go back to their
-- versions from 20261028100000_waiter_devices.sql and 20261030100000_receipt_counter_floor.sql,
-- and the new columns, helpers and void_payment_group are dropped.

drop function if exists public.void_payment_group(uuid, text);
drop function if exists public.quick_takeout_receipt(jsonb, uuid, uuid, uuid);
CREATE OR REPLACE FUNCTION public.quick_takeout_receipt(p_lines jsonb, p_payment_type_id uuid DEFAULT NULL::uuid)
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
  due numeric;
  shift public.shifts%rowtype;
  cid uuid;
  type_id uuid;
  yymm text;
  shift_n integer;
  month_n integer;
  shift_label text;
  month_label text;
  assigned jsonb;
  line_count integer := 0;
begin
  perform private.require_till();
  if actor is null then
    return jsonb_build_object('ok', false, 'error', 'sign in as a cashier first');
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then
    return jsonb_build_object('ok', false, 'error', 'cart is empty');
  end if;
  type_id := p_payment_type_id;
  if type_id is not null and not exists (select 1 from public.payment_types where id = type_id and restaurant_id = actor) then
    type_id := null;
  end if;
  insert into public.orders (restaurant_id, table_id, status, service_type, payment_type_id)
  values (actor, null, 'served', 'takeout', type_id)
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
    year_month, shift_order_number, monthly_order_number, shift_display_number, monthly_display_number
  ) values (
    actor, ord.id, null, due, due, 0, cid, shift.id, type_id, yymm, shift_n, month_n, shift_label, month_label
  );
  update public.orders set status = 'paid', payment_type_id = type_id, service_type = 'takeout' where id = ord.id;
  update public.shifts set cash_sales = cash_sales + due, transaction_count = transaction_count + 1 where id = shift.id;
  return jsonb_build_object('ok', true, 'order_id', ord.id, 'total_due', due, 'year_month', yymm,
    'shift_order_number', shift_n, 'monthly_order_number', month_n);
end;
$function$
;
revoke all on function public.quick_takeout_receipt(jsonb, uuid) from public;
grant execute on function public.quick_takeout_receipt(jsonb, uuid) to anon, authenticated;
CREATE OR REPLACE FUNCTION public.reserve_receipt_numbers(p_count integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  rid uuid := private.cashier_restaurant_id();
  cid uuid := private.session_cashier_id();
  n integer := least(greatest(coalesce(p_count, 50), 1), 200);
  yymm text := to_char(now() at time zone 'Africa/Tripoli', 'YYMM');
  day_key text := to_char(now() at time zone 'Africa/Tripoli', 'YYMMDD');
  m_last integer;
  d_last integer;
begin
  perform private.require_till();
  if rid is null or cid is null then
    return jsonb_build_object('ok', false, 'error', 'session expired, sign in again');
  end if;
  insert into public.order_number_counters as c (restaurant_id, scope, last_value)
  values (rid, 'month:' || yymm, n)
  on conflict (restaurant_id, scope) do update set last_value = c.last_value + n
  returning last_value into m_last;
  insert into public.order_number_counters as c (restaurant_id, scope, last_value)
  values (rid, 'day:' || day_key, n)
  on conflict (restaurant_id, scope) do update set last_value = c.last_value + n
  returning last_value into d_last;
  insert into public.receipt_blocks (restaurant_id, cashier_id, year_month, first_no, last_no, day_key, day_first, day_last)
  values (rid, cid, yymm, m_last - n + 1, m_last, day_key, d_last - n + 1, d_last);
  return jsonb_build_object('ok', true, 'year_month', yymm, 'first', m_last - n + 1, 'last', m_last,
    'day_key', day_key, 'day_first', d_last - n + 1, 'day_last', d_last);
end;
$function$
;
CREATE OR REPLACE FUNCTION public.refund_payment_line(p_payment_id uuid, p_line_id uuid, p_qty integer, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  cid uuid := private.session_cashier_id();
  rid uuid := private.cashier_restaurant_id();
  pay public.payments%rowtype;
  line public.order_lines%rowtype;
  done integer;
  done_all integer;
  lines_qty integer;
  lines_total numeric;
  amount numeric;
begin
  perform private.require_till();
  if cid is null or rid is null then
    return jsonb_build_object('ok', false, 'error', 'sign in as a cashier first');
  end if;
  if btrim(coalesce(p_reason, '')) = '' then
    return jsonb_build_object('ok', false, 'error', 'reason required');
  end if;
  if p_qty is null or p_qty < 1 then
    return jsonb_build_object('ok', false, 'error', 'too many');
  end if;
  -- An offline sale keeps its till-side id as client_id, so either id finds it.
  select * into pay
  from public.payments
  where (id = p_payment_id or client_id = p_payment_id)
    and restaurant_id = rid and cashier_id = cid
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if pay.voided_at is not null then
    return jsonb_build_object('ok', false, 'error', 'already voided');
  end if;
  if not exists (
    select 1 from public.shifts
    where id = pay.shift_id and cashier_id = cid and closed_at is null
  ) then
    return jsonb_build_object('ok', false, 'error', 'shift closed');
  end if;
  select * into line
  from public.order_lines
  where id = p_line_id and order_id = pay.order_id and restaurant_id = rid;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;

  select coalesce(sum((r->>'qty')::int) filter (where r->>'line_id' = line.id::text), 0), coalesce(sum((r->>'qty')::int), 0)
    into done, done_all
  from jsonb_array_elements(pay.refunds) r;
  if done + p_qty > line.qty then
    return jsonb_build_object('ok', false, 'error', 'too many');
  end if;
  select coalesce(sum(l.qty), 0), coalesce(sum(l.qty * l.unit_price), 0) into lines_qty, lines_total
  from public.order_lines l where l.order_id = pay.order_id;

  if done_all + p_qty >= lines_qty then
    amount := pay.total_due - pay.refunded_total;
  elsif lines_total = 0 then
    amount := 0;
  else
    amount := least(round(line.unit_price * p_qty * pay.total_due / lines_total, 2), pay.total_due - pay.refunded_total);
  end if;

  update public.payments
    set refunds = refunds || jsonb_build_array(jsonb_build_object(
          'line_id', line.id, 'menu_item_id', line.menu_item_id, 'name', line.name, 'qty', p_qty,
          'amount', amount, 'reason', left(btrim(p_reason), 200), 'at', now(), 'by', cid)),
        refunded_total = refunded_total + amount
    where id = pay.id;
  update public.shifts
    set cash_sales = greatest(cash_sales - amount, 0),
        cash_refunds = cash_refunds + case when private.is_cash_payment(pay.payment_type_id) then amount else 0 end
    where id = pay.shift_id;
  return jsonb_build_object('ok', true, 'id', pay.id, 'amount', amount);
end;
$function$
;
CREATE OR REPLACE FUNCTION public.void_payment(p_payment_id uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  cid uuid := private.session_cashier_id();
  rid uuid := private.cashier_restaurant_id();
  pay public.payments%rowtype;
begin
  perform private.require_till();
  if cid is null or rid is null then
    return jsonb_build_object('ok', false, 'error', 'sign in as a cashier first');
  end if;
  if btrim(coalesce(p_reason, '')) = '' then
    return jsonb_build_object('ok', false, 'error', 'reason required');
  end if;
  -- An offline sale keeps its till-side id as client_id, so either id finds it.
  select * into pay
  from public.payments
  where (id = p_payment_id or client_id = p_payment_id)
    and restaurant_id = rid and cashier_id = cid
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if pay.voided_at is not null then
    return jsonb_build_object('ok', false, 'error', 'already voided');
  end if;
  if not exists (
    select 1 from public.shifts
    where id = pay.shift_id and cashier_id = cid and closed_at is null
  ) then
    return jsonb_build_object('ok', false, 'error', 'shift closed');
  end if;
  update public.payments
    set voided_at = now(), voided_by = cid, void_reason = left(btrim(p_reason), 200)
    where id = pay.id;
  -- What was already refunded left the sales and, for cash, the drawer; the void takes the rest.
  update public.shifts
    set cash_sales = greatest(cash_sales - (pay.total_due - pay.refunded_total), 0),
        cash_refunds = greatest(cash_refunds - case when private.is_cash_payment(pay.payment_type_id) then pay.refunded_total else 0 end, 0),
        transaction_count = greatest(transaction_count - 1, 0)
    where id = pay.shift_id;
  return jsonb_build_object('ok', true, 'id', pay.id);
end;
$function$
;
CREATE OR REPLACE FUNCTION public.settle_part(p_table_id uuid, p_lines jsonb, p_cash_received numeric, p_apply_service boolean DEFAULT true, p_payment_type_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor uuid := coalesce(private.cashier_restaurant_id(), private.current_restaurant_id());
  ord public.orders%rowtype;
  part public.orders%rowtype;
  line public.order_lines%rowtype;
  pick jsonb;
  pick_qty integer;
  picked_qty integer := 0;
  total_qty integer;
  copy_id uuid;
  due numeric;
  rate numeric;
  shift public.shifts%rowtype;
  cid uuid;
  type_id uuid;
  yymm text;
  shift_n integer;
  month_n integer;
  shift_label text;
  month_label text;
  assigned jsonb;
begin
  perform private.require_till();
  if actor is null then
    return jsonb_build_object('ok', false, 'error', 'sign in as a cashier first');
  end if;
  cid := private.session_cashier_id();
  if cid is null then
    return jsonb_build_object('ok', false, 'error', 'session expired, sign in again');
  end if;
  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) = 0 or jsonb_array_length(p_lines) > 100 then
    return jsonb_build_object('ok', false, 'error', 'pick dishes');
  end if;
  select * into ord
  from public.orders
  where table_id = p_table_id and restaurant_id = actor and status <> 'paid'
  order by created_at desc
  limit 1
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'no open bill');
  end if;
  if ord.status is distinct from 'served' then
    return jsonb_build_object('ok', false, 'error', 'order is not served');
  end if;

  -- Check every pick before changing anything.
  for pick in select * from jsonb_array_elements(p_lines) loop
    pick_qty := coalesce((pick->>'qty')::int, 0);
    if pick_qty < 1 or not exists (
      select 1 from public.order_lines
      where id = (pick->>'line_id')::uuid and order_id = ord.id and qty >= pick_qty
    ) then
      return jsonb_build_object('ok', false, 'error', 'pick dishes');
    end if;
    picked_qty := picked_qty + pick_qty;
  end loop;
  if (select count(distinct x->>'line_id') from jsonb_array_elements(p_lines) x) <> jsonb_array_length(p_lines) then
    return jsonb_build_object('ok', false, 'error', 'pick dishes');
  end if;
  select coalesce(sum(qty), 0) into total_qty from public.order_lines where order_id = ord.id;
  if picked_qty >= total_qty then
    return jsonb_build_object('ok', false, 'error', 'whole bill');
  end if;

  -- The part carries the tab's order number, so its receipt reads as part of that order. It is
  -- made paid at once: a table holds only one open order.
  if ord.shift_order_number is null or ord.number_day is distinct from to_char(now() at time zone 'Africa/Tripoli', 'YYMMDD') then
    assigned := public.assign_shift_order_number(ord.id);
    if coalesce(assigned->>'ok', 'false') <> 'true' then
      return assigned;
    end if;
    select * into ord from public.orders where id = ord.id;
  end if;
  insert into public.orders (
    restaurant_id, table_id, table_number, status, service_type, cashier_id, payment_type_id,
    year_month, shift_order_number, number_day
  ) values (
    actor, p_table_id, ord.table_number, 'paid', ord.service_type, cid, ord.payment_type_id,
    ord.year_month, ord.shift_order_number, ord.number_day
  )
  returning * into part;

  for pick in select * from jsonb_array_elements(p_lines) loop
    pick_qty := (pick->>'qty')::int;
    select * into line from public.order_lines where id = (pick->>'line_id')::uuid for update;
    if pick_qty = line.qty then
      update public.order_lines set order_id = part.id where id = line.id;
    else
      update public.order_lines set qty = qty - pick_qty where id = line.id;
      insert into public.order_lines (order_id, restaurant_id, menu_item_id, name, qty, unit_price)
      values (part.id, actor, line.menu_item_id, line.name, pick_qty, line.unit_price)
      returning id into copy_id;
      -- The new row is priced from today's menu on insert; give it back the ordered price.
      update public.order_lines
        set name = line.name, unit_price = line.unit_price, list_unit_price = line.list_unit_price,
            choices = line.choices, round = line.round
        where id = copy_id;
      -- Inserting took the dish's stock again; these were already counted when ordered.
      update public.menu_items set stock_qty = stock_qty + pick_qty
        where id = line.menu_item_id and restaurant_id = actor and stock_qty is not null;
    end if;
  end loop;

  -- Pay the part, as settle_cash does, but leave the table open for the rest.
  type_id := coalesce(p_payment_type_id, ord.payment_type_id);
  if type_id is not null and not exists (
    select 1 from public.payment_types where id = type_id and restaurant_id = actor
  ) then
    type_id := null;
  end if;
  select coalesce(sum(qty * unit_price), 0) into due from public.order_lines where order_id = part.id;
  select service_charge_rate into rate from public.restaurants where id = actor;
  due := round(case when p_apply_service then due * (1 + coalesce(rate, 0)) else due end, 2);
  if p_cash_received < due then
    raise exception 'insufficient cash' using errcode = 'P0001';
  end if;
  select * into shift
  from public.shifts
  where cashier_id = cid and restaurant_id = actor and closed_at is null
  order by opened_at desc
  limit 1;
  if not found then
    insert into public.shifts (restaurant_id, cashier_id, opening_cash) values (actor, cid, 0) returning * into shift;
  end if;
  yymm := to_char(now() at time zone 'Africa/Tripoli', 'YYMM');
  shift_n := part.shift_order_number;
  shift_label := coalesce(part.year_month, yymm) || case when length(shift_n::text) >= 3 then shift_n::text else lpad(shift_n::text, 3, '0') end;
  insert into public.order_number_counters as counters (restaurant_id, scope, last_value)
  values (actor, 'month:' || yymm, 1)
  on conflict (restaurant_id, scope)
  do update set last_value = counters.last_value + 1
  returning last_value into month_n;
  month_label := yymm || case when length(month_n::text) >= 3 then month_n::text else lpad(month_n::text, 3, '0') end;

  insert into public.payments (
    restaurant_id, order_id, table_id, total_due, cash_received, change_due, cashier_id, shift_id, payment_type_id,
    year_month, shift_order_number, monthly_order_number, shift_display_number, monthly_display_number
  ) values (
    actor, part.id, p_table_id, due, p_cash_received, p_cash_received - due, cid, shift.id, type_id,
    yymm, shift_n, month_n, shift_label, month_label
  );
  update public.orders set payment_type_id = type_id where id = part.id;
  update public.shifts
    set cash_sales = cash_sales + due,
        transaction_count = transaction_count + 1
    where id = shift.id;
  return jsonb_build_object('ok', true, 'order_id', part.id, 'total_due', due);
exception
  when sqlstate 'P0001' then
    if sqlerrm = 'insufficient cash' then
      return jsonb_build_object('ok', false, 'error', 'insufficient cash');
    end if;
    raise;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.settle_cash(p_table_id uuid, p_cash_received numeric, p_apply_service boolean DEFAULT true, p_payment_type_id uuid DEFAULT NULL::uuid)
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
  due numeric;
  rate numeric;
  shift public.shifts%rowtype;
  cid uuid;
  type_id uuid;
  yymm text;
  day_key text;
  shift_n integer;
  month_n integer;
  shift_label text;
  month_label text;
  assigned jsonb;
begin
  perform private.require_till();
  if actor is null then
    return jsonb_build_object('ok', false, 'error', 'sign in as a cashier first');
  end if;
  select * into ord
  from public.orders
  where table_id = p_table_id
    and restaurant_id = actor
    and status <> 'paid'
  order by created_at desc
  limit 1
  for update;
  if not found or ord.status = 'paid' then
    return jsonb_build_object('ok', false, 'error', 'no open bill');
  end if;
  if ord.status is distinct from 'served' then
    return jsonb_build_object('ok', false, 'error', 'order is not served');
  end if;
  type_id := coalesce(p_payment_type_id, ord.payment_type_id);
  if type_id is not null and not exists (
    select 1 from public.payment_types where id = type_id and restaurant_id = actor
  ) then
    type_id := null;
  end if;
  select coalesce(sum(qty * unit_price), 0) into due
  from public.order_lines
  where order_id = ord.id;
  select service_charge_rate into rate from public.restaurants where id = actor;
  if p_apply_service then
    due := round(due * (1 + coalesce(rate, 0)), 2);
  else
    due := round(due, 2);
  end if;
  if p_cash_received < due then
    return jsonb_build_object('ok', false, 'error', 'insufficient cash');
  end if;
  cid := private.session_cashier_id();
  if cid is null then
    return jsonb_build_object('ok', false, 'error', 'session expired, sign in again');
  end if;
  select * into shift
  from public.shifts
  where cashier_id = cid and restaurant_id = actor and closed_at is null
  order by opened_at desc
  limit 1;
  if not found then
    insert into public.shifts (restaurant_id, cashier_id, opening_cash)
    values (actor, cid, 0)
    returning * into shift;
  end if;

  day_key := to_char(now() at time zone 'Africa/Tripoli', 'YYMMDD');
  if ord.shift_order_number is null or ord.number_day is distinct from day_key then
    assigned := public.assign_shift_order_number(ord.id);
    if coalesce(assigned->>'ok', 'false') <> 'true' then
      return assigned;
    end if;
    select * into ord from public.orders where id = ord.id;
  end if;
  yymm := to_char(now() at time zone 'Africa/Tripoli', 'YYMM');
  shift_n := ord.shift_order_number;
  shift_label := coalesce(ord.year_month, yymm) || case when length(shift_n::text) >= 3 then shift_n::text else lpad(shift_n::text, 3, '0') end;

  insert into public.order_number_counters as counters (restaurant_id, scope, last_value)
  values (actor, 'month:' || yymm, 1)
  on conflict (restaurant_id, scope)
  do update set last_value = counters.last_value + 1
  returning last_value into month_n;
  month_label := yymm || case when length(month_n::text) >= 3 then month_n::text else lpad(month_n::text, 3, '0') end;

  insert into public.payments (
    restaurant_id, order_id, table_id, total_due, cash_received, change_due, cashier_id, shift_id, payment_type_id,
    year_month, shift_order_number, monthly_order_number, shift_display_number, monthly_display_number
  ) values (
    actor, ord.id, p_table_id, due, p_cash_received, p_cash_received - due, cid, shift.id, type_id,
    yymm, shift_n, month_n, shift_label, month_label
  );
  update public.orders set status = 'paid', payment_type_id = type_id where id = ord.id;
  update public.dining_tables set status = 'free', guests = 0 where id = p_table_id;
  delete from public.cart_lines where table_id = p_table_id;
  delete from public.carts where table_id = p_table_id;
  update public.staff_calls set resolved = true where table_id = p_table_id and resolved = false;
  update public.shifts
    set cash_sales = cash_sales + due,
        transaction_count = transaction_count + 1
    where id = shift.id;
  return jsonb_build_object('ok', true, 'total_due', due, 'year_month', yymm, 'shift_order_number', shift_n, 'monthly_order_number', month_n);
end;
$function$
;
create or replace function private.lift_month_counter()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  yymm text;
  step integer;
  taken integer;
begin
  if new.scope not like 'month:%' then
    return new;
  end if;
  yymm := substr(new.scope, 7);
  step := new.last_value - case when tg_op = 'UPDATE' then old.last_value else 0 end;
  if step <= 0 then
    return new;
  end if;
  select greatest(
    coalesce((select max(p.monthly_order_number) from public.payments p
              where p.restaurant_id = new.restaurant_id and p.year_month = yymm), 0),
    coalesce((select max(b.last_no) from public.receipt_blocks b
              where b.restaurant_id = new.restaurant_id and b.year_month = yymm), 0)
  ) into taken;
  new.last_value := greatest(new.last_value, taken + step);
  return new;
end;
$$;

revoke all on function private.lift_month_counter() from public, anon, authenticated;

drop function if exists private.bill_counts(uuid);
drop function if exists private.offline_receipt_base();
drop function if exists private.offline_order_base();
drop index if exists public.payments_split_group_idx;
drop index if exists public.payments_reissue_of_key;
alter table public.payments drop column if exists split_group;
alter table public.payments drop column if exists reissue_of;
