# 010 — Optional Admin screens in online Windows setup

- Status: TODO (planning only)
- Severity: NORMAL
- Category: Installer configuration, routing, authentication
- Estimated scope: 10–15 files, ~250–450 lines
- Depends on: focused verification of existing server-side admin permissions

## Scope

User clarified online version only: one existing Windows installer/application, POS mandatory, optional “Include Admin screens on this computer” checkbox (OFF by default on new online installs). No separate EXEs/products/update channels. Existing offline behavior is unchanged and outside scope. Admin means café manager screens, not the separate vendor dashboard.

## Problem

`lib/main.dart:149` defaults to `widget.store.hasAdmin ? '/login' : '/admin/setup'`. Its admin authentication guard at `lib/main.dart:175` does not consider an installation preference. `lib/screens/auth_screens.dart:105` links to admin sign-in/setup directly.

`lib/features/app_feature.dart:132` parses the existing installer configuration, with compatibility defaults for older feature lists. `lib/features/feature_file_io.dart:5` reads editable install-folder `features.json`. `windows/installer/cafe_pos.iss:65` documents preserving settings during updates. Extend this mechanism rather than creating new packaging.

## Change

1. **Installation preference:** In `lib/features/app_feature.dart`, add a separate top-level `includeAdminScreens` boolean to the parsed installer configuration and preserve it through every FeatureSet reconstruction/copy/merge. New online setup explicitly writes false unless selected. Legacy online configuration with no key retains current enabled behavior; web/no-installer behavior remains compatible. Offline ignores this preference and retains current behavior. Keep this distinct from server roles and the generic feature-list compatibility defaults.
2. **Existing setup checkbox:** Update `windows/installer/cafe_pos.iss` to offer “Include Admin screens on this computer” only during online setup, alongside existing feature choices. POS is mandatory. Default unchecked on new installs; preload saved choice on reconfiguration; legacy missing-key installs show enabled. Write the explicit boolean to `features.json`. Preserve it through “keep settings” and silent updates. Reconfiguration stays behind the existing seller-authorized setup flow. Keep AppId, executable/native metadata, install/data directories and updater unchanged.
3. **Route and navigation guards:** Update `lib/main.dart`, `lib/screens/auth_screens.dart`, and audit `lib/navigation/app_sections.dart`, `lib/screens/admin_screens.dart` and shared navigation. Hide admin switches when disabled; centrally block direct `/admin/*` requests, setup/forgot/password flows, `/c/:slug/admin` and indirect redirects. Redirect to cashier login without loops. POS-only first run on an unconfigured café explains that Admin setup must occur from an enabled installation instead of opening `/admin/setup`. Keep independent developer authorization for `/dev`. Enabled Admin still requires genuine admin authentication. Preserve web, waiter and offline behavior.
4. **Session handling:** In `lib/state/cafe_store.dart`, guard admin sign-in/setup/reset and session restoration using the online installation preference. On startup after disabling Admin, clear/sign out only this device's admin session; preserve cashier credentials, device identity, café link, receipts and pending uploads. Change `lib/data/app_database.dart` only if a local admin-auth cleanup helper is required by its existing storage abstraction. Do not revoke other devices' sessions. Setup must use its existing close/restart path so changes take effect consistently.
5. **Verify server authorization:** Audit existing privileged writes in `lib/data/app_database.dart`, store auth and relevant Supabase policies/RPCs. Prove anonymous/cashier requests cannot perform admin actions or access another café, including direct API calls. Editing a local option or hiding screens is not an access-control boundary. Do not store service-role keys, seller passwords or secrets in installer configuration. Report actual permission gaps separately before proposing SQL fixes.
6. **Strings and docs:** Add new app text to `lib/l10n/app_en.arb` and `app_ar.arb`, regenerate localization outputs. Checkbox copy belongs in the installer. Reuse `lib/theme/cafe_theme.dart` without new tokens. Update `docs/windows-installer-and-auto-update.md` with defaults, legacy behavior and update preservation. `.github/workflows/windows-release.yml` continues producing one installer; no new product matrix or manifests are needed.

## Security considerations

Potential risks to check, **not confirmed vulnerabilities**:

- Editable local configuration or a modified client can reveal Admin screens: server-side permissions and genuine admin sign-in must still reject unauthorized operations.
- Remembered admin authentication could survive disabling the screens: clear the local admin session and guard restoration.
- Direct links, password-reset paths or automatic first-run redirects could bypass button-only hiding: central route guards must cover every entry point.
- Overbroad RPC/RLS permissions could permit unauthorized or cross-café access: verify using anonymous, cashier and admin requests against separate test cafés.
- Updates could silently re-enable Admin or remove existing owner access: preserve explicit choices and legacy defaults in both update modes.

## Database

No SQL migration is expected for this UI/installation preference. No migration has been prepared or applied. Verify current server authorization before calling the change ready. If an actual defect needs SQL, prepare an exact migration, check live migration history and identify main/café projects requiring it before application. No QR deployment is required for the installer preference.

## UI

One optional setup checkbox; POS stays the normal login. Admin screens appear only when enabled and remain protected by admin sign-in. No visual redesign.

## Verify

1. Extend `test/app_feature_test.dart`: true/false, missing-key legacy behavior, malformed value, reconstruction, offline unchanged and web/no-file compatibility.
2. Add focused route/auth tests for disabled/enabled Admin, direct/deep links, setup/forgot/password redirects, remembered-session cleanup and normal cashier login. Reuse existing store/auth/password-reset tests.
3. Verify representative admin reads/writes as anonymous/cashier/admin across two test cafés. No real café data mutations during checks.
4. Run `flutter analyze`, relevant tests and repository required checks. Hot reload changed Flutter UI and inspect runtime errors; build existing Windows installer.
5. Test new online setup OFF/ON, reconfigure both directions, legacy upgrade with no key, silent update preserving both choices, and unchanged offline install behavior. Confirm existing sales/settings survive.

Implementation, live database changes and deployment remain unstarted.
