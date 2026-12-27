# Janthina (`janthina.app`) — Comprehensive Manual Testing Checklist

**Target Release:** `v0.2.1+3` (`dev` branch) • **Plugin Channel:** `dev-latest` / `v0.2.1` (`Jellyfin.Plugin.Janthina`) • **Cast Receiver:** `janthina.app/cast/` (`750848E1`)

> **Maintenance Guide (Keep Markdown & HTML in 1:1 Sync)**
> 1. Every section number/title (`1`–`11`, `D`) and item ID (`1.01`–`D.08`) in this file **must match** `/home/asher/janthina-app/docs/manual-testing-checklist.html` in exact order.
> 2. Keep each row to **one atomic, testable check** with clear Setup tags (`S1`–`S7` or `All`) and Pass/Fail/Notes columns.
> 3. Move implemented features out of Section `D` into their functional section (and assign sequential IDs) as soon as they land on `dev`.
> 4. After editing either file, verify parity and render `manual-testing-checklist.html` via Chrome Print Preview / PDF (`Letter` & `A4`) to confirm clean page breaks and zero horizontal clipping.

---

## Test Run Metadata

| Field | Entry | Field | Entry |
| :--- | :--- | :--- | :--- |
| **Tester** | | **Date** | |
| **App Build / Commit** | | **Plugin Version / Channel** | |
| **Android Device & OS** | | **iOS / iPadOS Device & OS** | |
| **Cast / Display Device(s)** | | **Jellyfin Server Version** | |

---

## Test Setup Matrix (`S1`–`S7`)

| Code | Setup / Environment | Key Configuration & Verification Scope |
| :---: | :--- | :--- |
| **`S1`** | **Android Pixel (Debug APK)** | Side-by-side `app.janthina.player.debug` (`Janthina Dev`, `-dev` suffix) alongside release `app.janthina.player`; Cast + ML Kit GenAI, adaptive/monochrome icon, home widget, Android Auto. |
| **`S2`** | **iPad / iOS (Unsigned IPA)** | Sideloaded `Janthina-unsigned.ipa` (Sideloadly); display name `Janthina`, `#121212` opaque `AppIcon`, AirPlay (`AVRoutePickerView`), `GoogleCastDynamic` (`CastBridge.swift`), Bluetooth route changes, lock screen / Control Center, `BGTaskScheduler`. |
| **`S3`** | **Chromecast / Nest Hub** | Custom Cast Web Receiver (`janthina.app/cast/`, App ID `750848E1`): Google TV (`display-tv`, right-half `#lyrics-overlay`) & Nest Hub (`display-touch`, `ControlsSlot`, Up Next/Chapters carousel, `#speed-pill` fallback). |
| **`S4`** | **Companion Plugin (`dev-latest`)** | Jellyfin with `Jellyfin.Plugin.Janthina` (`plugin-manifest-dev.json`); test both Admin & Non-Admin Jellyfin users, optional `AudioMuseBaseUrl`, Google Sheets webhook sync. |
| **`S5`** | **Standalone / No Plugin** | Plain Jellyfin server without Janthina plugin (or `Continue with Podcasts Only` mode); verify 100% standalone playback, local search, downloads, RSS podcasts, and `"Not detected"` plugin card. |
| **`S6`** | **Strict Self-Hosted / Offline** | `Privacy & External Lookups -> Strict Self-Hosted Mode` (disables LRCLIB + `DiscoveryService`; note iTunes podcast search still runs online unless `Offline Mode` or `Library only` is active) + `Offline Mode` transitions. |
| **`S7`** | **Form Factors & Orientations** | Phone portrait (`<600dp`), Phone short landscape (`height < 500`, 64px right rail, 56px mini-player), Tablet/iPad portrait (`>=600dp`), Tablet/iPad landscape (`>=900dp` or `height >= 500`, 76px right rail). |

---

## 1. Build Variants, Icons, Navigation & Adaptive Layouts

| Done | ID | Check & Expected Result | Setup | Result | Notes |
| :---: | :--- | :--- | :---: | :---: | :--- |
| [ ] | `1.01` | **Android side-by-side debug APK** — Install `app.janthina.player.debug` (`Janthina Dev`) alongside release `app.janthina.player`; both coexist with separate icons and isolated local data. | `S1` | [ ] P / [ ] F | |
| [ ] | `1.02` | **Android adaptive & monochrome themed icon** — Verify adaptive foreground/background icon + Android 13+ monochrome themed icon (`ic_launcher.xml`) render cleanly on the launcher. | `S1` | [ ] P / [ ] F | |
| [ ] | `1.03` | **iOS unsigned IPA sideload & app icon** — Sideload `Janthina-unsigned.ipa` via Sideloadly; verify display name `Janthina`, opaque `#121212` `AppIcon`, and local network / Bonjour discovery permission prompts. | `S2` | [ ] P / [ ] F | |
| [ ] | `1.04` | **3-tab nested navigation & back behavior** — Push subpages in `Home`, `Search`, and `Library`; switching tabs preserves each stack; system back pops stack/Now Playing before exiting; re-tapping active tab pops to root/scrolls top (and focuses Search input). | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `1.05` | **Phone portrait & short landscape layouts** — On phone (`<600dp`), verify portrait 3x3 `For You` grid + bottom nav vs short landscape (`height < 500`) 64px right nav rail, 56px mini-player, single-row `For You` scroll, and two-pane compact player. | `S7` | [ ] P / [ ] F | |
| [ ] | `1.06` | **Tablet / iPad portrait & landscape layouts** — On tablet/iPad (`>=600dp`), verify portrait 5x2 `For You` grid + 440px max modal sheets vs landscape 76px right rail, 6x2 `For You` grid, two-pane album detail, and square uncropped player art. | `S7` | [ ] P / [ ] F | |

