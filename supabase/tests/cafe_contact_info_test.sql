-- Checks 20261202100000_cafe_contact_info.sql: a new cafe shows no contact details, the admin can
-- save them, guest_menu hands only the known keys to the guest page, and the column stays a
-- small JSON object.
-- Run by tool/test_db.sh. Everything is rolled back; any failed check aborts with its message.

begin;

do $test$
declare
  r jsonb;
  rid uuid;
  admin_id uuid;
  blocked boolean;
begin
  insert into public.restaurants (name) values ('contact cafe') returning id into rid;
  insert into public.dining_tables (restaurant_id, number, qr_slug) values (rid, 'C1', 'contact-slug-1');
  alter table auth.users disable trigger user;
  insert into auth.users (email) values ('admin@contact-info.test') returning id into admin_id;
  alter table auth.users enable trigger user;
  insert into public.profiles (id, restaurant_id) values (admin_id, rid);

  -- ---------------------------------------------------------------- nothing saved yet
  perform set_config('request.headers', '{}', true);
  execute 'set local role anon';
  r := public.guest_menu('contact-slug-1');
  assert r->'cafe'->'contact' = '{}'::jsonb, 'a new cafe has no contact details: ' || r::text;
  execute 'reset role';

  -- ---------------------------------------------------------------- the admin saves them
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  execute 'set local role authenticated';
  update public.restaurants
    set contact_info = '{"phone":"0919806868","address":"Main street","instagram":"mycafe","secret":"x"}'
    where id = rid;
  execute 'reset role';

  execute 'set local role anon';
  r := public.guest_menu('contact-slug-1');
  assert r->'cafe'->'contact'->>'phone' = '0919806868', 'the phone reaches guests: ' || r::text;
  assert r->'cafe'->'contact'->>'instagram' = 'mycafe', 'instagram reaches guests';
  assert not (r->'cafe'->'contact' ? 'secret'), 'unknown keys stay private';
  assert not (r->'cafe'->'contact' ? 'facebook'), 'empty keys are left out';
  execute 'reset role';

  -- ---------------------------------------------------------------- only a JSON object
  blocked := false;
  begin
    update public.restaurants set contact_info = '[]' where id = rid;
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a non-object is refused';

  raise notice 'cafe_contact_info_test: all checks passed';
end;
$test$;

rollback;
