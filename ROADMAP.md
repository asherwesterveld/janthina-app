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

## P2 — Jellyfin Companion Plugin (`Jellyfin.Plugin.Janthina`) (Done)
*Optional C# Jellyfin plugin detected automatically via `/Janthina/capabilities` — app works 100% without it, lights up extra features when installed.*

- [x] Plugin scaffold (ASP.NET Core controller + SQLite store + `IScheduledTask`)
- [x] **Per-user Podcast Sync**: sync RSS subscriptions, episode played states, and exact resume timestamps across devices
- [x] **Smart Playlist & Radio Generation**:
  - [x] Instant Mix / Song Radio (using Jellyfin play counts, genres, tags, and listening history)
  - [x] **AudioMuse-AI** integration (mood/sonic similarity playlists & mixes)
  - [x] Auto-refreshing "Supermix", "Forgotten Favorites", "On Repeat", "Explore Mix", and Artist/Genre/Decade mixes
- [x] **Server-Side Management**:
  - [x] Synced app preferences, followed artists, dislikes, & media requests (with Google Sheets sync) across devices
  - [x] Server-side Speed Dial refresh pre-warming & instant disk-cached Mixes / For You / New Releases
- [x] **App page design polish & layout lock-in** (unified peeking carousels, top bars, podcast episode tiles, and queue sleep timer)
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
- [x] Plugin `GetMixCatalog` per-user caching (30 min), batched artist lookups, library-query Christmas mix, and async controller actions with `HttpContext.RequestAborted`
- [x] Android R8 minification & resource shrinking + ProGuard keep rules; unmetered/battery-gated 6h Smart Downloads with single foreground notification

---

## P3 — Smart Podcast Ad Skipping
*On-device Pixel AI ad detection & skipping with zero server dependency.*

- [x] **Flutter Stack** *(implemented natively on Android with Drift v6 + WorkManager + MediaCodec + ML Kit GenAI Prompt API)*:
  - [x] Audio boundary & fingerprint engine (`AdSkipBridge.kt` via `MediaExtractor`/`MediaCodec` 1s RMS/ZCR frames + 32-bin normalized energy signatures; `mediapipe_audio` not needed)
  - [x] Ad Segment Labeling on Tensor NPU (`com.google.mlkit:genai-prompt:1.0.0` via Android AICore, with keyword heuristic fallback when AICore unavailable)
  - [x] Background Execution (AndroidX `WorkManager` charging-only `OneTimeWorkRequest`)
  - [x] Non-Destructive Playback (`AppAudioHandler` seeks past `[startMs, endMs]` and shows `"Skipped ad — Undo"` toast)
- [x] **Local Self-Improving Feedback Loop (Drift v6 / SQLite)**:
  - [x] *A. Capture User Signals*: explicit `"Undo Skip"` (false positive) & `markRecentPodcastWindowAsAd` (missed ad), plus implicit rapid `+30s` scrubs (`PodcastAdSegments` + `PodcastAdExamples`)
  - [x] *B. Per-Show Few-Shot Prompting*: rolling per-feed table of confirmed ad snippets & false positives injected into Gemini Nano prompts
  - [x] *C. Local Audio Fingerprint Bank*: 32-bin energy signatures matched via cosine similarity (`>= 0.90`) across all shows (`PodcastAdFingerprints`)
  - [x] *D. Learned Per-Show Priors*: average intro/outro lengths, ad-break percentage zones, and music/silence boundary counts (`PodcastShowPriors`)
- [x] **End-to-End Episode Pipeline**:
  1. Download finishes → `WorkManager` queues charging-only job.
  2. Fast Pass (Local DB) → cosine match against fingerprint bank for known intros, outros, and recycled DAI ads.
  3. Boundary Pass (`MediaCodec`) → locates music/jingle shifts and silence gaps.
  4. NPU Pass (`AICore` Gemini Nano) → classifies transcript cues with per-show few-shot examples (with keyword heuristic fallback).
  5. Playback & Learn → non-destructive seek; Undo or rapid `+30s` scrubs update local Drift tables for future episodes.

---

## P4 — Git Hosting & CI/CD
*Remote repos, automated checks, and release pipelines (prerequisite for iOS builds).*

- [x] Git repository hosting for `janthina-app`, `janthina-plugin`, and `janthina-website` (GitHub remotes live & synced)
- [x] `justfile` + pre-deploy test gate in `deploy-to-jellyfin.sh`
- [x] Automated CI/CD workflows:
  - [x] Linux Flutter CI (`flutter analyze` + `flutter test` on push/PR)
  - [x] Jellyfin plugin CI & release ZIP + manifest (`dotnet test -c Release`)
  - [x] Android release workflow (APK/AAB build on tags)
  - [x] Manual/tag-only iOS unsigned + signed IPA workflow (`macos-15-intel`, auto-selects Xcode 26 for iOS 26 SDK)
