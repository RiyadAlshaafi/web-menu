-- Checks 20261203120000_material_costs.sql: the café owner can save materials and recipe lines;
-- cashiers (anon with a cashier token), an owner login carrying a cashier token, and another
-- café's owner see and change nothing. Units never mix weight and volume, amounts stay in order,
-- and a retried upsert keeps one row.
-- Run by tool/test_db.sh. Everything is rolled back; any failed check aborts with its message.

begin;

do $test$
declare
  rid uuid;
  other uuid;
  cat uuid;
  latte uuid;
  other_dish uuid;
  admin_id uuid;
  other_admin uuid;
  cid uuid;
  beans uuid := gen_random_uuid();
  milk uuid := gen_random_uuid();
  line_id uuid := gen_random_uuid();
  n integer;
  blocked boolean;
begin
  insert into public.restaurants (name) values ('cost cafe') returning id into rid;
  insert into public.restaurants (name) values ('other cost cafe') returning id into other;
  insert into public.menu_categories (restaurant_id, name_en, name_ar) values (rid, 'Coffee', 'قهوة') returning id into cat;
  insert into public.menu_items (restaurant_id, category_id, name_en, price) values (rid, cat, 'Latte', 5) returning id into latte;
  insert into public.menu_categories (restaurant_id, name_en, name_ar) values (other, 'Tea', 'شاي') returning id into cat;
  insert into public.menu_items (restaurant_id, category_id, name_en, price) values (other, cat, 'Tea', 2) returning id into other_dish;
  alter table auth.users disable trigger user;
  insert into auth.users (email) values ('owner@costs.test') returning id into admin_id;
  insert into auth.users (email) values ('other@costs.test') returning id into other_admin;
  alter table auth.users enable trigger user;
  insert into public.profiles (id, restaurant_id) values (admin_id, rid), (other_admin, other);
  insert into public.cashiers (restaurant_id, name, initials, pin_hash) values (rid, 'C', 'C', 'x') returning id into cid;
  insert into public.cashier_sessions (cashier_id, restaurant_id, token_hash, expires_at)
    values (cid, rid, encode(extensions.digest('cost-token', 'sha256'), 'hex'), now() + interval '1 hour');

  -- ---------------------------------------------------------------- the owner saves
  perform set_config('request.headers', '{}', true);
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  execute 'set local role authenticated';
  insert into public.cost_materials (id, restaurant_id, name, price_unit, pack_count, pack_size, pack_unit, total_paid)
    values (beans, rid, 'Beans', 'kg', 2, 1, 'kg', 80);
  -- A retry of the same save keeps one row.
  insert into public.cost_materials (id, restaurant_id, name, price_unit, pack_count, pack_size, pack_unit, total_paid)
    values (beans, rid, 'Beans', 'kg', 2, 1, 'kg', 80)
    on conflict (id) do update set total_paid = excluded.total_paid;
  insert into public.cost_materials (id, restaurant_id, name, price_unit) values (milk, rid, 'Milk', 'l');
  insert into public.cost_recipe_lines (id, restaurant_id, menu_item_id, material_id, unit, amount, amount_low, amount_high)
    values (line_id, rid, latte, beans, 'g', 18, 17, 20);
  select count(*) into n from public.cost_materials;
  assert n = 2, 'the owner sees their two materials, got ' || n;
  select count(*) into n from public.cost_recipe_lines;
  assert n = 1, 'the owner sees the recipe line';

  -- Weight and volume never mix.
  blocked := false;
  begin
    insert into public.cost_recipe_lines (restaurant_id, menu_item_id, material_id, unit, amount) values (rid, latte, milk, 'g', 5);
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a gram amount of a litre-priced material is refused';
  blocked := false;
  begin
    insert into public.cost_materials (restaurant_id, name, price_unit, pack_count, pack_size, pack_unit, total_paid)
      values (rid, 'Sugar', 'kg', 1, 1, 'l', 5);
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a purchase in litres for a kg-priced material is refused';
  blocked := false;
  begin
    update public.cost_materials set price_unit = 'l' where id = beans;
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a material used in a recipe cannot switch from weight to volume';

  -- Amounts stay in order, and a purchase is all or nothing.
  blocked := false;
  begin
    update public.cost_recipe_lines set amount_low = 19 where id = line_id;
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'low above usual is refused';
  blocked := false;
  begin
    insert into public.cost_materials (restaurant_id, name, price_unit, pack_count) values (rid, 'Cups', 'pc', 50);
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a half-filled purchase is refused';
  blocked := false;
  begin
    insert into public.cost_materials (restaurant_id, name, price_unit) values (rid, ' beans ', 'g');
  exception when unique_violation then blocked := true;
  end;
  assert blocked, 'a duplicate name in the same café is refused';

  -- Another café's dish can't be costed with this café's material.
  blocked := false;
  begin
    insert into public.cost_recipe_lines (restaurant_id, menu_item_id, material_id, unit, amount) values (rid, other_dish, milk, 'ml', 5);
  exception when insufficient_privilege then blocked := true;
  end;
  assert blocked, 'another café''s dish is refused';
  execute 'reset role';

  -- ---------------------------------------------------------------- a cashier sees nothing
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.headers', json_build_object('x-cashier-token', 'cost-token')::text, true);
  execute 'set local role anon';
  blocked := false;
  begin
    select count(*) into n from public.cost_materials;
  exception when insufficient_privilege then blocked := true;
  end;
  assert blocked, 'anon has no access to materials at all';
  execute 'reset role';

  -- An owner login still remembered on a till during a cashier session sees nothing either.
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.cost_materials;
  assert n = 0, 'a request with a cashier token never reads prices, got ' || n;
  select count(*) into n from public.cost_recipe_lines;
  assert n = 0, 'a request with a cashier token never reads recipes';
  update public.cost_materials set total_paid = 1 where id = beans;
  execute 'reset role';
  select total_paid into n from public.cost_materials where id = beans;
  assert n = 80, 'a request with a cashier token changes nothing';

  -- ---------------------------------------------------------------- another café's owner
  perform set_config('request.headers', '{}', true);
  perform set_config('request.jwt.claim.sub', other_admin::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.cost_materials;
  assert n = 0, 'another café''s owner sees no materials';
  blocked := false;
  begin
    insert into public.cost_materials (restaurant_id, name, price_unit) values (rid, 'Planted', 'g');
  exception when insufficient_privilege then blocked := true;
  end;
  assert blocked, 'another café''s owner cannot add a material here';
  execute 'reset role';

  -- Deleting a material removes it from recipes.
  delete from public.cost_materials where id = beans;
  select count(*) into n from public.cost_recipe_lines where id = line_id;
  assert n = 0, 'recipe lines go with their material';

  raise notice 'material_costs_test: all checks passed';
end;
$test$;

rollback;
