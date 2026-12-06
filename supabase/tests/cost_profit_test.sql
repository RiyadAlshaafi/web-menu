-- Checks 20261204100000_cost_purchases_and_profit.sql: the café owner keeps dated purchases,
-- monthly costs and report settings; cashiers, an owner login carrying a cashier token, and
-- another café's owner see and change none of it. Units never mix. admin_dish_sales_periods
-- splits dishes sold into price periods by the Tripoli day of each kept payment.
-- Run by tool/test_db.sh. Everything is rolled back; any failed check aborts with its message.

begin;

do $test$
declare
  rid uuid;
  other uuid;
  admin_id uuid;
  other_admin uuid;
  cid uuid;
  sid uuid;
  cat uuid;
  tea uuid;
  cake uuid;
  o1 uuid;
  o2 uuid;
  o3 uuid;
  o4 uuid;
  o5 uuid;
  o6 uuid;
  beans uuid := gen_random_uuid();
  milk uuid := gen_random_uuid();
  buy uuid := gen_random_uuid();
  rent uuid := gen_random_uuid();
  r jsonb;
  p jsonb;
  n integer;
  blocked boolean;
begin
  insert into public.restaurants (name) values ('profit cafe') returning id into rid;
  insert into public.restaurants (name) values ('other profit cafe') returning id into other;
  alter table auth.users disable trigger user;
  insert into auth.users (email) values ('owner@profit.test') returning id into admin_id;
  insert into auth.users (email) values ('other@profit.test') returning id into other_admin;
  alter table auth.users enable trigger user;
  insert into public.profiles (id, restaurant_id) values (admin_id, rid), (other_admin, other);
  insert into public.cashiers (restaurant_id, name, initials, pin_hash) values (rid, 'C', 'C', 'x') returning id into cid;
  insert into public.cashier_sessions (cashier_id, restaurant_id, token_hash, expires_at)
    values (cid, rid, encode(extensions.digest('profit-token', 'sha256'), 'hex'), now() + interval '1 hour');
  insert into public.shifts (restaurant_id, cashier_id, opening_cash) values (rid, cid, 0) returning id into sid;

  -- ---------------------------------------------------------------- the owner saves
  perform set_config('request.headers', '{}', true);
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  execute 'set local role authenticated';
  insert into public.cost_materials (id, restaurant_id, name, price_unit) values (beans, rid, 'Beans', 'kg'), (milk, rid, 'Milk', 'l');
  insert into public.cost_purchases (id, restaurant_id, material_id, purchased_on, pack_count, pack_size, pack_unit, total_paid)
    values (buy, rid, beans, '2026-01-05', 2, 1, 'kg', 80);
  -- A retry of the same save keeps one row.
  insert into public.cost_purchases (id, restaurant_id, material_id, purchased_on, pack_count, pack_size, pack_unit, total_paid)
    values (buy, rid, beans, '2026-01-05', 2, 1, 'kg', 80)
    on conflict (id) do update set total_paid = excluded.total_paid;
  insert into public.cost_purchases (restaurant_id, material_id, purchased_on, pack_count, pack_size, pack_unit, total_paid)
    values (rid, beans, '2026-04-02', 4, 500, 'g', 96);
  select count(*) into n from public.cost_purchases;
  assert n = 2, 'the owner sees two purchases, got ' || n;

  blocked := false;
  begin
    insert into public.cost_purchases (restaurant_id, material_id, purchased_on, pack_count, pack_size, pack_unit, total_paid)
      values (rid, beans, '2026-05-01', 1, 1, 'l', 5);
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a purchase in litres for a kg-priced material is refused';
  blocked := false;
  begin
    insert into public.cost_purchases (restaurant_id, material_id, purchased_on, pack_count, pack_size, pack_unit, total_paid)
      values (rid, beans, '2026-05-01', 0, 1, 'kg', 5);
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'zero packs are refused';
  blocked := false;
  begin
    update public.cost_materials set price_unit = 'l' where id = beans;
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a material with purchases cannot switch from weight to volume';
  update public.cost_materials set price_unit = 'g' where id = beans;
  update public.cost_materials set price_unit = 'kg' where id = beans;

  insert into public.cost_fixed_costs (id, restaurant_id, name, kind, monthly_amount, starts_on)
    values (rent, rid, 'Rent', 'rent', 1500, '2026-01-01');
  insert into public.cost_fixed_costs (restaurant_id, name, kind, monthly_amount, starts_on, ends_on)
    values (rid, 'Tawla', 'tawla', 100, '2026-01-01', '2026-06-01');
  blocked := false;
  begin
    insert into public.cost_fixed_costs (restaurant_id, name, monthly_amount, starts_on) values (rid, 'Mid', 5, '2026-01-15');
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a monthly cost starts on the 1st';
  blocked := false;
  begin
    insert into public.cost_fixed_costs (restaurant_id, name, monthly_amount, starts_on, ends_on) values (rid, 'Back', 5, '2026-03-01', '2026-02-01');
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a monthly cost ends on or after its start';
  blocked := false;
  begin
    insert into public.cost_fixed_costs (restaurant_id, name, kind, monthly_amount, starts_on) values (rid, 'Odd', 'party', 5, '2026-03-01');
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'an unknown kind is refused';
  blocked := false;
  begin
    insert into public.cost_fixed_costs (restaurant_id, name, monthly_amount, starts_on) values (rid, 'Minus', -5, '2026-03-01');
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a negative amount is refused';

  insert into public.cost_settings (restaurant_id, excluded_expense_keys) values (rid, array['withdrawal']);
  insert into public.cost_settings (restaurant_id, excluded_expense_keys) values (rid, array['withdrawal', 'cafe'])
    on conflict (restaurant_id) do update set excluded_expense_keys = excluded.excluded_expense_keys;
  select cardinality(excluded_expense_keys) into n from public.cost_settings where restaurant_id = rid;
  assert n = 2, 'the settings row is replaced, not doubled';
  execute 'reset role';

  -- ---------------------------------------------------------------- a cashier sees nothing
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.headers', json_build_object('x-cashier-token', 'profit-token')::text, true);
  execute 'set local role anon';
  blocked := false;
  begin
    select count(*) into n from public.cost_purchases;
  exception when insufficient_privilege then blocked := true;
  end;
  assert blocked, 'anon has no access to purchases';
  blocked := false;
  begin
    select count(*) into n from public.cost_fixed_costs;
  exception when insufficient_privilege then blocked := true;
  end;
  assert blocked, 'anon has no access to monthly costs';
  blocked := false;
  begin
    r := public.admin_dish_sales_periods('2026-01-01', '2026-01-31', null);
  exception when insufficient_privilege then blocked := true;
  end;
  assert blocked, 'a till (anon) must not read dish sales';
  execute 'reset role';

  -- An owner login still remembered on a till during a cashier session sees nothing either.
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.cost_purchases;
  assert n = 0, 'a request with a cashier token never reads purchases, got ' || n;
  select count(*) into n from public.cost_fixed_costs;
  assert n = 0, 'a request with a cashier token never reads monthly costs';
  select count(*) into n from public.cost_settings;
  assert n = 0, 'a request with a cashier token never reads settings';
  update public.cost_fixed_costs set monthly_amount = 1 where id = rent;
  execute 'reset role';
  select count(*) into n from public.cost_fixed_costs where id = rent and monthly_amount = 1500;
  assert n = 1, 'a request with a cashier token changes nothing';

  -- ---------------------------------------------------------------- another café's owner
  perform set_config('request.headers', '{}', true);
  perform set_config('request.jwt.claim.sub', other_admin::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.cost_purchases;
  assert n = 0, 'another café''s owner sees no purchases';
  select count(*) into n from public.cost_fixed_costs;
  assert n = 0, 'another café''s owner sees no monthly costs';
  select count(*) into n from public.cost_settings;
  assert n = 0, 'another café''s owner sees no settings';
  blocked := false;
  begin
    insert into public.cost_fixed_costs (restaurant_id, name, monthly_amount, starts_on) values (rid, 'Planted', 1, '2026-01-01');
  exception when insufficient_privilege then blocked := true;
  end;
  assert blocked, 'another café''s owner cannot add a monthly cost here';
  blocked := false;
  begin
    insert into public.cost_purchases (restaurant_id, material_id, purchased_on, pack_count, pack_size, pack_unit, total_paid)
      values (other, beans, '2026-01-05', 1, 1, 'kg', 1);
  exception when foreign_key_violation or insufficient_privilege then blocked := true;
  end;
  assert blocked, 'a purchase can''t point at another café''s material';
  execute 'reset role';

  -- Deleting a material removes its purchases.
  delete from public.cost_materials where id = beans;
  select count(*) into n from public.cost_purchases where material_id = beans;
  assert n = 0, 'purchases go with their material';

  -- ---------------------------------------------------------------- dishes sold per period
  insert into public.menu_categories (restaurant_id, name_en, name_ar) values (rid, 'Drinks', 'مشروبات') returning id into cat;
  insert into public.menu_items (restaurant_id, category_id, name_en, price) values (rid, cat, 'Tea', 2) returning id into tea;
  insert into public.menu_items (restaurant_id, category_id, name_en, price) values (rid, cat, 'Cake', 5) returning id into cake;
  insert into public.orders (restaurant_id, table_id, status, service_type) values (rid, null, 'paid', 'takeout') returning id into o1;
  insert into public.orders (restaurant_id, table_id, status, service_type) values (rid, null, 'paid', 'takeout') returning id into o2;
  insert into public.orders (restaurant_id, table_id, status, service_type) values (rid, null, 'paid', 'takeout') returning id into o3;
  insert into public.orders (restaurant_id, table_id, status, service_type) values (rid, null, 'paid', 'takeout') returning id into o4;
  insert into public.orders (restaurant_id, table_id, status, service_type) values (rid, null, 'paid', 'takeout') returning id into o5;
  insert into public.orders (restaurant_id, table_id, status, service_type) values (rid, null, 'paid', 'takeout') returning id into o6;
  insert into public.order_lines (order_id, restaurant_id, menu_item_id, name, qty, unit_price) values
    (o1, rid, tea, 'Tea', 3, 2),
    (o2, rid, tea, 'Tea', 2, 2), (o2, rid, cake, 'Cake', 1, 5),
    (o3, rid, cake, 'Cake', 2, 5),
    (o4, rid, tea, 'Tea', 9, 2),
    (o5, rid, tea, 'Tea', 4, 2),
    (o6, rid, cake, 'Cake', 6, 5);
  insert into public.payments (restaurant_id, order_id, total_due, cash_received, change_due, cashier_id, shift_id, client_id, paid_at)
  values
    -- o1: January.
    (rid, o1, 6, 6, 0, cid, sid, gen_random_uuid(), '2026-01-10 10:00+00'),
    -- o2: 21:30 UTC on 14 Feb is still 14 Feb in Tripoli.
    (rid, o2, 8.1, 8.1, 0, cid, sid, gen_random_uuid(), '2026-02-14 21:30+00'),
    -- o3: 22:30 UTC on 31 Jan is 1 Feb in Tripoli.
    (rid, o3, 10, 10, 0, cid, sid, gen_random_uuid(), '2026-01-31 22:30+00'),
    -- o6: before the range.
    (rid, o6, 30, 30, 0, cid, sid, gen_random_uuid(), '2025-12-31 10:00+00');
  -- o4: voided.
  insert into public.payments (restaurant_id, order_id, total_due, cash_received, change_due, cashier_id, shift_id, client_id, paid_at, voided_at, void_reason)
  values (rid, o4, 18, 18, 0, cid, sid, gen_random_uuid(), '2026-01-20 10:00+00', '2026-01-20 10:05+00', 'left');
  -- o5: March, one tea given back.
  insert into public.payments (restaurant_id, order_id, total_due, cash_received, change_due, cashier_id, shift_id, client_id, paid_at, refunds, refunded_total)
  values (rid, o5, 8, 8, 0, cid, sid, gen_random_uuid(), '2026-03-05 10:00+00',
          jsonb_build_array(jsonb_build_object('menu_item_id', tea, 'name', 'Tea', 'qty', 1, 'amount', 2)), 2);

  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  execute 'set local role authenticated';
  r := public.admin_dish_sales_periods('2026-01-01', '2026-03-31',
         array['2026-02-01', '2026-03-01', '2026-02-15', '2025-12-01', '2026-02-01']::date[]);
  execute 'reset role';
  assert (r->>'ok')::boolean, 'it works: ' || r::text;
  assert jsonb_array_length(r->'periods') = 4, 'four periods (a break outside the range and a repeat are ignored): ' || r::text;
  p := r->'periods'->0;
  assert p->>'from' = '2026-01-01' and p->>'to' = '2026-01-31', 'January first: ' || p::text;
  assert jsonb_array_length(p->'dishes') = 1 and (p->'dishes'->0->>'qty')::int = 3,
    'January: 3 tea; the voided sale and December''s do not count: ' || p::text;
  p := r->'periods'->1;
  assert p->>'from' = '2026-02-01' and p->>'to' = '2026-02-14', 'then 1–14 Feb: ' || p::text;
  assert (select (d->>'qty')::int from jsonb_array_elements(p->'dishes') d where d->>'id' = cake::text) = 3,
    'cakes paid late on 14 Feb and just after midnight on 1 Feb in Tripoli: ' || p::text;
  assert (select (d->>'qty')::int from jsonb_array_elements(p->'dishes') d where d->>'id' = tea::text) = 2,
    'two tea: ' || p::text;
  assert (select (d->>'total')::numeric from jsonb_array_elements(p->'dishes') d where d->>'id' = tea::text) = 3.6,
    'receipt-level discount allocated to tea: ' || p::text;
  assert (select (d->>'total')::numeric from jsonb_array_elements(p->'dishes') d where d->>'id' = cake::text) = 14.5,
    'receipt-level discount allocated only to cake on that receipt: ' || p::text;
  p := r->'periods'->2;
  assert p->>'from' = '2026-02-15' and p->>'to' = '2026-02-28' and p->'dishes' = '[]'::jsonb, 'nothing sold 15–28 Feb: ' || p::text;
  p := r->'periods'->3;
  assert (p->'dishes'->0->>'qty')::int = 3 and (p->'dishes'->0->>'total')::numeric = 6, 'March: 4 tea less 1 given back: ' || p::text;

  execute 'set local role authenticated';
  r := public.admin_dish_sales_periods('2026-01-01', '2026-01-31', null);
  assert (r->>'ok')::boolean and jsonb_array_length(r->'periods') = 1, 'no breaks: one period: ' || r::text;
  r := public.admin_dish_sales_periods('2026-02-01', '2026-01-01', null);
  assert not (r->>'ok')::boolean, 'backwards is refused: ' || r::text;
  r := public.admin_dish_sales_periods('2025-01-01', '2026-03-01', null);
  assert not (r->>'ok')::boolean, 'over a year is refused: ' || r::text;
  r := public.admin_dish_sales_periods('2026-01-01', '2026-01-31', array(select '2026-01-01'::date + g from generate_series(1, 401) g));
  assert not (r->>'ok')::boolean, 'too many breaks are refused: ' || r::text;
  execute 'reset role';

  perform set_config('request.jwt.claim.sub', other_admin::text, true);
  execute 'set local role authenticated';
  r := public.admin_dish_sales_periods('2026-01-01', '2026-03-31', null);
  execute 'reset role';
  assert r->'periods'->0->'dishes' = '[]'::jsonb, 'another café''s owner sees no sales: ' || r::text;

  raise notice 'cost_profit_test: all checks passed';
end;
$test$;

rollback;