---

## 2. Authentication, Server Resolution & Core Library Sync (P0 / P1.5)

| Done | ID | Check & Expected Result | Setup | Result | Notes |
| :---: | :--- | :--- | :---: | :---: | :--- |
| [ ] | `2.01` | **Login branding, LAN auto-discovery, Logs & Podcasts-only entry** — Fresh launch displays the full Janthina text logo (light/dark-matched PNG), `"Music, audiobook & podcasts player for Jellyfin"` subscript only, discreet top-right Logs button (opens `LogsScreen`), LAN Jellyfin UDP auto-discovery chips (tap to connect), and `Continue with Podcasts Only` bypass. | `S1, S2, S5` | [ ] P / [ ] F | |
| [ ] | `2.02` | **Server URL resolution & whitespace guard** — Type server host without `http://` or `https://` (spaces/auto-space after `.` blocked); app auto-probes HTTPS then HTTP, supporting LAN HTTP (`network_security_config`) and homelab TLS user certs. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `2.03` | **Public user chips & password sign-in** — Public user avatars load as tappable chips (single public user auto-fills username); username/password login enters Home cleanly. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `2.04` | **Quick Connect sign-in & error recovery** — Start Quick Connect, approve code on Jellyfin web UI within 2s polling; verify error/retry state recovers cleanly after 5 consecutive failed poll attempts. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `2.05` | **Secure token storage & `401` session expiry** — Auth token persists across restarts in Keystore/Keychain (`flutter_secure_storage`, never SQLite/URLs); revoking token triggers `401` session-expired re-auth banner. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `2.06` | **Intentional logout preservation** — Log out via Account Sheet; auth clears back to Login while downloaded files, podcast subscriptions, and local episode progress stay intact upon re-login. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `2.07` | **Drift local mirror & incremental `warmSync`** — Re-launch loads cached SQLite catalog in `0ms`; `warmSync` triggers after 2s delay (2h recent `DateCreated`, 24h full sweep, paged playlists/audiobooks) and updates UI via `.watch()` streams. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `2.08` | **Manual library cache refresh & legacy DB cleanup** — Trigger `Settings -> Library Cache -> Refresh local SQLite cache` (`_syncNow`) to clear & re-sync Drift DB; confirm legacy `janthina_library_v1.db` sidecars are cleaned up on launch. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `2.09` | **Podcasts-Only -> Connect Server upgrade** — From `Continue with Podcasts Only` mode, tap `Account Sheet -> Connect to Jellyfin Server` and sign in; verify existing RSS subscriptions and local episode progress stay intact. | `S1, S2, S5` | [ ] P / [ ] F | |

---

## 3. Core Playback, Queue, Long-Form & Now Playing Sheet (P0 / P1 / Dev)

