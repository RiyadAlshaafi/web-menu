# 009 — Remember Supabase token on this PC

User approved optional secure token persistence. Store only the management token in Windows Credential Manager as a generic, current-user, local-machine credential scoped to the main Supabase project. Do not store backup passphrases, owner passwords or service-role keys. No database changes.

1. Implement a narrow Windows method channel for read/write/delete of the app's fixed project-scoped credential target, with bounded input, sanitized failures and no plaintext fallback.
2. Add a reusable account token form field: load once without replacing text the user already entered; explicit unchecked-by-default Remember on this PC; save edits explicitly; allow Forget saved token. Use it across backup/restore, move, both resume screens and add-server setup. Preserve field labels/validators and existing API/backup behavior.
3. Verify mocked channel behavior, opt-in/save/edit/delete/error UI, late-read races, full regression tests, analyzer, Windows release build, native synthetic credential write across process restart/read/delete and Flutter hot reload/runtime errors. Never read or overwrite real credentials in the smoke test.
4. Apply from `.work/vendor_token` to `D:/coding/vendor_dashboard` only after baseline hash checks. Publish the verified Windows update; no SQL changes or real backup/restore operation.

## Verification and delivery

- Implemented Windows Credential Manager generic credentials with `CRED_PERSIST_LOCAL_MACHINE`, fixed app prefix and main-project scope; this is for the current Windows user. Bounded token blob, sanitized errors, no shell/registry/plaintext fallback and no new dependencies. The native channel is removed before engine teardown.
- Shared opt-in field on all five account-token pages (backup and restore share one page), explicit edit save, forget/uncheck behavior, password masking, preservation of typed/cleared values during delayed loads and manual entry if secure storage is unavailable. No backup passphrases, owner passwords or project service keys are persisted.
- Clean Flutter analyzer; all 72 tests pass, including six new storage/control tests. Native synthetic credential write/read across two app launches passed, followed by verified deletion and idempotent deletion. The unique `token-smoke-…` credential was removed. No real token was read or written by verification.
- Windows release build `1.6.0+7` passes. Mock-store UI hot reload succeeds with no runtime errors; temporary preview closed. Smoke/preview tools are not shipped.
- Source applied with baseline SHA256 checks; vendor commit `a1b81ba`, tag `v1.6.0` pushed. Windows release workflow building. No Supabase migration or live cafe data change.
- Released at https://github.com/RiyadAlshaafi/tawla-vendor/releases/tag/v1.6.0 . GitHub tests/build/upload succeeded. Downloaded ZIP verified against SHA256 `c30e47cd5e585f0d9456987e42fd763ded45975ac7d0329f069d0d76d1aad86d`, executable product version `1.6.0+7`, no environment/private-key files. Local download: `.work/vendor_token_release_verify/TawlaVendor-v1.6.0-windows.zip`.
