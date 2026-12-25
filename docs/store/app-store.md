# Apple App Store Listing (iOS & iPadOS)

## App Metadata
- **Name** (<= 30 chars): `Janthina`
- **Subtitle** (<= 30 chars): `Jellyfin Audio & Podcasts`
- **Primary Category**: Music
- **Secondary Category**: Entertainment
- **Privacy Policy URL**: `https://janthina.app/privacy.html`
- **Support / Website URL**: `https://janthina.app`

---

## Promotional Text (<= 170 chars)
Stream your self-hosted Jellyfin music and audiobooks alongside direct-RSS podcasts with gapless playback, offline smart downloads, AirPlay, and Google Cast.

---

## Description

Janthina is a fast, open-source client for your self-hosted Jellyfin music and audiobook library, paired with a full-featured direct-RSS podcast player for iPhone and iPad.

### Music & Smart Mixes
- Stream music from your Jellyfin server with gapless playback and ReplayGain loudness normalization
- Select streaming and offline download quality profiles (Original Direct Play, 320, 192, or 128 kbps)
- Adaptive iPhone and two-pane iPad layouts with Light/Dark themes and optional Liquid Glass chrome
- Follow time-synced lyrics with tap-to-seek lines

### Audiobooks & Podcasts
- Long-form player with persistent resume position, playback speeds (0.75x–2.5x), -10s/+30s skip buttons, and auto-rewind on resume
- Timestamped audiobook bookmarks and sleep timer (including "End of track / chapter")
- Direct RSS podcast subscriptions, unified New Episodes inbox, OPML import/export, and automatic cleanup of played episodes

### Offline-First & Background Refresh
- Download tracks, albums, audiobooks, or podcast episodes for offline listening with configurable storage caps
- Background refresh (`BGTaskScheduler`) for podcast feeds and smart downloads
- One-tap Offline Mode and queued offline favorite/playlist mutations that sync automatically on reconnect

### AirPlay & Google Cast
- Native AirPlay output picker (`AVRoutePickerView`) and Google Cast SDK support with position handoff and custom Cast Web Receiver UI
- Lock screen and Control Center media controls

### Optional Companion Plugin
Janthina works 100% standalone with any Jellyfin server. Adding the optional open-source `Jellyfin.Plugin.Janthina` server plugin unlocks cross-device podcast sync, synced app preferences, server-cached smart mixes (`Supermix`, `Forgotten Favorites`, `Explore`, `On Repeat`), optional AudioMuse-AI integration, and media requests.

### Privacy
- **Zero analytics, ads, or tracking.**
- Access tokens are stored securely in the iOS Keychain, never in SQLite.
- Optional third-party lookups (LRCLIB lyrics fallback, Deezer/iTunes previews, MusicBrainz concerts) can be disabled individually or via Strict Self-Hosted Mode in **Settings → Privacy & External Lookups**.

---

## App Privacy Nutrition Label Guidance
- **Data Not Collected**: Janthina collects no analytics, crash telemetry, advertising identifiers, or usage tracking data.
- **User-Entered Credentials**: Your Jellyfin server URL and credentials are sent only to your self-hosted Jellyfin server; tokens are stored locally in the iOS Keychain.
- **Optional Third-Party Requests**: Enabled by default for convenience and toggleable in Settings → Privacy & External Lookups (LRCLIB, Deezer/iTunes, MusicBrainz).
