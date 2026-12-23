import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../player/now_playing_sheet.dart';
import '../screens/detail_screens.dart';
import '../screens/home_screen.dart';
import '../screens/library_screen.dart';
import '../screens/login_screen.dart';
import '../screens/search_screen.dart';
import '../theme/adaptive_layout.dart';
import '../widgets/artwork_image.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _tabIndex = 0;
  final Set<int> _builtTabs = {0};
  bool _skippedLogin = false;
  bool _warmedUp = false;
  bool _playerExpanded = false;
  Timer? _podcastSyncDebounce;
  late final AnimationController _playerController;
  final ValueNotifier<int> _tabIndexNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _searchFocusTickNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _homeResetTickNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _libraryResetTickNotifier = ValueNotifier<int>(0);

  final List<GlobalKey<NavigatorState>> _tabNavKeys = [
    GlobalKey<NavigatorState>(),
    GlobalKey<NavigatorState>(),
    GlobalKey<NavigatorState>(),
  ];
  final List<bool> _tabCanPop = [false, false, false];
  late final List<_TabNavObserver> _tabObservers = List.generate(
    3,
    (i) => _TabNavObserver(() => _syncTabCanPop(i)),
  );

  static const double _navHeight = 54;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _playerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..addListener(_onPlayerControllerTick);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        !ref.read(settingsProvider).offlineMode) {
      unawaited(
        ref.read(offlineMutationServiceProvider).flushPendingMutations(),
      );
    }
  }

  void _onPlayerControllerTick() {
    final expanded = _playerController.value >= 0.1;
    if (expanded != _playerExpanded && mounted) {
      setState(() => _playerExpanded = expanded);
    }
  }

  void _syncTabCanPop(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final canPop = _tabNavKeys[index].currentState?.canPop() ?? false;
      if (canPop != _tabCanPop[index]) {
        setState(() => _tabCanPop[index] = canPop);
      }
    });
  }

  @override
  void dispose() {
    _podcastSyncDebounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _playerController.removeListener(_onPlayerControllerTick);
    _playerController.dispose();
    _tabIndexNotifier.dispose();
    _searchFocusTickNotifier.dispose();
    _homeResetTickNotifier.dispose();
    _libraryResetTickNotifier.dispose();
    super.dispose();
  }

  void _warmLibraryCache() {
    if (_warmedUp) return;
    _warmedUp = true;
    unawaited(
      Future<void>.delayed(const Duration(seconds: 2)).then((_) async {
        if (!mounted) return;
        await ref.read(libraryRepositoryProvider).warmSync();
        if (mounted) ref.invalidate(audiobooksProvider);
        if (mounted && !ref.read(settingsProvider).offlineMode) {
          unawaited(
            ref.read(offlineMutationServiceProvider).flushPendingMutations(),
          );
          unawaited(_syncCompanionPlugin());
        }
        await Future<void>.delayed(const Duration(seconds: 5));
        if (!mounted) return;
        final settings = ref.read(settingsProvider);
        if (settings.offlineMode) return;
        final podcasts = ref.read(podcastsProvider);
        await ref.read(smartDownloadServiceProvider).run(
              settings: settings,
              podcasts: podcasts,
            );
      }),
    );
  }

  Future<void> _syncCompanionPlugin() async {
    try {
      final caps = await ref.read(pluginCapabilitiesProvider.future);
      if (caps == null || !mounted) return;
      final plugin = ref.read(janthinaPluginClientProvider);
      if (caps.features.podcastSync) {
        final ok = await plugin.syncPodcasts();
        if (ok && mounted) {
          await ref.read(podcastsProvider.notifier).reloadFromDb();
          ref.invalidate(podcastInboxProvider);
        }
      }
      if (caps.features.preferencesSync && mounted) {
        final merged =
            await plugin.syncPreferences(ref.read(settingsProvider));
        if (merged != null && mounted) {
          ref.read(settingsProvider.notifier).applySynced(merged);
        }
      }
      if (mounted) {
        await ref.read(followedArtistsProvider.notifier).syncWithPlugin();
      }
      if (mounted && !ref.read(settingsProvider).offlineMode) {
        final storage = ref.read(appStorageProvider);
        final pending = storage.loadPendingTelemetryEvents();
        if (pending.isNotEmpty) {
          final sent = await plugin.postTelemetryEvents(pending);
          if (sent) {
            await storage.clearPendingTelemetryEvents();
          }
        }
      }
    } catch (_) {}
  }

  Widget _buildTabNavigator(int index, Widget root) {
    return Navigator(
      key: _tabNavKeys[index],
      observers: [_tabObservers[index]],
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) => root,
      ),
    );
  }

  void _onTabSelected(int index) {
    if (index == _tabIndex) {
      _tabNavKeys[index].currentState?.popUntil((r) => r.isFirst);
      if (index == 0) {
        _homeResetTickNotifier.value++;
      } else if (index == 1) {
        _searchFocusTickNotifier.value++;
      } else if (index == 2) {
        _libraryResetTickNotifier.value++;
      }
    } else {
      setState(() {
        _builtTabs.add(index);
        _tabIndex = index;
      });
      _tabIndexNotifier.value = index;
      if (index == 1) {
        _searchFocusTickNotifier.value++;
      }
    }
  }

  void _pushInActiveTab(Widget screen) {
    _tabNavKeys[_tabIndex].currentState?.push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider);

    ref.listen(playbackProvider, (prev, next) {
      final err = next.lastError;
      final prevErr = prev?.lastError;
      if (err != null && err != prevErr && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    });

    ref.listen(sessionExpiredProvider, (prev, expired) {
      if (expired && prev != true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Session expired — please sign in again'),
          ),
        );
        ref.read(sessionExpiredProvider.notifier).clear();
      }
    });

    ref.listen<bool>(
      settingsProvider.select((s) => s.offlineMode),
      (prev, next) {
        if (prev == true && next == false && mounted) {
          unawaited(
            ref.read(offlineMutationServiceProvider).flushPendingMutations(),
          );
        }
      },
    );

    ref.listen<(String?, MediaKind?, bool)>(
      playbackProvider.select(
        (s) => (s.currentTrack?.id, s.currentTrack?.kind, s.isPlaying),
      ),
      (prev, next) {
        if (prev == null || ref.read(settingsProvider).offlineMode) return;
        final (prevId, prevKind, prevPlaying) = prev;
        final (nextId, _, nextPlaying) = next;
        final pausedPodcast =
            prevKind == MediaKind.podcast && prevPlaying && !nextPlaying;
        final leftPodcast = prevKind == MediaKind.podcast && prevId != nextId;
        if (pausedPodcast || leftPodcast) {
          _podcastSyncDebounce?.cancel();
          _podcastSyncDebounce = Timer(const Duration(milliseconds: 1500), () {
            if (!mounted || ref.read(settingsProvider).offlineMode) return;
            if (ref.read(authProvider) == null) return;
            unawaited(
              ref
                  .read(janthinaPluginClientProvider)
                  .syncPodcasts()
                  .then((ok) {
                if (ok && mounted) {
                  ref.invalidate(podcastInboxProvider);
                }
              }),
            );
          });
        }
      },
    );

    if (session == null && !_skippedLogin) {
      _warmedUp = false;
      return LoginScreen(
        onSkip: () => setState(() => _skippedLogin = true),
      );
    }

    if (session != null) {
      _warmLibraryCache();
    }

    final padding = MediaQuery.paddingOf(context);
    final bottomInset = padding.bottom;
    final layout = AdaptiveLayout.of(context);
    final isLandscape = layout.isLandscape;
    final miniPlayerHeight = layout.miniPlayerHeight;

    final tabStack = IndexedStack(
      index: _tabIndex,
      children: [
        _buildTabNavigator(
          0,
          HomeScreen(
            onOpenLogin: () => setState(() => _skippedLogin = false),
            resetTickListenable: _homeResetTickNotifier,
          ),
        ),
        if (_builtTabs.contains(1))
          _buildTabNavigator(
            1,
            SearchScreen(
              tabIndexListenable: _tabIndexNotifier,
              focusTickListenable: _searchFocusTickNotifier,
              onOpenLogin: () => setState(() => _skippedLogin = false),
            ),
          )
        else
          const SizedBox.shrink(),
        if (_builtTabs.contains(2))
          _buildTabNavigator(
            2,
            LibraryScreen(
              onOpenLogin: () => setState(() => _skippedLogin = false),
              resetTickListenable: _libraryResetTickNotifier,
            ),
          )
        else
          const SizedBox.shrink(),
      ],
    );

    final playerSheet = NowPlayingSheet(
      controller: _playerController,
      minHeight: miniPlayerHeight,
      bottomNavHeight: isLandscape ? 0 : _navHeight,
      onOpenAlbum: (album) =>
          _pushInActiveTab(AlbumDetailScreen(album: album)),
      onOpenArtist: (artist) =>
          _pushInActiveTab(ArtistDetailScreen(artist: artist)),
      onOpenAuthor: (name, id) => _pushInActiveTab(
        AuthorDetailScreen(authorName: name, authorId: id),
      ),
      onOpenPodcastShow: (show) =>
          _pushInActiveTab(PodcastDetailScreen(show: show)),
      onOpenFavorites: () =>
          _pushInActiveTab(const FavoritesDetailScreen()),
    );

    return ValueListenableBuilder<({String url, String? title, MediaKind kind})?>(
      valueListenable: fullScreenArtworkNotifier,
      builder: (context, artworkPayload, child) {
        final canSystemPop = artworkPayload == null &&
            _tabIndex == 0 &&
            !_playerExpanded &&
            !_tabCanPop[0];
        return PopScope(
          canPop: canSystemPop,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            if (dismissFullScreenArtworkIfOpen()) return;
            final rootNav = Navigator.of(context, rootNavigator: true);
            if (rootNav.canPop()) {
              rootNav.pop();
              return;
            }
            if (_playerController.value >= 0.1) {
              _playerController.animateTo(
                0.0,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
              );
              return;
            }
            final nav = _tabNavKeys[_tabIndex].currentState;
            if (nav != null && nav.canPop()) {
              nav.pop();
              return;
            }
            if (_tabIndex != 0) {
              setState(() => _tabIndex = 0);
              _tabIndexNotifier.value = 0;
            }
          },
          child: child!,
        );
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: isLandscape
            ? Stack(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: SafeArea(
                          top: false,
                          bottom: false,
                          right: false,
                          child: Stack(
                            children: [
                              tabStack,
                              playerSheet,
                            ],
                          ),
                        ),
                      ),
                      AnimatedBuilder(
                        animation: _playerController,
                        builder: (context, child) {
                          final totalW = layout.railWidth + padding.right;
                          final w = totalW * (1.0 - _playerController.value);
                          if (w <= 0.5) return const SizedBox.shrink();
                          return ClipRect(
                            child: SizedBox(
                              width: w,
                              child: OverflowBox(
                                alignment: Alignment.centerLeft,
                                minWidth: totalW,
                                maxWidth: totalW,
                                child: child!,
                              ),
                            ),
                          );
                        },
                        child: _YtmNavigationRail(
                          selectedIndex: _tabIndex,
                          width: layout.railWidth,
                          compact: layout.isShortLandscape,
                          rightInset: padding.right,
                          onSelected: _onTabSelected,
                        ),
                      ),
                    ],
                  ),
                  const FullScreenArtworkOverlay(),
                ],
              )
            : Stack(
                children: [
                  tabStack,

                  // YouTube Music–style compact bottom bar
                  AnimatedBuilder(
                    animation: _playerController,
                    builder: (context, child) {
                      final slide =
                          _playerController.value * (_navHeight + bottomInset);
                      return Align(
                        alignment: Alignment.bottomCenter,
                        child: Transform.translate(
                          offset: Offset(0, slide),
                          child: child!,
                        ),
                      );
                    },
                    child: _YtmBottomBar(
                      selectedIndex: _tabIndex,
                      height: _navHeight,
                      bottomInset: bottomInset,
                      onSelected: _onTabSelected,
                    ),
                  ),

                  // Persistent Expandable YTM-style Mini-Player / Full Now Playing Sheet
                  playerSheet,
                  const FullScreenArtworkOverlay(),
                ],
              ),
      ),
    );
  }
}

