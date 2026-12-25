# Janthina

A fast, open-source, YouTube Music–inspired Flutter client for **Jellyfin** (**Music**, **Audiobooks**, and **Podcasts**).

- **Website:** [janthina.app](https://janthina.app)
- **Companion Plugin:** [asherwesterveld/janthina-plugin](https://github.com/asherwesterveld/janthina-plugin) *(optional Jellyfin server plugin)*
- **Website & Cast Receiver:** [asherwesterveld/janthina-website](https://github.com/asherwesterveld/janthina-website)

---

## Features

- **Unified media client:** Stream Music, Audiobooks, and direct-RSS Podcasts in one app — hide any media type you don't use under **Settings → Content & Libraries**.
- **Adaptive layouts:** Phone portrait/landscape, tablet/iPad two-pane layouts, and Android Auto `MediaBrowserService` support.
- **Offline-first & Smart Downloads:** Background downloads with configurable storage cap, Offline Mode, and queued offline favorite/playlist mutations.
- **Chromecast & AirPlay:** Native Android Google Cast SDK, iOS Google Cast SDK + AirPlay picker, and a custom Cast Web Receiver (`janthina.app/cast/`).
- **Audiobooks & Podcasts:** Persistent resume positions, playback speed `0.75x–2.5x`, auto-rewind on resume, sleep timer, bookmarks, OPML import/export, and on-device Android podcast ad skipping (Tensor NPU / AICore + local fingerprints).
- **Themes:** Default Janthina/Jellyfin violet & blue Light/Dark (follows system), Android Material You dynamic colors, and optional experimental Liquid Glass chrome. Appearance stays **device-local**.
- **Privacy-first:** Zero analytics or telemetry. Optional third-party lookups (LRCLIB lyrics fallback, Deezer/iTunes previews, MusicBrainz concerts) can be disabled in **Settings → Privacy & External Lookups**.

---

## Optional Companion Plugin (`Jellyfin.Plugin.Janthina`)

Janthina works 100% standalone against any Jellyfin server. Adding the optional companion plugin unlocks:
- Cross-device podcast subscription, played state, and resume sync
- Cross-device synced app preferences
- Server-cached Smart Mixes (`Supermix`, `Forgotten Favorites`, `Explore`, `On Repeat`, artist/genre/decade mixes) and optional **AudioMuse-AI** integration
- Media requests (with optional Google Sheets sync)

In **Jellyfin Dashboard → Plugins → Repositories**, add:

```text
https://janthina.app/plugin-manifest.json
```

---

## Architecture

- **State & DI:** `flutter_riverpod`
- **Local Mirror:** **Drift** SQLite (`lib/core/storage/app_database.dart`) with `server_id`, `sync_generation` pruning, and reactive streams
- **Secrets:** `flutter_secure_storage` for Jellyfin access tokens + per-install `deviceId`
- **Audio & Queue:** `just_audio` + `audio_service` behind `PlaybackEngine` (`LocalAudioEngine` / `CastAudioEngine`) and pure-Dart `QueueController`
- **Streams:** `StreamResolver` builds `local`, `cast`, and `download` URLs on demand — no tokens or server URLs stored in SQLite
- **Logging:** Rolling in-app log viewer (`Settings → About & Support → App Logs`)

---

## Development Setup

### Standard Flutter

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze --no-fatal-infos
flutter test
flutter build apk --debug
```

### NixOS / Nix Flakes

```bash
nix develop --command flutter pub get
nix develop --command dart run build_runner build --delete-conflicting-outputs
nix develop --command flutter analyze --no-fatal-infos
nix develop --command flutter test
nix develop --command flutter build apk --debug
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for repo layout and PR guidelines, [SECURITY.md](SECURITY.md) for security and privacy details, [CHANGELOG.md](CHANGELOG.md) for release notes, and [ROADMAP.md](ROADMAP.md) for what's next.
