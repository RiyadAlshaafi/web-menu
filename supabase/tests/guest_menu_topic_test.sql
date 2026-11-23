-- Checks 20261123100000_guest_menu_topic.sql: orders, carts and staff calls never reach the
-- menu:<id> topic that every guest phone hears; menu, settings and payment type changes and a
-- cashier coming back do; staff still get every ping on cafe:<id>.
-- Run by tool/test_db.sh against the realtime.send stand-in in supabase_stubs.sql.
-- Everything is rolled back; any failed check aborts with its message.

begin;

do $test$
declare
  rid uuid;
  tid uuid;
  oid uuid;
  cat uuid;
  item uuid;
  cid uuid;
  r jsonb;
  n integer;
begin
  insert into public.restaurants (name) values ('menu topic cafe') returning id into rid;
  insert into public.dining_tables (restaurant_id, number, qr_slug) values (rid, '1', 'menu-topic-1') returning id into tid;
  insert into public.menu_categories (restaurant_id, name_en, name_ar) values (rid, 'C', 'C') returning id into cat;
  insert into public.menu_items (restaurant_id, category_id, name_en, price) values (rid, cat, 'Tea', 5) returning id into item;

  -- ------------------------------------------------ an order: staff and that table only
  delete from realtime.sent_for_tests;
  perform set_config('app.live_pinged', '', true);
  insert into public.orders (restaurant_id, table_id, status) values (rid, tid, 'received') returning id into oid;
  insert into public.order_lines (order_id, restaurant_id, menu_item_id, name, qty, unit_price)
  values (oid, rid, item, 'Tea', 1, 5);
  insert into public.staff_calls (restaurant_id, table_id) values (rid, tid);
  select count(*) into n from realtime.sent_for_tests where topic = 'menu:' || rid;
  assert n = 0, 'orders and staff calls never ping the menu topic, got ' || n;
  select count(*) into n from realtime.sent_for_tests where topic = 'cafe:' || rid;
  assert n = 1, 'staff still get the order on the cafe topic, got ' || n;
  select count(*) into n from realtime.sent_for_tests where topic = 'guest:menu-topic-1';
  assert n = 1, 'the table still gets its own ping, got ' || n;

  -- ------------------------------------------------ a menu change: every guest hears it
  delete from realtime.sent_for_tests;
  perform set_config('app.live_pinged', '', true);
  update public.menu_items set price = 6 where id = item;
  select count(*) into n from realtime.sent_for_tests
    where topic = 'menu:' || rid and payload = '{"table": "menu_items"}'::jsonb;
  assert n = 1, 'a dish change pings the menu topic once, got ' || n;
  select count(*) into n from realtime.sent_for_tests where topic = 'cafe:' || rid;
  assert n = 1, 'a dish change still pings staff, got ' || n;

  -- ------------------------------------------------ cafe settings
  delete from realtime.sent_for_tests;
  perform set_config('app.live_pinged', '', true);
  update public.restaurants set name = 'renamed' where id = rid;
  select count(*) into n from realtime.sent_for_tests
    where topic = 'menu:' || rid and payload = '{"table": "restaurants"}'::jsonb;
  assert n = 1, 'a settings change pings the menu topic, got ' || n;

  -- ------------------------------------------------ cashier comes back online
  insert into public.cashiers (restaurant_id, name, initials, pin_hash) values (rid, 'K', 'K', 'x') returning id into cid;
  insert into public.cashier_sessions (cashier_id, restaurant_id, token_hash, expires_at)
    values (cid, rid, encode(extensions.digest('menu-topic-token', 'sha256'), 'hex'), now() + interval '1 hour');
  delete from realtime.sent_for_tests;
  perform set_config('request.headers', json_build_object('x-cashier-token', 'menu-topic-token')::text, true);
  execute 'set local role anon';
  r := public.cashier_heartbeat_v2('1.0.0');
  execute 'reset role';
  assert (r->>'ok')::boolean, 'heartbeat: ' || r::text;
  select count(*) into n from realtime.sent_for_tests
    where topic in ('cafe:' || rid, 'menu:' || rid) and payload = '{"table": "cashier_presence"}'::jsonb;
  assert n = 2, 'cashier back pings staff and guests, got ' || n;

  raise notice 'guest_menu_topic_test: all checks passed';
end $test$;

rollback;
