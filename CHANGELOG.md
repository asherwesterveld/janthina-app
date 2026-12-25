# Changelog

All notable changes to Janthina are documented in this file.

## [1.0.0] - 2026-12-24

### Added
- Jellyfin music, audiobook, and direct RSS podcast playback (`just_audio` + `audio_service`)
- Smart Downloads (6h unmetered background refresh) and Offline Mode with offline-first mutation queueing
- Chromecast / Google Cast support on Android & iOS (`GoogleCastDynamic` via SPM) plus AirPlay picker on iOS
- On-device Smart Podcast Ad Skipping on Android (MediaCodec boundaries, audio fingerprinting, ML Kit Gemini Nano, headless WorkManager charging sweep)
- Adaptive phone & tablet/iPad layouts, square portrait Mid-view artwork, and optional experimental Liquid Glass chrome
- Signature Janthina / Jellyfin Light & Dark themes with Follow System switching and Android Material You toggle
- Android Auto `MediaBrowserService` browse tree (`For You`, `Mixes`, `Playlists`, `Podcasts Inbox`, `Audiobooks`, `Downloads`) and voice search
- CarPlay template scaffold (`CarPlaySceneDelegate.swift`)
- Companion plugin integration: cross-device podcast sync, smart mixes, media requests, and admin-only Server Plugin Settings UI
- Branded welcome hero (`janthina_snail.gif`), iOS App Icon & LaunchImage, and `BGTaskScheduler` background refresh
- Android release signing via `android/key.properties` and `network_security_config.xml`
