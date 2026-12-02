-- Completed-day activity, tenant separation, unknown storage and vendor authorization.
begin;

do $test$
declare
  r jsonb;
  c jsonb;
  other_c jsonb;
  empty_c jsonb;
  rid uuid := (select id from public.restaurants where slot = 2);
  other_rid uuid := (select id from public.restaurants where slot = 3);
  empty_rid uuid := (select id from public.restaurants where slot = 4);
  cid uuid;
  sid uuid;
  ord uuid;
  takeout_ord uuid;
  tbl uuid;
  today date := (now() at time zone 'Africa/Tripoli')::date;
  yesterday_start timestamptz := ((now() at time zone 'Africa/Tripoli')::date - 1)::timestamp at time zone 'Africa/Tripoli';
  start_at timestamptz := ((now() at time zone 'Africa/Tripoli')::date - 7)::timestamp at time zone 'Africa/Tripoli';
  end_at timestamptz := (now() at time zone 'Africa/Tripoli')::date::timestamp at time zone 'Africa/Tripoli';
begin
  insert into public.dev_access (password_hash)
  values (extensions.crypt('usage-pw', extensions.gen_salt('bf', 4)));
  -- Do not depend on fixture traffic from unrelated tests or slots.
  delete from public.orders where restaurant_id in (rid, other_rid, empty_rid);
  delete from public.guest_visit_days where restaurant_id in (rid, other_rid, empty_rid);
  delete from storage.objects where bucket_id = 'menu-images';

  insert into public.cashiers (restaurant_id, name, initials, pin_hash)
  values (rid, 'Usage', 'U', 'x') returning id into cid;
  insert into public.shifts (restaurant_id, cashier_id) values (rid, cid) returning id into sid;
  insert into public.dining_tables (restaurant_id, number, qr_slug)
  values (rid, 'usage', 'usage-test-table') returning id into tbl;
  -- One dine-in and one takeout receipt yesterday. Joining raw rows by café
  -- would multiply these into four rows, so report aggregates independently.
  insert into public.orders (restaurant_id, table_id, status, service_type, created_at)
  values (rid, tbl, 'served', 'dine_in', yesterday_start) returning id into ord;
  insert into public.orders (restaurant_id, table_id, status, service_type, created_at)
  values (rid, null, 'served', 'takeout', yesterday_start + interval '1 hour') returning id into takeout_ord;
  insert into public.payments (restaurant_id, order_id, table_id, total_due, cash_received, change_due, cashier_id, shift_id, client_id, paid_at)
  values
    (rid, ord, tbl, 3, 3, 0, cid, sid, gen_random_uuid(), yesterday_start + interval '2 hours'),
    (rid, takeout_ord, null, 4, 4, 0, cid, sid, gen_random_uuid(), yesterday_start + interval '3 hours');
  -- Start inclusive, end exclusive; today's and older rows do not leak in.
  insert into public.orders (restaurant_id, table_id, service_type, created_at) values
    (rid, null, 'takeout', start_at),
    (rid, null, 'takeout', start_at - interval '1 microsecond'),
    (rid, null, 'takeout', end_at),
    (other_rid, null, 'takeout', yesterday_start);
  insert into public.guest_visit_days (restaurant_id, day, visitors) values
    (rid, today - 1, 8), (rid, today - 7, 2), (rid, today - 8, 50),
    (rid, today, 99), (other_rid, today - 1, 21);
  insert into storage.objects (bucket_id, name, metadata) values
    ('menu-images', rid::text || '/a.png', '{"size":1000}'),
    ('menu-images', rid::text || '/b.png', '{"size":"500"}'),
    ('menu-images', other_rid::text || '/unknown.png', '{}'),
    ('menu-images', other_rid::text || '/bad.png', '{"size":"not-a-number"}'),
    ('menu-images', other_rid::text || '/huge.png', '{"size":"9999999999999999999999999"}'),
    ('menu-images', other_rid::text || '/negative.png', '{"size":-1}'),
    ('menu-images', 'unassigned/a.png', '{"size":700}'),
    ('other-bucket', rid::text || '/not-menu.png', '{"size":9000}');

  execute 'set local role anon';
  r := public.vendor_cafe_usage('wrong', 7);
  execute 'reset role';
  assert r = '{"ok":false}'::jsonb, 'wrong password reveals no metrics';
  execute 'set local role authenticated';
  r := public.vendor_cafe_usage('wrong', 7);
  execute 'reset role';
  assert r = '{"ok":false}'::jsonb, 'a JWT alone does not authorize vendor reads';
  assert not exists (
    select 1 from pg_proc p cross join lateral aclexplode(p.proacl) a
    where p.oid = 'public.vendor_cafe_usage(text,integer)'::regprocedure
      and a.grantee = 0 and a.privilege_type = 'EXECUTE'
  ), 'PUBLIC cannot execute';

  -- Deliberately use another connection timezone; day boundaries must stay Tripoli.
  perform set_config('TimeZone', 'Pacific/Honolulu', true);
  execute 'set local role anon';
  r := public.vendor_cafe_usage('usage-pw', 7);
  execute 'reset role';
  assert (r->>'ok')::boolean, 'correct password works';
  assert r->>'timezone' = 'Africa/Tripoli' and (r->>'span_days')::integer = 7, 'explicit calendar';
  assert (r->>'period_start')::date = today - 7 and (r->>'period_end')::date = today - 1, 'seven completed days';
  assert (r->>'sampled_at')::timestamptz = now(), 'fresh sample timestamp';
  select x into c from jsonb_array_elements(r->'cafes') x where x->>'id' = rid::text;
  select x into other_c from jsonb_array_elements(r->'cafes') x where x->>'id' = other_rid::text;
  select x into empty_c from jsonb_array_elements(r->'cafes') x where x->>'id' = empty_rid::text;
  assert c is not null and other_c is not null and empty_c is not null, 'all slots are represented';
  assert (c->>'orders_yesterday')::int = 2, 'dine-in plus takeout counted once each';
  assert (c->>'payments_yesterday')::int = 2, 'two independent receipts do not multiply orders';
  assert (c->>'orders_period')::int = 3 and (c->>'payments_period')::int = 2, 'bounded independent totals';
  assert (c->>'visitors_period')::int = 10 and (c->>'visitors_yesterday')::int = 8, 'visitor-days exclude today';
  assert jsonb_array_length(c->'days') = 7 and (c->'days'->0->>'day')::date = today - 7
    and (c->'days'->6->>'day')::date = today - 1, 'dense ordered daily series';
  assert (c->'days'->0->>'orders')::int = 1 and (c->'days'->1->>'orders')::int = 0, 'inclusive start and zero-filled gap';
  assert (other_c->>'orders_period')::int = 1 and (other_c->>'visitors_period')::int = 21, 'tenant aggregates do not mix';
  assert (empty_c->>'orders_period')::int = 0 and (empty_c->>'visitors_period')::int = 0
    and (empty_c->>'storage_bytes')::bigint = 0, 'an empty cafe reports measured zero';
  assert (c->>'storage_bytes')::bigint = 1500 and (c->>'storage_objects')::int = 2, 'only cafe menu files attributed';
  assert other_c->'storage_bytes' = 'null'::jsonb and (other_c->>'storage_unknown_objects')::int = 4,
    'missing, malformed, oversized and negative sizes mean unknown, not zero';
  assert (r->>'storage_unattributed_bytes')::int = 700 and (r->>'storage_unattributed_objects')::int = 1,
    'unassigned menu files retained separately';

  r := public.vendor_cafe_usage('usage-pw', 30);
  select x into c from jsonb_array_elements(r->'cafes') x where x->>'id' = rid::text;
  assert (r->>'span_days')::int = 30 and jsonb_array_length(c->'days') = 30, 'thirty completed days supported';
  assert (c->>'orders_period')::int = 4 and (c->>'visitors_period')::int = 60, 'larger window includes older rows';
  r := public.vendor_cafe_usage('usage-pw');
  assert (r->>'span_days')::int = 30, 'default is thirty days';
  r := public.vendor_cafe_usage('usage-pw', 90);
  assert not (r->>'ok')::boolean and r->>'error' = 'Choose 7 or 30 days.', 'unsupported spans rejected';
  r := public.vendor_cafe_usage('usage-pw', null);
  assert not (r->>'ok')::boolean, 'null span rejected';
end
$test$;

rollback;
