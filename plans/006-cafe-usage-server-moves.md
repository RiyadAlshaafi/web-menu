# 006 — Show café usage and safely move cafés between servers

- **Status**: Server-move code complete and vendor v1.3.0 published. POS/QR/database rollout remains pending.
- **Severity**: HIGH for migration correctness; MEDIUM for reporting
- **Category**: Vendor operations, multi-project routing, tenant migration
- **Estimated scope**: 30–45 existing/new files across POS, guest web, vendor app and SQL; roughly 2,000–4,000 lines plus integration fixtures. Re-estimate after the migration inventory.
- **Depends on**: Vendor repository `D:/coding/vendor_dashboard`; matching schema versions on each Supabase project; stable café routing; approved maintenance window.

## Open questions and defaults

- Confirmed user requirements: move only while the café is closed; store a complete café backup, including actual image files, on the vendor device before importing; billing differences are accepted and are not a blocker.
- Closure is a scheduling condition, not proof that writes stopped: drain every till, block new guest orders and background writes, then capture the backup.
- “Server” means a Supabase project, consistent with the existing installer. Start with **scheduled moves while the café is closed**, not uninterrupted live moves.
- Usage means understandable operational activity, plus separately displayed server capacity. It does not mean exact per-café Supabase charges.
- Before implementing migration, confirm that all tills can be brought online and stopped for the maintenance window. Offline or unaccounted-for tills block a move.
- Phase 1 vendor changes have been applied to `D:/coding/vendor_dashboard` through the filesystem approval check; original files were preserved locally before replacement.

## Phase 1 delivery

