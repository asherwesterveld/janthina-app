import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/logging/app_logger.dart';
import '../../core/models/media_models.dart';
import '../../core/plugin/janthina_plugin_client.dart' show MediaRequestItem;
import '../../core/providers/app_providers.dart';
import '../../core/storage/app_database.dart' show Bookmark;
import '../../core/storage/library_db.dart'
    show EpisodeStateRecord, LibraryDb, ResumePositionRecord;
import '../../l10n/l10n.dart';
import '../theme/adaptive_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/account_sheet.dart';
import '../widgets/artwork_image.dart';
import '../widgets/detail_shared_widgets.dart';
import '../widgets/edge_safe_dismissible.dart';
import '../widgets/external_links.dart';
import '../widgets/inline_undo_row.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/media_context_menu.dart';
import '../widgets/media_track_tile.dart';
import '../widgets/podcast_episode_tile.dart';
import '../widgets/simple_input_dialog.dart';
import 'detail_screens.dart';

part 'library/library_entries.dart';
part 'library/library_views.dart';
part 'library/library_scope_views.dart';

enum _LibraryScope { all, downloads, favorites, bookmarks, requests, dislikes }

enum _LibraryCategory {
  playlists,
  songs,
  albums,
  artists,
  books,
  authors,
  podcasts,
  episodes,
}

