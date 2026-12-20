-- Checks 20261220120000_material_stock.sql: a material is untracked until the owner counts it;
-- an upsert of an older copy never changes its stock; purchases add what was received and a
-- correction or delete changes it by the difference (not after a later count); each dish sold
-- takes recipe amount × qty × (1 + loss %), lines with no amount and untracked materials are
-- skipped, a sold line is taken once, a split bill does not take twice, stock may go below 0
-- without making the dish sold out; counts return the difference; cashiers and another café's
-- owner see and change nothing.
-- Run by tool/test_db.sh. Everything is rolled back; any failed check aborts with its message.

begin;

do $test$
declare
  r jsonb;
  rid uuid;
  other uuid;
  cat uuid;
  latte uuid;
  cake uuid;
  admin_id uuid;
  other_admin uuid;
  cid uuid;
  sid uuid;
  t1 uuid;
  o1 uuid;
  latte_line uuid;
  beans uuid := gen_random_uuid();
  milk uuid := gen_random_uuid();
  sugar uuid := gen_random_uuid();
  cups uuid := gen_random_uuid();
  bag uuid := gen_random_uuid();
  carton uuid := gen_random_uuid();
  n integer;
  v numeric;
  blocked boolean;
begin
  insert into public.restaurants (name) values ('stock cost cafe') returning id into rid;
  insert into public.restaurants (name) values ('other stock cafe') returning id into other;
  insert into public.menu_categories (restaurant_id, name_en, name_ar) values (rid, 'Coffee', 'قهوة') returning id into cat;
  insert into public.menu_items (restaurant_id, category_id, name_en, price) values (rid, cat, 'Latte', 5) returning id into latte;
  insert into public.menu_items (restaurant_id, category_id, name_en, price) values (rid, cat, 'Cake', 4) returning id into cake;
  alter table auth.users disable trigger user;
  insert into auth.users (email) values ('owner@stock.test') returning id into admin_id;
  insert into auth.users (email) values ('other@stock.test') returning id into other_admin;
  alter table auth.users enable trigger user;
  insert into public.profiles (id, restaurant_id) values (admin_id, rid), (other_admin, other);
  insert into public.cashiers (restaurant_id, name, initials, pin_hash) values (rid, 'C', 'C', 'x') returning id into cid;
  insert into public.cashier_sessions (cashier_id, restaurant_id, token_hash, expires_at)
    values (cid, rid, encode(extensions.digest('mstock-token', 'sha256'), 'hex'), now() + interval '1 hour') returning id into sid;
  insert into public.cashier_presence (session_id, restaurant_id, last_seen) values (sid, rid, now());
  insert into public.dining_tables (restaurant_id, number, qr_slug, status, guests) values (rid, 'M1', 'mstock-1', 'dining', 2) returning id into t1;

  -- ---------------------------------------------------------------- the owner sets up
  perform set_config('request.headers', '{}', true);
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  execute 'set local role authenticated';
  -- A new material starts untracked, even if the app sends an amount.
  insert into public.cost_materials (id, restaurant_id, name, price_unit, stock_qty, loss_percent)
    values (beans, rid, 'Beans', 'kg', 50, 10);
  insert into public.cost_materials (id, restaurant_id, name, price_unit) values (milk, rid, 'Milk', 'l');
  insert into public.cost_materials (id, restaurant_id, name, price_unit) values (sugar, rid, 'Sugar', 'g');
  insert into public.cost_materials (id, restaurant_id, name, price_unit) values (cups, rid, 'Cups', 'pc');
  -- Latte: 18 g beans (+10% loss), 200 ml milk, sugar (untracked), a cup with no amount yet.
  insert into public.cost_recipe_lines (restaurant_id, menu_item_id, material_id, unit, amount, amount_low, amount_high)
    values (rid, latte, beans, 'g', 18, 17, 20), (rid, latte, milk, 'ml', 200, null, null),
           (rid, latte, sugar, 'g', 5, null, null), (rid, latte, cups, 'pc', null, null, null);
  select stock_qty into v from public.cost_materials where id = beans;
  assert v is null, 'a new material starts untracked, got ' || coalesce(v::text, 'null');

  blocked := false;
  begin
    update public.cost_materials set loss_percent = 120 where id = beans;
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a loss over 100% is refused';

  -- Counting starts tracking.
  r := public.count_material_stock(beans, 1);
  assert (r->>'ok')::boolean and r->>'expected' is null and r->>'difference' is null, 'first count: ' || r::text;
  r := public.count_material_stock(milk, 10);
  r := public.count_material_stock(cups, 100);
  select stock_qty into v from public.cost_materials where id = beans;
  assert v = 1, 'beans counted at 1 kg, got ' || v;

  -- Saving an older copy (an upsert or update) keeps the stock.
  insert into public.cost_materials (id, restaurant_id, name, price_unit, stock_qty)
    values (beans, rid, 'Beans', 'kg', 999)
    on conflict (id) do update set name = excluded.name, stock_qty = excluded.stock_qty;
  update public.cost_materials set stock_qty = 5 where id = beans;
  select stock_qty into v from public.cost_materials where id = beans;
  assert v = 1, 'an upsert never changes stock, got ' || v;

  -- The owner cannot write stock history directly.
  blocked := false;
  begin
    insert into public.cost_stock_moves (restaurant_id, material_id, kind, change) values (rid, beans, 'count', 5);
  exception when insufficient_privilege then blocked := true;
  end;
  assert blocked, 'the owner cannot write stock moves';

  -- ---------------------------------------------------------------- purchases
  insert into public.cost_purchases (id, restaurant_id, material_id, purchased_on, pack_count, pack_size, pack_unit, total_paid)
    values (bag, rid, beans, current_date, 2, 1, 'kg', 80);
  select stock_qty into v from public.cost_materials where id = beans;
  assert v = 3, '2 × 1 kg adds 2 kg, got ' || v;
  -- A retried save of the same purchase adds nothing more.
  insert into public.cost_purchases (id, restaurant_id, material_id, purchased_on, pack_count, pack_size, pack_unit, total_paid)
    values (bag, rid, beans, current_date, 2, 1, 'kg', 80)
    on conflict (id) do update set pack_count = excluded.pack_count;
  select stock_qty into v from public.cost_materials where id = beans;
  assert v = 3, 'a retried purchase is added once, got ' || v;
  -- Corrected to 2 × 500 g: the stock follows.
  update public.cost_purchases set pack_size = 500, pack_unit = 'g' where id = bag;
  select stock_qty into v from public.cost_materials where id = beans;
  assert v = 2, 'a corrected purchase changes stock by the difference, got ' || v;
  -- A purchase of an untracked material changes nothing.
  insert into public.cost_purchases (restaurant_id, material_id, purchased_on, pack_count, pack_size, pack_unit, total_paid)
    values (rid, sugar, current_date, 1, 1, 'kg', 5);
  select stock_qty into v from public.cost_materials where id = sugar;
  assert v is null, 'sugar stays untracked';
  -- 1 L of milk bought, then deleted.
  insert into public.cost_purchases (id, restaurant_id, material_id, purchased_on, pack_count, pack_size, pack_unit, total_paid)
    values (carton, rid, milk, current_date, 1, 1, 'l', 3);
  select stock_qty into v from public.cost_materials where id = milk;
  assert v = 11, 'milk 10 + 1 = 11, got ' || v;
  delete from public.cost_purchases where id = carton;
  select stock_qty into v from public.cost_materials where id = milk;
  assert v = 10, 'a deleted purchase takes its amount back, got ' || v;
  execute 'reset role';

  -- ---------------------------------------------------------------- a cashier sells
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.headers', json_build_object('x-cashier-token', 'mstock-token')::text, true);
  execute 'set local role anon';
  r := public.quick_takeout_receipt(jsonb_build_array(
    jsonb_build_object('menu_item_id', latte, 'qty', 2),
    jsonb_build_object('menu_item_id', cake, 'qty', 1)
  ), null);
  assert (r->>'ok')::boolean, 'takeout: ' || r::text;
  -- Cashiers never see stock or count it.
  blocked := false;
  begin
    select count(*) into n from public.cost_stock_moves;
  exception when insufficient_privilege then blocked := true;
  end;
  assert blocked, 'a cashier cannot read stock moves';
  blocked := false;
  begin
    r := public.count_material_stock(beans, 0);
  exception when insufficient_privilege then blocked := true;
  end;
  assert blocked, 'a cashier cannot count';
  execute 'reset role';

  -- 2 lattes: 2 × 18 g × 1.1 = 39.6 g beans, 2 × 200 ml = 0.4 L milk.
  select stock_qty into v from public.cost_materials where id = beans;
  assert v = 1.9604, 'beans 2 − 0.0396 = 1.9604 kg, got ' || v;
  select stock_qty into v from public.cost_materials where id = milk;
  assert v = 9.6, 'milk 10 − 0.4 = 9.6 L, got ' || v;
  select stock_qty into v from public.cost_materials where id = cups;
  assert v = 100, 'a recipe line with no amount takes nothing, got ' || v;
  select count(*) into n from public.cost_stock_moves where material_id = sugar;
  assert n = 0, 'an untracked material gets no moves';

  -- A sold line takes its materials once, even when asked again.
  select id into latte_line from public.order_lines where menu_item_id = latte and restaurant_id = rid limit 1;
  perform private.move_line_materials(latte_line, rid, latte, 2, 'sale', -1);
  select stock_qty into v from public.cost_materials where id = beans;
  assert v = 1.9604, 'a sold line is taken once, got ' || v;

  -- ---------------------------------------------------------------- a split bill
  insert into public.orders (restaurant_id, table_id, table_number, status) values (rid, t1, 'M1', 'served') returning id into o1;
  insert into public.order_lines (order_id, restaurant_id, menu_item_id, name, qty, unit_price)
    values (o1, rid, latte, 'Latte', 3, 5) returning id into latte_line;
  select stock_qty into v from public.cost_materials where id = milk;
  assert v = 9, 'three lattes on the tab take 0.6 L, got ' || v;
  perform set_config('request.headers', json_build_object('x-cashier-token', 'mstock-token')::text, true);
  execute 'set local role anon';
  r := public.open_shift();
  r := public.settle_part(t1, jsonb_build_array(jsonb_build_object('line_id', latte_line, 'qty', 1)), 10);
  execute 'reset role';
  assert (r->>'ok')::boolean, 'split: ' || r::text;
  select stock_qty into v from public.cost_materials where id = milk;
  assert v = 9, 'a split bill does not take the milk twice, got ' || v;
  select count(*) into n from public.cost_stock_moves where material_id = milk and kind = 'split' and change = 0.2;
  assert n = 1, 'the split gives back one latte of milk';

  -- ---------------------------------------------------------------- running out
  insert into public.order_lines (order_id, restaurant_id, menu_item_id, name, qty, unit_price)
    values (o1, rid, latte, 'Latte', 50, 5);
  select stock_qty into v from public.cost_materials where id = milk;
  assert v = -1, 'stock may go below 0 (9 − 10 = −1), got ' || v;
  select count(*) into n from public.menu_items where id = latte and not sold_out;
  assert n = 1, 'running out of a material only warns: the dish keeps selling';

  -- ---------------------------------------------------------------- the owner counts
  perform set_config('request.headers', '{}', true);
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  execute 'set local role authenticated';
  -- Beans: 1.9604 − 3 lattes (0.0594) − 50 lattes (0.99) = 0.911 kg expected; 0.9 kg counted.
  r := public.count_material_stock(beans, 0.9);
  assert (r->>'ok')::boolean and (r->>'expected')::numeric = 0.911 and (r->>'difference')::numeric = -0.011,
    'count returns expected and difference: ' || r::text;
  select count(*) into n from public.cost_stock_moves where material_id = beans and kind = 'count' and expected = 0.911 and counted = 0.9;
  assert n = 1, 'the count is kept';
  -- A purchase corrected after a later count leaves the counted amount alone.
  update public.cost_purchases set pack_size = 1, pack_unit = 'kg' where id = bag;
  select stock_qty into v from public.cost_materials where id = beans;
  assert v = 0.9, 'a count already says what is there, got ' || v;
  r := public.count_material_stock(beans, -1);
  assert r->>'error' = 'bad amount', 'a negative count is refused: ' || r::text;
  select count(*) into n from public.cost_stock_moves;
  assert n > 0, 'the owner reads the stock history';
  -- Switching kg to g converts the amount: 0.9 kg is 900 g, not 0.9 g.
  update public.cost_materials set price_unit = 'g' where id = beans;
  select stock_qty into v from public.cost_materials where id = beans;
  assert v = 900, 'kg to g converts the stock, got ' || v;
  update public.cost_materials set price_unit = 'kg' where id = beans;
  -- Null stops tracking.
  r := public.count_material_stock(cups, null);
  select stock_qty into v from public.cost_materials where id = cups;
  assert v is null, 'cups untracked again';
  execute 'reset role';

  -- ---------------------------------------------------------------- another café's owner
  perform set_config('request.jwt.claim.sub', other_admin::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.cost_stock_moves;
  assert n = 0, 'another café sees no stock moves';
  r := public.count_material_stock(beans, 0);
  assert r->>'error' = 'not found', 'another café cannot count our beans: ' || r::text;
  execute 'reset role';

  -- Deleting a material deletes its history.
  delete from public.cost_materials where id = milk;
  select count(*) into n from public.cost_stock_moves where material_id = milk;
  assert n = 0, 'a deleted material takes its history with it';
  raise notice 'material_stock_test: all checks passed';
end;
$test$;

rollback;
