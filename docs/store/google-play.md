# Google Play Store Listing (`standard` Flavor)

## App Metadata
- **App Name** (<= 30 chars): `Janthina — Jellyfin Audio`
- **Short Description** (<= 80 chars): `Stream Jellyfin music, audiobooks, and podcasts offline with smart downloads.`
- **Category**: Music & Audio
- **Content Rating**: Everyone / PEGI 3 (user-hosted media client)
- **Privacy Policy URL**: `https://janthina.app/privacy.html`
- **Source Repository**: `https://github.com/asherwesterveld/janthina-app`
- **Build Artifact**: `flutter build appbundle --release --flavor standard` (Fastlane metadata in `fastlane/metadata/android/en-US/`)

---

## Full Description (<= 4000 chars)

Janthina is a fast, open-source client for your self-hosted Jellyfin music and audiobook library, paired with a full-featured direct-RSS podcast player.

### Music & Smart Mixes
- Stream music from your Jellyfin server with gapless playback and ReplayGain loudness normalization
- Choose your streaming and download quality profile (Original Direct Play, 320, 192, or 128 kbps)
- Browse albums, artists, playlists, genres, and Quick Picks in a clean, responsive dark or light interface
- Follow time-synced lyrics with tap-to-seek lines

### Audiobooks & Podcasts
- Dedicated long-form player with per-show playback speeds (0.75x–2.5x), -10s/+30s skip buttons, and auto-rewind on resume
- Timestamped audiobook bookmarks and sleep timer (including "End of track / chapter")
- Direct RSS podcast subscriptions, unified New Episodes inbox, OPML import/export, and automatic cleanup of played episodes
- On-device Android podcast ad skipping powered by local audio boundary analysis, acoustic fingerprints, and Android AICore (zero server dependency)

### Offline-First & Smart Downloads
- Download individual tracks, albums, audiobooks, or podcast episodes for offline listening
- Automatic Smart Downloads on unmetered Wi-Fi with configurable storage caps and oldest-first eviction
- One-tap Offline Mode and queued offline favorite/playlist mutations that sync automatically on reconnect

### Cast & Android Auto
- Cast music, audiobooks, and podcasts to Chromecast and Google Cast speakers/displays with seamless position handoff
- Browse For You, Mixes, Playlists, Podcasts Inbox, Audiobooks, and Downloads directly from Android Auto
- Home screen widget with live artwork and quick playback controls

### Optional Companion Plugin
Janthina works 100% standalone with any Jellyfin server. Adding the optional open-source `Jellyfin.Plugin.Janthina` server plugin unlocks cross-device podcast sync, synced app preferences, server-cached smart mixes (Supermix, Forgotten Favorites, Explore, On Repeat), optional AudioMuse-AI integration, and media requests.

### Privacy & Data Safety Notes
- **Zero analytics, ads, or telemetry.**
- **Access tokens** are stored locally in Android Keystore via `flutter_secure_storage`, never in SQLite.
- **Self-hosted**: Janthina connects directly to your own Jellyfin server and any RSS feeds you subscribe to.
- **Optional external lookups**: LRCLIB (lyrics fallback), Deezer/iTunes (30-second track previews and podcast search), and MusicBrainz (upcoming artist concerts) can each be disabled individually or via Strict Self-Hosted Mode in **Settings → Privacy & External Lookups**.
