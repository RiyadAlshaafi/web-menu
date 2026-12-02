-- Checks 20261203100000_shared_receipt_sequence.sql as a signed-in cashier device:
-- takeout and table bills share one receipt sequence even while a till holds an offline block;
-- a voided sale re-rung today keeps its order number with a new receipt number, once only;
-- a refunded sale leaves the shift's count; split parts share split_group, count once, and
-- void_payment_group voids them all.
-- Run by tool/test_db.sh. Everything is rolled back; any failed check aborts with its message.

begin;

do $test$
declare
  r jsonb;
  rid uuid;
  cat uuid;
  tea uuid;
  cid uuid;
  sid uuid;
  t1 uuid;
  o1 uuid;
  tea_line uuid;
  first_pay uuid;
  line_id uuid;
  n integer;
  m1 integer;
  m2 integer;
  d1 integer;
  yymm text := to_char(now() at time zone 'Africa/Tripoli', 'YYMM');
begin
  insert into public.restaurants (name) values ('sequence cafe') returning id into rid;
  insert into public.menu_categories (restaurant_id, name_en, name_ar) values (rid, 'C', 'C') returning id into cat;
  insert into public.menu_items (restaurant_id, category_id, name_en, price) values (rid, cat, 'Tea', 5) returning id into tea;
  insert into public.cashiers (restaurant_id, name, initials, pin_hash) values (rid, 'S', 'S', 'x') returning id into cid;
  insert into public.cashier_sessions (cashier_id, restaurant_id, token_hash, expires_at)
  values (cid, rid, encode(extensions.digest('seq-token', 'sha256'), 'hex'), now() + interval '1 hour');
  insert into public.dining_tables (restaurant_id, number, qr_slug, status, guests) values (rid, '2', 'seq-2', 'dining', 2) returning id into t1;
  perform set_config('request.headers', json_build_object('x-cashier-token', 'seq-token')::text, true);

  execute 'set local role anon';
  r := public.open_shift();
  sid := (r->>'shift_id')::uuid;

  -- ------------------------------------------------ an offline block does not move the live counter
  r := public.reserve_receipt_numbers(50, 10);
  assert (r->>'ok')::boolean, 'reserve: ' || r::text;
  assert (r->>'first')::int = 9001 and (r->>'day_first')::int = 901, 'offline numbers come from their own range: ' || r::text;

  r := public.quick_takeout_receipt(jsonb_build_array(jsonb_build_object('menu_item_id', tea, 'qty', 1)), null, gen_random_uuid());
  assert (r->>'ok')::boolean, 'takeout: ' || r::text;
  m1 := (r->>'monthly_order_number')::int;
  d1 := (r->>'shift_order_number')::int;
  first_pay := (select id from public.payments where order_id = (r->>'order_id')::uuid);
  assert m1 = 1 and d1 = 1, 'the first takeout is receipt 1, order #1: ' || r::text;

  execute 'reset role';
  insert into public.orders (restaurant_id, table_id, table_number, status) values (rid, t1, '2', 'served') returning id into o1;
  insert into public.order_lines (order_id, restaurant_id, menu_item_id, name, qty, unit_price)
  values (o1, rid, tea, 'Tea', 3, 5) returning id into tea_line;
  execute 'set local role anon';
  r := public.settle_cash(t1, 100);
  assert (r->>'ok')::boolean, 'table settle: ' || r::text;
  m2 := (r->>'monthly_order_number')::int;
  assert m2 = 2 and (r->>'shift_order_number')::int = 2, 'the table bill comes right after the takeout: ' || r::text;

  -- ------------------------------------------------ a retried takeout is not charged twice
  r := public.quick_takeout_receipt(jsonb_build_array(jsonb_build_object('menu_item_id', tea, 'qty', 1)), null,
    (select client_id from public.payments where id = first_pay));
  assert (r->>'duplicate')::boolean and (r->>'monthly_order_number')::int = 1, 'retry returns the first sale: ' || r::text;

  -- ------------------------------------------------ re-ring a voided sale under its order number
  r := public.quick_takeout_receipt(jsonb_build_array(jsonb_build_object('menu_item_id', tea, 'qty', 1)), null, null, first_pay);
  assert r->>'error' = 'cannot reissue', 'a sale that is not voided cannot be re-rung: ' || r::text;
  r := public.void_payment(first_pay, 'customer changed the order');
  assert (r->>'ok')::boolean, 'void: ' || r::text;
  r := public.quick_takeout_receipt(jsonb_build_array(jsonb_build_object('menu_item_id', tea, 'qty', 2)), null, null, first_pay);
  assert (r->>'ok')::boolean, 'reissue: ' || r::text;
  assert (r->>'shift_order_number')::int = d1, 'the re-rung sale keeps order #1: ' || r::text;
  assert (r->>'monthly_order_number')::int = 3, 'the re-rung sale gets the next receipt number: ' || r::text;
  r := public.quick_takeout_receipt(jsonb_build_array(jsonb_build_object('menu_item_id', tea, 'qty', 1)), null, null, first_pay);
  assert r->>'error' = 'already reissued', 'a sale is re-rung once: ' || r::text;
  r := public.quick_takeout_receipt(jsonb_build_array(jsonb_build_object('menu_item_id', tea, 'qty', 1)), null);
  assert (r->>'shift_order_number')::int = 3, 'the next new sale takes the next order number: ' || r::text;

  execute 'reset role';
  -- takeout 1 (voided), table, re-rung takeout, new takeout
  select transaction_count into n from public.shifts where id = sid;
  assert n = 3, 'the voided sale left the count: ' || n;

  -- ------------------------------------------------ a fully refunded sale leaves the count
  select l.id into line_id from public.order_lines l join public.payments p on p.order_id = l.order_id
  where p.id = (select id from public.payments where restaurant_id = rid and monthly_order_number = 4);
  execute 'set local role anon';
  r := public.refund_payment_line((select id from public.payments where restaurant_id = rid and monthly_order_number = 4),
    line_id, 1, 'cold');
  assert (r->>'ok')::boolean, 'refund: ' || r::text;
  execute 'reset role';
  select transaction_count into n from public.shifts where id = sid;
  assert n = 2, 'the fully refunded sale left the count: ' || n;

  -- ------------------------------------------------ split bill: one bill, voided together
  update public.dining_tables set status = 'dining' where id = t1;
  insert into public.orders (restaurant_id, table_id, table_number, status) values (rid, t1, '2', 'served') returning id into o1;
  insert into public.order_lines (order_id, restaurant_id, menu_item_id, name, qty, unit_price)
  values (o1, rid, tea, 'Tea', 3, 5) returning id into tea_line;
  execute 'set local role anon';
  r := public.settle_part(t1, jsonb_build_array(jsonb_build_object('line_id', tea_line, 'qty', 1)), 100);
  assert (r->>'ok')::boolean, 'part: ' || r::text;
  r := public.settle_cash(t1, 100);
  assert (r->>'ok')::boolean, 'rest: ' || r::text;
  execute 'reset role';
  select count(*) into n from public.payments where split_group = o1;
  assert n = 2, 'both parts carry the split group: ' || n;
  select transaction_count into n from public.shifts where id = sid;
  assert n = 3, 'a split bill counts once: ' || n;

  execute 'set local role anon';
  r := public.void_payment((select id from public.payments where split_group = o1 order by paid_at, monthly_order_number limit 1), 'wrong part');
  assert (r->>'ok')::boolean, 'void one part: ' || r::text;
  execute 'reset role';
  select transaction_count into n from public.shifts where id = sid;
  assert n = 3, 'the bill still counts while one part is live: ' || n;

  execute 'set local role anon';
  r := public.void_payment_group((select id from public.payments where split_group = o1 and voided_at is null), 'whole bill');
  assert (r->>'ok')::boolean and (r->>'voided')::int = 1, 'void the rest of the bill: ' || r::text;
  execute 'reset role';
  select count(*) into n from public.payments where split_group = o1 and voided_at is null;
  assert n = 0, 'every part is voided';
  select transaction_count into n from public.shifts where id = sid;
  assert n = 2, 'the voided bill left the count: ' || n;
  raise notice 'shared_receipt_sequence_test: all checks passed';
end;
$test$;

rollback;
