# 007 — Standalone full cafe backup and restore

Status: implemented, verified and released in vendor v1.4.0+5. User chose replacement of the same cafe with an automatic safety backup. Live databases and cafes have not been changed; prerequisite rollout remains pending.

1. Add Full backup and Restore to each vendor usage card, plus a global resume screen. Keep existing move and sales-log exports. Use the encrypted `.tawlabackup` format, scoped account token in memory, disk-space checks, complete image bytes and SHA256 verification.
2. Reuse the move-compatible POS readiness protocol and database write fences while the cafe is closed. Persist resumable jobs on the main and source projects; pause guest requests. Do not change the cafe's assigned server or slot.
3. Restore only the selected cafe UUID and compatible data schema. Verify the selected archive before pausing. Save and verify the current cafe to a separate safety archive before staging restored images. Preserve owner login, current server/slot/slug and operational suspension. Local printer/device preferences and unsynced local receipts are outside the server archive.
4. Upload restored images under a unique job prefix; never overwrite live image paths. Replace cafe business records in one database transaction, validate counts/financial totals/references and retain old image objects. Preserve other cafes. Clear stale cashier sessions and require tills to reload after restore.
5. Cancellation first claims the job and blocks commit; after the restore transaction, recovery is forward-only. Complete paused source jobs even after a lost response. Keep route-generation changes idempotent. Do not touch a live cafe during implementation.

Files: new `full_cafe_backup` migration/rollback and SQL suites; vendor `full_backup.dart`, `full_backup_page.dart`, `full_backup_jobs_page.dart`, existing usage/API modules and tests. Vendor edits stage under `.work/vendor_full_backup` before application to `D:/coding/vendor_dashboard`.

Inherited limit: 64 MiB per transfer/archive frame; no silent truncation or partial-success label. Lost recovery passphrases cannot be recovered.

Verification: `node .work/sql_verify/check.mjs full_cafe_backup_test.sql`; all SQL suites via `tool/test_db.sh` or its isolated PGlite equivalent; paired existing move rehearsal; vendor `flutter analyze --no-pub`, `flutter test --no-pub`, Windows build and hot reload with sample data. No live database or hosted Auth/Storage rehearsal is implied by these checks.

## Verification and delivery

- Vendor source: `D:/coding/vendor_dashboard`, commit `a66a471ddf5243be665ff781cdb6af36c09630db`, tag `v1.4.0`. Applied from staging with baseline SHA256 checks; unrelated POS/QR/user work preserved.
- Flutter: clean analyzer; 63 tests pass, including 11 new full-backup tests. Production encryption checks cover full records/images and wrong passphrases; orchestration checks cover missing images, wrong cafes, safety download failure, image mismatch, lost begin/commit responses, missing safety files and early cancellation.
- Database: 97 migrations compile; all 40 current-schema SQL suites pass. Full restore suite verifies sales, expenses, stock, counters, image replacement under new paths, retained old images, owner/profile preservation, other-cafe isolation, blocked late writers and early-cancel tombstones. `old_app_compat_test.sql` is deliberately a separate older-schema test in `tool/test_db.sh`.
- Rehearsals: `node tool/rehearse_full_backup.mjs` verifies separate main/source projects, automatic safety snapshot, resume after a lost commit response, unchanged server/slot/owner, isolated main cafes and rollback/reapply. `node tool/rehearse_cafe_move.mjs` still passes. Rollback also refuses pending operations in an isolated check.
- Windows v1.4.0+5 release build passes. Local restore screen hot reloads with no runtime errors. Preview uses only generated sample data; it was closed after verification.
- Prerequisites remain pending: apply missing usage, move and full-backup SQL in order to the main and participating projects, deploy protocol-1 POS and the routing-compatible QR site. Existing POS v2.10.0 candidate is recorded under plan 006. New-server vendor setup contains all 97 migrations; existing databases are not silently upgraded by the backup buttons.
- Restore preserves the current owner Auth/password and profile. Local printer/device preferences and unsynced receipts are not server data, and external image URLs remain external. Full backup includes all cafe-owned stored image objects, including retained restore versions; old image paths are retained for recovery.
- Published release: https://github.com/RiyadAlshaafi/tawla-vendor/releases/tag/v1.4.0 . Attached Windows ZIP and all three SQL prerequisites. Downloaded ZIP verified: SHA256 `6964b68ad9ac45b6e7509ec6e515528b49ad11e98e6b8e21dd3c8abcd12b4487`, product version `1.4.0+5`, exact 97-migration bundle, no `.env` or private key files.

## Live read-only verification — 2026-11-10

Supabase was connected after release. Project `web-menu` (Server 1) contains the usage, move and full-backup SQL objects. No secondary servers are registered. All 58 relevant function bodies/signatures/security modes/search paths match the local release; the hosted service role additionally inherits execution on the already password-protected usage RPC. All 10 private control tables have RLS and deny ordinary table access; all 28 business/Storage write fences are enabled. Tenant inventory check succeeds, and there are zero incomplete backup/move jobs or paused cafes. No live backup/restore or business-data change was performed during this check.

The three updates have no migration-history entries by name or expected version, consistent with manual SQL-editor application. Do not rerun their DDL; reconcile history separately after verification. Operational readiness is blocked: active slot 1 has open shifts/orders/carts and no registered compatible tills; active slot 5 has open shifts, no registered compatible tills and no owner account. Supabase health advisors returned no notices. Security advisors include expected RPC/deny-by-default RLS notices plus disabled leaked-password protection; this check does not assert that every existing public RPC has undergone a new security review.
