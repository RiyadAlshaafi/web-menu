-- Undoes 20261220130000_material_stock_unit_switch.sql: the keep-stock trigger function goes
-- back to the one in 20261220120000_material_stock.sql (no unit conversion).

create or replace function private.cost_material_keep_stock()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user in ('anon', 'authenticated') then
    if tg_op = 'INSERT' then
      new.stock_qty := null;
    else
      new.stock_qty := old.stock_qty;
    end if;
  end if;
  return new;
end;
$$;

revoke all on function private.cost_material_keep_stock() from public;
