-- Share the amount actually charged on each receipt across its lines, before subtracting refunds.
create or replace function public.admin_dish_sales_periods(p_from date, p_to date, p_breaks date[])
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_rid uuid := private.current_restaurant_id();
  v_start timestamptz;
  v_end timestamptz;
begin
  if v_rid is null then
    return jsonb_build_object('ok', false, 'error', 'not allowed');
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 366
    or coalesce(cardinality(p_breaks), 0) > 400 then
    return jsonb_build_object('ok', false, 'error', 'bad range');
  end if;
  v_start := p_from::timestamp at time zone 'Africa/Tripoli';
  v_end := (p_to + 1)::timestamp at time zone 'Africa/Tripoli';

  return (
    with starts as (
      select p_from as day
      union
      select b from unnest(coalesce(p_breaks, '{}'::date[])) b where b > p_from and b <= p_to
    ),
    periods as (
      select day as starts_on, coalesce(lead(day) over (order by day) - 1, p_to) as ends_on
      from starts
    ),
    sold as (
      select p.order_id, p.total_due, (p.paid_at at time zone 'Africa/Tripoli')::date as day
      from public.payments p
      where p.restaurant_id = v_rid and p.voided_at is null and p.paid_at >= v_start and p.paid_at < v_end
    ),
    sold_lines as (
      select s.day, l.menu_item_id, l.name, l.qty,
             case when weight.subtotal > 0 then s.total_due * (l.qty * l.unit_price) / weight.subtotal
                  when weight.quantity > 0 then s.total_due * l.qty / weight.quantity
                  else 0 end as total
      from public.order_lines l
      join sold s on s.order_id = l.order_id
      cross join lateral (
        select sum(x.qty * x.unit_price) as subtotal, sum(x.qty) as quantity
        from public.order_lines x where x.order_id = s.order_id and x.restaurant_id = v_rid
      ) weight
      where l.restaurant_id = v_rid
      union all
      select (p.paid_at at time zone 'Africa/Tripoli')::date, (r->>'menu_item_id')::uuid, r->>'name',
             -(r->>'qty')::int, -(r->>'amount')::numeric
      from public.payments p
      cross join lateral jsonb_array_elements(p.refunds) r
      where p.restaurant_id = v_rid and p.voided_at is null and p.paid_at >= v_start and p.paid_at < v_end
    ),
    dishes as (
      select pr.starts_on, sl.menu_item_id, max(sl.name) as name, sum(sl.qty) as qty, sum(sl.total) as total
      from sold_lines sl
      join periods pr on sl.day between pr.starts_on and pr.ends_on
      group by pr.starts_on, sl.menu_item_id, case when sl.menu_item_id is null then sl.name end
      having sum(sl.qty) > 0
    )
    select jsonb_build_object(
      'ok', true,
      'periods', coalesce((
        select jsonb_agg(jsonb_build_object(
          'from', pr.starts_on,
          'to', pr.ends_on,
          'dishes', coalesce((
            select jsonb_agg(jsonb_build_object('id', d.menu_item_id, 'name', d.name, 'qty', d.qty, 'total', d.total)
                             order by d.qty desc, d.total desc)
            from dishes d
            where d.starts_on = pr.starts_on
          ), '[]'::jsonb)
        ) order by pr.starts_on)
        from periods pr
      ), '[]'::jsonb)
    )
  );
end;
$$;

revoke all on function public.admin_dish_sales_periods(date, date, date[]) from public, anon;
grant execute on function public.admin_dish_sales_periods(date, date, date[]) to authenticated;