| Done | ID | Check & Expected Result | Setup | Result | Notes |
| :---: | :--- | :--- | :---: | :---: | :--- |
| [ ] | `3.01` | **Background audio & OS media controls** — Screen-off/background audio continues uninterrupted; notification/Control Center/lock screen expose music (`Prev`, `Play/Pause`, `Next`, `Favorite`) or spoken-word (`-10s`, `Play/Pause`, `+30s`, `Speed`). | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.02` | **iOS Bluetooth route changes & background resume** — On iPad/iOS, test Bluetooth/AirPods connect/disconnect (clean pause on disconnect, smooth speaker/Bluetooth/AirPlay switching) and background resume + `BGTaskScheduler` refresh. | `S2` | [ ] P / [ ] F | |
| [ ] | `3.03` | **Jellyfin `/Sessions/Playing/Progress` reporting** — Stream Jellyfin music & audiobooks and verify `/Sessions/Playing`, `/Sessions/Playing/Progress`, and `/Sessions/Playing/Stopped` update live session & resume timestamps on Jellyfin (explicitly skipped for direct-RSS podcasts). | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.04` | **Gapless album playback & ReplayGain** — Play consecutive album tracks with zero audible gap (`setAudioSources`); toggle `ReplayGain` in Audio & Streaming settings and confirm normalized loudness (`-18..+6 dB` clamp). | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.05` | **Streaming quality profiles** — Switch `StreamingQuality` (`Original Direct Play`, `320`, `192`, `128 kbps`) and verify expected Direct Play vs Transcode output in `DETAILS`. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.06` | **Mini-player swipe: music vs spoken word** — Swipe left/right on Mini-Player: music skips previous/next track (`_SyncedQueuePager`); podcasts and audiobooks seek `-10s` / `+30s` (`_SpokenWordSwipeWrapper`). | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.07` | **Expandable Now Playing sheet & active indicator** — Swipe up Mini-Player across `0.0` / `0.5` / `1.0` stops; confirm album-art gradient, edge-to-edge portrait mid-view art, and animated `PlayingBarsIndicator` on active track rows. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.08` | **Queue controls, editing & persistence** — Verify Play, Shuffle (un-shuffle restores original order), Repeat (`Off`/`All`/`One`), Play Next (`EdgeSafeDismissible`), Add to Queue, drag reorder, swipe remove, Clear keeping current, Save as Playlist (online & offline), and Recreate Radio. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.09` | **Long-form resume & auto-rewind** — Pause an audiobook or podcast for >= 60s; verify exact timestamp persists across restarts and configurable Auto-Rewind (`0/5/10/15s`) rewinds on resume. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.10` | **Playback speed & speed-adjusted remaining time (`dev`)** — Adjust speed sheet (`0.5x–3.0x` slider + `1.0x`–`2.0x` presets); when speed != `1.0x` on long-form media, seek bar displays `"MM:SS left at X.Xx"`. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.11` | **Undo accidental seek (`dev`)** — On long-form media, jump >= 5s on seek bar; verify `"Back to MM:SS"` `ActionChip` appears for 10 seconds and tapping it restores the prior timestamp. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.12` | **Sleep timer & `+15m` extend (`dev`)** — Set Sleep Timer (`15/30/45/60m` or `End of track / chapter`) in `UpNextPanel`; verify active countdown exposes `+15m` extend pill (1.5s debounce) and `Cancel` clears it. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.13` | **Named bookmarks (`dev`)** — In `MARKS` tab, save a bookmark, tap `"Label"` on snackbar (or edit existing entry) to rename (`updateBookmarkNote`), tap to jump, delete, and verify visibility in `Library -> Bookmarks`. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.14` | **Time-synced lyrics & manual scroll sync** — Open Lyrics panel on music (Jellyfin API or LRCLIB fallback); active line highlights/auto-scrolls, manual scroll pauses auto-scroll showing `Sync` button, and tapping any line seeks. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.15` | **Audio stream `DETAILS` panel** — Open `DETAILS` tab and verify quality tier (`Hi-Res Lossless` / `Lossless` / `Lossy`), codec, container, bitrate, sample rate, bit depth, delivery badge (`Direct Play`, `Transcode`, `Local File`, `RSS Stream`, `30s Preview`), and ReplayGain status. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.16` | **Skip-Previous `>4s` restart, headset buttons & app-kill rebind** — Tap Previous after `>4s` to restart current track at `0:00` (vs `<=4s` skips to previous); test wired/Bluetooth headset media buttons (Play/Pause/Next/Prev); swipe app away from Android Recents while paused and tap Play on notification/widget (`AudioServiceRebinder`) to confirm clean rebind. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.17` | **Queue reorder safety, removal & cold-restart persistence** — Drag queue items via reorder handle *above* and *below* the active track without restarting or losing position; swipe to remove upcoming vs active track; long-press a queue row for its context menu; force-close and reopen app to verify queue, active track, shuffle/repeat, and position restore. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.18` | **Endless autoplay radio & long-form completion suggestion** — Play a single song or radio queue to the last track and verify autoplay radio seamlessly appends tracks (`onFetchAutoplayRadio`); finish an audiobook or podcast episode and verify the completed long-form "Up Next" suggestion banner appears and can be played or dismissed. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `3.19` | **Long-form `DETAILS` / show notes panel** — On podcasts and audiobooks, open `DETAILS` (`long_form_info_panel`) and verify HTML-stripped/linkified show notes/synopsis and episode/book metadata render cleanly without clipping. | `S1, S2` | [ ] P / [ ] F | |

---

## 4. Chromecast, AirPlay & Custom Cast Web Receiver (P1 / P2)

| Done | ID | Check & Expected Result | Setup | Result | Notes |
| :---: | :--- | :--- | :---: | :---: | :--- |
| [ ] | `4.01` | **Cast & AirPlay discovery sheets** — Open Cast picker: Android lists `MediaRouter`/Cast targets; iPad/iOS lists native `GoogleCastDynamic` targets plus AirPlay `AVRoutePickerView` button. | `S1, S2, S3` | [ ] P / [ ] F | |
| [ ] | `4.02` | **Local <-> Cast handoff & session adoption** — Cast mid-track/audiobook preserving live position & queue (`loadQueue`); stop Cast to resume locally at same timestamp; reconnect to an already-casting speaker to adopt its active session. | `S1, S2, S3` | [ ] P / [ ] F | |
| [ ] | `4.03` | **Cast volume & hardware volume keys** — Control Cast volume via in-app slider and physical device volume buttons (`MainActivity.dispatchKeyEvent` / `CastBridge.swift`) on both Android & iPad. | `S1, S2, S3` | [ ] P / [ ] F | |
| [ ] | `4.04` | **Custom Receiver on Google TV (`display-tv`, `750848E1`)** — Cast music to Google TV with `Lyrics on Cast` enabled; verify Janthina splash/branding and right-half `#lyrics-overlay` synced every ~350ms (hidden when toggled off or spoken word). | `S3` | [ ] P / [ ] F | |
| [ ] | `4.05` | **Custom Receiver on Nest Hub (`display-touch`, `750848E1`)** — Cast to Nest Hub with native overlay: music shows `LIKE_HEART`, `QUEUE_PREV`, `QUEUE_NEXT`; spoken-word shows `-10s` & `+30s`; Up Next / Chapters carousel (`setBrowseContent`) jumps on tap. | `S3` | [ ] P / [ ] F | |
| [ ] | `4.06` | **Cast two-way favorite & `3.0x` speed sync** — Toggle Favorite on Nest Hub (`TOGGLE_FAVORITE`) and verify app updates (and vice versa); set speed up to `3.0x` (`SET_SPEED`) and confirm receiver reapplies speed on `PLAYING`. | `S3` | [ ] P / [ ] F | |
| [ ] | `4.07` | **Cast `#speed-pill` fallback (touch without native overlay)** — On touch displays where `hasMediaControlsOverlay()` is false, verify `#speed-pill` displays for spoken word and cycles `0.75x`–`2.0x` on tap. | `S3` | [ ] P / [ ] F | |
| [ ] | `4.08` | **Seeking, scrubbing & spoken-word jumps while casting** — While casting music, audiobooks, or podcasts, scrub the seek bar (`seekConfirmed`), tap `-10s` / `+30s`, and jump to chapters/bookmarks; verify smooth seek without position snapping backward or desyncing. | `S1, S2, S3` | [ ] P / [ ] F | |
| [ ] | `4.09` | **Live queue manipulation while casting** — While casting, test `Play Next`, `Add to Queue`, drag-to-reorder, swipe-to-remove, tapping another track in `Up Next`, Shuffle/Unshuffle (`syncQueueOrder`), and Repeat (`setLoopMode`); confirm Cast receiver and app stay in sync. | `S1, S2, S3` | [ ] P / [ ] F | |