class _YtmBottomBar extends ConsumerWidget {
  const _YtmBottomBar({
    required this.selectedIndex,
    required this.height,
    required this.bottomInset,
    required this.onSelected,
  });

  final int selectedIndex;
  final double height;
  final double bottomInset;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offlineMode =
        ref.watch(settingsProvider.select((s) => s.offlineMode));
    final liquidGlass =
        ref.watch(settingsProvider.select((s) => s.liquidGlassUi));
    final scheme = Theme.of(context).colorScheme;
    final baseBg = Theme.of(context).navigationBarTheme.backgroundColor ??
        scheme.surfaceContainerLow;
    final solidBg = offlineMode
        ? Color.alphaBlend(
            scheme.primaryContainer.withValues(alpha: 0.24),
            baseBg,
          )
        : baseBg;
    final bg = liquidGlass ? solidBg.withValues(alpha: 0.56) : solidBg;
    final activeColor = offlineMode ? scheme.primary : scheme.onSurface;
    final inactiveColor = scheme.onSurfaceVariant.withValues(alpha: 0.72);

    const items = [
      (Icons.home_outlined, Icons.home_rounded, 'Home'),
      (Icons.search_outlined, Icons.search_rounded, 'Search'),
      (Icons.library_music_outlined, Icons.library_music_rounded, 'Library'),
    ];