enum _LibrarySort {
  recentActivity,
  recentlyAdded,
  recentlyPlayed,
  aToZ,
  zToA,
  oldestFirst,
  newestFirst,
  releaseYearNewest,
  releaseYearOldest,
  artistAToZ,
  albumAToZ,
  durationLongest,
  durationShortest,
  mostItems,
}

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({
    super.key,
    required this.onOpenLogin,
    this.resetTickListenable,
  });

  final VoidCallback onOpenLogin;
  final ValueListenable<int>? resetTickListenable;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final ScrollController _scrollController = ScrollController();
  _LibraryScope _scope = _LibraryScope.all;
  _LibraryCategory? _category;
  final Map<String, _LibrarySort> _sortsByKey = {};
  final Map<String, bool> _gridByKey = {};

  String get _viewKey => '${_scope.name}:${_category?.name ?? 'all'}';

  _LibrarySort get _defaultSortForCurrentView =>
      _category == _LibraryCategory.episodes
      ? _LibrarySort.oldestFirst
      : _LibrarySort.recentActivity;

  _LibrarySort get _sort {
    final stored = _sortsByKey[_viewKey];
    if (stored != null && _sortsForCurrentView().contains(stored)) {
      return stored;
    }
    return _defaultSortForCurrentView;
  }

  bool get _isGridView => _gridByKey[_viewKey] ?? true;

  void _setSortForCurrentView(_LibrarySort next) {
    setState(() => _sortsByKey[_viewKey] = next);
    unawaited(
      ref.read(appStorageProvider).saveLibrarySort(_viewKey, next.name),
    );
  }

  void _applyScopeReset(_LibraryScope targetScope) {
    setState(() {
      _scope = targetScope;
      _category = null;
    });
  }

  void _toggleGridForCurrentView() {
    final next = !_isGridView;
    setState(() => _gridByKey[_viewKey] = next);
    unawaited(ref.read(appStorageProvider).saveLibraryGridMode(_viewKey, next));
  }

  Future<void> _refreshLibrary() async {
    final offline = ref.read(settingsProvider).offlineMode;
    if (!offline) {
      try {
        await ref.read(libraryRepositoryProvider).warmSync(force: true);
      } catch (e) {
        AppLogger.instance.log(
          'Library refresh warmSync failed: $e',
          level: 'W',
        );
      }
    }
    ref.invalidate(playlistsProvider);
    ref.invalidate(songsProvider);
    ref.invalidate(albumsProvider);
    ref.invalidate(artistsProvider);
    ref.invalidate(audiobooksProvider);
    ref.invalidate(podcastInboxRefreshProvider);
    ref.invalidate(podcastInboxProvider);
    ref.invalidate(allPodcastEpisodesProvider);
    ref.invalidate(mediaRequestsProvider);
  }

  @override
  void initState() {
    super.initState();
    final storage = ref.read(appStorageProvider);
    final savedSorts = storage.loadLibrarySorts();
    for (final e in savedSorts.entries) {
      final match = _LibrarySort.values.where((v) => v.name == e.value);
      if (match.isNotEmpty) _sortsByKey[e.key] = match.first;
    }
    _gridByKey.addAll(storage.loadLibraryGridModes());
    if (ref.read(settingsProvider).offlineMode) {
      _scope = _LibraryScope.downloads;
    }
    widget.resetTickListenable?.addListener(_onLibraryTabRetap);
  }

  @override
  void didUpdateWidget(covariant LibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetTickListenable != widget.resetTickListenable) {
      oldWidget.resetTickListenable?.removeListener(_onLibraryTabRetap);
      widget.resetTickListenable?.addListener(_onLibraryTabRetap);
    }
  }

  void _onLibraryTabRetap() {
    if (!mounted) return;
    setState(() {
      _scope = ref.read(settingsProvider).offlineMode
          ? _LibraryScope.downloads
          : _LibraryScope.all;
      _category = null;
    });
    if (_scrollController.hasClients) {
      unawaited(
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.resetTickListenable?.removeListener(_onLibraryTabRetap);
    _scrollController.dispose();
    super.dispose();
  }

  void _selectScope(_LibraryScope next) {
    final offlineMode = ref.read(settingsProvider).offlineMode;
    if (offlineMode &&
        (next == _LibraryScope.all || next == _LibraryScope.requests)) {
      unawaited(_promptGoOnline(next));
      return;
    }
    setState(() {
      _scope = next;
      _category = null;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(settingsProvider.select((s) => s.offlineMode), (prev, next) {
      if (next && prev != true && mounted) {
        setState(() {
          _scope = _LibraryScope.downloads;
          _category = null;
        });
      }
    });

    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final scheme = Theme.of(context).colorScheme;
    final hasTrack = ref.watch(
      playbackProvider.select((s) => s.currentTrack != null),
    );
    final offlineMode = ref.watch(
      settingsProvider.select((s) => s.offlineMode),
    );
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final effectiveBottomInset =
        liquidGlass ? math.max(bottomInset, 10.0) : bottomInset;
    final visibility = ref.watch(effectiveMediaVisibilityProvider);
    final isConnected = visibility.isConnected;
    final showMusic = visibility.showMusic;
    final showAudiobooks = visibility.showAudiobooks;
    final showPodcasts = visibility.showPodcasts;

    final scopeChips = <(_LibraryScope, String)>[
      (_LibraryScope.all, l10n.commonAll),
      (_LibraryScope.downloads, l10n.libraryScopeDownloads),
      if (isConnected && showMusic)
        (_LibraryScope.favorites, l10n.libraryScopeFavorites),
      if (showAudiobooks || showPodcasts)
        (_LibraryScope.bookmarks, l10n.libraryScopeBookmarks),
      if (isConnected && (showMusic || showAudiobooks))
        (_LibraryScope.requests, l10n.libraryScopeRequests),
      if (isConnected && showMusic)
        (_LibraryScope.dislikes, l10n.playerDislikesLabel),
    ];
    if (!scopeChips.any((e) => e.$1 == _scope)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !scopeChips.any((e) => e.$1 == _scope)) {
          setState(() => _scope = _LibraryScope.all);
        }
      });
    }

    final categories = _categoriesForScope(
      _scope,
      showMusic: showMusic,
      showAudiobooks: showAudiobooks,
      showPodcasts: showPodcasts,
    );
    if (_category != null && !categories.contains(_category)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _category != null && !categories.contains(_category)) {
          setState(() => _category = null);
        }
      });
    }
    final forceList =
        _scope == _LibraryScope.dislikes ||
        _category == _LibraryCategory.songs ||
        _category == _LibraryCategory.episodes;
    final effectiveGrid =
        !forceList && (_scope == _LibraryScope.bookmarks ? false : _isGridView);

    final showViewToggle = !forceList && _scope != _LibraryScope.bookmarks;
    final showRequestBtn = _scope == _LibraryScope.requests;
    final bottomPadding = (hasTrack ? 144.0 : 84.0) + effectiveBottomInset;

    if (liquidGlass) {
      final topInset = MediaQuery.paddingOf(context).top;
      final floatingTopPadding = topInset + 108.0;
      final countLabel = _currentItemCountLabel();
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final subtleBorder = (isDark ? Colors.white : Colors.black).withValues(
        alpha: isDark ? 0.14 : 0.10,
      );

      final sortPillChild = Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              _sortLabel(_sort),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 17,
            color: scheme.onSurface,
          ),
        ],
      );

      Widget buildCategoryFilterPill() {
        final active = _category;
        final isSelected = active != null;
        final fg = isSelected
            ? liquidGlassPrimaryForeground(context)
            : scheme.onSurface;
        return Semantics(
          button: true,
          label: isSelected ? _categoryLabel(active) : l10n.commonAll,
          child: LiquidGlassInteractive(
            onTap: () => _showCategorySheet(categories),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Center(
                widthFactor: 1.0,
                heightFactor: 1.0,
                child: SizedBox(
                  width: 126,
                  height: 38,
                  child: LiquidGlassSurface(
                    variant: LiquidGlassVariant.clear,
                    radius: 999,
                    tintColor: isSelected ? scheme.primary : null,
                    tintOpacity: isSelected ? 0.42 : null,
                    borderColor: isSelected
                        ? scheme.primary.withValues(alpha: 0.65)
                        : subtleBorder,
                    borderWidth: isSelected ? 1.2 : 0.65,
                    enableShadow: isSelected,
                    padding: EdgeInsets.fromLTRB(
                      12,
                      0,
                      isSelected ? 6 : 10,
                      0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            isSelected
                                ? _categoryLabel(active)
                                : l10n.commonAll,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: fg,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        if (isSelected)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _category = null),
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: fg,
                              ),
                            ),
                          )
                        else
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 17,
                            color: fg,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      final header = Stack(
        children: [
          const Positioned.fill(child: LiquidGlassTopEdgeFade()),
          SafeArea(
            bottom: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Row 1: Avatar + Scope pills (clean, no trailing buttons)
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 50),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                    child: Row(
                      children: [
                        AccountAvatarButton(onOpenLogin: widget.onOpenLogin),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final entry in scopeChips)
                                  _buildScopePill(
                                    context,
                                    scope: entry.$1,
                                    label: entry.$2,
                                    offlineMode: offlineMode,
                                    liquidGlass: true,
                                    scheme: scheme,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Row 2: [Item Type pill (left)] ... [Sort pill + List/Grid (right)]
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 12, 6),
                    child: Row(
                      children: [
                        if (categories.isNotEmpty)
                          buildCategoryFilterPill()
                        else if (countLabel != null ||
                            _scope == _LibraryScope.dislikes)
                          Flexible(
                            child: Text(
                              countLabel ?? l10n.librarySongsOnly,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                        if (showRequestBtn) ...[
                          const SizedBox(width: 8),
                          LiquidGlassButton(
                            enabled: true,
                            style: LiquidGlassButtonStyle.tonal,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            onPressed: () {
                              unawaited(_showNewRequestDialog());
                            },
                            icon: const Icon(Icons.add_rounded, size: 15),
                            label: Text(
                              l10n.commonRequest,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                        const Spacer(),
                        Semantics(
                          button: true,
                          label: l10n.librarySortBySemantics(_sortLabel(_sort)),
                          child: LiquidGlassInteractive(
                            onTap: _showSortSheet,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Center(
                                widthFactor: 1.0,
                                heightFactor: 1.0,
                                child: SizedBox(
                                  width: 132,
                                  height: 38,
                                  child: LiquidGlassSurface(
                                    variant: LiquidGlassVariant.clear,
                                    radius: 999,
                                    borderColor: subtleBorder,
                                    borderWidth: 0.65,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: sortPillChild,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (showViewToggle) ...[
                          const SizedBox(width: 4),
                          LiquidGlassIconButton(
                            visualSize: 38,
                            iconSize: 19,
                            tooltip: _isGridView
                                ? l10n.libraryListViewTooltip
                                : l10n.libraryGridViewTooltip,
                            icon: _isGridView
                                ? Icons.view_list_rounded
                                : Icons.grid_view_rounded,
                            onPressed: _toggleGridForCurrentView,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );

      return Scaffold(
        floatingActionButton: Padding(
          padding: EdgeInsets.only(
            bottom: (hasTrack ? 128 : 68) + effectiveBottomInset,
          ),
          child: LiquidGlassFloatingActionButton(
            enabled: true,
            heroTag: 'library_add_fab',
            onPressed: _showNewMenu,
            tooltip: l10n.libraryNewFabTooltip,
            icon: const Icon(Icons.add_rounded),
          ),
        ),
        body: Stack(
          children: [
            RefreshIndicator(
              edgeOffset: floatingTopPadding,
              onRefresh: _refreshLibrary,
              child: _buildScopeBody(
                context,
                isGrid: effectiveGrid,
                topPadding: floatingTopPadding,
                bottomPadding: bottomPadding,
              ),
            ),
            Positioned(top: 0, left: 0, right: 0, child: header),
          ],
        ),
      );
    }

    return Scaffold(
      floatingActionButton: Padding(
        padding: EdgeInsets.only(
          bottom: (hasTrack ? 128 : 68) + effectiveBottomInset,
        ),
        child: LiquidGlassFloatingActionButton(
          enabled: false,
          heroTag: 'library_add_fab',
          onPressed: _showNewMenu,
          tooltip: l10n.libraryNewFabTooltip,
          icon: const Icon(Icons.add_rounded),
        ),
      ),
      body: Column(
        children: [
          Stack(
            children: [
              if (liquidGlass)
                const Positioned.fill(child: LiquidGlassTopEdgeFade()),
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 52),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                        child: Row(
                          children: [
                            AccountAvatarButton(
                              onOpenLogin: widget.onOpenLogin,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final entry in scopeChips)
                                      _buildScopePill(
                                        context,
                                        scope: entry.$1,
                                        label: entry.$2,
                                        offlineMode: offlineMode,
                                        liquidGlass: liquidGlass,
                                        scheme: scheme,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (categories.isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                padding: EdgeInsets.fromLTRB(
                                  16,
                                  2,
                                  _category != null ? 2 : 16,
                                  4,
                                ),
                                child: Row(
                                  children: [
                                    for (final (i, cat) in categories.indexed) ...[
                                      if (i > 0) const SizedBox(width: 8),
                                      liquidGlass
                                          ? LiquidGlassPill(
                                              label: _categoryLabel(cat),
                                              selected: _category == cat,
                                              onTap: () => setState(() {
                                                _category = _category == cat
                                                    ? null
                                                    : cat;
                                              }),
                                            )
                                          : FilterChip(
                                              label: Text(_categoryLabel(cat)),
                                              selected: _category == cat,
                                              showCheckmark: false,
                                              selectedColor: scheme.primary,
                                              labelStyle: TextStyle(
                                                color: _category == cat
                                                    ? scheme.onPrimary
                                                    : scheme.onSurface,
                                                fontWeight: _category == cat
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                              ),
                                              materialTapTargetSize:
                                                  MaterialTapTargetSize.padded,
                                              onSelected: (_) => setState(() {
                                                _category = _category == cat
                                                    ? null
                                                    : cat;
                                              }),
                                            ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            if (_category != null)
                              LiquidGlassIconButton(
                                enabled: liquidGlass,
                                tooltip: l10n.libraryClearCategoryTooltip,
                                onPressed: () =>
                                    setState(() => _category = null),
                                icon: Icons.close_rounded,
                              ),
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                      child: Builder(
                        builder: (context) {
                          final countLabel = _currentItemCountLabel();
                          final showRequestBtn =
                              _scope == _LibraryScope.requests;
                          final showViewToggle =
                              !forceList && _scope != _LibraryScope.bookmarks;
                          final sortChild = Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  _sortLabel(_sort),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: liquidGlass
                                        ? scheme.onSurface
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: liquidGlass
                                    ? scheme.onSurface
                                    : scheme.onSurfaceVariant,
                              ),
                            ],
                          );
                          final sortButton = Semantics(
                            button: true,
                            label: l10n.librarySortBySemantics(
                              _sortLabel(_sort),
                            ),
                            child: liquidGlass
                                ? LiquidGlassInteractive(
                                    onTap: _showSortSheet,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        minHeight: 48,
                                      ),
                                      child: Center(
                                        widthFactor: 1.0,
                                        heightFactor: 1.0,
                                        child: LiquidGlassSurface(
                                          variant: LiquidGlassVariant.clear,
                                          radius: 999,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 7,
                                          ),
                                          child: sortChild,
                                        ),
                                      ),
                                    ),
                                  )
                                : InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: _showSortSheet,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        minHeight: 48,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 8,
                                        ),
                                        child: sortChild,
                                      ),
                                    ),
                                  ),
                          );
                          final requestBtn = showRequestBtn
                              ? LiquidGlassButton(
                                  enabled: liquidGlass,
                                  style: LiquidGlassButtonStyle.tonal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  onPressed: () {
                                    unawaited(_showNewRequestDialog());
                                  },
                                  icon: const Icon(Icons.add_rounded, size: 16),
                                  label: Text(
                                    l10n.commonRequest,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                )
                              : null;
                          final viewToggleBtn = showViewToggle
                              ? LiquidGlassIconButton(
                                  enabled: liquidGlass,
                                  tooltip: _isGridView
                                      ? l10n.libraryListViewTooltip
                                      : l10n.libraryGridViewTooltip,
                                  icon: _isGridView
                                      ? Icons.view_list_rounded
                                      : Icons.grid_view_rounded,
                                  onPressed: _toggleGridForCurrentView,
                                )
                              : null;
                          final textScale = MediaQuery.textScalerOf(
                            context,
                          ).scale(1.0);
                          return LayoutBuilder(
                            builder: (context, constraints) {
                              final useCompactWrap =
                                  textScale > 1.35 ||
                                  constraints.maxWidth < 340;
                              if (useCompactWrap) {
                                return SizedBox(
                                  width: double.infinity,
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      sortButton,
                                      if (_scope == _LibraryScope.dislikes)
                                        Text(
                                          countLabel ?? l10n.librarySongsOnly,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: scheme.primary,
                                          ),
                                        )
                                      else ...[
                                        if (countLabel != null)
                                          Text(
                                            countLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: scheme.primary,
                                            ),
                                          ),
                                        if (requestBtn != null ||
                                            viewToggleBtn != null)
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              ?requestBtn,
                                              ?viewToggleBtn,
                                            ],
                                          ),
                                      ],
                                    ],
                                  ),
                                );
                              }
                              return Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(child: sortButton),
                                  if (countLabel != null &&
                                      _scope != _LibraryScope.dislikes)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: Text(
                                          countLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: scheme.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (_scope == _LibraryScope.dislikes)
                                    Flexible(
                                      child: Padding(
                                        padding: const EdgeInsets.only(left: 8),
                                        child: Text(
                                          countLabel ?? l10n.librarySongsOnly,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.end,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: scheme.primary,
                                          ),
                                        ),
                                      ),
                                    )
                                  else if (requestBtn != null ||
                                      viewToggleBtn != null)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (requestBtn != null)
                                          Padding(
                                            padding: EdgeInsets.only(
                                              right: viewToggleBtn != null
                                                  ? 6
                                                  : 0,
                                            ),
                                            child: requestBtn,
                                          ),
                                        ?viewToggleBtn,
                                      ],
                                    ),
                                ],
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshLibrary,
              child: _buildScopeBody(
                context,
                isGrid: effectiveGrid,
                bottomPadding: (hasTrack ? 144 : 84) + effectiveBottomInset,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScopePill(
    BuildContext context, {
    required _LibraryScope scope,
    required String label,
    required bool offlineMode,
    required bool liquidGlass,
    required ColorScheme scheme,
  }) {
    final selected = _scope == scope;
    final locked = offlineMode && scope == _LibraryScope.requests;
    if (liquidGlass) {
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: LiquidGlassPill(
          label: label,
          selected: selected,
          locked: locked,
          onTap: () => _selectScope(scope),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _selectScope(scope),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? scheme.primary
                      : scheme.surfaceContainerHigh.withValues(
                          alpha: locked ? 0.45 : 0.9,
                        ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (locked) ...[
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 13,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected
                            ? scheme.onPrimary
                            : (locked
                                  ? scheme.onSurfaceVariant.withValues(
                                      alpha: 0.65,
                                    )
                                  : scheme.onSurface),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showCategorySheet(List<_LibraryCategory> categories) {
    final active = _category;
    final liquidGlass = readLiquidGlassUi(ref);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        constraints: modalSheetConstraints(context),
        backgroundColor: liquidGlass ? AppTheme.transparent : null,
        elevation: liquidGlass ? 0 : null,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) => LiquidGlassSheetContainer(
          enabled: liquidGlass,
          child: MediaQuery.removePadding(
            context: ctx,
            removeLeft: true,
            removeRight: true,
            child: SafeArea(
              top: false,
              left: false,
              right: false,
              bottom: !liquidGlass,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: Icon(
                        active == null
                            ? Icons.check_rounded
                            : Icons.apps_rounded,
                        color: active == null
                            ? Theme.of(ctx).colorScheme.primary
                            : null,
                      ),
                      title: Text(l10nOf(ctx).commonAll),
                      onTap: () {
                        Navigator.pop(ctx);
                        setState(() => _category = null);
                      },
                    ),
                    for (final cat in categories)
                      ListTile(
                        leading: Icon(
                          active == cat
                              ? Icons.check_rounded
                              : Icons.label_outline_rounded,
                          color: active == cat
                              ? Theme.of(ctx).colorScheme.primary
                              : null,
                        ),
                        title: Text(_categoryLabel(cat)),
                        onTap: () {
                          Navigator.pop(ctx);
                          setState(() => _category = cat);
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScopeBody(
    BuildContext context, {
    required bool isGrid,
    required double bottomPadding,
    double topPadding = 0,
  }) {
    switch (_scope) {
      case _LibraryScope.bookmarks:
        return _buildBookmarksScope(bottomPadding, topPadding: topPadding);
      case _LibraryScope.requests:
        return _buildRequestsScope(
          isGrid: isGrid,
          bottomPadding: bottomPadding,
          topPadding: topPadding,
        );
      case _LibraryScope.dislikes:
        return _buildDislikesScope(bottomPadding, topPadding: topPadding);
      case _LibraryScope.favorites:
        return _buildFavoritesScope(
          isGrid: isGrid,
          bottomPadding: bottomPadding,
          topPadding: topPadding,
        );
      case _LibraryScope.all:
      case _LibraryScope.downloads:
        return _buildMainScope(
          downloadsOnly: _scope == _LibraryScope.downloads,
          isGrid: isGrid,
          bottomPadding: bottomPadding,
          topPadding: topPadding,
        );
    }
  }
}