---

## 5. Smart Downloads, Offline Mode & Offline Mutation Queue (P1 / P7 / Dev)

| Done | ID | Check & Expected Result | Setup | Result | Notes |
| :---: | :--- | :--- | :---: | :---: | :--- |
| [ ] | `5.01` | **Manual downloads & Library Downloads** — Download individual tracks, full albums, audiobooks, and podcast episodes (`AudioSource.file`); play offline, delete items in `Library -> Downloads`, and test `Clear All Downloads`. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `5.02` | **Smart Downloads rules, cap & triggers** — Set storage cap (`1/2/5/10 GB/Unlimited`), `Auto-download Podcast Inbox` (`autoDownloadPodcastInbox`), and `Auto-delete played podcast episodes`; trigger `Run Smart Downloads Now` (plus Android 6h WorkManager & iOS `BGProcessingTask`) verifying priority order & 95% oldest-first eviction. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `5.03` | **Offline Mode toggle & Library scope swap** — Enable Offline Mode (Settings or `AccountAvatarButton` sheet); verify crossed-out cloud badge on avatar, Library locked to `Downloads`, and `"Go Online?"` prompt when tapping `All` or `Requests`. | `S1, S2, S6` | [ ] P / [ ] F | |
| [ ] | `5.04` | **Offline mutation queue (FIFO replay)** — While offline or on transient network failure, favorite/unfavorite tracks, create a playlist, and add/remove playlist tracks; reconnect or resume app and confirm Drift mutations replay FIFO. | `S1, S2, S6` | [ ] P / [ ] F | |
| [ ] | `5.05` | **Transient `429`/`408`/`401` retry & `Retry-After` (`dev`)** — Simulate `429` (with integer or HTTP-date `Retry-After`, clamped 1–300s), `408`, or `401` during mutation replay; verify flush pauses and preserves pending edits. | `S1, S2, S6` | [ ] P / [ ] F | |
| [ ] | `5.06` | **Permanent 4xx mutation discard (`dev`)** — Trigger a permanent `400`/`404` failure on a queued mutation; verify invalid mutation is discarded cleanly without blocking later queued edits. | `S1, S2, S6` | [ ] P / [ ] F | |
| [ ] | `5.07` | **Download cancel & Smart-to-Manual promotion** — Cancel an in-progress single-track or full-album download mid-transfer (verify clean stop + no partial file left behind); manually tap Download on a Smart-Downloaded item (`promoteToManual`) and confirm Smart Downloads eviction no longer evicts it. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `5.08` | **Offline Mode queue skipping (`_skipOffline`)** — In Offline Mode with a mixed queue of downloaded and undownloaded tracks, tap Next/Previous and verify playback automatically skips undownloaded tracks to the next/previous downloaded item. | `S1, S2, S6` | [ ] P / [ ] F | |

---

## 6. Podcasts (Direct RSS), Transcript Search & Smart Ad Skipping (P1 / P3 / Dev)