    final bar = Container(
      height: height + bottomInset,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          top: BorderSide(
            color: offlineMode
                ? scheme.primary
                : scheme.onSurface.withValues(alpha: liquidGlass ? 0.18 : 0.08),
            width: offlineMode ? 2.0 : (liquidGlass ? 0.6 : 0.8),
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelected(i),
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          selectedIndex == i ? items[i].$2 : items[i].$1,
                          size: 24,
                          color:
                              selectedIndex == i ? activeColor : inactiveColor,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          items[i].$3,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: selectedIndex == i
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: selectedIndex == i
                                ? activeColor
                                : inactiveColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!liquidGlass) return bar;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: bar,
      ),
    );
  }
}

/// Non-expandable right-side NavigationRail used in tablet & phone landscape.
class _YtmNavigationRail extends ConsumerWidget {
  const _YtmNavigationRail({
    required this.selectedIndex,
    required this.width,
    required this.compact,
    required this.rightInset,
    required this.onSelected,
  });

  final int selectedIndex;
  final double width;
  final bool compact;
  final double rightInset;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offlineMode =
        ref.watch(settingsProvider.select((s) => s.offlineMode));
    final liquidGlass =
        ref.watch(settingsProvider.select((s) => s.liquidGlassUi));
    final scheme = Theme.of(context).colorScheme;
    final baseBg = Theme.of(context).navigationBarTheme.backgroundColor ??
        scheme.surfaceContainerLow;
    final solidBg = offlineMode
        ? Color.alphaBlend(
            scheme.primaryContainer.withValues(alpha: 0.24),
            baseBg,
          )
        : baseBg;
    final bg = liquidGlass ? solidBg.withValues(alpha: 0.56) : solidBg;
    final activeFg = scheme.onSurface;
    final inactiveFg = scheme.onSurfaceVariant.withValues(alpha: 0.78);

