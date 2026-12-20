# 013 — Presto delivery section

Presto (a delivery app, like DoorDash) takes 10–20% of each sale, so cafes sell on it at higher
prices. A Presto section on the till works like Quick takeout, with each dish's Presto price.

## Decisions

- **Feature:** `AppFeature.presto` (setup checkbox, works offline, added later). The admin also
  turns it on in Settings → Presto, where the commission % is set. Off by default.
- **Price:** a "Presto price" box under the price in the dish editor. Empty = the normal price
  (no dish discount on Presto).
- **A Presto sale** is a takeout order with `orders.channel = 'presto'`. The server prices its
  lines from `menu_items.presto_price` (trigger), so the till cannot send its own prices.
- **Paid by Presto:** the sale gets the cafe's "Presto" payment type (made on the first Presto
  sale), so it is not cash and stays out of the drawer. The cashier's normal method picker hides it.
- **Commission:** the sale keeps the rate at that moment (`payments.presto_rate`). Commission =
  net paid (after refunds) × rate. Changing the % later never changes old sales.
- **Reports:** Presto sales, Presto commission, and what the cafe receives.
- Re-ringing a voided Presto sale is not offered (v1).

## Database — `supabase/migrations/20261220100000_presto_delivery.sql`

- `menu_items.presto_price numeric null` (≥ 0)
- `restaurants.presto_enabled bool`, `presto_rate numeric` (0 ≤ rate < 1), `presto_payment_type_id`
- `orders.channel text null` (`'presto'`), `payments.presto_rate numeric null`
- `private.stamp_order_line`: Presto price on a Presto order's lines
- `quick_takeout_receipt` and `sync_offline_takeout` take `p_channel` (default null)

## App

1. Models: `MenuItem.prestoPrice`, `Payment.prestoRate`; cafe settings `prestoEnabled`, `prestoRate`.
2. Online (`app_database.dart`), offline outbox (`cafe_store_offline.dart`) and local database
   (`app_database_local.dart`) all sell Presto.
3. Admin: Presto card in Settings; Presto price box in the dish editor.
4. Cashier: `/pos/presto` section (Quick takeout screen in Presto mode, its own ticket).
5. Receipt says Presto; reports show sales, commission, net.
6. `AppFeature.presto` + installer checkbox; English and Arabic text.
7. Tests: pricing, commission, drawer, feature flag.