| Done | ID | Check & Expected Result | Setup | Result | Notes |
| :---: | :--- | :--- | :---: | :---: | :--- |
| [ ] | `6.01` | **Podcast search vs RSS URL & Strict Self-Hosted note** — Search podcasts via `itunes.apple.com/search` when online (note: runs whenever `!offlineMode`, not gated by `enableExternalDiscovery`) or subscribe directly via `Library -> + -> Add Podcast RSS URL`. | `S1, S2, S6` | [ ] P / [ ] F | |
| [ ] | `6.02` | **OPML import & export** — Export subscriptions as OPML to clipboard; import valid OPML XML from clipboard and confirm shows subscribe without duplicates. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `6.03` | **Podcasts Inbox, conditional GET & per-show settings** — Open `Home -> Podcasts` / Inbox (`ETag`/`If-Modified-Since` 304 checks); configure per-show `Auto-add to Inbox`, `Default playback speed (0.5x–3.0x)`, `Disable Ad Skip`, `Keep Latest 3`, `Clear Inbox`, and played toggle. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `6.04` | **Auto-delete played podcast episodes** — Play an episode to completion (`>= 95%` or `<= 30s` remaining) with `Auto-delete played podcast episodes` enabled; confirm local download file is deleted automatically. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `6.05` | **Bounded refresh, zero-enclosure safety & log redaction (`dev`)** — Trigger concurrent feed refresh (`refreshFeedsBounded`, cap 4 + dedup); verify feeds with zero usable audio enclosures (`allItemsRejected`) keep cached episodes and `AppLogger` redacts URL queries/credentials. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `6.06` | **Podcast 2.0 & Audiobook chapters** — Play an episode or audiobook with chapters; verify sticky chapter header and tap-to-seek navigation in `ChaptersTranscriptPanel`. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `6.07` | **Local transcript phrase search + 2s lead-in (`dev`)** — Search a phrase in `ChaptersTranscriptPanel` transcript search box; verify case-insensitive cue filtering and tapping a timed result seeks to `max(0, startTime - 2000ms)`. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `6.08` | **Android Smart Ad Skipping settings & AICore check (P3)** — On Android (`Settings -> Podcasts & Ad Skipping`), toggle `Smart Ad Skipping` & `Analyze While Charging Only`; tap `Gemini Nano (Android AICore)` to test (`available` test prompt / `downloadable` download / `unavailable` fallback). | `S1` | [ ] P / [ ] F | |
| [ ] | `6.09` | **Background & manual episode ad analysis (P3)** — Download episode and run charging-only WorkManager sweep or manual `"Download & Analyze"` / `"Analyze for Ads"` (diagnostic dialog); confirm colored ad segment bands render on seek bar. | `S1` | [ ] P / [ ] F | |
| [ ] | `6.10` | **Auto-skip ad & `"Skipped ad — Undo"` / `"Skip Ad"` pill (P3)** — Play across detected segments: high-confidence ads auto-skip with `"Skipped ad — Undo"` (tapping seeks back & logs false positive); medium-confidence segments show `"Skip Ad"` pill. | `S1` | [ ] P / [ ] F | |
| [ ] | `6.11` | **Missed-ad feedback & scrub learning (P3)** — Tap `"Mark Last 45s as Ad"` or perform rapid `+30s` scrubs (2–5 taps within 12s, confirmed after 10s); confirm local Drift learning tables update and `"Reset Ad-Skip Learning Data"` clears them. | `S1` | [ ] P / [ ] F | |

---

## 7. Companion Plugin (dev-latest), Mixes, Sync & Stats (P2 / Dev)

| Done | ID | Check & Expected Result | Setup | Result | Notes |
| :---: | :--- | :--- | :---: | :---: | :--- |
| [ ] | `7.01` | **Standalone operation without companion plugin** — Connect to Jellyfin without plugin; verify `Settings -> Companion Plugin` displays `"Not detected"` + Copy Plugin Repo URL card, Home falls back to Quick Picks, and search/downloads/RSS podcasts work fully. | `S5` | [ ] P / [ ] F | |
| [ ] | `7.02` | **Companion plugin detection (`dev-latest` / `v0.2.1`)** — Install plugin from `plugin-manifest-dev.json` (`dev-latest`); confirm `GET /Janthina/capabilities` lights up `PodcastSync`, `SmartMixes`, `PreferencesSync`, `MediaRequests`, `AudioMuse`, `MixBias`, `ListeningStats`. | `S4` | [ ] P / [ ] F | |
| [ ] | `7.03` | **Home filters, actions, mood pills & `For You` grid** — Test Home `All`/`Music`/`Books`/`Podcasts` chips, `Shuffle All`, `Random Album`, mood pills, and paginated `For You` Speed Dial (up to 45 tiles, long-press context menu, pin/unpin). | `S4` | [ ] P / [ ] F | |
| [ ] | `7.04` | **Smart Mixes hub & `Rediscovery` mix (`dev`)** — Open `MixesHubScreen`; verify `By Mood`, `From Your Library` (including `Rediscovery` mix), `Kids`, and `Seasonal` sections load and play. | `S4` | [ ] P / [ ] F | |
| [ ] | `7.05` | **Radio Bias Pill (`dev`) & `skipIds`/`saveIds` API note** — Cycle `_RadioBiasPill` (`Balanced` -> `Familiar` -> `Explore`) in `UpNextPanel`, then open a mix on `SmartMixScreen` and tap **Refresh** (`refresh=true`, required by 15m cache key; `Recreate Radio` unaffected); verify `skipIds`/`saveIds` via `GET /Janthina/Recommendations/Mix/{mixId}` API (no app UI control yet). | `S4` | [ ] P / [ ] F | |
| [ ] | `7.06` | **Explainability Inspector (`"Why these?"` / `"Why this mix?"`)** — Open `"Why these?"` on `For You` and `"Why this mix?"` on `SmartMixScreen`; inspect Funnel, Included Tracks, and Dropped Candidates (`?debug=true`). | `S4` | [ ] P / [ ] F | |
| [ ] | `7.07` | **AudioMuse-AI vs Jellyfin fallback** — With `AudioMuseBaseUrl` configured, confirm sonic-similarity mixes come from AudioMuse-AI; with it blank/unreachable, verify graceful Jellyfin genre/metadata fallback. | `S4` | [ ] P / [ ] F | |
| [ ] | `7.08` | **Dislikes, Exclusions, Kids quota & seasonal window** — Dislike/exclude items (`Library -> Dislikes`, `/dislikes/{id}`, `/Exclusions/{id}`) verifying removal from mixes; test `kidsSpeedDialQuota` (`0..4`), `KidsLibraryIds` & `HolidayLibraryIds` separation, and `Christmas` MMDD window. | `S4` | [ ] P / [ ] F | |
| [ ] | `7.09` | **Cross-device LWW podcast, prefs & artist sync** — Pause/switch podcast or edit prefs/followed artists on Device A; verify debounced `podcasts/sync/v2`, `/preferences`, `/artists/followed`, and `/Telemetry/Events` sync onto Device B. | `S1, S2, S4` | [ ] P / [ ] F | |
| [ ] | `7.10` | **Media Requests & Google Sheets sync** — Create/delete a request in app (`Library -> Requests`, Search/Player action); toggle `Pending`/`Fulfilled` in Jellyfin admin dashboard and trigger `Sync with Google Sheet`. | `S4` | [ ] P / [ ] F | |
| [ ] | `7.11` | **`Listening Statistics` screen (`dev`)** — Open `Settings -> Companion Plugin -> Listening Statistics`; switch `Month` (30d) / `Year` (365d) / `All Time`, check partial-period note, total plays, estimated minutes, top 10 tracks/artists, and pull-to-refresh. | `S4` | [ ] P / [ ] F | |
| [ ] | `7.12` | **Jellyfin Scheduled Task (`Janthina Maintenance`)** — Run `Dashboard -> Scheduled Tasks -> Janthina Maintenance`; confirm it completes cleanly, prunes expired podcast tombstones/stale caches/old telemetry, runs SQLite `PRAGMA optimize` + WAL checkpoint, and syncs Google Sheets request statuses. | `S4` | [ ] P / [ ] F | |
| [ ] | `7.13` | **Website, live plugin manifests & Cast receiver availability (`janthina.app`)** — Verify `https://janthina.app/`, `privacy.html`, `plugin-manifest.json`, `dev-latest/plugin-manifest-dev.json`, 16:9 plugin banner (`janthina_plugin_banner.png`), and `janthina.app/cast/` load cleanly with valid JSON/assets. | `S3, S4` | [ ] P / [ ] F | |

