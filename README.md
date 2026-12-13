# Janthina

A lightweight, responsive, opinionated Flutter client for **Jellyfin** (Music & Audiobooks) and **Podcasts**, inspired by YouTube Music.

## Architecture
- **State & DI:** `flutter_riverpod` (`StreamProvider`s backed by reactive Drift queries)
- **Persistence:** **Drift** (`lib/core/storage/app_database.dart`) with `server_id`, `sync_generation` deletion tracking, `updated_at` timestamps, and relative-path downloads
- **Secrets & Identity:** `flutter_secure_storage` for Jellyfin access tokens + persistent per-install `deviceId`
- **Audio & Queue:** `just_audio` + `audio_service` with pure-Dart `QueueController` and `PlaybackEngine` interface
- **Stream Resolution:** `StreamResolver` builds `local`, `cast` (MP3 transcoding for audiobooks), and `download` (original quality) URLs on demand — no tokens or server URLs stored in models or SQLite
- **Background Downloads:** `background_downloader` (Android WorkManager / iOS URLSession) with smart-first cap eviction and active-track protection
- **Chromecast:** Native Android Google Cast SDK (`CastBridge.kt` + `CastOptionsProvider.kt`, receiver ID configured via `android/app/src/main/res/values/strings.xml`)

## Development (NixOS)

```bash
nix develop --command flutter pub get
nix develop --command dart run build_runner build --delete-conflicting-outputs
nix develop --command flutter analyze
nix develop --command flutter test
nix develop --command flutter build apk --debug
```

See [ROADMAP.md](ROADMAP.md) for the prioritized feature checklist.