- [x] CI hardening & full test coverage:
  - [x] Adaptive layout widget & theme matrix tests (phone portrait/landscape, iPad portrait/landscape, Nord/Catppuccin)
  - [x] App ↔ plugin synced preferences JSON contract test
  - [x] Shared Dart/C# JSON test fixtures & `dart format` CI gate
  - [x] Fake-engine playback / queue / cast handoff / controller auth tests

---

## P5 — iOS Builds & Platform Parity (Core Complete — Remaining Items Rolled Into P7)
*Bring Janthina to iOS/iPadOS with full daily-driver parity alongside Android.*

- [x] **Bundle ID & full rename** to `app.janthina.player` (Android + iOS)
- [x] **iOS Audio & Background foundations**: `AVAudioSession` playback config, `Info.plist` background modes (`audio`/`fetch`/`processing`), ATS local networking, Swift Package Manager native build, display name `Janthina`
- [x] **iOS App Icon** (`AppIcon.appiconset` generated from `janthina_icon.png` with opaque `#121212` background)
- [x] **AirPlay picker foundation** (`AVRoutePickerView` via method channel from `showCastPickerSheet`)
- [x] **iPadOS / iOS adaptive polish (Wave 1)**: two-pane landscape album detail, square uncropped landscape player art, edge-to-edge portrait art, consistent nav rail (no active pill), debounced podcast sync on pause/refresh
- [x] **Optional iOS Liquid Glass aesthetic** (toggle in Settings — floating rounded nav capsule, nav rail, mini-player, and frosted pills)
- [x] **Native Google Cast iOS SDK bridge** (`GoogleCastDynamic` Swift Package + `CastBridge.swift`) alongside AirPlay for Chromecast / Nest Hub discovery *(live iPad verification tracked in P7.1)*
- [x] **iOS Background Refresh** (`BGTaskScheduler` wired on both Swift & Dart sides) for podcast feeds & smart downloads

*Rolled into P7: live iOS/iPadOS verification → P7.1; iOS Home Screen Widgets (WidgetKit) & iOS Podcast Ad Skipping parity → P7.2; TestFlight / App Store signing & distribution → P7.2–P7.4.*

---

## P6 — Android Auto & CarPlay (Android Auto Done — CarPlay Rolled Into P7.2)
*Dedicated car browsing, voice playback, and safe driver controls.*

- [x] **Android Auto** `MediaBrowserService` browse tree (For You, Mixes, Playlists, Podcasts Inbox, Audiobooks, Downloads) + `automotive_app_desc.xml`
- [x] **Android Auto voice search & resume playback** (`playFromMediaId` / `playFromSearch` implemented)

*Rolled into P7.2: Apple CarPlay `Info.plist` scene wiring, `CarPlaySceneDelegate.swift` completion, and Siri/CarPlay voice search.*

---

## P6.5 — Settings, Themes & Plugin-Managed Config
*Polish appearance switching, clearly label synced vs. device-local prefs, and surface plugin-managed knobs.*

- [x] **Theme auto-switching**: Default Janthina/Jellyfin violet & blue Light/Dark with Follow System / Light / Dark `SegmentedButton` + Android Material You dynamic color toggle
- [x] **Synced vs. device-local labeling**: initial badges in Settings (Appearance/Liquid Glass marked device-local)
- [x] **Plugin-managed settings UI**: admin-only Server Plugin Settings screen reading/writing `/Janthina/admin/config` (feature flags, genres, AudioMuse URL)
- [x] **Expand Settings organization**: grouped into concise sub-pages (Appearance, Audio & Streaming, Downloads & Offline, Podcasts & Ad Skipping, Companion Plugin & Recommendations, Library Cache) with Synced / This device badges

---

## P7 — Public Release
*Serious code review, full QA pass, developer accounts & store compliance, closed testing, and public launch.*

### P7.0 — Pre-Release Hardening, Docs & `dev` Polish (Done)
- [x] **First-run welcome hero** (`janthina_snail.gif` branded login screen with server discovery & Quick Connect)
- [x] **Documentation & release prep**: `CHANGELOG.md`, `CONTRIBUTING.md`, `SECURITY.md`, GitHub issue/PR templates, aligned `README.md` across all 3 repos, `janthina.app` landing page (`janthina_snail.gif` hero), `plugin-manifest.json`, and store listings (Google Play, F-Droid, App Store, Fastlane metadata, & privacy policy) added
- [x] **Competitive polish vs. Jellybox / Finamp / Manet / Mornye**:
  - [x] **Audio stream info**: Lossless / Hi-Res / bitrate / Direct Play vs. Transcode / ReplayGain details in Player Info page
  - [x] **Offline-first mutations**: Queue favorite / playlist edits while offline and sync automatically on reconnect
