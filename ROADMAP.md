# Janthina — Prioritized Feature Checklist & Roadmap

Working reference for **Janthina** (`janthina.app`) — a lightweight, responsive, opinionated Flutter client for **Jellyfin** (Music + Audiobooks) and **Podcasts**, inspired by YouTube Music.

**Rollout order:** Android-first (personal daily driver) → iOS → Public Release → Desktop.

---

## P0 — Core Foundation & MVP (Done)
*Make the app a rock-solid, fast daily driver on Android.*

### Authentication & Server
- [x] Jellyfin login without requiring `http://` or `https://` (auto-detects HTTPS → HTTP)
- [x] No auto-space after periods in server URL input
- [x] Public user auto-population (tappable user avatars)
- [x] Quick Connect sign-in flow with auto-polling
- [x] Local SQLite (`sqflite`) library mirror & incremental sync *(0ms library/album/search loading + offline browsing)*
- [x] Pagination / full catalog sync for huge libraries (albums, songs, artists)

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
- [x] **Chromecast support** (native Google Cast SDK `play-services-cast-framework` + `MediaRouter` instant discovery + Cast picker)
- [x] Seamless local ↔ Cast handoff (preserve position, audiobook resume, & speaker-first session adoption on reconnect)
- [x] Cast volume control (in-app slider + hardware volume keys) & native Cast queue (`queueLoad` / `queueJumpToItem`)

### Smart Downloads & Offline Mode
- [x] **Download manager** with local file playback (`AudioSource.file`) + Library Downloads view
- [x] **Smart Download rules**:
  - [x] Download individual tracks, full albums, or audiobooks
  - [x] Auto-delete played podcast episodes
  - [x] Configurable storage cap (1 GB / 2 GB / 5 GB / 10 GB / Unlimited) with oldest-first eviction
- [x] One-tap **Offline Mode** toggle in Settings

### Home Screen Widgets & Car Integration
- [x] **Android Home Screen Widget** (basic MVP; full YTM widget polish moved to P2)

### Podcasts (Direct RSS)
- [x] In-app Podcast search (iTunes Search API) & one-tap subscribe
- [x] Direct RSS XML feed parsing + episode playback & resume tracking
- [x] **Podcasts Inbox / "New Episodes" feed** across all subscribed shows
- [x] **OPML import & export** (clipboard XML import/export)
- [x] Played episode tracking & auto-delete on completion

### Audiobooks (Jellyfin)
- [x] Jellyfin Audiobook library detection & dedicated long-form controls
- [x] Server-side progress reporting (`/Sessions/Playing/Progress`)
- [x] **Bookmarks** (save timestamp in Now Playing **MARKS** tab & tap to jump)

### "Music You Don't Have" & Discovery
- [x] One-tap **Open in YouTube Music / YouTube / Spotify / Google** from Search & track menu
- [x] **30-second audio previews** for unowned tracks right in Search (`Discover • 30s Previews`)

---

## P1.5 — Architecture Foundations (Done)
- [x] Persistent per-install `deviceId`, dynamic `Device`/`Version` headers, and `flutter_secure_storage` token storage
- [x] Dio `401` session-expired interceptor with re-auth notification
- [x] `StreamResolver` (`local` / `cast` / `download`) — no URLs or tokens stored in models or DB
- [x] Typed `MediaSource { jellyfin, podcast, discovery }` ownership model
- [x] Migrated persistence from `sqflite` to **Drift** with `serverId`, `updatedAt`, `syncGeneration` deletion tracking, unlimited pagination, and reactive `.watch()` repository streams
- [x] `guid`-only podcast IDs, `Isolate.run` XML parsing, and UTC-preserving RFC-822 date parsing
- [x] Pure-Dart `QueueController` (with original-order restore on un-shuffle), `PlaybackEngine` interface, separate `playbackPositionProvider`, and decoupled home-widget sync
- [x] `background_downloader` with real container extensions, relative paths in Drift, active-track eviction guard, and intentional logout policy (preserves podcast state & downloads)
- [x] Domain model value equality (`==`/`hashCode`) and configurable Android Cast receiver ID (`strings.xml`)
- [x] Drift-backed podcast show settings, episode states (`played`/`inboxState`), episode cache, and HTTP `ETag`/`If-Modified-Since` conditional GETs
- [x] Completed `PlaybackEngine` split (`LocalAudioEngine` + `CastAudioEngine`) and in-app `App Logs` viewer with copy, save, and share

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
- [ ] **App page design polish & layout lock-in** (final visual/spacing pass across Home, Library, Search, Album, Artist, Audiobook, Podcast, and Now Playing screens)
- [ ] **Android Home Screen Widget Polish** (live artwork sync, working background Play/Pause/Favorite, dynamic quick-access tiles)
- [ ] **Custom Janthina Cast Web Receiver (`janthina.app/cast/`)**:
  - [ ] Register Custom Web Receiver App ID in Google Cast Developer Console
  - [ ] Janthina branding + snail logo, dynamic album-art background, touch Previous/Play-Pause/Next controls, and YouTube Music–style Up Next artwork strip at the bottom for Nest Hub / Chromecast TV displays