---

## 8. Settings, Themes, Privacy, Plugin Admin UI & Logs (P6.5 / P7 / Dev)

| Done | ID | Check & Expected Result | Setup | Result | Notes |
| :---: | :--- | :--- | :---: | :---: | :--- |
| [ ] | `8.01` | **Settings hub badges & Content/Libraries min-1 guard** — Verify Settings sub-pages display `Synced` / `This device` / `Mixed` badges; toggle `showMusic`/`showAudiobooks`/`showPodcasts` and confirm disabling the last active type is blocked by snackbar. | `S1, S2, S4` | [ ] P / [ ] F | |
| [ ] | `8.02` | **Theme auto-switching, Material You & legacy note** — Switch `Follow System` / `Light` / `Dark` `SegmentedButton` (Janthina/Jellyfin violet & blue themes, migrating any legacy P0/P4 `themePreset` like AMOLED/Gruvbox/Nord/Catppuccin) and toggle Android `Material You Dynamic Color`. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `8.03` | **Liquid Glass UI toggle (iOS & Android)** — Toggle `Liquid Glass` in Appearance settings on both iOS and Android; verify floating rounded bottom nav capsule, frosted nav rail, floating mini-player card, and frosted filter pills. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `8.04` | **Privacy & External Lookups / Strict Self-Hosted Mode** — Toggle `enableExternalLyrics` (LRCLIB) and `enableExternalDiscovery` (30s previews, MusicBrainz concerts, related artists) separately, then tap **Strict Self-Hosted Mode** to turn both off together. | `S6` | [ ] P / [ ] F | |
| [ ] | `8.05` | **Admin-only Server Plugin Settings & `configPage.html`** — As Jellyfin admin, edit `Enable*` flags, `AudioMuseBaseUrl`, and genre lists in `Server Plugin Settings` (`/Janthina/admin/config`) and web `configPage.html`; confirm disabling a flag updates `/capabilities` and returns HTTP `503` on that endpoint. | `S4` | [ ] P / [ ] F | |
| [ ] | `8.06` | **App Logs viewer & redaction** — Open `Settings -> App Logs`; test filter chips (`All`/`Errors`/`Cast`/`Playback`), search, Copy, Save, Share, Clear, and confirm zero auth tokens or podcast URL credentials appear. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `8.07` | **About screen & external URL safety** — Open `Settings -> About`; verify displayed app version/build matches installed build and tapping GitHub repo / Privacy Policy opens cleanly via `safeLaunchUrl`. | `S1, S2` | [ ] P / [ ] F | |

---

## 9. Search, Discovery, Library Views, Android Widget & Android Auto (P1 / P2 / P6)