    const items = [
      (Icons.home_outlined, Icons.home_rounded, 'Home'),
      (Icons.search_outlined, Icons.search_rounded, 'Search'),
      (Icons.library_music_outlined, Icons.library_music_rounded, 'Library'),
    ];

    final rail = Container(
      width: width + rightInset,
      padding: EdgeInsets.only(right: rightInset),
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          left: BorderSide(
            color: offlineMode
                ? scheme.primary
                : scheme.onSurface.withValues(alpha: liquidGlass ? 0.18 : 0.08),
            width: offlineMode ? 2.0 : (liquidGlass ? 0.6 : 0.8),
          ),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) SizedBox(height: compact ? 6 : 10),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onSelected(i),
              child: Container(
                width: compact ? 50 : 56,
                padding: EdgeInsets.symmetric(vertical: compact ? 7 : 10),
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selectedIndex == i ? items[i].$2 : items[i].$1,
                      size: compact ? 20 : 22,
                      color: selectedIndex == i ? activeFg : inactiveFg,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      items[i].$3,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: selectedIndex == i
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selectedIndex == i ? activeFg : inactiveFg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
    if (!liquidGlass) return rail;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: rail,
      ),
    );
  }
}

class _TabNavObserver extends NavigatorObserver {
  _TabNavObserver(this._onChanged);

  final VoidCallback _onChanged;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _onChanged();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _onChanged();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _onChanged();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _onChanged();
}
