-- Checks 20261204120000_cost_wage_source.sql: each café's profit-report wage choice. Existing
-- settings stay unchosen (the report keeps its old results); the owner saves Automatic or Manual
-- with one of the café's own expense categories; half a choice, an unknown source and another
-- café's category are refused; a category deleted later never blocks saving; cashiers and other
-- cafés see and change nothing.
-- Run by tool/test_db.sh. Everything is rolled back; any failed check aborts with its message.

begin;

do $test$
declare
  rid uuid;
  other uuid;
  admin_id uuid;
  other_admin uuid;
  cid uuid;
  wages_cat uuid;
  stock_cat uuid;
  other_cat uuid;
  src text;
  cat uuid;
  n integer;
  blocked boolean;
begin
  insert into public.restaurants (name) values ('wage cafe') returning id into rid;
  insert into public.restaurants (name) values ('other wage cafe') returning id into other;
  alter table auth.users disable trigger user;
  insert into auth.users (email) values ('owner@wages.test') returning id into admin_id;
  insert into auth.users (email) values ('other@wages.test') returning id into other_admin;
  alter table auth.users enable trigger user;
  insert into public.profiles (id, restaurant_id) values (admin_id, rid), (other_admin, other);
  insert into public.cashiers (restaurant_id, name, initials, pin_hash) values (rid, 'C', 'C', 'x') returning id into cid;
  insert into public.cashier_sessions (cashier_id, restaurant_id, token_hash, expires_at)
    values (cid, rid, encode(extensions.digest('wage-token', 'sha256'), 'hex'), now() + interval '1 hour');
  insert into public.expense_categories (restaurant_id, name_en, name_ar) values (rid, 'Salaries', 'رواتب') returning id into wages_cat;
  insert into public.expense_categories (restaurant_id, name_en, name_ar) values (rid, 'Stock purchases', 'مشتريات') returning id into stock_cat;
  insert into public.expense_categories (restaurant_id, name_en, name_ar) values (other, 'Wages', 'أجور') returning id into other_cat;

  -- ---------------------------------------------------------------- settings saved before the choice
  insert into public.cost_settings (restaurant_id, excluded_expense_keys) values (rid, array['withdrawal']);
  select wage_source, wage_category_id into src, cat from public.cost_settings where restaurant_id = rid;
  assert src is null and cat is null, 'existing settings stay unchosen, so old results are kept';

  -- ---------------------------------------------------------------- the owner chooses
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  perform set_config('request.headers', '{}', true);
  execute 'set local role authenticated';
  insert into public.cost_settings (restaurant_id, excluded_expense_keys, wage_source, wage_category_id)
    values (rid, array['withdrawal', stock_cat::text], 'automatic', wages_cat)
    on conflict (restaurant_id) do update set excluded_expense_keys = excluded.excluded_expense_keys,
      wage_source = excluded.wage_source, wage_category_id = excluded.wage_category_id;
  select wage_source, wage_category_id into src, cat from public.cost_settings where restaurant_id = rid;
  assert src = 'automatic' and cat = wages_cat, 'Automatic with the wage category is saved';
  select cardinality(excluded_expense_keys) into n from public.cost_settings where restaurant_id = rid;
  assert n = 2, 'the types left out are saved alongside';

  update public.cost_settings set wage_source = 'manual' where restaurant_id = rid;
  select wage_source into src from public.cost_settings where restaurant_id = rid;
  assert src = 'manual', 'the owner can switch to Manual';

  blocked := false;
  begin
    update public.cost_settings set wage_category_id = null where restaurant_id = rid;
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a source needs a wage category';
  blocked := false;
  begin
    update public.cost_settings set wage_source = null where restaurant_id = rid;
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'a wage category needs a source';
  blocked := false;
  begin
    update public.cost_settings set wage_source = 'both' where restaurant_id = rid;
  exception when check_violation then blocked := true;
  end;
  assert blocked, 'only automatic or manual';
  blocked := false;
  begin
    update public.cost_settings set wage_category_id = other_cat where restaurant_id = rid;
  exception when foreign_key_violation then blocked := true;
  end;
  assert blocked, 'another café''s expense category is refused';
  blocked := false;
  begin
    update public.cost_settings set wage_category_id = gen_random_uuid() where restaurant_id = rid;
  exception when foreign_key_violation then blocked := true;
  end;
  assert blocked, 'an unknown expense category is refused';
  execute 'reset role';

  -- ---------------------------------------------------------------- the category is deleted later
  delete from public.expense_categories where id = wages_cat;
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  execute 'set local role authenticated';
  insert into public.cost_settings (restaurant_id, excluded_expense_keys, wage_source, wage_category_id)
    values (rid, array['withdrawal'], 'manual', wages_cat)
    on conflict (restaurant_id) do update set excluded_expense_keys = excluded.excluded_expense_keys,
      wage_source = excluded.wage_source, wage_category_id = excluded.wage_category_id;
  select cardinality(excluded_expense_keys) into n from public.cost_settings where restaurant_id = rid;
  assert n = 1, 'an unchanged, since-deleted wage category never blocks saving the other settings';
  update public.cost_settings set wage_category_id = stock_cat where restaurant_id = rid;
  select wage_category_id into cat from public.cost_settings where restaurant_id = rid;
  assert cat = stock_cat, 'the owner can pick another of the café''s categories';
  execute 'reset role';

  -- ---------------------------------------------------------------- a cashier sees nothing
  perform set_config('request.headers', json_build_object('x-cashier-token', 'wage-token')::text, true);
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.cost_settings;
  assert n = 0, 'a request with a cashier token never reads the wage choice';
  update public.cost_settings set wage_source = 'automatic' where restaurant_id = rid;
  execute 'reset role';
  select wage_source into src from public.cost_settings where restaurant_id = rid;
  assert src = 'manual', 'a request with a cashier token changes nothing';

  perform set_config('request.jwt.claim.sub', '', true);
  execute 'set local role anon';
  blocked := false;
  begin
    select count(*) into n from public.cost_settings;
  exception when insufficient_privilege then blocked := true;
  end;
  assert blocked, 'anon has no access to the wage choice';
  execute 'reset role';

  -- ---------------------------------------------------------------- another café's owner
  perform set_config('request.headers', '{}', true);
  perform set_config('request.jwt.claim.sub', other_admin::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.cost_settings;
  assert n = 0, 'another café''s owner sees no wage choice';
  update public.cost_settings set wage_source = 'automatic' where restaurant_id = rid;
  blocked := false;
  begin
    insert into public.cost_settings (restaurant_id, wage_source, wage_category_id) values (other, 'automatic', stock_cat);
  exception when foreign_key_violation then blocked := true;
  end;
  assert blocked, 'another café cannot point at this café''s category';
  insert into public.cost_settings (restaurant_id, wage_source, wage_category_id) values (other, 'automatic', other_cat);
  execute 'reset role';
  select wage_source into src from public.cost_settings where restaurant_id = rid;
  assert src = 'manual', 'another café''s owner changes nothing here';
  select wage_category_id into cat from public.cost_settings where restaurant_id = other;
  assert cat = other_cat, 'each café keeps its own choice';

  raise notice 'cost_wage_source_test: all checks passed';
end;
$test$;

rollback;