| Done | ID | Check & Expected Result | Setup | Result | Notes |
| :---: | :--- | :--- | :---: | :---: | :--- |
| [ ] | `9.01` | **Instant local + online Search & filters** — Search merges `0ms` Drift matches with online Jellyfin + iTunes podcasts; verify `Library only` toggle, category chips (`Songs`, `Albums`, `Artists`, `Books`, `Podcasts`), and recent queries/selections. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `9.02` | **"Music You Don't Have" discovery, overlay & external links** — Play 30-second unowned track previews (`Discover • 30s Previews`), verify the unowned Now Playing overlay (`unowned_art_overlay`) with one-tap `Request` and `Open in…` actions, inspect MusicBrainz concerts & related artists, and test `Open in another app` (YouTube Music, YouTube, Spotify, Apple Music, etc.). | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `9.03` | **Library scopes, views, sorts & `+` FAB** — Verify scopes (`All`, `Downloads`, `Favorites`, `Bookmarks`, `Requests`, `Dislikes`), categories (`Playlists`..`Episodes`), persisted per-view sort & Grid/List toggle, and `+` FAB (`Create Playlist`, `Add Podcast RSS URL`). | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `9.04` | **Listening History screen** — Open `Account Sheet -> History`; verify chronological plays and `All` / `Music` / `Books` / `Podcasts` filter chips. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `9.05` | **Android Home Screen Widget** — Place Janthina widget on launcher; verify live artwork/metadata sync, Play/Pause, Favorite, `-10s` Rewind (spoken word), Next, and tapping dynamic `For You` quick-access tiles (`playForYouTile`). | `S1` | [ ] P / [ ] F | |
| [ ] | `9.06` | **Android Auto browse tree & voice search** — Connect to Android Auto / Desktop Head Unit; browse `For You`, `Mixes`, `Playlists`, `Podcasts Inbox`, `Audiobooks`, `Downloads`, and verify `playFromMediaId` resume + `playFromSearch` voice playback. | `S1` | [ ] P / [ ] F | |
| [ ] | `9.07` | **Detail views (Album, Artist, Author, Audiobook, Episode)** — Verify Artist Follow/Unfollow + Top Songs/Albums, Author detail (audiobooks by author), Audiobook detail (chapters, bookmarks, mark played/unplayed), and Podcast Episode detail (clickable `LinkifiedText` show notes + `Share RSS Link`). | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `9.08` | **Playlist management & editing** — Rename a playlist (`Edit Playlist`), add/remove individual tracks, delete a playlist, and confirm changes persist on Jellyfin (or queue properly while offline). | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `9.09` | **3-dot Context Menu & track-row swipe (`EdgeSafeDismissible`)** — Test `Start Radio`, `Go to Album / Artist / Author / Podcast`, `Download Latest Episode`, item-level `Bookmark / Remove Bookmark`, and `View Details`; swipe track rows in Library/Album/Home lists to `Play Next` / `Add to Queue` without triggering Android edge-back. | `S1, S2` | [ ] P / [ ] F | |

---

## 10. Boundary, Fault & Accessibility Edge Cases

| Done | ID | Check & Expected Result | Setup | Result | Notes |
| :---: | :--- | :--- | :---: | :---: | :--- |
| [ ] | `10.01` | **200% system font scale accessibility** — Set OS font scale to 200% and check Login, Home, Library, Now Playing, Speed Sheet, and Settings for zero overlapping controls, clipped headers, or <48dp touch targets. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `10.02` | **Unreachable / wrong server URL on login** — Enter invalid hostname or offline LAN IP; verify clean timeout/error feedback without crash or stuck spinner. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `10.03` | **Token `401` expiry during playback or mutation flush** — Revoke user session on Jellyfin mid-playback or during offline mutation replay; verify `401` re-auth banner triggers and pending offline mutations remain queued. | `S1, S2, S6` | [ ] P / [ ] F | |
| [ ] | `10.04` | **Malformed / zero-enclosure RSS feed (`allItemsRejected`)** — Refresh a podcast feed returning items with zero usable audio enclosures; verify cached episodes are preserved instead of wiped. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `10.05` | **OPML unsafe URL scheme rejection** — Import OPML containing `javascript:`, `file:`, or non-HTTP(S) feed URLs; verify `isSafeHttpUrl` rejects unsafe entries without crashing. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `10.06` | **Empty library, zero search hits & empty Listening Stats** — Test empty Jellyfin user library, gibberish search query, and zero-play `Listening Statistics`; verify clean empty states. | `S1, S2, S4` | [ ] P / [ ] F | |
| [ ] | `10.07` | **Out-of-season Christmas mix access** — Open `christmas` mix outside configured `MMDD-MMDD` seasonal window; verify informative outside-window message instead of error screen. | `S4` | [ ] P / [ ] F | |
| [ ] | `10.08` | **Non-admin access to Server Plugin Settings** — Open `Server Plugin Settings` as a non-admin Jellyfin user; verify `"Admin access required"` guard blocks edits cleanly. | `S4` | [ ] P / [ ] F | |
| [ ] | `10.09` | **Active-track download eviction & delete guard** — Trigger Smart Downloads eviction or manual deletion while a downloaded track is actively playing; verify active-track eviction guard protects playback. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `10.10` | **Cast disconnect mid-playback** — Power off or disconnect Chromecast / Nest Hub mid-stream; verify app resumes cleanly on local audio without losing queue or timestamp. | `S1, S2, S3` | [ ] P / [ ] F | |
| [ ] | `10.11` | **Audio focus loss / incoming call interruption** — Trigger incoming call or competing media app focus loss; verify clean pause and proper resume/ducking behavior afterward. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `10.12` | **iOS podcast ad-skipping platform guard** — Open `Settings -> Podcasts & Ad Skipping` on iPad/iOS; verify clean Android-only informational card renders with no broken toggles. | `S2` | [ ] P / [ ] F | |

---

## 11. Gestures, Animations, Orientation & UI Polish

