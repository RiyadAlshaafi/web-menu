# 014 — One "Stock & Costs" section: sales use up material stock

Plan agreed by the owner on 2026-12-20 (all three recommended defaults). Step 1 (online) built
2026-12-20: SQL prepared, **not applied** to any live project; DB tests pass in Docker. Steps 2–5 to do.

The owner likes Materials & Costs and wants each sale to take its dish's materials (from the
recipe) out of how much of each material is in stock, plus a loss % for what is lost while
working (spills, test shots, trimming). The Stock page and Materials & Costs become one section.

## How it works today

- **Dish stock** (`20261019160000_dish_stock.sql`): `menu_items.stock_qty` (null = no limit).
  The `take_dish_stock` trigger on `order_lines` insert lowers it, never below 0; at 0 the dish is
  sold out on every till and the guest menu. Offline: `_localTakeStock` in
  `lib/data/app_database_local.dart`. Page: `lib/screens/admin_stock_screen.dart` (`/admin/stock`).
- **Split bills** (`settle_part`, latest in `20261203100000_shared_receipt_sequence.sql`) insert a
  copy of the line, which fires the trigger again, then add the dish stock back by hand.
- **Materials & Costs** (`/admin/costs`, owner only): `cost_materials` (name, price unit),
  `cost_purchases` (dated packs and total paid), `cost_recipe_lines` (amount per serving, with
  optional low/high), monthly costs, profit report. Offline rows in
  `lib/data/app_database_local_costs.dart`; maths in `lib/core/cost_calc.dart`. No stock amounts.
