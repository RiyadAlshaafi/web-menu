-- Profit report: where wages come from, chosen per café in Materials & Costs → Monthly costs.
--   wage_source null      : not chosen yet; the report works as it did before this column.
--   wage_source automatic : wages the cashier records under wage_category_id count; the owner's
--                           "wages" monthly costs are left out.
--   wage_source manual    : the owner's "wages" monthly costs count; till expenses under
--                           wage_category_id are left out.
-- wage_category_id is the stable id of one of the café's expense categories, never a name.
-- Only the profit report (worked out in the app) reads these columns: drawer cash, the cashier,
-- receipts and the wages ledger are untouched, and no expense or monthly cost row changes.
-- Existing rows get nulls, so every café keeps its current results until the owner chooses.

alter table public.cost_settings
  add column wage_source text,
  add column wage_category_id uuid,
  add constraint cost_settings_wage_source_check check (wage_source in ('automatic', 'manual')),
  add constraint cost_settings_wage_choice_check check ((wage_source is null) = (wage_category_id is null));

-- A newly chosen wage category must be one of the café's own expense categories. An unchanged
-- value is not checked again, so a category deleted later never blocks saving other settings.
-- (An upsert fires the insert trigger first, hence the look at the stored row.)
create or replace function private.cost_settings_wage_check()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.wage_category_id is null then
    return new;
  end if;
  if tg_op = 'UPDATE' and new.wage_category_id is not distinct from old.wage_category_id then
    return new;
  end if;
  if tg_op = 'INSERT' and exists (
    select 1 from public.cost_settings s
    where s.restaurant_id = new.restaurant_id and s.wage_category_id = new.wage_category_id
  ) then
    return new;
  end if;
  if not exists (
    select 1 from public.expense_categories c
    where c.id = new.wage_category_id and c.restaurant_id = new.restaurant_id
  ) then
    raise exception 'wage category is not an expense category of this cafe' using errcode = '23503';
  end if;
  return new;
end;
$$;

revoke all on function private.cost_settings_wage_check() from public;

create trigger cost_settings_wage_check
  before insert or update on public.cost_settings
  for each row execute function private.cost_settings_wage_check();
