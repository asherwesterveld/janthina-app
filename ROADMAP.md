# Janthina — Prioritized Feature Checklist & Roadmap

Working reference for **Janthina** (`janthina.app`) — a lightweight, responsive, opinionated Flutter client for **Jellyfin** (Music + Audiobooks) and **Podcasts**, inspired by YouTube Music.

**Rollout order:** Android-first (personal daily driver) → iOS → Public Release → Desktop.

---

## P0 — Core Foundation & MVP (In Progress)
*Make the app a rock-solid, fast daily driver on Android.*

### Authentication & Server
- [x] Jellyfin login without requiring `http://` or `https://` (auto-detects HTTPS → HTTP)
- [x] No auto-space after periods in server URL input
- [x] Public user auto-population (tappable user avatars)
- [x] Quick Connect sign-in flow with auto-polling
- [x] Local SQLite (`sqflite`) library mirror & incremental sync *(0ms library/album/search loading + offline browsing)*
- [ ] Pagination / infinite scroll for huge libraries (albums, songs, artists)

### Core Playback & Audio Engine
- [x] Background audio playback (`just_audio` + `audio_service`) with Android notification & lock-screen controls
- [x] Queue management (Play, Shuffle, Play Next, Add to Queue, Up Next list)
- [x] Separate long-form mode for Audiobooks & Podcasts (persistent resume position + playback speed `0.75x–2.5x` + `-15s/+30s`)
- [x] Sleep timer (15 / 30 / 45 / 60 min)
- [x] **Gapless playback** (via `just_audio` `setAudioSources` pre-buffering)
- [x] **Queue editing** (drag-to-reorder, swipe-to-remove, save queue as Jellyfin playlist)
- [x] **ReplayGain / loudness normalization** (track gain from Jellyfin metadata)
- [x] **Offline / Streaming quality profiles** (Original Direct Play / 320 / 192 / 128 kbps)
- [x] **Auto-rewind on resume** for Audiobooks & Podcasts (configurable 0/5/10/15s after pause)
- [x] **Sleep timer extras**: "End of track / chapter"

### YouTube Music–Style UI & Animations
- [x] Dark-first Material 3 + Material You dynamic accent colors
- [x] 3-tab bottom bar (Home / Search / Library) with nested navigators
- [x] Gesture-driven expandable Mini-Player (squared off, flat) → Opaque Full Now Playing sheet with album-art gradient
- [x] YTM-style 4-row horizontal Quick Picks grid + Home filter chips
- [x] **Swipe left/right on Mini-Player** to skip previous/next track
- [x] **Currently playing indicator** (animated equalizer bars on active track rows)
- [x] **Time-synced Lyrics** (Jellyfin lyrics API + LRCLIB fallback, tap-to-seek lines)
- [x] **Theme presets**: Material You Dark, AMOLED Pitch Black, and **Gruvbox Dark Hard**
- [x] **Adaptive Android icon** (foreground/background layers + Android 13+ themed monochrome icon)

---

## P1 — Daily Driver Differentiators (Android)
*The big features missing from Finamp and Jellybox.*

### Chromecast & Casting
- [ ] **Chromecast support** (Android Cast SDK bridge, device picker in top bar & Now Playing)
- [ ] Seamless local ↔ Cast handoff (preserve position & queue)
- [ ] Cast volume control & remote queue sync

### Smart Downloads & Offline Mode
- [ ] **Local SQLite (`Drift`) download manager** with background `WorkManager` queue
- [ ] **Smart Download rules**:
  - [ ] Pin/auto-sync specific playlists, albums, or audiobooks
  - [ ] Auto-download latest N episodes of subscribed podcasts + auto-delete after played
  - [ ] Auto-cache recently played / "Quick Picks" up to a configurable storage cap (e.g., 2 GB / 5 GB)
  - [ ] Wi-Fi-only & charging-only toggles
  - [ ] Transcoded downloads (e.g., Opus 128kbps) vs. original lossless
- [ ] One-tap **Offline Mode** toggle (hide uncached items cleanly)

