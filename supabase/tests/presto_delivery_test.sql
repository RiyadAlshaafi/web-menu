-- Checks 20261220100000_presto_delivery.sql as a signed-in cashier device: a Presto sale is
-- refused while Presto is off; once on, it is priced from the Presto price (or the plain price,
-- never the dish discount), paid with the cafe's own disabled Presto payment type, and keeps the
-- rate it was sold at. Offline uploads are priced the same way; normal takeout is unchanged.
-- Run by tool/test_db.sh. Everything is rolled back; any failed check aborts with its message.

begin;

do $test$
declare
  r jsonb;
  b jsonb;
  rid uuid;
  cat uuid;
  tea uuid;
  cake uuid;
  cid uuid;
  sid uuid;
  pay public.payments%rowtype;
  ord public.orders%rowtype;
  presto_type uuid;
  n integer;
  yymm text := to_char(now() at time zone 'Africa/Tripoli', 'YYMM');
  today text := to_char(now() at time zone 'Africa/Tripoli', 'YYMMDD');
begin
  insert into public.restaurants (name) values ('presto cafe') returning id into rid;
  insert into public.menu_categories (restaurant_id, name_en, name_ar) values (rid, 'C', 'C') returning id into cat;
  insert into public.payment_types (restaurant_id, name_en, name_ar, sort_order) values (rid, 'Cash', 'نقداً', 0);
  -- Tea: 5, 10% off in the cafe, 7 on Presto. Cake: 4, no Presto price.
  insert into public.menu_items (restaurant_id, category_id, name_en, price, discount_percent, discount_applied, presto_price)
  values (rid, cat, 'Tea', 5, 10, true, 7) returning id into tea;
  insert into public.menu_items (restaurant_id, category_id, name_en, price) values (rid, cat, 'Cake', 4) returning id into cake;
  insert into public.cashiers (restaurant_id, name, initials, pin_hash) values (rid, 'P', 'P', 'x') returning id into cid;
  insert into public.cashier_sessions (cashier_id, restaurant_id, token_hash, expires_at)
  values (cid, rid, encode(extensions.digest('presto-token', 'sha256'), 'hex'), now() + interval '1 hour');
  perform set_config('request.headers', json_build_object('x-cashier-token', 'presto-token')::text, true);

  execute 'set local role anon';
  r := public.open_shift();
  sid := (r->>'shift_id')::uuid;

  -- ------------------------------------------------ off: refused, nothing booked
  r := public.quick_takeout_receipt(jsonb_build_array(jsonb_build_object('menu_item_id', tea, 'qty', 1)),
    null, gen_random_uuid(), null, 'presto');
  assert r->>'error' = 'presto is off', 'a Presto sale must be refused while Presto is off: ' || r::text;
  execute 'reset role';
  assert not exists (select 1 from public.orders where restaurant_id = rid), 'a refused Presto sale must book nothing';
  -- an offline Presto upload is refused at a cafe that never used Presto
  execute 'set local role anon';
  b := public.reserve_receipt_numbers(1, 0);
  r := public.sync_offline_takeout(gen_random_uuid(), cid, sid,
    jsonb_build_array(jsonb_build_object('menu_item_id', tea::text, 'name', 'Tea', 'qty', 1, 'unit_price', 1)),
    null, now(), yymm, (b->>'first')::integer, today, null, 'presto');
  assert r->>'error' = 'presto is off', 'an offline Presto sale needs Presto: ' || r::text;
  execute 'reset role';
  -- the owner had made their own "presto" type for hand-logged delivery sales: it is taken over
  insert into public.payment_types (restaurant_id, name_en, name_ar, enabled, sort_order)
  values (rid, ' presto', 'بريستو', true, 5) returning id into presto_type;
  update public.restaurants set presto_enabled = true, presto_rate = 0.2 where id = rid;
  execute 'set local role anon';

  -- ------------------------------------------------ on: Presto prices, Presto type, rate kept
  r := public.quick_takeout_receipt(
    jsonb_build_array(jsonb_build_object('menu_item_id', tea, 'qty', 2), jsonb_build_object('menu_item_id', cake, 'qty', 1)),
    null, gen_random_uuid(), null, 'presto');
  assert (r->>'ok')::boolean, 'Presto sale: ' || r::text;
  assert (r->>'total_due')::numeric = 18, 'Presto total must be 2 x 7 + 4 (no discount), got ' || (r->>'total_due');
  execute 'reset role';
  select * into pay from public.payments where order_id = (r->>'order_id')::uuid;
  select * into ord from public.orders where id = pay.order_id;
  assert (select presto_payment_type_id from public.restaurants where id = rid) = presto_type,
    'the owner''s own Presto type must be taken over, not duplicated';
  assert pay.presto_rate = 0.2, 'the sale must keep the rate it was sold at';
  assert pay.payment_type_id = presto_type and presto_type is not null, 'the sale must be paid with the Presto type';
  assert pay.is_takeout, 'a Presto sale is a takeout';
  assert ord.channel = 'presto', 'the order must be marked Presto';
  assert exists (select 1 from public.payment_types where id = presto_type and not enabled),
    'the Presto type must exist and stay out of the cashier''s picker';

  -- a later change of the rate leaves the sale alone; a second sale reuses the type
  update public.restaurants set presto_rate = 0.15 where id = rid;
  execute 'set local role anon';
  r := public.quick_takeout_receipt(jsonb_build_array(jsonb_build_object('menu_item_id', cake, 'qty', 1)),
    null, gen_random_uuid(), null, 'presto');
  assert (r->>'ok')::boolean, 'second Presto sale: ' || r::text;
  execute 'reset role';
  assert (select presto_rate from public.payments where id = pay.id) = 0.2, 'an old sale must keep its rate';
  assert (select presto_rate from public.payments where order_id = (r->>'order_id')::uuid) = 0.15, 'a new sale takes the new rate';
  select count(*) into n from public.payment_types where restaurant_id = rid and lower(btrim(name_en)) = 'presto';
  assert n = 1, 'only one Presto type may be made, got ' || n;

  -- ------------------------------------------------ normal takeout is unchanged
  execute 'set local role anon';
  r := public.quick_takeout_receipt(jsonb_build_array(jsonb_build_object('menu_item_id', tea, 'qty', 2)), null, gen_random_uuid());
  assert (r->>'ok')::boolean, 'takeout: ' || r::text;
  assert (r->>'total_due')::numeric = 9, 'takeout keeps the discounted price 2 x 4.5, got ' || (r->>'total_due');
  execute 'reset role';
  assert (select presto_rate from public.payments where order_id = (r->>'order_id')::uuid) is null, 'takeout is not Presto';
  assert (select channel from public.orders where id = (r->>'order_id')::uuid) is null, 'a takeout order has no channel';

  -- ------------------------------------------------ Presto keeps its own type
  execute 'set local role anon';
  r := public.change_payment_type(pay.id, (select id from public.payment_types where restaurant_id = rid and name_en = 'Cash' limit 1));
  assert r->>'error' = 'presto sale', 'a Presto sale must not move to Cash: ' || r::text;
  r := public.change_payment_type((select id from public.payments where restaurant_id = rid and presto_rate is null limit 1), presto_type);
  assert r->>'error' = 'presto sale', 'a normal sale must not move to Presto: ' || r::text;
  execute 'reset role';

  -- ------------------------------------------------ a Presto sale is not re-rung
  update public.payments set voided_at = now(), void_reason = 'test' where id = pay.id;
  execute 'set local role anon';
  r := public.quick_takeout_receipt(jsonb_build_array(jsonb_build_object('menu_item_id', tea, 'qty', 1)),
    null, gen_random_uuid(), pay.id);
  assert r->>'error' = 'cannot reissue', 'a voided Presto sale must not be re-rung as takeout: ' || r::text;

  -- ------------------------------------------------ offline upload: server Presto prices
  b := public.reserve_receipt_numbers(5, 0);
  assert (b->>'ok')::boolean, 'reserve failed: ' || b::text;
  r := public.sync_offline_takeout(
    gen_random_uuid(), cid, sid,
    jsonb_build_array(jsonb_build_object('menu_item_id', tea::text, 'name', 'Tea', 'qty', 3, 'unit_price', 1)),
    null, now(), yymm, (b->>'first')::integer, today, null, 'presto');
  assert (r->>'ok')::boolean, 'offline Presto upload: ' || r::text;
  assert (r->>'total_due')::numeric = 21, 'an offline Presto sale must use 3 x 7, got ' || (r->>'total_due');
  execute 'reset role';
  select * into pay from public.payments where order_id = (r->>'order_id')::uuid;
  assert pay.presto_rate = 0.15 and pay.payment_type_id = presto_type, 'an offline Presto sale is paid by Presto at the cafe rate';

  -- ------------------------------------------------ admin report: kept Presto sales and their cut
  -- Kept: the 4-cake sale at 15% and the 21 offline sale at 15%; the voided 18 sale is left out.
  update public.profiles set restaurant_id = rid where id = (select id from public.profiles limit 1)
  returning id into cat;
  perform set_config('request.jwt.claim.sub', cat::text, true);
  r := public.admin_presto_report((now() at time zone 'Africa/Tripoli')::date, (now() at time zone 'Africa/Tripoli')::date);
  assert (r->>'ok')::boolean, 'Presto report: ' || r::text;
  assert (r->>'count')::integer = 2, 'two kept Presto sales, got ' || r::text;
  assert (r->>'total')::numeric = 25, 'Presto sales 4 + 21, got ' || r::text;
  assert (r->>'commission')::numeric = 3.75, 'cut 0.60 + 3.15, got ' || r::text;
  perform set_config('request.jwt.claim.sub', '', true);
  r := public.admin_presto_report(current_date, current_date);
  assert r->>'error' = 'not allowed', 'only the cafe''s admin reads its Presto report';
end;
$test$;

rollback;
