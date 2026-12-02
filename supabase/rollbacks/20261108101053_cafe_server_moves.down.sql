-- Routing tombstones are required once a cafe has moved. Never silently remove them.
do $$ begin
 if exists(select 1 from private.cafe_move_locks) or exists(select 1 from private.cafe_move_jobs where stage<>'cancelled') or exists(select 1 from private.cafe_move_cancelled_jobs) then
  raise exception 'Cannot remove cafe-move support while move jobs or routing tombstones exist';
 end if;
end $$;
do $$ declare f record; begin
 for f in select p.oid::regprocedure as name from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where (n.nspname='private' and p.proname like 'cafe_move_%') or (n.nspname='public' and (p.proname like 'cafe_move_%' or p.proname='resolve_cafe_route'))
 loop execute format('drop function if exists %s cascade',f.name); end loop;
end $$;
drop table private.cafe_move_receipts,private.cafe_move_reservations,private.cafe_move_devices,
 private.cafe_move_locks,private.cafe_move_jobs,private.cafe_route_aliases,private.cafe_routes,private.cafe_move_cancelled_jobs;

-- Café activity, not billed resource allocation. Uses completed calendar days in Tripoli;
-- offline receipts appear only after upload. Storage is a current snapshot of menu-images.
create or replace function public.vendor_cafe_usage(p_password text, p_days integer default 30)
returns jsonb
language plpgsql
volatile -- dev_allowed records failed password attempts
security definer
set search_path = ''
as $$
declare
  today date := (now() at time zone 'Africa/Tripoli')::date;
  starts timestamptz;
  ends timestamptz := today::timestamp at time zone 'Africa/Tripoli';
  report jsonb;
begin
  if not private.dev_allowed(p_password) then
    return jsonb_build_object('ok', false);
  end if;
  if p_days is null or p_days not in (7, 30) then
    return jsonb_build_object('ok', false, 'error', 'Choose 7 or 30 days.');
  end if;
  starts := (today - p_days)::timestamp at time zone 'Africa/Tripoli';

  with files as materialized (
    select r.id as restaurant_id,
      -- Missing or malformed size metadata must not silently become zero bytes.
      case when o.metadata->>'size' ~ '^[0-9]{1,18}$'
        then (o.metadata->>'size')::bigint end as bytes
    from storage.objects o
    left join public.restaurants r
      on split_part(o.name, '/', 1) = r.id::text and position('/' in o.name) > 0
    where o.bucket_id = 'menu-images'
  ), file_totals as (
    select restaurant_id, count(*) as objects, count(*) filter (where bytes is null) as unknown_objects,
      case when count(*) filter (where bytes is null) = 0
        then coalesce(sum(bytes), 0) end as bytes
    from files
    group by restaurant_id
  ), cafe_reports as (
    select r.id, r.name, r.slot, r.created_at,
      a.orders_yesterday, a.payments_yesterday, a.visitors_yesterday,
      a.orders_period, a.payments_period, a.visitors_period,
      case when f.objects is null then 0 else f.bytes end as storage_bytes,
      coalesce(f.objects, 0) as storage_objects,
      coalesce(f.unknown_objects, 0) as storage_unknown_objects,
      a.days
    from public.restaurants r
    left join file_totals f on f.restaurant_id = r.id
    cross join lateral (
      -- Independent, bounded scans use the existing (restaurant_id, timestamp) indexes.
      -- Aggregate before joining so multiple payments never multiply order counts.
      with order_days as (
        select (o.created_at at time zone 'Africa/Tripoli')::date as day, count(*) as orders
        from public.orders o
        where o.restaurant_id = r.id and o.created_at >= starts and o.created_at < ends
        group by 1
      ), payment_days as (
        select (p.paid_at at time zone 'Africa/Tripoli')::date as day, count(*) as payments
        from public.payments p
        where p.restaurant_id = r.id and p.paid_at >= starts and p.paid_at < ends
        group by 1
      ), daily as (
        select today - p_days + g.offset_day as day,
          coalesce(o.orders, 0) as orders, coalesce(p.payments, 0) as payments,
          coalesce(v.visitors, 0) as visitors
        from generate_series(0, p_days - 1) as g(offset_day)
        left join order_days o on o.day = today - p_days + g.offset_day
        left join payment_days p on p.day = today - p_days + g.offset_day
        left join public.guest_visit_days v
          on v.restaurant_id = r.id and v.day = today - p_days + g.offset_day
      )
      select coalesce(sum(d.orders) filter (where d.day = today - 1), 0) as orders_yesterday,
        coalesce(sum(d.payments) filter (where d.day = today - 1), 0) as payments_yesterday,
        coalesce(sum(d.visitors) filter (where d.day = today - 1), 0) as visitors_yesterday,
        coalesce(sum(d.orders), 0) as orders_period,
        coalesce(sum(d.payments), 0) as payments_period,
        coalesce(sum(d.visitors), 0) as visitors_period,
        jsonb_agg(to_jsonb(d) order by d.day) as days
      from daily d
    ) a
  )
  select jsonb_build_object(
    'ok', true,
    'span_days', p_days,
    'timezone', 'Africa/Tripoli',
    'sampled_at', now(),
    'period_start', today - p_days,
    'period_end', today - 1,
    'storage_unattributed_bytes', case when exists (select 1 from file_totals where restaurant_id is null)
      then (select bytes from file_totals where restaurant_id is null) else 0 end,
    'storage_unattributed_objects', coalesce((select objects from file_totals where restaurant_id is null), 0),
    'storage_unattributed_unknown_objects', coalesce((select unknown_objects from file_totals where restaurant_id is null), 0),
    'cafes', coalesce((select jsonb_agg(to_jsonb(c) order by c.orders_period desc, c.slot nulls last, c.name)
      from cafe_reports c), '[]'::jsonb)
  ) into report;
  return report;
end;
$$;

-- This intentionally follows the existing vendor RPC model: cross-café reads require
-- the rate-limited developer password, even when called with a valid app JWT.
revoke all on function public.vendor_cafe_usage(text, integer) from public, anon, authenticated;
grant execute on function public.vendor_cafe_usage(text, integer) to anon, authenticated;

create or replace function public.vendor_fleet(p_password text)
returns jsonb
language plpgsql
volatile -- the password check records failed attempts, so this cannot be stable
security definer
set search_path = ''
as $$
begin
  if not private.dev_allowed(p_password) then
    return jsonb_build_object('ok', false);
  end if;

  return jsonb_build_object(
    'ok', true,
    'min_app_version', coalesce((select r.min_app_version from public.app_release r where r.id), '0.0.0'),
    'new_feedback', (select count(*) from public.feedback f where f.status = 'new'),
    'cafes', coalesce((
      select jsonb_agg(c order by c.slot nulls last, c.name)
      from (
        select
          r.id,
          r.name,
          r.slot,
          r.created_at,
          r.suspended_at is not null as suspended,
          coalesce(max(p.last_seen) > now() - interval '75 seconds', false) as online,
          max(p.last_seen) as last_seen,
          (array_agg(p.app_version order by p.last_seen desc) filter (where p.app_version is not null))[1] as app_version,
          count(distinct p.session_id) filter (where p.last_seen > now() - interval '75 seconds') as tills_online
        from public.restaurants r
        left join public.cashier_presence p on p.restaurant_id = r.id
        group by r.id
      ) c
    ), '[]'::jsonb)
  );
end;
$$;
