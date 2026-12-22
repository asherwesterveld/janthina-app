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

- [x] Plugin scaffold (ASP.NET Core controller + SQLite store + `IScheduledTask`)
- [x] **Per-user Podcast Sync**: sync RSS subscriptions, episode played states, and exact resume timestamps across devices
- [x] **Smart Playlist & Radio Generation**:
  - [x] Instant Mix / Song Radio (using Jellyfin play counts, genres, tags, and listening history)
  - [x] **AudioMuse-AI** integration (mood/sonic similarity playlists & mixes)
  - [x] Auto-refreshing "Supermix", "Forgotten Favorites", "On Repeat", "Explore Mix", and Artist/Genre/Decade mixes
- [x] **Server-Side Management**:
  - [x] Synced app preferences, followed artists, dislikes, & media requests (with Google Sheets sync) across devices
  - [ ] Curated Home screen sections / server-wide featured playlists
- [ ] **App page design polish & layout lock-in** (final visual/spacing pass across Home, Library, Search, Album, Artist, Audiobook, Podcast, and Now Playing screens)
- [x] **Android Home Screen Widget Polish** (live artwork sync, working background Play/Pause/Favorite, dynamic quick-access tiles)
- [x] **Custom Janthina Cast Web Receiver (`janthina.app/cast/`) & Media Controls**:
  - [x] Register Cast Receiver App ID (`750848E1`, custom receiver)
  - [x] Custom Web Receiver UI: Janthina branding + snail logo, dynamic album-art background, touch Previous/Play-Pause/Next controls, and YouTube Music–style Up Next artwork strip for Nest Hub / Chromecast TV displays *(ready in `/home/asher/janthina-website` for GitHub Pages)*
  - [x] **Optional live synced lyrics on Cast display** (toggleable)
  - [x] **Media card & Cast controls**: Favorite button when playing music; playback speed + `-10s` / `+30s` controls when playing spoken word (podcasts & audiobooks)

### Performance & Launch Speed (from Improvement Brief)
- [x] Derived active-index providers for Lyrics & Transcripts so rebuilds happen only when the active line changes
- [x] Pass `memCacheWidth: (size * dpr).round()` in `ArtworkImage` (keep 1200px for full player)
- [x] Decouple `podcastInboxProvider` stream combination from network feed refreshes
- [x] Cache parsed `AppSettings` in `AppStorage`
- [x] Batch/stream `AppLogger` writes with one `IOSink` (defer log preload & read 64 KB tail only when Logs opens)
- [x] Throttle `DownloadManager` progress updates (~4/s)
- [x] Faster launch (Wave 1): parallelize `SharedPreferences`, `LibraryDb`, `PackageInfo`, `DeviceInfo`, and dynamic color before `runApp`; move startup download file verification off UI isolate; stale-while-revalidate `HomeFeedData` cache + cached library IDs; defer & throttle `warmSync` (2s delay, 2h cooldown); lazy-mount Search/Library tabs; defer Cast scan; match `LaunchTheme` dark background color (`#121212`)
- [x] Isolate `DownloadManager` progress into its own provider and use `.select((s) => s.items.containsKey(id))` per row
- [x] Incremental `warmSync` (`DateCreated` recent fetch every 2h, full sweep every 24h); split `HomeScreen` into per-section `ConsumerWidget`s
- [x] Manage `NowPlayingSheet` `PageController`s outside `build()`
- [x] Plugin `GetMixCatalog` per-user caching (10 min), batched artist lookups, library-query Christmas mix, and async controller actions with `HttpContext.RequestAborted`
- [x] Android R8 minification & resource shrinking + ProGuard keep rules; skip smart-download background sync in offline mode (remaining: metered/low-battery gating)

---

## P3 — Smart Podcast Ad Skipping
*On-device Pixel AI ad detection & skipping with zero server dependency.*

- [ ] **Flutter Stack**:
  - Audio Cues & Transcription (`mediapipe_audio`): YAMNet (1s chunk classification: speech/music/jingles/silence) + offline Parakeet TDT transcriber in a background isolate.
  - Ad Segment Labeling on Tensor NPU (`gemini_nano_android` / `flutter_device_ai` via Android AICore): 0 MB APK overhead; pass chunked timestamped transcripts to Gemini Nano for structured JSON `[startMs, endMs]` ad ranges.
  - Background Execution (`workmanager`): charging-only jobs to avoid battery drain and thermal throttling.
  - Non-Destructive Playback (`just_audio` + `audio_service`): listen to position stream, `player.seek(endMs)`, and show brief `"Skipped ad — Undo"` snackbar.
- [ ] **Local Self-Improving Feedback Loop (Drift / SQLite)**:
  - *A. Capture User Signals*: explicit `"Undo Skip"` (false positive) or `"Mark as Ad"` (missed ad), plus implicit rapid 2–4× `+30s` scrubs before resuming playback (`feedId` + `episodeId`).
  - *B. Per-Show Few-Shot Prompting*: rolling per-feed table of confirmed ad snippets & false positives; inject top 2–3 confirmed + 1–2 false-positive examples into Gemini Nano prompts.
  - *C. Local Audio Fingerprint & Embedding Bank* (`mediapipe_retrieval` / `sqlite-vec`): store embeddings/fingerprints of confirmed ads, intros, and outros so recycled DAI spots across shows are caught in milliseconds before transcription runs.
  - *D. Learned Per-Show Priors*: track average intro/outro lengths, typical ad-break percentage windows, and YAMNet music/silence transition patterns so only high-probability windows are transcribed.