- Recipes are per dish only, not per dish choice (size/option). Cost tables stay out of café
  moves and backups (owner's decision, 2026-12-03).

## Proposed design

1. **Material stock.** Each material gets an "in stock" amount in its own unit (kg, L, pieces).
   Empty = not tracked, like dishes today.
2. **Purchases add stock.** Saving a purchase adds what was received (2 × 1 kg = 2 kg). Editing or
   deleting a purchase corrects it.
3. **Sales take stock.** Each dish sold takes recipe amount × qty × (1 + loss %) of each material.
   Recipe amount = the "usual" amount; if empty, the middle of low/high. Lines with no amount are
   skipped.
4. **Count.** The owner can type the real amount at any time. The app keeps the difference
   ("expected 2.0 kg, counted 1.8 kg = 0.2 kg lost") and, after a few counts, suggests a loss %.
   This answers "we don't know exactly how much gets used".
5. **History.** Every change (purchase, sale, count) is one row in a stock-moves list, keyed by
   its source (order line, purchase, count), so a retried or uploaded offline sale is counted once
   and split bills do not take materials twice.
6. **One section.** "Stock & Costs" at `/admin/costs` with tabs: Materials (price + stock),
   Dishes (today's dish counts), Recipes, Monthly costs, Report. `/admin/stock` opens the Dishes
   tab. Owner only, as costs are today.

## Decisions (agreed 2026-12-20)

1. **Where the loss % lives** — **per material** (milk 5%, coffee 8%, cups 0%), because
   losses differ a lot by material. Alternative: one % for the whole café.
2. **When a material runs out** — **warn only**: it shows red and "low" on the Materials
   tab and the till keeps selling, because recipe amounts are estimates and a wrong count must not
   block sales. Alternative: dishes using it turn sold out at 0.
3. **Dish stock** — **keep it** as the Dishes tab, for things bought ready (pastries,
   bottles) that have no recipe.

## Build steps (after the owner agrees)

1. Online: migration `20261221100000_material_stock.sql` — `cost_materials.stock_qty`,
   `loss_percent`, `low_at`; `cost_stock_moves` (owner-only RLS, not-staff policy, unique source);
   a security-definer trigger on `order_lines` insert and on `cost_purchases`; the split-bill fix
   in the latest `settle_part`; tables marked reviewed in `cafe_move_inventory`, not moved/backed up.
   Tests in `supabase/tests/` run in Docker with `tool/test_db.sh`.
2. Offline: the same in `app_database_local.dart` / `app_database_local_costs.dart` (deduct in
   `_localTakeStock`'s place, one transaction with the sale).
3. Screens: merged section, Materials tab stock column + count dialog, loss % in the material
   dialog, nav and Arabic/English strings.
4. `AppFeature.materialStock` (`worksOffline: true`, `addedLater: true`) + checkbox in
   `windows/installer/cafe_pos.iss`; the old Stock feature keeps the Dishes tab working.
5. Tests: unit tests for the deduction maths, DB tests (sale, split bill, retry, offline upload,
   purchase edit, count difference).

## Step 1 as built (online)

- `supabase/migrations/20261220120000_material_stock.sql`: `cost_materials.stock_qty` /
  `loss_percent` / `low_at`, `cost_stock_moves`, `public.count_material_stock(material, counted)`
  (owner only; null stops tracking). Stock is numeric(16,4) in the material's price unit and may
  go below 0.
- Only the stock functions change `stock_qty`: an owner upsert keeps it, a new material starts
  untracked, so the app must call `count_material_stock` to start tracking.
- Split bills: an `order_lines` qty decrease gives materials back (only `settle_part` lowers qty),
  so `settle_part` was not changed.
- A purchase correction/delete changes stock only if that purchase was added and no count came
  after it.
- Rollback: `supabase/rollbacks/20261220120000_material_stock.down.sql`; the material_costs
  rollback now also drops `cost_stock_moves`. Test: `supabase/tests/material_stock_test.sql`.
- Known gap, same as dish stock: re-ringing a voided receipt takes materials again; voids and
  refunds give nothing back.

## Step 2 as built (offline)

- `lib/core/material_stock.dart`: the shared maths (recipe use with loss %, purchase received, rounding to 4 decimals, ±1e9 limit) and the stock move model.
- `CostMaterial` has `stockQty` (null = not tracked), `lossPercent`, `lowAt`, `isLow` and `copyWith`. Editing a material keeps its stock; switching kg ↔ g or L ↔ mL converts it, online and offline. Online that fix is its own file, `20261220130000_material_stock_unit_switch.sql`, because 20261220120000 was already applied on main.
- `CostRepository` gained `countStock` and `loadMoves`. Online calls `count_material_stock` and reads `cost_stock_moves`; it sends the loss % and low mark only once the server has them, so material saves keep working before the SQL is applied.
- Offline: moves are kept one row each (`costStockMoves` records). A sale on this PC (`quickTakeoutReceipt`, `sendTableCart`) runs `_localTakeMaterials` in the same transaction as dish stock. Purchases add, corrections change by the difference, and a count wins over later corrections, as on the server.
- Tests: `test/material_stock_test.dart` (maths) and `test/material_stock_local_test.dart` (offline flows). Full Flutter suite and DB suite pass.

## Step 3 as built (screens)

- One menu entry, **Stock & Costs** (`/admin/costs`), shown when the Cost Calculator or dish Stock is on. Tabs: Materials, Dishes (dish stock, only with Stock on), Cost Calculator (opens first), Monthly costs, Profit report. `/admin/stock` opens the Dishes tab (`?tab=dishes`). With the Cost Calculator off the page is the Dishes list alone.
- Materials tab: each row shows "1.2 kg left" or "Stock not counted", red with a Low badge at or under its warning, and the loss %. New buttons: Count stock (type what is there; shows expected vs counted; Stop counting) and Stock history (latest changes, plus "your counts suggest X %" with Use it).
- Material dialog: Loss % (0–100) and Warn when below (in the material's unit).
- `suggestLossPercent` in `lib/core/material_stock.dart`: from two or more counts with sales between them.
- English and Arabic strings; widget tests in `test/admin_costs_screen_test.dart`. Not tried in the running app yet.

## Step 4 as built (feature entry)

- `AppFeature.materialStock` (`material_stock`, works offline, added later, needs the Cost Calculator). Off, the Materials tab and material dialog show prices only; a hidden loss % is kept.
- Windows setup: a "Material stock" box among the big features, after the Cost Calculator, needing it (`FeatureCount` 20, `BigCount` 10).
- `test/app_feature_test.dart` now checks the setup's feature list, added-later list, online-only list and needs-another-feature list against `AppFeature`.
- Release notes for the next version are not written yet (add with the release).

## Not in this step

- Per dish choice recipes (large vs small), refunds giving materials back, dated recipes,
  purchase forecasts.
