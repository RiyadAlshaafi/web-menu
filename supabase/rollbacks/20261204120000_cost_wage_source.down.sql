-- Undo 20261204120000_cost_wage_source.sql. The owner's wage choice is lost and every café's
-- profit report works as before it (wage expenses and "wages" monthly costs both count).
-- No expense, monthly cost or wages ledger row is touched.

drop function if exists private.cost_settings_wage_check() cascade;

alter table if exists public.cost_settings
  drop constraint if exists cost_settings_wage_choice_check,
  drop constraint if exists cost_settings_wage_source_check,
  drop column if exists wage_category_id,
  drop column if exists wage_source;
