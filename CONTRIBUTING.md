# Contributing to Janthina

Thanks for contributing! Janthina spans three repositories:

| Repo | Purpose | Stack |
| :--- | :--- | :--- |
| `janthina-app` | Mobile/tablet client (Android & iOS) | Flutter, Dart, Riverpod, Drift, Kotlin, Swift |
| `janthina-plugin` | Optional Jellyfin companion plugin | C# / .NET 10, ASP.NET Core, SQLite |
| `janthina-website` | Landing page, `plugin-manifest.json`, Cast Web Receiver | HTML/CSS/JS (GitHub Pages) |

---

## Getting Started

1. Fork and clone the repo(s) you're working on.
2. Install dependencies and run code generation (if you change Drift tables):
   ```bash
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   ```
   *(On NixOS, prefix commands with `nix develop --command`.)*
3. Verify your changes pass static analysis and tests:
   ```bash
   flutter analyze --no-fatal-infos
   flutter test
   ```

## Conventions

- Keep **Appearance** settings (`themeMode`, `useMaterialYou`, `liquidGlassUi`) **device-local** — never add them to `AppSettings.toSyncedJson()`.
- Route all external HTTP(S) launches through `safeLaunchUrl()` in `lib/core/utils/url_utils.dart`.
- Gate any third-party API call behind the user's `enableExternalLyrics` / `enableExternalDiscovery` preference.
- Log caught errors that shouldn't fail silently using `AppLogger.instance.log(..., level: 'W')`.
- Add unit or widget tests for new logic, migrations, and settings contracts.
- Never commit secrets, tokens, or `android/key.properties`.

## Pull Request Checklist

- [ ] `flutter analyze --no-fatal-infos` passes with zero errors or warnings
- [ ] `flutter test` passes
- [ ] Drift schema changes include a migration test in `test/drift_schema_migration_test.dart`
- [ ] Synced preference changes stay compatible with `janthina-plugin`
- [ ] PR description explains *what* changed and *why*
