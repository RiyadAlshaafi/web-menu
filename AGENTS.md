# Supabase update communication

- Whenever a feature, fix or release needs Supabase changes, explicitly tell the user before calling it ready to use.
- Include clickable links to the exact SQL migration files directly in the chat, in application order. State which projects need them, including the main project when applicable.
- Distinguish SQL files prepared or attached to a release from migrations actually applied to live projects. State any pending POS or QR deployment prerequisites.
- Check migration history before applying updates; skip already-applied migrations.
- Keep replies short, answer-first, and end with one concrete `Next:` step.

# New features

- Every new POS feature needs two versions: online (Supabase) and offline (the PC's local database, `lib/data/app_database_local.dart`).
- Add every new feature to the feature list: `AppFeature` in `lib/features/app_feature.dart` (`worksOffline: true`, and `addedLater: true` for features that come after existing installs) and the Windows setup's feature checkboxes in `windows/installer/cafe_pos.iss`.