| Done | ID | Check & Expected Result | Setup | Result | Notes |
| :---: | :--- | :--- | :---: | :---: | :--- |
| [ ] | `11.01` | **Full-player album-art horizontal swipe (portrait & landscape)** — Swipe album art left/right in both portrait and landscape full player (`_SyncedQueuePager`) to skip tracks smoothly without glitches. | `S7` | [ ] P / [ ] F | |
| [ ] | `11.02` | **Landscape player swipe-down scaling animation** — Drag down on the landscape full player to minimize; verify album art scales smoothly into the mini-player with zero ghosting, double-rendering, or sideways jump before shrinking. | `S7` | [ ] P / [ ] F | |
| [ ] | `11.03` | **Queue & drawer handle drag smoothness (`0.0` / `0.5` / `1.0`)** — Repeatedly drag the Queue/Lyrics/Details handle up and down across all stops; verify zero freezes, stuck mid-states, crashes, or jarring layout jumps/refreshes. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `11.04` | **Drawer tab swipe & visual micro-animations** — Swipe horizontally between `UP NEXT` / `LYRICS` / `DETAILS` / `CHAPTERS` / `MARKS` tabs; verify equal top/bottom vertical art spacing in portrait full player (phone & iPad), smooth gradient crossfade on track change, `PlayingBarsIndicator` pauses when paused, and `MarqueeText` scrolls long titles cleanly. | `S1, S2, S7` | [ ] P / [ ] F | |
| [ ] | `11.05` | **Inline swipe-with-undo (`InlineUndoRow`) & haptics** — Swipe podcast episodes (Inbox archive / mark played) and track rows (`QueueSwipeDismissible`); verify crisp threshold haptic feedback and tapping inline `Undo` restores the item cleanly. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `11.06` | **Long-press menus & pull-to-refresh (`RefreshIndicator`)** — Long-press Home cards (`Continue Listening`, `For You`, carousels, pinned items) and long-press a pending item in `Library -> Requests` to cancel; pull-to-refresh Home, Library, Mixes, Podcasts Inbox, and Listening Stats without losing playback/scroll stability. | `S1, S2` | [ ] P / [ ] F | |
| [ ] | `11.07` | **Live rotation & modal sheet layout regression check** — Rotate portrait <-> landscape while Now Playing, Queue drawer, Album detail, 3-dot menu, Account sheet, Speed sheet, or Sleep timer is open; verify zero `RenderFlex` overflow warnings, full-width sheets on portrait phone, and no large gray panel on the left in landscape/tablet. | `S7` | [ ] P / [ ] F | |
| [ ] | `11.08` | **Cold launch & scroll frame smoothness** — Cold-start app and verify matching splash color (`LaunchTheme`, no wrong-theme flash), instant cached Home render, and smooth scrolling across peeking carousels and large Library lists without stutter. | `S1, S2` | [ ] P / [ ] F | |

---

## D. Deferred / Not Currently Testable

> Items below are intentionally out of scope for current `dev` manual QA and tracked against future milestones in `ROADMAP.md`.

| Status | ID | Deferred Feature & Reason | Target | Notes |
| :---: | :--- | :--- | :---: | :--- |
| `DEFERRED` | `D.01` | **Apple CarPlay** — `ios/Runner/CarPlaySceneDelegate.swift` is a scaffold only; `Info.plist` scene wiring, Siri/CarPlay voice search, and `com.apple.developer.carplay-audio` entitlement are pending. | `P7.2` | |
| `DEFERRED` | `D.02` | **iOS Home Screen Widgets (WidgetKit)** — No WidgetKit extension or App Group target exists in `ios/` yet. | `P7.2` | |
| `DEFERRED` | `D.03` | **iOS Podcast Ad Skipping Parity** — On-device ad detection is Android-only (`MediaCodec` + ML Kit GenAI); Apple Speech / Foundation Models evaluation is pending. | `P7.2` | |
| `DEFERRED` | `D.04` | **App Store / Play Store Demo Mode & Store Compliance** — Reviewer Demo Mode, `ITSAppUsesNonExemptEncryption` verification, automated TestFlight/Play signing, and 12-tester 14-day closed testing are pending. | `P7.2–P7.4` | |
| `DEFERRED` | `D.05` | **Desktop Targets (Linux / macOS / Windows)** — Collapsible left rail, keyboard shortcuts (`Space`, `J`/`L`, `Cmd/Ctrl+K`), MPRIS/SMTC/Now Playing, tray mode, and Discord Rich Presence are not implemented yet. | `P8` | |
| `DEFERRED` | `D.06` | **Audio Polish Extras (Crossfade, EQ, Trim Silence)** — Music crossfade, multi-band EQ presets, and spoken-word silence trimming are unimplemented. | `P8` | |
| `DEFERRED` | `D.07` | **Scrobbling, Multi-Server Switching & Year-in-Review** — Last.fm / ListenBrainz scrobbling, quick multi-server switching, and "Wrapped" stats are unimplemented. | `P8` | |
| `DEFERRED` | `D.08` | **Large Library Scaling Extras (10k+ Keyset Paging & FTS5)** — Optional keyset Drift pagination and SQLite FTS5 indexing are deferred. | `P8` | |
| `DEFERRED` | `D.09` | **F-Droid / FOSS Android Flavor** — Proprietary-free `foss` flavor (excluding Google Cast SDK & ML Kit GenAI) moved to P8 to keep builds/releases single-APK for now. | `P8` | |