- [ ] **End-to-End Episode Pipeline**:
  1. Download finishes → `workmanager` queues charging-only job.
  2. Fast Pass (Local DB) → match against fingerprint/embedding bank for known intros, outros, and recycled DAI ads.
  3. Boundary Pass (`mediapipe_audio`) → YAMNet locates music beds and silence gaps.
  4. NPU Pass (`mediapipe_audio` + AICore) → transcribe candidate windows and send with per-show few-shot examples to Gemini Nano.
  5. Playback & Learn → `just_audio` skips flagged ranges; Undo or rapid `+30s` scrubs update local SQLite bank for future episodes.

---

## P4 — Git Hosting & CI/CD
*Remote repos, automated checks, and release pipelines (prerequisite for iOS builds).*

- [ ] Git repository hosting for both `janthina` and `janthina-plugin` (GitHub / Forgejo)
- [ ] Nix `checks` + local `just check` + pre-deploy test gate in `deploy-to-jellyfin.sh`
- [ ] Automated CI/CD release builds (Android APK / AAB, Jellyfin plugin ZIP + manifest, **iOS IPA prerequisite**)
- [ ] App ↔ plugin `apiVersion` contract + shared Dart/C# JSON test fixtures; fake-engine/fake-HTTP/controller auth/golden tests

---

## P5 — iOS Builds
*Bring Janthina to iOS using the CI/CD pipeline from P4.*

- [x] **Bundle ID & full rename** to `app.janthina.player` (Android + iOS)
- [ ] **iOS Audio & Background**: AVAudioSession config, Lock Screen / Control Center, gapless playback
- [ ] **AirPlay** picker + iOS Chromecast support
- [ ] **iOS Home Screen Widgets** (WidgetKit in SwiftUI)
- [ ] **iOS Background Refresh** (`BGTaskScheduler`) for podcast feeds & smart downloads
- [ ] TestFlight / App Store build signing & distribution

---

## P6 — Public Release
*Serious code review, settings lock-in, first-run experience, and documentation.*

- [ ] **Settings lock-in & first-run experience** (onboarding wizard, server discovery, permission prompts, sensible defaults)
- [ ] **Documentation & release prep**: `janthina.app` landing page, Jellyfin plugin repo manifest, F-Droid / IzzyOnDroid, Play Store / App Store listings, `LICENSE`, semantic versioning / `CHANGELOG`, and README alignment
- [ ] **Serious Code Review, Robustness & Hygiene**:
  - [ ] Drift schema snapshots (`drift_dev schema dump`) + `SchemaVerifier` migration tests; decide `(serverId, id)` multi-server keying; one-time cleanup of legacy `downloads/*.audio` & `janthina_library_v1.db`
  - [ ] Android release hardening: `key.properties` signing config, R8 + Cast/`audio_service` keep rules, network security config replacing global `usesCleartextTraffic`, and widget background command routing via foreground/media-button intent
  - [ ] Lint & code structure: enable `strict-casts`/`strict-raw-types`/`discarded_futures`, replace silent `catch (_)` blocks, split large files (`now_playing_sheet.dart`, `search_screen.dart`, `home_screen.dart`, `jellyfin_client.dart`, `app_audio_handler.dart`, `library_db.dart`, `CastBridge.kt`)
  - [ ] Accessibility & theme hygiene: `IconButton` tooltips, `Semantics` for custom gestures, 48dp targets, 200% text scale check, centralize hard-coded colors in `AppTheme`, single `safeLaunch()` URL helper
  - [ ] Small app hygiene: sort podcast episodes by date before 200-item cap, page playlists/audiobooks in `warmSync`, ReplayGain clamp, clear cast callbacks in `disposeHandler`, log `_init` errors
  - [ ] Plugin hygiene: rate-limit/serialize `requests/sync-sheet` (`SemaphoreSlim`), `updatedAt` check in `ApplySheetStatusUpdatesAsync`, enforce `Enable*` feature flags, input length/kind/decade validation, reject `Guid.Empty` API-key callers, `PRAGMA user_version` migrations + `PRAGMA optimize`/WAL checkpoint, tombstone pruning policy, rely on Jellyfin SQLite (`ExcludeAssets="runtime"`), `IHttpClientFactory`, clean `Plugin.cs` startup
  - [ ] Localization (`ARB`/`gen_l10n`), `foss` flavor without proprietary Cast SDK, third-party lookup privacy toggles, WorkManager battery/unmetered constraints

---

## P7 — Desktop, Car & Next-Level Discovery
*Expand Janthina to desktop, cars, large libraries, and next-level recommendations.*

### Desktop (Linux / macOS / Windows)
- [ ] Responsive desktop layout (collapsible left rail instead of bottom nav + docked bottom player bar)
- [ ] Keyboard shortcuts (Space, arrows, `J`/`L`, `Cmd/Ctrl+K` quick search)
- [ ] OS media controls (Linux MPRIS, macOS Now Playing, Windows SMTC)
- [ ] Mini-window / system tray mode
- [ ] Discord Rich Presence (optional)

### Car Integration
- [ ] **Android Auto** & **CarPlay** integration

### Next-Level Mixes, `For You` & Multi-Server
- [ ] **Next-level Mixes & `For You`**: deeper personalization, listening-session adaptation, richer mood/context signals, and curated server-wide featured playlists
- [ ] Multi-server / quick account switching

### Large Library Scaling (10k+ tracks)
- [ ] Keyset-page large Drift library queries and batch background upserts *(optional if libraries grow large)*
- [ ] Add FTS5 search if libraries grow large
