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

## Development & Release Lifecycle

- **`main` stays releasable** — every commit passes `gen-l10n`, `dart format`, `flutter analyze`, and tests.
- **Develop on branches** (`feat/...`, `fix/...`, or `dev`) and validate with local ADB/homelab deploys or manual `workflow_dispatch` APK/IPA artifacts.
- **Release by tagging `main`** with matching versions on both `janthina-app` and `janthina-plugin`. Hyphenated tags (e.g. `v0.3.0-rc.1`) automatically publish as GitHub **Pre-releases**.

```text
  feature/* or dev branch                 main (always green)                 Public Release
  ───────────────────────                 ───────────────────                 ──────────────
  Code + Unit Tests                       Bump matching versions:             GitHub Release vX.Y
  Local ADB / Homelab        PR / Merge     app:    X.Y.Z+N                   • app-standard-release.apk
  Optional manual CI build  ───────────►    plugin: X.Y.Z.0     git tag vX.Y  • app-foss-release.apk
    (APK/IPA artifact)                      Update CHANGELOG.md ───────────►  • Janthina-unsigned.ipa
                                                                              • Janthina_X.Y.Z.0.zip
                                                                                        │
                                                                                        ▼
                                                                              janthina-website
                                                                              plugin-manifest.json
                                                                              → Jellyfin auto-updates
```

## Pull Request Checklist

- [ ] `flutter analyze --no-fatal-infos` passes with zero errors or warnings
- [ ] `flutter test` passes
- [ ] Drift schema changes include a migration test in `test/drift_schema_migration_test.dart`
- [ ] Synced preference changes stay compatible with `janthina-plugin`
- [ ] PR description explains *what* changed and *why*
