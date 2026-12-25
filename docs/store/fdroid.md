# F-Droid Store Listing (`foss` Flavor)

## App Metadata
- **App Name**: `Janthina`
- **Summary** (<= 80 chars): `Open-source Jellyfin music, audiobook, and RSS podcast player.`
- **Category**: Multimedia
- **License**: See repository `LICENSE`
- **Website**: `https://janthina.app`
- **Source Code**: `https://github.com/asherwesterveld/janthina-app`
- **Privacy Policy**: `https://janthina.app/privacy.html`
- **Build Artifact**: `flutter build apk --release --flavor foss`

---

## F-Droid `foss` Flavor Notes (Anti-Features & Proprietary Dependency Exclusion)
- **Zero proprietary Google Play Services / ML Kit dependencies**: Built from the `foss` Android product flavor (`android/app/src/foss/`), excluding `com.google.android.gms:play-services-cast-framework`, `androidx.mediarouter`, `com.google.mlkit:genai-prompt`, `com.google.mlkit:genai-speech-recognition`, Firebase components, and Google DataTransport.
- **Chromecast / Google Cast**: Disabled cleanly in the `foss` flavor (the Cast button is hidden in the UI). All local playback, Jellyfin streaming, offline downloads, Android Auto `MediaBrowserService`, home screen widget, and direct-RSS podcasts work identically.
- **On-device podcast ad skipping**: Uses local `MediaExtractor`/`MediaCodec` audio boundary analysis, 32-bin acoustic fingerprinting, Android platform on-device speech recognition (when available on API 33+), and local transcript keyword heuristics — no proprietary ML Kit GenAI / AICore binaries included.
- **Network / Anti-Feature transparency**:
  - Connects to your self-hosted Jellyfin server and RSS podcast feeds you subscribe to.
  - Optional third-party lookups (LRCLIB lyrics fallback, Deezer/iTunes search & 30s previews, MusicBrainz concerts) are clearly disclosed and can be disabled individually or together with Strict Self-Hosted Mode in **Settings → Privacy & External Lookups**.

---

## Description

Janthina is a fast, open-source client for self-hosted Jellyfin music and audiobook libraries, paired with a direct-RSS podcast player.

### Features
- **Music & Audiobooks**: Gapless playback, ReplayGain loudness normalization, selectable quality profiles (Original Direct Play, 320, 192, or 128 kbps), time-synced lyrics, long-form resume positions, per-show/book playback speeds (0.75x–2.5x), auto-rewind on resume, bookmarks, and sleep timer.
- **Direct-RSS Podcasts**: Unified New Episodes inbox, OPML import/export, played episode tracking, and local audio-boundary + fingerprint podcast ad skipping.
- **Offline-First & Smart Downloads**: Download tracks, albums, audiobooks, or podcast episodes; automatic background Smart Downloads on unmetered Wi-Fi with storage caps; Offline Mode with queued favorite/playlist mutations.
- **Android Auto & Widget**: Browse library sections, podcasts inbox, audiobooks, and downloads in Android Auto, and control playback from the adaptive home screen widget.
- **Optional Companion Plugin**: Works standalone with any Jellyfin server, or pair with `Jellyfin.Plugin.Janthina` for cross-device podcast sync, synced preferences, server-cached Smart Mixes, and optional AudioMuse-AI integration.
- **Privacy-First**: Zero analytics, ads, or telemetry. Credentials stay in Android Keystore, and external metadata lookups can be turned off completely for strict self-hosted operation.