### Home Screen Widgets & Car Integration
- [ ] **Android Home Screen Widgets** (Jetpack Glance): compact player, 4x2 artwork + controls, quick-resume card
- [ ] **Android Auto** media browser tree (Home, Playlists, Albums, Audiobooks, Podcasts) *(low priority)*

### Podcasts (Direct RSS)
- [x] In-app Podcast search (iTunes Search API) & one-tap subscribe
- [x] Direct RSS XML feed parsing + episode playback & resume tracking
- [ ] **Podcasts Inbox / "New Episodes" feed** across all subscribed shows
- [ ] **OPML import & export** (easy migration from Pocket Casts / AntennaPod)
- [ ] **Background feed refresh** + new episode notifications (optional)
- [ ] **Per-show settings**: custom playback speed, skip intro/outro seconds, auto-download toggle
- [ ] Mark episode played / unplayed, filter unplayed episodes
- [ ] Chapter markers & clickable timestamps in show notes

### Audiobooks (Jellyfin)
- [x] Jellyfin Audiobook library detection & dedicated long-form controls
- [x] Server-side progress reporting (`/Sessions/Playing/Progress`)
- [ ] **Chapter list & chapter-relative progress bar** (from Jellyfin chapters / M4B metadata)
- [ ] **Bookmarks** (save timestamp + optional note)
- [ ] Mark book finished / in-progress filter

### "Music You Don't Have" & Discovery
- [x] One-tap **Open in YouTube Music / YouTube / Spotify / Google** from Search & track menu
- [ ] **30-second audio previews** for unowned tracks (Deezer / iTunes API) directly in search & artist pages
- [ ] **Full artist discographies & similar artists** (show owned albums normally, unowned albums with preview + external links)
- [ ] Optional **Lidarr / Slskd request hook** (one-tap "Request to server" on unowned albums)

---

## P2 — Jellyfin Companion Plugin (`Jellyfin.Plugin.Janthina`)
*Optional C# Jellyfin plugin detected automatically via `/Janthina/capabilities` — app works 100% without it, lights up extra features when installed.*

- [ ] Plugin scaffold (ASP.NET Core controller + SQLite store + `IScheduledTask`)
- [ ] **Per-user Podcast Sync**: sync RSS subscriptions, episode played states, and exact resume timestamps across devices
- [ ] **Smart Playlist & Radio Generation**:
  - [ ] Instant Mix / Song Radio (using Jellyfin play counts, genres, tags, and listening history)
  - [ ] **AudioMuse-AI** integration (mood/sonic similarity playlists & mixes)
  - [ ] Auto-refreshing "Supermix", "Forgotten Favorites", and "Recently Discovered" mixes
- [ ] **Server-Side Management**:
  - [ ] Synced app preferences & smart download profiles across devices
  - [ ] Curated Home screen sections / server-wide featured playlists

---

## P3 — iOS Port & Public Release
*Bring Janthina to iOS and polish for open-source / store launch.*

- [ ] **Bundle ID & full rename** to `app.janthina.player` (Android + iOS)
- [ ] **iOS Audio & Background**: AVAudioSession config, Lock Screen / Control Center, gapless playback
- [ ] **AirPlay** picker + iOS Chromecast support
- [ ] **iOS Home Screen Widgets** (WidgetKit in SwiftUI)
- [ ] **CarPlay** integration
- [ ] **iOS Background Refresh** (`BGTaskScheduler`) for podcast feeds & smart downloads
- [ ] Multi-server / quick account switching *(low priority)*
- [ ] Public release prep: GitHub repo, CI/CD release builds (APK, F-Droid / IzzyOnDroid, Play Store, TestFlight/App Store), `janthina.app` landing page + Jellyfin plugin repo manifest

---

## P4 — Desktop (Linux / macOS / Windows)
*Expand the same Flutter codebase to desktop.*

- [ ] Responsive desktop layout (collapsible left rail instead of bottom nav + docked bottom player bar)
- [ ] Keyboard shortcuts (Space, arrows, `J`/`L`, `Cmd/Ctrl+K` quick search)
- [ ] OS media controls (Linux MPRIS, macOS Now Playing, Windows SMTC)
- [ ] Mini-window / system tray mode
- [ ] Discord Rich Presence (optional)
