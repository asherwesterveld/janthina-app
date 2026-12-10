# Janthina — Architecture, Standards & Cleanup Plan

This document captures the cleanup, architectural refactoring, and long-term engineering standards for **Janthina** (`app.janthina.player`) before starting **P2 (Companion Plugin)**, **iOS**, and **Desktop**.

---

## Engineering Standards

1. **Riverpod `.select()` Rule**: Never `ref.watch(playbackProvider)` directly inside a full screen or list item. Always `.select()` the exact fields needed (e.g., `(s) => (s.currentTrack?.id, s.isPlaying)`), and isolate high-frequency `position` updates into tiny seek-bar / lyrics widgets.
2. **Typed Domain Models over String Prefixes**: Never check `id.startsWith('preview:')` or `id.startsWith('unowned_...')` in UI widgets. Expose typed getters (`isOwned`, `isUnowned`, `isUnownedBook`) on `AudioTrack`, `AlbumItem`, and `ArtistItem`.
3. **File Size Guideline**: Keep UI files under ~400 lines. Split multi-screen files, panels, and dialogs into focused widgets in feature/sub-directories.
4. **Shared Widgets for Repeated Patterns**:
   - Use `GrayscaleIf(enabled: !item.isOwned, child: ...)` instead of inline `ColorFiltered` matrices.
   - Use `MediaTrackTile` for standard track rows and `SimpleInputDialog` for text/URL prompts.
5. **Strict Static Analysis**: Enforce `prefer_const_constructors`, `unawaited_futures`, `prefer_single_quotes`, `cancel_subscriptions`, `close_sinks`, and `avoid_redundant_argument_values` in `analysis_options.yaml`.
6. **Platform-Safe Native Bridges**: Guard Android-only `MethodChannel` calls with `!kIsWeb && Platform.isAndroid` so iOS and Desktop remain clean.
7. **Test Baseline**: Every core service (`LibraryDb`, `LyricsService`, `PodcastService`, `MediaModels`) must have fast, deterministic unit tests in `test/` that run before every release build.

---

## Phased Execution Plan

### Phase 1 — Dead Code, Bug Fixes, Typed Ownership & Rebuild Performance
- [x] Delete unused Android drawable `ic_cast_notification.xml`
- [x] Delete 5 rejected logo drafts in `assets/logos/` (keep `janthina_snail_profile.svg`, `janthina_snail_foreground.svg`, `janthina_snail_monochrome.svg`)
- [x] Remove unused `queueNext`/`queuePrev` from `CastManager` & `CastBridge.kt`, and guard `CastManager` with `!kIsWeb && Platform.isAndroid`
- [x] Remove unused `snapshotStream`/`_stateController` from `AppAudioHandler`
- [x] Fix `enqueueNext` / `enqueueLast` in `AppAudioHandler` to use `_buildAudioSource(track)` so queued downloads play offline
- [x] Add typed `isOwned` / `isUnowned` / `isUnownedAlbum` / `isUnownedBook` getters on `AudioTrack`, `AlbumItem`, `ArtistItem`
- [x] Add `GrayscaleIf` widget in `artwork_image.dart` and replace all 12 inline `ColorFiltered` blocks
- [x] Fix 4–5×/sec full-screen rebuilds using `playbackProvider.select(...)` in `LibraryScreen`, `AlbumDetailScreen`, `FavoritesDetailScreen`, and `NowPlayingSheet`
- [x] Tighten `analysis_options.yaml` and fix all warnings
- [x] Verify with `flutter analyze` & `flutter test`, commit locally

### Phase 2 — Split Monolith UI Files & Extract Shared Widgets
- [ ] Extract `SimpleInputDialog` (`lib/ui/widgets/simple_input_dialog.dart`) and `MediaTrackTile` (`lib/ui/widgets/media_track_tile.dart`)
- [ ] Split `lib/ui/screens/detail_screens.dart` (1,249 lines) into `lib/ui/screens/details/` (`album_detail_screen.dart`, `artist_detail_screen.dart`, `playlist_detail_screen.dart`, `favorites_detail_screen.dart`, `podcast_detail_screen.dart`) + barrel export
- [ ] Split `lib/ui/screens/library_screen.dart` (1,153 lines): move `PodcastInboxScreen` to `lib/ui/screens/details/podcast_inbox_screen.dart`
- [ ] Split `lib/ui/player/now_playing_sheet.dart` (1,580 lines) into `lib/ui/player/` (`player_seek_bar.dart`, `up_next_panel.dart`, `lyrics_panel.dart`, `bookmarks_panel.dart`, `unowned_art_overlay.dart`)
- [ ] Verify with `flutter analyze` & `flutter test`, commit locally

### Phase 3 — Core Architecture (`LibraryRepository`, SQLite Prep, Playback Cleanup & Unit Tests)
- [ ] Add `lib/core/storage/library_repository.dart` to unify cache-first reads & `warmSync`
- [ ] Add SQLite v2 tables (`podcasts`, `resume_positions`, `bookmarks`) with `updated_at` timestamps in `LibraryDb`
- [ ] Consolidate repeated Cast-track loading logic in `AppAudioHandler` into `_castJumpOrLoad`
- [ ] Add unit tests in `test/` for `MediaModels`, `LyricsService.parseLrc`, `PodcastService` OPML round-trip, and `CastState`
- [ ] Full `flutter analyze`, `flutter test`, `flutter build apk --debug`, commit locally, and install on Pixel 11
