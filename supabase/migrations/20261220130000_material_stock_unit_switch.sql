-- Material stock: switching a material between kg and g (or L and mL) converts its stock
-- amount, so 2 kg becomes 2000 g and not 2 g. Needs 20261220120000_material_stock.sql first.
-- Only replaces the keep-stock trigger function; the trigger itself stays as it is.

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
  -- The unit math is written out here: this trigger runs as the writer, whose role cannot use
  -- the private schema's unit functions. kg ↔ g and L ↔ mL are the only same-type switches.
  if tg_op = 'UPDATE' and new.stock_qty is not null
    and (old.price_unit, new.price_unit) in (('kg', 'g'), ('g', 'kg'), ('l', 'ml'), ('ml', 'l')) then
    new.stock_qty := least(greatest(
      round(case when new.price_unit in ('g', 'ml') then new.stock_qty * 1000 else new.stock_qty / 1000 end, 4),
      -1000000000), 1000000000);
  end if;
  return new;
end;
$$;

revoke all on function private.cost_material_keep_stock() from public;