---

## P3 — iOS Port & Public Release
*Bring Janthina to iOS and polish for open-source / store launch.*

- [x] **Bundle ID & full rename** to `app.janthina.player` (Android + iOS)
- [ ] **iOS Audio & Background**: AVAudioSession config, Lock Screen / Control Center, gapless playback
- [ ] **AirPlay** picker + iOS Chromecast support
- [ ] **iOS Home Screen Widgets** (WidgetKit in SwiftUI)
- [ ] **CarPlay** & **Android Auto** integration *(low priority)*
- [ ] **iOS Background Refresh** (`BGTaskScheduler`) for podcast feeds & smart downloads
- [ ] Multi-server / quick account switching *(low priority)*
- [ ] **On-Device Podcast Ad Skipping (Pixel / Zero-Server AI)**:
  - **Flutter Stack**:
    - Audio Cues & Transcription (`mediapipe_audio`): YAMNet (1s chunk classification: speech/music/jingles/silence) + offline Parakeet TDT transcriber in a background isolate.
    - Ad Segment Labeling on Tensor NPU (`gemini_nano_android` / `flutter_device_ai` via Android AICore): 0 MB APK overhead; pass chunked timestamped transcripts to Gemini Nano for structured JSON `[startMs, endMs]` ad ranges.
    - Background Execution (`workmanager`): charging-only jobs to avoid battery drain and thermal throttling.
    - Non-Destructive Playback (`just_audio` + `audio_service`): listen to position stream, `player.seek(endMs)`, and show brief `"Skipped ad — Undo"` snackbar.
  - **Local Self-Improving Feedback Loop (Drift / SQLite)**:
    - *A. Capture User Signals*: explicit `"Undo Skip"` (false positive) or `"Mark as Ad"` (missed ad), plus implicit rapid 2–4× `+30s` scrubs before resuming playback (`feedId` + `episodeId`).
    - *B. Per-Show Few-Shot Prompting*: rolling per-feed table of confirmed ad snippets & false positives; inject top 2–3 confirmed + 1–2 false-positive examples into Gemini Nano prompts.
    - *C. Local Audio Fingerprint & Embedding Bank* (`mediapipe_retrieval` / `sqlite-vec`): store embeddings/fingerprints of confirmed ads, intros, and outros so recycled DAI spots across shows are caught in milliseconds before transcription runs.
    - *D. Learned Per-Show Priors*: track average intro/outro lengths, typical ad-break percentage windows, and YAMNet music/silence transition patterns so only high-probability windows are transcribed.
  - **End-to-End Episode Pipeline**:
    1. Download finishes → `workmanager` queues charging-only job.
    2. Fast Pass (Local DB) → match against fingerprint/embedding bank for known intros, outros, and recycled DAI ads.
    3. Boundary Pass (`mediapipe_audio`) → YAMNet locates music beds and silence gaps.
    4. NPU Pass (`mediapipe_audio` + AICore) → transcribe candidate windows and send with per-show few-shot examples to Gemini Nano.
    5. Playback & Learn → `just_audio` skips flagged ranges; Undo or rapid `+30s` scrubs update local SQLite bank for future episodes.
- [ ] Public release prep: GitHub repo, CI/CD release builds (APK, F-Droid / IzzyOnDroid, Play Store, TestFlight/App Store), `janthina.app` landing page + Jellyfin plugin repo manifest

---

## P4 — Desktop (Linux / macOS / Windows)
*Expand the same Flutter codebase to desktop.*

- [ ] Responsive desktop layout (collapsible left rail instead of bottom nav + docked bottom player bar)
- [ ] Keyboard shortcuts (Space, arrows, `J`/`L`, `Cmd/Ctrl+K` quick search)
- [ ] OS media controls (Linux MPRIS, macOS Now Playing, Windows SMTC)
- [ ] Mini-window / system tray mode
- [ ] Discord Rich Presence (optional)
