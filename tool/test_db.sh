#!/usr/bin/env bash
# Rebuilds the database from supabase/migrations on a plain local Postgres and
# runs the checks in supabase/tests. Nothing touches a Supabase project.
#
# Needs a running Postgres (14+) reachable with psql as a superuser; set
# PGHOST / PGPORT / PGUSER as usual. Creates and drops the database
# $TEST_DB (default cafe_test).
#
#   PGHOST=/tmp PGPORT=5432 PGUSER=postgres tool/test_db.sh
set -euo pipefail

cd "$(dirname "$0")/.."
DB="${TEST_DB:-cafe_test}"
PART2=supabase/migrations/20261008110000_lock_down_direct_writes.sql
PART1=supabase/migrations/20261008100000_security_and_money_fixes.sql
# Removes guest direct table access; the "previous app build" below predates it.
GUEST_LOCK=supabase/migrations/20261014110000_guest_lock_down.sql

quiet() { PGOPTIONS='-c client_min_messages=error' psql -X -q -o /dev/null -v ON_ERROR_STOP=1 "$@"; }
loud() { psql -X -q -v ON_ERROR_STOP=1 "$@"; }

# Builds $DB from every migration except the ones passed as arguments.
build() {
  quiet -d postgres -c "drop database if exists $DB" -c "create database $DB"
  quiet -d "$DB" -f supabase/tests/supabase_stubs.sql
  for file in supabase/migrations/*.sql; do
    case " $* " in *" $file "*) continue ;; esac
    quiet -d "$DB" -f "$file"
  done
  quiet -d "$DB" -f supabase/tests/seed.sql
  # Prove part 1 can reapply without replacing today's routines with old ones.
  # Later one-time table migrations must not be replayed just to restore functions.
  quiet -d "$DB" -c 'begin' -f "$PART1" -c 'rollback'
}

echo "== Part 1 only: the previous app build must keep working"
build "$PART2" "$GUEST_LOCK"
loud -d "$DB" -f supabase/tests/old_app_compat_test.sql

echo "== Parts 1 and 2: the new rules"
build
loud -d "$DB" -f supabase/tests/security_and_money_fixes_test.sql
loud -d "$DB" -f supabase/tests/takeout_and_numbers_test.sql
loud -d "$DB" -f supabase/tests/app_updates_test.sql
loud -d "$DB" -f supabase/tests/live_pings_test.sql
loud -d "$DB" -f supabase/tests/audit_fixes_test.sql
loud -d "$DB" -f supabase/tests/guest_web_test.sql
loud -d "$DB" -f supabase/tests/guest_lock_down_test.sql
loud -d "$DB" -f supabase/tests/close_shift_unpaid_test.sql
loud -d "$DB" -f supabase/tests/dish_choices_test.sql
loud -d "$DB" -f supabase/tests/void_payment_test.sql
loud -d "$DB" -f supabase/tests/same_cafe_links_test.sql
loud -d "$DB" -f supabase/tests/offline_trust_test.sql
loud -d "$DB" -f supabase/tests/offline_table_rounds_test.sql
loud -d "$DB" -f supabase/tests/pin_rate_and_table_test.sql
loud -d "$DB" -f supabase/tests/dish_stock_test.sql
loud -d "$DB" -f supabase/tests/vendor_fleet_test.sql
loud -d "$DB" -f supabase/tests/slot_suspension_test.sql
loud -d "$DB" -f supabase/tests/vendor_export_logs_test.sql
loud -d "$DB" -f supabase/tests/vendor_db_health_test.sql
loud -d "$DB" -f supabase/tests/vendor_cafe_usage_test.sql
loud -d "$DB" -f supabase/tests/cafe_server_moves_test.sql
loud -d "$DB" -f supabase/tests/cafe_move_import_test.sql
loud -d "$DB" -f supabase/tests/full_cafe_backup_test.sql
loud -d "$DB" -f supabase/tests/guest_visitors_test.sql
loud -d "$DB" -f supabase/tests/table_claims_test.sql
loud -d "$DB" -f supabase/tests/feedback_test.sql
loud -d "$DB" -f supabase/tests/dev_import_test.sql
loud -d "$DB" -f supabase/tests/kitchens_test.sql
loud -d "$DB" -f supabase/tests/expense_employee_test.sql
loud -d "$DB" -f supabase/tests/guest_menu_url_dev_only_test.sql
loud -d "$DB" -f supabase/tests/receipt_settings_test.sql
loud -d "$DB" -f supabase/tests/sales_report_test.sql
loud -d "$DB" -f supabase/tests/dish_sales_test.sql
loud -d "$DB" -f supabase/tests/receipt_counter_floor_test.sql
loud -d "$DB" -f supabase/tests/refund_line_test.sql
loud -d "$DB" -f supabase/tests/move_table_test.sql
loud -d "$DB" -f supabase/tests/settle_part_test.sql
loud -d "$DB" -f supabase/tests/guest_bill_needs_payment_type_test.sql
loud -d "$DB" -f supabase/tests/cashier_back_ping_test.sql
loud -d "$DB" -f supabase/tests/waiter_devices_test.sql
loud -d "$DB" -f supabase/tests/guest_menu_layout_test.sql
loud -d "$DB" -f supabase/tests/cafe_contact_info_test.sql
loud -d "$DB" -f supabase/tests/guest_menu_topic_test.sql
loud -d "$DB" -f supabase/tests/shared_receipt_sequence_test.sql
loud -d "$DB" -f supabase/tests/material_costs_test.sql
loud -d "$DB" -f supabase/tests/cost_profit_test.sql
loud -d "$DB" -f supabase/tests/cost_wage_source_test.sql
loud -d "$DB" -f supabase/tests/presto_delivery_test.sql
loud -d "$DB" -f supabase/tests/material_stock_test.sql

echo "== Rollbacks undo their migration, and the migration applies again afterwards"
for down in supabase/rollbacks/*.down.sql; do
  up="supabase/migrations/$(basename "$down" .down.sql).sql"
  quiet -d "$DB" -f "$down"
  quiet -d "$DB" -f "$up"
done
loud -d "$DB" -f supabase/tests/vendor_cafe_usage_test.sql
loud -d "$DB" -f supabase/tests/cafe_server_moves_test.sql
loud -d "$DB" -f supabase/tests/cafe_move_import_test.sql
loud -d "$DB" -f supabase/tests/app_updates_test.sql
loud -d "$DB" -f supabase/tests/audit_fixes_test.sql
loud -d "$DB" -f supabase/tests/guest_web_test.sql
loud -d "$DB" -f supabase/tests/guest_lock_down_test.sql
loud -d "$DB" -f supabase/tests/close_shift_unpaid_test.sql
loud -d "$DB" -f supabase/tests/dish_choices_test.sql
loud -d "$DB" -f supabase/tests/void_payment_test.sql
loud -d "$DB" -f supabase/tests/same_cafe_links_test.sql
loud -d "$DB" -f supabase/tests/offline_trust_test.sql
loud -d "$DB" -f supabase/tests/pin_rate_and_table_test.sql
loud -d "$DB" -f supabase/tests/table_claims_test.sql
loud -d "$DB" -f supabase/tests/kitchens_test.sql
loud -d "$DB" -f supabase/tests/expense_employee_test.sql
loud -d "$DB" -f supabase/tests/guest_menu_url_dev_only_test.sql
loud -d "$DB" -f supabase/tests/receipt_settings_test.sql
loud -d "$DB" -f supabase/tests/sales_report_test.sql
loud -d "$DB" -f supabase/tests/dish_sales_test.sql
loud -d "$DB" -f supabase/tests/receipt_counter_floor_test.sql
loud -d "$DB" -f supabase/tests/refund_line_test.sql
loud -d "$DB" -f supabase/tests/move_table_test.sql
loud -d "$DB" -f supabase/tests/settle_part_test.sql
loud -d "$DB" -f supabase/tests/guest_bill_needs_payment_type_test.sql
loud -d "$DB" -f supabase/tests/cashier_back_ping_test.sql
loud -d "$DB" -f supabase/tests/waiter_devices_test.sql
loud -d "$DB" -f supabase/tests/guest_menu_layout_test.sql
loud -d "$DB" -f supabase/tests/cafe_contact_info_test.sql
loud -d "$DB" -f supabase/tests/guest_menu_topic_test.sql
loud -d "$DB" -f supabase/tests/shared_receipt_sequence_test.sql
loud -d "$DB" -f supabase/tests/material_costs_test.sql
loud -d "$DB" -f supabase/tests/cost_profit_test.sql
loud -d "$DB" -f supabase/tests/cost_wage_source_test.sql
loud -d "$DB" -f supabase/tests/presto_delivery_test.sql
loud -d "$DB" -f supabase/tests/material_stock_test.sql

quiet -d postgres -c "drop database if exists $DB"
echo "== All database checks passed"