- [x] **Serious Code Review, Robustness & Hygiene**:
  - [x] One-time cleanup of legacy `janthina_library_v1.db` sidecars on launch
  - [x] Drift schema & v1→v8 migration tests (`drift_schema_migration_test.dart`); decide `(serverId, id)` multi-server keying later
  - [x] Android release hardening: `key.properties` signing config (+ `key.properties.example`), R8 + Cast/`audio_service` keep rules, and `network_security_config.xml` replacing global `usesCleartextTraffic`
  - [x] Lint & code structure: enable `strict-casts`/`strict-raw-types`/`discarded_futures`, replace silent `catch (_)` blocks, split large files (`now_playing_sheet.dart`, `search_screen.dart`, `home_screen.dart`, `library_screen.dart`, `jellyfin_client.dart`, `app_audio_handler.dart`, `library_db.dart`, `CastBridge.kt`)
  - [x] Single `safeLaunchUrl()` HTTP(S) helper + OPML URL validation (`lib/core/utils/url_utils.dart`)
  - [x] Accessibility & theme hygiene: `IconButton` tooltips, `Semantics` for custom gestures, 48dp targets, 200% text scale check, centralize hard-coded colors in `AppTheme`
  - [x] Small app hygiene: page playlists/audiobooks in `warmSync` (*`_init` & `warmSync` error logging, podcast sort-before-200-cap, ReplayGain clamp, unused asset cleanup & cast callback cleanup done*)
  - [x] Plugin hardening (Wave 2): `SemaphoreSlim` on `requests/sync-sheet`, enforce `Enable*` feature flags, input length validation, reject `Guid.Empty`, `PRAGMA user_version = 2` + `RunMaintenanceAsync` (`PRAGMA optimize`/WAL checkpoint/tombstone pruning)
  - [x] Plugin hygiene (Wave 4): `IHttpClientFactory` optional injection in `AudioMuseClient`, `ExcludeAssets="runtime"` already set on Jellyfin packages
  - [x] Third-party lookup privacy toggles (`enableExternalLyrics`, `enableExternalDiscovery`, Strict Self-Hosted Mode) & Content/Libraries media toggles (`showMusic`, `showAudiobooks`, `showPodcasts`)
  - [x] Localization (`ARB`/`gen_l10n`), WorkManager battery/unmetered constraints
- [x] **Review Round 1 hardening (`dev`)**: offline mutation `429`/`408`/`401` retry & `Retry-After` handling, release APK cert fingerprint verification, podcast log URL redaction & bounded refresh concurrency, bounded Speed Dial prewarm cache, and `just contract` gate
- [x] **Listening & discovery features (`dev`)**: undo accidental seek (`"Back to MM:SS"`), named bookmarks, speed-adjusted remaining time, sleep timer `+15m` extend, podcast transcript local search, `Familiar / Balanced / Explore` radio bias + session signals + Rediscovery mix, and Listening Statistics screen
- [x] **Dev testing channels**: side-by-side `Janthina Dev` debug APK (`app.janthina.player.debug`) & rolling `dev-latest` Jellyfin plugin channel with auto-published `plugin-manifest-dev.json`

### P7.1 — Master Feature Testing & Bug-Squash
- [ ] Create & maintain printable end-to-end QA testing checklist covering all features, setups, and edge cases
- [ ] Complete full feature testing pass across Android (`Janthina Dev`), iPad/iOS, Jellyfin plugin (`dev` channel), Cast Web Receiver, Android Auto, and offline/edge cases
- [ ] Live iOS/iPadOS verification: Google Cast (`GoogleCastDynamic` / `CastBridge.swift`), AirPlay, lock screen / Control Center controls, Bluetooth route changes, and background resume *(rolled up from P5)*
- [ ] Fix all issues found during personal testing pass
- [ ] Merge `dev` → `main` on `janthina-app` & `janthina-plugin`, cut matching release (`v0.3.0`), and sync stable `plugin-manifest.json` on `janthina.app`

