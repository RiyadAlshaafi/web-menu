-- Guests hear only what they need from Realtime (load test bug 8, Oct 30 report).
--
-- Why: guest phones listened to cafe:<id>, which pings on every order, cart, payment and
-- shift change in the cafe. With 60 tables, each change reached all 60 phones, so Realtime
-- messages grew with tables squared and became the first plan limit.
--
-- Fix: a new public topic menu:<restaurant id> that pings only when something every guest in
-- the cafe sees changes: the menu, the cafe settings, payment types, or the cashier coming
-- back online. Guest phones listen to guest:<slug> (their own table) and menu:<id> only.
-- Staff devices keep cafe:<id> exactly as before: every ping they got, they still get.
-- Like the other topics, a ping carries only the changed table's name, never row data.
-- Order: apply this first, then deploy guest-web. Old guest pages keep working meanwhile.
-- Rollback: supabase/rollbacks/20261123100000_guest_menu_topic.down.sql

create or replace function private.live_ping()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  row_data jsonb := to_jsonb(case when tg_op = 'DELETE' then old else new end);
  cafe uuid;
  table_row uuid;
  slug text;
  topic text;
  sent text := coalesce(current_setting('app.live_pinged', true), '');
begin
  cafe := case when tg_table_name = 'restaurants' then (row_data ->> 'id')::uuid
               else (row_data ->> 'restaurant_id')::uuid end;
  table_row := case tg_table_name
    when 'dining_tables' then (row_data ->> 'id')::uuid
    when 'order_lines' then (select o.table_id from public.orders o where o.id = (row_data ->> 'order_id')::uuid)
    else (row_data ->> 'table_id')::uuid
  end;
  if table_row is not null then
    select t.qr_slug into slug from public.dining_tables t where t.id = table_row;
  end if;

  foreach topic in array array[
    case when cafe is not null then 'cafe:' || cafe end,
    case when slug is not null then 'guest:' || slug end,
    -- Only what changes the guest menu or the guest status (guest-web MENU_TABLES).
    case when cafe is not null
          and tg_table_name in ('restaurants', 'menu_items', 'menu_categories', 'payment_types')
         then 'menu:' || cafe end
  ] loop
    continue when topic is null or position(',' || topic || ',' in sent) > 0;
    begin
      perform realtime.send(jsonb_build_object('table', tg_table_name), 'change', topic, false);
      sent := sent || ',' || topic || ',';
    exception when others then
      -- The app's safety refresh catches a missed ping; it must never block a sale.
      raise warning 'live update ping to % failed: %', topic, sqlerrm;
    end;
  end loop;
  perform set_config('app.live_pinged', sent, true);
  return null;
end;
$$;
revoke all on function private.live_ping() from public, anon, authenticated;

-- Same body as 20261028100000_waiter_devices.sql, plus the menu topic for guest phones.
create or replace function public.cashier_heartbeat_v2(p_app_version text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  sess public.cashier_sessions%rowtype;
  v text := nullif(left(btrim(coalesce(p_app_version, '')), 32), '');
  was_online boolean;
  topic text;
begin
  select s.* into sess from public.cashier_sessions s
  join public.restaurants r on r.id = s.restaurant_id
  where s.token_hash = encode(extensions.digest(coalesce(private.header('x-cashier-token'), ''), 'sha256'), 'hex')
    and s.expires_at > now()
    and r.suspended_at is null
  limit 1;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'session expired, sign in again');
  end if;
  was_online := private.cashier_online(sess.restaurant_id);
  insert into public.cashier_presence (session_id, restaurant_id, last_seen, app_version)
  values (sess.id, sess.restaurant_id, now(), v)
  on conflict (session_id) do update set last_seen = now(), app_version = excluded.app_version;
  -- The cafe just came back online: tell staff (cafe:) and guest phones (menu:) at once.
  -- Only on that change, so the usual heartbeat sends nothing.
  if not was_online and sess.kind = 'till' then
    foreach topic in array array['cafe:' || sess.restaurant_id, 'menu:' || sess.restaurant_id] loop
      begin
        perform realtime.send(jsonb_build_object('table', 'cashier_presence'), 'change', topic, false);
      exception when others then
        raise warning 'cashier back ping to % failed: %', topic, sqlerrm;
      end;
    end loop;
  end if;
  return jsonb_build_object(
    'ok', true,
    'min_app_version', coalesce((select r.min_app_version from public.app_release r where r.id), '0.0.0')
  );
end;
$$;

revoke all on function public.cashier_heartbeat_v2(text) from public;
grant execute on function public.cashier_heartbeat_v2(text) to anon, authenticated;
