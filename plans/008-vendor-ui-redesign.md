# 008 — Vendor UI redesign

Scope: vendor overview, shared theme, cafe usage and backup/restore/move forms. Preserve existing API calls, readiness checks, confirmation, recovery, tenant scope and passwords. No Supabase migration or live data change is required.

1. Add a shared visual system: warm neutral background, high contrast ink, forest accent, consistent borders, spacing, typography, fields and semantic status notices. Use existing Flutter dependencies and system fonts.
2. Make overview navigation fit narrow windows, retain all existing destinations/actions, add cafe search and explain status without relying only on color.
3. Redesign usage around reporting coverage, clear activity metrics, cafe search, understandable per-server activity, visible backup/restore/move actions and resume controls. Retain unknown/stale/error states and full daily detail.
4. Group backup/restore/move forms into readable sections. Keep every required field, closure/device acknowledgement, danger explanation and cancellation/recovery rule. Give completed operations a clear endpoint.
5. Verify `flutter analyze --no-pub`, existing regression suite plus meaningful search/narrow-window/navigation checks, Windows build, hot reload/runtime errors and visual inspection with sample data. Apply to `D:/coding/vendor_dashboard` only after baseline hash checks. Stage in `.work/vendor_redesign`; preserve all unrelated workspace changes.

## Implemented

Vendor v1.5.0+6, commit `8057c3c`, includes the shared visual system, updated sign-in, responsive overview navigation and cafe search, clearer CSV export labels, usage reporting coverage/search/order-share bars, visible backup/restore actions, grouped transfer form and four-section full-backup/restore form. Persistent form actions validate all fields and scroll the first invalid field into view. Existing API/SQL/recovery code is unchanged. Unavailable usage aggregates show Unavailable rather than zero.

Verification: clean Flutter analyzer, all 66 production tests pass (including three new search, unknown-state and narrow restore validation tests), Windows release build, successful hot reload and no runtime errors. Sample-data Flutter rendering previews were inspected at `.work/vendor_redesign/tool/ui_usage.png` and `ui_restore.png`. Native desktop visual access timed out pending app approval; it was not used for verification. Generated preview capture code and sample data are not shipped. The temporary native preview was closed afterward.

Source applied to the actual vendor repository after baseline SHA256 checks; final Windows font adjustment likewise checked its prior hash. No new dependencies, Supabase migrations, live data operations or unrelated POS/QR changes. Existing database/POS/QR operational prerequisites remain applicable.

Released: https://github.com/RiyadAlshaafi/tawla-vendor/releases/tag/v1.5.0 . GitHub tests/build/upload succeeded. Downloaded Windows ZIP verified against GitHub SHA256 `0d680d990037b041654aad5bb5442574214b1b46b66c2d40d2aaf0158700ee0a`; executable product version `1.5.0+6`; no environment/private-key files. Local download: `.work/vendor_redesign_release_verify/TawlaVendor-v1.5.0-windows.zip`.