- Release: [Tawla Vendor v1.2.0](https://github.com/RiyadAlshaafi/tawla-vendor/releases/tag/v1.2.0), version `1.2.0+3`, commit `510bd4e5fac6e4677fd5b85670bce8c554d75bfe`, published 2026-11-08. Windows ZIP is `TawlaVendor-v1.2.0-windows.zip`.
- Vendor: new `lib/usage.dart`, `lib/usage_api.dart`, `lib/usage_page.dart`, `test/usage_test.dart`; wired through `lib/main.dart` and `lib/fleet_page.dart`. Usage is a separate read-only page across registered servers; existing fleet actions retain their original server scope.
- Reporting: `supabase/migrations/20261107134357_vendor_cafe_usage.sql`, corresponding rollback, SQL regression suite, and `tool/test_db.sh` integration. The vendor migration bundle includes the new SQL and preserves all historical migration contents.
- Screen: 7/30 completed days in Tripoli time, per-server café sorting by orders, separate payments/QR visitor-days, image storage, daily trends, sample freshness, and unknown states on partial failures. Activity badges await calibrated thresholds.
- Verification: vendor `flutter analyze --no-pub` returned no issues; `flutter test --no-pub` passed all 41 tests. `flutter build windows --release --dart-define-from-file=.env` succeeded. Isolated PGlite with pgcrypto built all 95 migrations and passed usage, fleet, DB-health, visitors and export suites; usage rollback/reapply also passed. The existing orders index was used on 120,000 historical orders. A Windows preview parsed an actual SQL response, hot reloaded successfully, and reported no runtime errors.
- Rollout: the user confirmed applying the reporting migration. New-server setup bundles the SQL. Live schema drift, live metrics and Supabase advisors remain unverified by the agent; no production database was changed by the agent. A registered server also needs the vendor password configured to accept reporting requests.

## Feasibility

### Server-move implementation progress

- Published [Tawla Vendor v1.3.0](https://github.com/RiyadAlshaafi/tawla-vendor/releases/tag/v1.3.0) on 2026-11-09, version `1.3.0+4`, commit `01ce6cb8419713bafd5fa904ad1a9cd54fcdc768`. The release includes the Windows ZIP and tested move SQL. GitHub tests/build passed; the downloaded ZIP and SQL checksums match the published digests, and the executable reports `1.3.0+4`.
- POS stable UUID routing, preserved offline queues, fresh sign-in after cutover, periodic device acknowledgements and Arabic/English maintenance UI are implemented. Full POS suite: 440 passed; focused analysis clean; Windows maintenance preview hot reloaded with no runtime errors.
- Guest APIs and realtime resolve the main directory, pause during preparation/freeze and reconnect after generation changes. Deployed-site capability endpoint lets the vendor block moves until the QR site is updated. Guest checks: 235 tests, typecheck, lint and production Next build passed.
- Vendor move, encrypted backup, free-space check, new owner login, image readback verification, independent Resume list and pre-cutover Cancel are applied to `D:/coding/vendor_dashboard`. Analysis clean; 52 tests (including the added usage-card navigation regression) passed. Cancellation claims the source before deleting any target data, including when the main checkpoint lags a completed source action. Windows preview showed both move and resume buttons, hot reloaded successfully and reported no runtime errors.
- Database migration: `20261108101053_cafe_server_moves.sql`, matching rollback, `cafe_server_moves_test.sql` and `cafe_move_import_test.sql`. It provides deny-by-default job state, write fences, reserved empty slots, selective copying, generation-based routing and replay protection. All 39 SQL suites pass; paired-project rehearsal and rollback/reapply checks pass. The reusable rehearsal is `node tool/rehearse_cafe_move.mjs` (its header gives the pinned optional test-runtime install command).
- Practical scope: Windows vendor app; at most 64 MiB per response/archive frame; jobs stay paused safely if the app closes and need manual resume. The source copy and original slot remain reserved for recovery. Staff PINs are preserved; the owner uses the same email with a new password. Direct swaps into occupied slots are blocked.
- Rollout is still required: install the new POS on every till, deploy the route-aware QR website, apply the move migration on each server, then update the vendor app. No live cafe has been moved and no production move migration has been applied by the agent.

### Rollout checklist

1. Back up the main and participating servers, then apply the [move database update](D:/coding/menu_web_v1/supabase/migrations/20261108101053_cafe_server_moves.sql) once through the existing migration process. It requires all earlier project migrations. Do not remove the migration after any cafe has moved; its rollback deliberately refuses active jobs or retained routing records.
2. Install the move-compatible POS on every till. Download the locally verified [Windows POS candidate 2.10.0+57](D:/coding/menu_web_v1/.work/move_delivery/Tawla-POS-2.10.0-move-candidate-windows.zip); keep each installation's existing `features.json` and cafe configuration when updating. This candidate is built locally, not a published POS release. Its ZIP excludes environment files.
3. Deploy the changed `guest-web` through its existing hosting pipeline. Check `GET /api/guest/move-capabilities` returns `{"protocol":1,"routing":true}` at the cafe's configured public menu origin. A successful local Next build does not mean the deployed Cloudflare site has updated.
4. Install vendor `1.3.0+4`, open **Cafe usage · all servers**, then **Move to another server** on the selected cafe. Use **Resume a cafe move** for an interrupted job. A scoped account token needs `database_write`, `api_gateway_keys_read` and `api_gateway_keys_secret_read` on the main/source/destination projects. The token and project keys are kept in memory only.
5. Rehearse using a closed test cafe and two disposable hosted projects before moving production data. Local tests simulate hosted Auth/Storage roles and verify real file bytes in the vendor tests; no live Supabase pair, advisors or deployed-schema comparison was available during implementation.

**Changing the server address alone remains unsafe.** The implemented protocol combines stable routing, full backup/import verification, write fencing and resumable cutover. All participating applications and servers must have this protocol installed before the vendor permits a move.

Subscriptions also need a distinction: Supabase plans belong to organizations; different plans require separate organizations. Compute is allocated per project, while many included usage allowances are pooled across an organization. Moving a café to another project in the same organization does not create another independent included bandwidth allowance. A stronger compute project can still help busy cafés. Record the actual project compute and organization plan instead of a vague “expensive server” flag.

References verified during planning:

- [Supabase billing](https://supabase.com/docs/guides/platform/billing-on-supabase)
- [Supabase backup/restore migration](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore): Storage objects require separate handling. A whole-project restore is not a selective café migration into an already populated target.

## Problem

Current evidence, relative to `D:/coding/menu_web_v1` unless an absolute path is shown:

```sql
-- supabase/migrations/20261104100000_server_list.sql:1
-- Extra Supabase projects ("servers") the tills can be set up on, each with its own 8 cafe slots.
```

```dart
// lib/features/app_feature.dart:128 (installer configuration comment)
// `"server": 2, "server_url": ..., "server_key": ...` when set up on an extra server

// lib/data/app_database.dart:241
if (!_ready) {
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );
```

The existing singleton cannot safely switch projects simply by calling `init` again. Installer settings also reassert the old server on restart.

```dart
// lib/offline/outbox_store.dart:52
static String fileNameFor(String serverUrl) => 'offline_outbox_${scopeOf(serverUrl)}.sqlite';
```

Switching URLs opens a different queue. Unsent receipts can remain stranded on the old server's file. This protects against accidental uploads to another database, so do not remove that isolation without an explicit migration protocol.

```ts
// guest-web/lib/server/env.ts:26
const url = process.env.SUPABASE_URL || process.env.NEXT_PUBLIC_SUPABASE_URL;
// guest-web/lib/client/live.ts:7
const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
```

Guest API calls and realtime currently use one configured project. Both must resolve the same café destination; otherwise QR menus and live bills keep hitting the old project.

```dart
// D:/coding/vendor_dashboard/lib/config.dart:2
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
// D:/coding/vendor_dashboard/lib/main.dart:55
loadFleet: () => fetchFleet(password),
```

Adding a server exists in `vendor_dashboard/lib/server_setup.dart`, but the reporting APIs still target the compiled endpoint. All café actions, including suspension, exports and feedback, must carry server identity once the fleet combines servers.

```sql
-- supabase/migrations/20261020140000_vendor_db_health.sql:4
-- It reports system-wide totals only, never anything per cafe.
-- supabase/migrations/20260926170000_init_cafe.sql:33
id uuid primary key references auth.users (id) on delete cascade,
```

Existing `vendor_fleet` supplies presence/version, `vendor_db_health` supplies project totals, and `vendor_visitors` already supplies per-café browser-days. None supplies reliable per-café CPU or billed bandwidth. Auth accounts are project-local dependencies, not ordinary menu rows. `vendor_export_logs` exports only payments/expenses for a date window; it is not a café backup.

## Change

### 1. Deliver understandable usage reporting

1. Add a new migration via the repository's migration workflow, plus `supabase/tests/vendor_usage_test.sql`, defining developer-authorized `vendor_cafe_usage`. Reuse `guest_visit_days`; aggregate orders and payments separately so takeout and dine-in counts are not double-counted. Include last-completed-day counts, 7/30-day daily series, stored image bytes, sample timestamp and completeness. Use indexed café/date filters or bounded daily rollups; do not rescan all history every 30 seconds. Add required indexes only after checking the actual query plan.
2. File bytes come from `menu-images` object paths prefixed by the café UUID (`lib/data/app_database.dart:2558`). Report unattributed objects separately. Do not label row-size estimates as total database allocation: indexes, bloat and shared tables cannot be exactly attributed this way.
3. In the vendor repository, add `lib/server.dart`, `lib/servers_api.dart`, `lib/usage.dart`, `lib/usage_api.dart`, `lib/usage_page.dart`; update `config.dart`, `main.dart`, `cafe.dart`, `fleet_api.dart`, `fleet_page.dart`, `health_api.dart`, `database_page.dart`, `visitors_api.dart`, `feedback_api.dart`, `log_backup.dart` and associated callback consumers. Pass an explicit endpoint context for every read and action. Discover the main server plus `list_servers()` entries; use bounded parallel fetches and separate per-server errors. Preserve successful results when one server is unavailable.
4. Identify records by `(serverId, restaurantId)` until globally unique routing identity is installed. A button on Server 2 must never suspend or export a café on Server 1. Clear cached results when credentials/server selection change. Keep credentials in memory; send them only to administrator-registered endpoints.
5. Show one café row: **Café · Server · Low/Medium/High activity · orders yesterday · QR visitors · stored files**. Default to busiest first, with a 7/30-day selector and short trend. “Activity estimate, not your hosting bill” explains the badge. Show the exact configured daily order/visitor thresholds on the details view. Calibrate thresholds with collected baseline/load-test results before enabling automatic badges; until configured, show counts and “Not rated.” Missing/stale data is “Unknown,” never Low or zero.
6. Keep project health separately: measured database/storage size, connections and verified capacity/quota metadata with freshness. Show percentages only when a trustworthy denominator exists. Do not invent per-café CPU, network or bill percentages, or automatically recommend a move based on orders alone.

### 2. Establish stable café routing before a move button

1. New control-plane migration: private move jobs/audit plus an allowlisted café directory on the main project. Persist a global café UUID, current server/slot, monotonically increasing routing generation and migration state. Public lookup returns only necessary public connection data; privileged writes require vendor authorization. Reserve target slots atomically; “inactive” alone does not prove a slot is empty.
2. Add `lib/data/cafe_route.dart`; update `lib/features/app_feature.dart`, `lib/features/feature_file_io.dart`, `lib/data/app_database.dart`, `lib/state/cafe_store.dart`, `lib/state/cafe_store_offline.dart`, `lib/state/cafe_store_update.dart`, and `windows/installer/cafe_pos.iss`. Persist stable café identity independently of its location. Resolve before initializing Supabase; use restart/reconnect after migration rather than mutating an initialized singleton. Cache last known route, but never silently fall back to Server 1 when routing fails.
3. New migration must fence every café write path at database level, including direct RLS writes, RPCs, storage policies and offline uploads. Old clients must receive a specific moved/maintenance result, not keep writing the source. A preflight inventory must prove coverage. Do not equate existing suspension behavior with a complete write fence.
4. In guest web, add a server-only route resolver and change `lib/server/env.ts`, `rpc.ts`, `guest.ts`, `page.ts`, `lib/client/live.ts`, applicable `app/api/guest/**/route.ts`, and café/table page loaders to use the same resolved generation. Preserve existing QR links through a globally unique alias directory; detect current slug collisions and require explicit disambiguation before moving. Cache by café and generation; invalidate on cutover. Never accept an arbitrary client-supplied backend URL. Old browser realtime subscriptions must reconnect to the new destination.
5. Review `lib/widgets/table_qr.dart` and the guest URL configuration so printed URLs remain stable. Inventory direct project URLs and any deployed guest builds outside this checkout. A checkout review does not prove deployed guest routing supports multiple servers.

### 3. Implement a durable, scheduled migration job

Vendor-device recovery package: download a versioned, encrypted archive containing all tenant records and dependencies, staff PIN hashes, actual image files, required identity mapping, schema version, source/destination identity and a manifest of row counts, financial totals and file checksums. Do not include reusable login sessions or project service keys. Check disk space before export, finalize the archive atomically, verify its checksum and rehearse a restore into an isolated compatible target before relying on it. Preserve the source read-only through retention. A backup restores the captured state; transactions accepted after cutover require reconciliation before restoring that snapshot. Device loss or disk failure also requires a second encrypted copy. Import remains selective to this café so other cafés on the destination are preserved.

Login handling: cashier sign-in uses stored PIN hashes (`cashiers.pin_hash` and `cashier_login` in `supabase/migrations/20260926170000_init_cafe.sql`), so migrate those records and verify the same PIN works on the target; issue fresh sessions. Owner/admin sign-in uses Supabase Auth email/password (`lib/state/cafe_store.dart`). Recreate or migrate that identity through a trusted supported process and relink its profile to the same café. The initial reliable fallback is a one-time owner password reset and fresh sign-in; preserving the existing owner password requires a separately proven identity migration. Successful owner and cashier login checks are cutover prerequisites.

Create a trusted migration worker and checkpointed job API (proposed `tool/cafe_migration/` for orchestration and versioned server functions/migrations). The vendor app starts/checks the job; closing the dashboard must not abandon a half-copy. Keep privileged project credentials out of customer clients and job logs. Do not build a general anonymous export/import endpoint.

Ordered job stages:

1. **Preflight:** compare schema versions and required functions/storage configuration; confirm destination capacity and genuinely empty reserved slot; inventory every tenant-owned table and indirect dependency from database catalogs. Include profiles/auth identity links, menu, staff/PIN hashes, tables/slugs, orders/lines/carts, payments/refunds, shifts/expenses, numbering counters, features/settings, visitors, feedback, upload deduplication records, files and applicable private-schema records. Preserve UUIDs where safe; reject collisions rather than overwrite another café.
2. **Prepare devices:** require supported app versions and acknowledgement from every registered till. Drain and confirm pending AND failed uploads, back up local queues, close shifts/active tabs and prevent new operations. A presence timeout is not proof that an offline till has no queued sales. Unreachable tills block migration until reconciled or explicitly retired under a documented recovery procedure.
3. **Freeze:** acquire a per-café move lock and enforce source write fences. Keep target fenced too. Capture a consistent tenant snapshot and a manifest with counts/checksums, money totals and object hashes. Stop or fence background tasks touching that café. Persist job checkpoints and retry idempotently.
4. **Copy:** import selectively in dependency order inside bounded transactions. Preserve receipt numbering and upload idempotency. Copy actual Storage objects, verify hashes/bytes, and rewrite only source-owned public image URLs (current images use `getPublicUrl` at `lib/data/app_database.dart:2575`). Do not rewrite external images. Disable/guard business triggers during the controlled import so stock and counters are not applied twice, then restore and validate them.
5. **Auth:** rehearse selective admin identity migration separately against current Supabase APIs. Handle UUID/email conflicts without merging unrelated accounts. Do not copy active auth/cashier sessions or reuse JWTs. Recreate required account/profile mapping through an approved supported process, or require password reset if preserving credentials is not supported. Vendor reset-function secrets/settings also need per-project validation.
6. **Verify before cutover:** compare tenant row counts/checksums and totals, foreign keys, files, auth/PIN sign-in, QR menu/bill and isolation from existing target cafés. All checks run while customer writes remain fenced. A failed check leaves routing unchanged.
7. **Cut over:** atomically advance the directory generation after source and target are ready. Open writes only on target, retain a permanent source moved marker, invalidate guest caches, restart/reconnect tills and force fresh sign-in. A stale/offline device must be unable to upload to source. Retain its local queue backup and a visible reconciliation path; never erase it on endpoint change.
8. **Observe and retain:** keep source snapshot and manifest read-only for a defined retention window. Surface completion per device and any post-move errors. Deletion is a separate later operation, never automatic during cutover.

Rollback boundary: before target accepts writes, discard staged target data and unfreeze the original route. After target accepts writes, switching the pointer back loses target-only transactions; freeze again and reconcile/migrate those writes first. Record that recovery as a new auditable job.

### 4. Expose the move action after rehearsal passes

Vendor files: add `lib/move_cafe_api.dart`, `lib/move_cafe_dialog.dart`, `lib/move_job.dart`; update fleet row actions and server setup/schema readiness metadata. The review screen states café, source, destination, free slot, estimated copied data and blockers. Show plain stages: Checking → Waiting for tills → Copying → Checking copy → Reconnecting → Complete. Never show success merely because the directory changed. No automatic balancing or two-café live swap in v1; move one café into a free slot.

## Database

Before implementation, hand schema changes and selective-copy/fencing design to the **db-analyst**. Deliver migration/rollback/test artifacts through the repository's migration workflow, not improvised timestamp filenames. Validate RLS, explicit grants, authorization and fixed search paths for privileged functions. Run advisors and query-plan checks. Verify actual deployed schemas/configuration read-only before promising move support; no live database was queried during this planning review.

## UI

Before implementation, hand usage rows and migration review/progress states to the **designer**. Keep technical logs behind details. Vendor currently uses `ThemeData` in its own `lib/main.dart`; do not import the customer app theme. For new customer-facing maintenance/moved states, use `lib/theme/cafe_theme.dart` tokens and add English/Arabic strings in `lib/l10n/app_en.arb` and `app_ar.arb` (regenerate l10n outputs). Add guest maintenance copy in `guest-web/lib/i18n.ts`. Preserve unrelated work already present in these files.

## Verify

- Reporting SQL: two cafés plus empty café; visitor-day semantics; timezone boundaries; stale/unavailable server; correctly scoped storage; authorization failures; no duplicate activity counting; indexes used for bounded queries.
- Vendor tests: parser/null/unknown states, thresholds, per-server partial failure, sorting, cross-server action targeting, blocked/full destination, resumed job progress and no false success. Extend `fleet_parse_test.dart`, `db_health_test.dart`, `visitors_test.dart`, `server_setup_test.dart`; add usage/move suites.
- POS/guest tests: stable routing persistence, stale generation, no default-server fallback, pending/failed outbox blocks, crash recovery, auth re-login, preserved QR links, correct realtime destination and inaccessible other tenants. Add targeted tests under `test/` and `guest-web/tests/unit/`.
- Rehearse against two disposable projects with other cafés already on target. Compare all manifests, money totals, image hashes and subsequent receipt numbers. Include disconnected till returning after cutover, concurrent writes during freeze, target slot race, network failure at every checkpoint, duplicate retries, auth conflict, slug collision and rollback both before/after target writes.
- Implementation checks for remaining phases: `flutter analyze` and focused `flutter test` in changed Flutter repos; guest-web scripts from its package manifest; SQL suites through `tool/test_db.sh`. Then hot reload/restart the changed Flutter app and exercise blocked move and successful rehearsed move. Phase 1 completed checks are recorded above.

## Delivery order

1. Multi-server usage view and accurate labels.
2. Stable routing, device registration and complete write fencing.
3. Migration worker with successful failure/recovery rehearsal.
4. Vendor move button, limited initially to scheduled supervised moves.