### P7.2 — Developer Accounts, iOS Platform Parity & Store Compliance
- [ ] Set up paid Apple Developer account & Google Play Developer account
- [ ] Submit Apple CarPlay Audio entitlement request (`com.apple.developer.carplay-audio`) on Day 1
- [ ] Complete **Apple CarPlay** (`Info.plist` scene wiring, `CarPlaySceneDelegate.swift`, Siri/voice search & resume) *(rolled up from P6)*
- [ ] Build **iOS Home Screen Widgets** (WidgetKit in SwiftUI + App Groups) *(rolled up from P5)*
- [x] **iOS Podcast Ad Skipping parity** (`ios/Runner/AdSkipBridge.swift` — `AVAssetReader` RMS/ZCR & 32-bin fingerprints, on-device `Speech`, optional iOS 26 `FoundationModels` Apple Intelligence, charging-only `BGProcessingTask` sweep)
- [ ] App Review readiness: add/verify **Demo Mode** (or read-only demo Jellyfin account + review notes) so Apple/Google reviewers can test without a Jellyfin server
- [ ] Verify iOS `Info.plist` export compliance (`ITSAppUsesNonExemptEncryption = false`)
- [ ] Configure automated CI release signing & uploads (App Store Connect API key → TestFlight; Google Play service account → Closed Testing)
- [ ] Publish live Privacy Policy & Support URLs on `janthina.app`, complete App Privacy / Play Data Safety forms, capture required store screenshots (iPhone 6.9"/6.7", iPad 13", Android phone + tablet) & Play 1024×500 feature graphic, and document Play App Signing vs. GitHub APK signing key difference

### P7.3 — Closed Testing (TestFlight & Google Play)
- [ ] Launch **Google Play Closed Testing** early with **12+ Android testers opted in continuously for 14 days** (target 14–15+ for buffer)
- [ ] Distribute **iOS TestFlight** builds to friends & volunteer testers
- [ ] Share tester onboarding guide (in-app diagnostic log export + GitHub Issue template)
- [ ] Triage and fix issues reported by closed-testing volunteers

### P7.4 — Public Release & Store Listings
- [ ] Apply for Google Play Production access after 14-day closed testing window completes
- [ ] Submit final **Apple App Store** & **Google Play Store** production listings
- [ ] Cut matching `v1.0.0` releases across `janthina-app`, `janthina-plugin`, and `janthina-website`

---

## P8 — Desktop & Next-Level Discovery
*Expand Janthina to desktop, large libraries, and next-level recommendations.*

### Desktop (Linux / macOS / Windows)
- [ ] Responsive desktop layout (collapsible left rail instead of bottom nav + docked bottom player bar)
- [ ] Keyboard shortcuts (Space, arrows, `J`/`L`, `Cmd/Ctrl+K` quick search)
- [ ] OS media controls (Linux MPRIS, macOS Now Playing, Windows SMTC)
- [ ] Mini-window / system tray mode
- [ ] Discord Rich Presence (optional)

### Next-Level Mixes, `For You` & Multi-Server
- [ ] **Next-level Mixes & `For You`**: deeper personalization, listening-session adaptation, richer mood/context signals, and curated server-wide featured playlists
- [x] **Listening Stats / Year-in-Review ("Wrapped")** powered by the Janthina plugin play-history DB + Jellyfin play counts, podcast & audiobook progress
- [ ] **Offline ListenBrainz scrobbling**: queue offline music plays locally and submit on reconnect (online plays are already covered by Jellyfin's server-side Last.fm/ListenBrainz plugins)
- [ ] **Self-hosted device handoff (Continuity)**: sync active music queues (building on existing queue-level Continue Listening + cross-device podcast & audiobook sync) through the Janthina companion plugin so playback picks up seamlessly across phone, tablet, and desktop with zero cloud relay
- [ ] Multi-server / quick account switching

### Audio Polish
- [ ] **Crossfade**: smooth fade-out/fade-in overlap between consecutive music tracks (disabled for gapless album playback and spoken word)
- [ ] **Optional EQ**: multi-band equalizer with presets
- [ ] **Podcast silence-trimming (`Trim Silence`)**: automatically skip/compress dead air during spoken-word playback

### Large Library Scaling (10k+ tracks)
- [ ] Keyset-page large Drift library queries and batch background upserts *(optional if libraries grow large)*
- [ ] Add FTS5 search if libraries grow large

### F-Droid / FOSS Flavor
- [ ] Re-introduce proprietary-free `foss` Android flavor (exclude Google Cast SDK & ML Kit GenAI) for F-Droid / IzzyOnDroid submission

### Server-Hosted Podcasting & Ad Analysis *(Potential — Reconsider in P8)*
- [ ] **Optional server-hosted podcasting & server-side ad analysis**: Jellyfin companion plugin downloads/hosts podcast episode MP3s locally so a single canonical audio file can be analyzed server-side without DAI timestamp drift across devices
- [ ] **Cross-device ad-skip learning sync (lightweight alternative)**: sync position-independent per-show learning tables (`PodcastAdExamples`, `PodcastAdFingerprints`, `PodcastShowPriors`) via the companion plugin while keeping exact `[startMs, endMs]` resolution on-device
