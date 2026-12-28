import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/discovery/discovery_service.dart';
import '../../core/logging/app_logger.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../player/now_playing_sheet.dart';
import '../screens/detail_screens.dart';
import '../screens/home_screen.dart';
import '../screens/library_screen.dart';
import '../screens/login_screen.dart';
import '../screens/search_screen.dart';
import '../theme/adaptive_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';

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
  bool _autoEnabledOffline = false;
  bool? _lastMeteredState;
  Timer? _podcastSyncDebounce;
  Timer? _musicQueueSyncDebounce;
  Timer? _networkPollTimer;
  late final AnimationController _playerController;
  final ValueNotifier<int> _tabIndexNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _searchFocusTickNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _homeResetTickNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _libraryResetTickNotifier = ValueNotifier<int>(0);
  final ValueNotifier<bool> _homeIsFilteredNotifier = ValueNotifier<bool>(
    false,
  );
  final ValueNotifier<bool> _libraryIsFilteredNotifier = ValueNotifier<bool>(
    false,
  );
  ValueNotifier<int>? _explicitPlayTickNotifier;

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
  static const MethodChannel _bgRefreshChannel = MethodChannel(
    'app.janthina.player/background_refresh',
  );
  bool get _isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _playerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..addListener(_onPlayerControllerTick);
    final playTick = ref.read(audioHandlerProvider).explicitPlayTickNotifier;
    _explicitPlayTickNotifier = playTick..addListener(_onExplicitPlay);
    if (_isIos) {
      _bgRefreshChannel.setMethodCallHandler(_handleBackgroundRefresh);
      unawaited(
        _bgRefreshChannel.invokeMethod<void>('scheduleRefresh').catchError((
          Object e,
        ) {
          AppLogger.instance.log(
            'Background refresh schedule failed: $e',
            level: 'W',
          );
        }),
      );
    }
    unawaited(_checkNetworkMetered());
    _networkPollTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(_checkNetworkMetered()),
    );
  }

  Future<void> _checkNetworkMetered() async {
    if (!mounted) return;
    final adSkip = ref.read(adSkipServiceProvider);
    if (adSkip == null) return;
    try {
      final unmetered = await adSkip.isUnmeteredNetwork();
      if (!mounted) return;
      final metered = !unmetered;
      final prevMetered = _lastMeteredState;
      _lastMeteredState = metered;
      ref.read(isMeteredNetworkProvider.notifier).setMetered(metered);
      final settings = ref.read(settingsProvider);
      if (!settings.autoOfflineOnMetered) {
        _autoEnabledOffline = false;
        return;
      }
      // Only auto-toggle on initial detection or actual network transition so
      // a manual Offline Mode override stays put until the network changes.
      if (prevMetered == null || prevMetered != metered) {
        if (metered && !settings.offlineMode) {
          _autoEnabledOffline = true;
          await ref
              .read(settingsProvider.notifier)
              .update(settings.copyWith(offlineMode: true));
        } else if (!metered && settings.offlineMode && _autoEnabledOffline) {
          _autoEnabledOffline = false;
          await ref
              .read(settingsProvider.notifier)
              .update(settings.copyWith(offlineMode: false));
        }
      }
    } catch (e) {
      AppLogger.instance.log('Network metered check failed: $e', level: 'D');
    }
  }

  Future<dynamic> _handleBackgroundRefresh(MethodCall call) async {
    if (!mounted || ref.read(settingsProvider).offlineMode) return null;
    if (call.method == 'onPodcastRefresh') {
      await _syncCompanionPlugin();
    } else if (call.method == 'onSmartDownload') {
      final settings = ref.read(settingsProvider);
      final podcasts = ref.read(podcastsProvider);
      await ref
          .read(smartDownloadServiceProvider)
          .run(settings: settings, podcasts: podcasts);
    }
    return null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_checkNetworkMetered());
      if (!ref.read(settingsProvider).offlineMode) {
        unawaited(
          ref.read(offlineMutationServiceProvider).flushPendingMutations(),
        );
        if (ref.read(authProvider) != null) {
          unawaited(ref.read(janthinaPluginClientProvider).syncMusicQueues());
          unawaited(_checkReleaseAndRequestAlerts());
        }
      }
    }
  }

  void _onExplicitPlay() {
    if (!mounted) return;
    if (_playerController.value < 0.9) {
      unawaited(
        _playerController.animateTo(
          1.0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        ),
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
    if (_isIos) _bgRefreshChannel.setMethodCallHandler(null);
    _podcastSyncDebounce?.cancel();
    _musicQueueSyncDebounce?.cancel();
    _networkPollTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _playerController.removeListener(_onPlayerControllerTick);
    _explicitPlayTickNotifier?.removeListener(_onExplicitPlay);
    _playerController.dispose();
    _tabIndexNotifier.dispose();
    _searchFocusTickNotifier.dispose();
    _homeResetTickNotifier.dispose();
    _libraryResetTickNotifier.dispose();
    _homeIsFilteredNotifier.dispose();
    _libraryIsFilteredNotifier.dispose();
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
        Future<void>? pluginSync;
        if (mounted && !ref.read(settingsProvider).offlineMode) {
          unawaited(
            ref.read(offlineMutationServiceProvider).flushPendingMutations(),
          );
          pluginSync = _syncCompanionPlugin();
        }
        await Future.wait([
          Future<void>.delayed(const Duration(seconds: 5)),
          if (pluginSync != null)
            pluginSync.timeout(const Duration(seconds: 30), onTimeout: () {}),
        ]);
        if (!mounted) return;
        final settings = ref.read(settingsProvider);
        if (settings.offlineMode) return;
        final podcasts = ref.read(podcastsProvider);
        await ref
            .read(smartDownloadServiceProvider)
            .run(settings: settings, podcasts: podcasts);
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
        final merged = await plugin.syncPreferences(ref.read(settingsProvider));
        if (merged != null && mounted) {
          ref.read(settingsProvider.notifier).applySynced(merged);
        }
        await plugin.syncMusicQueues();
      }
      if (mounted) {
        await ref.read(followedArtistsProvider.notifier).syncWithPlugin();
      }
      if (mounted && !ref.read(settingsProvider).offlineMode) {
        unawaited(_checkReleaseAndRequestAlerts());
        final storage = ref.read(appStorageProvider);
        final pending = storage.loadPendingTelemetryEvents();
        if (pending.isNotEmpty) {
          final sent = await plugin.postTelemetryEvents(pending);
          if (sent) {
            await storage.clearPendingTelemetryEvents();
          }
        }
      }
    } catch (e) {
      AppLogger.instance.log('Companion plugin sync failed: $e', level: 'W');
    }
  }

  Future<void> _checkReleaseAndRequestAlerts() async {
    if (!mounted) return;
    final settings = ref.read(settingsProvider);
    if (settings.offlineMode || ref.read(authProvider) == null) return;
    final storage = ref.read(appStorageProvider);
    final adSkip = ref.read(adSkipServiceProvider);

    // 1. Completed media requests
    if (settings.notifyCompletedRequests) {
      final caps = ref.read(pluginCapabilitiesProvider).value;
      if (caps?.features.mediaRequests == true) {
        try {
          await ref.read(mediaRequestsProvider.notifier).refresh();
          if (!mounted) return;
          final fulfilled = ref
              .read(mediaRequestsProvider)
              .where((r) => r.isFulfilled)
              .toList();
          if (!storage.hasSeededRequestAlerts) {
            await storage.markFulfilledRequestsNotified(
              fulfilled.map((r) => r.id),
            );
          } else {
            final seen = storage.loadNotifiedFulfilledRequestIds();
            final fresh = fulfilled.where((r) => !seen.contains(r.id)).toList();
            if (fresh.isNotEmpty) {
              if (adSkip != null) {
                for (final req in fresh.take(3)) {
                  await adSkip.showAlertNotification(
                    id: 6100 + (req.id.hashCode.abs() % 500),
                    title: 'Request ready in your library',
                    body: req.artist.isNotEmpty
                        ? '${req.title} — ${req.artist}'
                        : req.title,
                  );
                }
              }
              await storage.markFulfilledRequestsNotified(
                fresh.map((r) => r.id),
              );
            }
          }
        } catch (e) {
          AppLogger.instance.log('Request alerts check failed: $e', level: 'D');
        }
      }
    }

    // 2. New releases from followed artists
    if (settings.notifyNewReleases && settings.enableExternalDiscovery) {
      try {
        final releases =
            ref.read(newReleasesProvider).value ?? const <NewReleaseItem>[];
        if (releases.isNotEmpty) {
          String keyOf(NewReleaseItem r) =>
              '${r.album.artist}|${r.album.title}'.toLowerCase();
          if (!storage.hasSeededNewReleaseAlerts) {
            await storage.markNewReleasesNotified(releases.map(keyOf));
          } else {
            final seen = storage.loadNotifiedNewReleaseIds();
            final fresh = releases
                .where((r) => !seen.contains(keyOf(r)))
                .toList();
            if (fresh.isNotEmpty) {
              if (adSkip != null) {
                for (final r in fresh.take(3)) {
                  await adSkip.showAlertNotification(
                    id: 6600 + (keyOf(r).hashCode.abs() % 500),
                    title: 'New release from ${r.album.artist}',
                    body: r.album.title,
                  );
                }
              }
              await storage.markNewReleasesNotified(fresh.map(keyOf));
            }
          }
        }
      } catch (e) {
        AppLogger.instance.log('New release alerts check failed: $e', level: 'D');
      }
    }
  }

  Widget _buildTabNavigator(int index, Widget root) {
    return Navigator(
      key: _tabNavKeys[index],
      observers: [_tabObservers[index]],
      onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => root),
    );
  }

  void _onTabSelected(int index) {
    if (readLiquidGlassUi(ref)) {
      unawaited(HapticFeedback.selectionClick());
    }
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
    final nav = _tabNavKeys[_tabIndex].currentState;
    if (nav != null) {
      unawaited(nav.push(MaterialPageRoute<void>(builder: (_) => screen)));
    }
  }

  EdgeInsets? _liquidGlassSnackBarMargin(bool liquidGlass) {
    if (!liquidGlass) return null;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final hasTrack = ref.read(playbackProvider).currentTrack != null;
    final isLandscape = AdaptiveLayout.of(context).isLandscape;
    final bottomClearance = isLandscape
        ? (hasTrack ? 96.0 : 16.0)
        : (hasTrack ? 142.0 : 80.0);
    return EdgeInsets.fromLTRB(16, 0, 16, bottomClearance + bottomInset);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider);

    ref.listen(playbackProvider, (prev, next) {
      final err = next.lastError;
      final prevErr = prev?.lastError;
      if (err != null && err != prevErr && mounted) {
        final liquidGlass = readLiquidGlassUi(ref);
        ScaffoldMessenger.of(context).showSnackBar(
          buildLiquidGlassSnackBar(
            context,
            liquidGlass: liquidGlass,
            message: err,
            margin: _liquidGlassSnackBarMargin(liquidGlass),
          ),
        );
      }
    });

    ref.listen(sessionExpiredProvider, (prev, expired) {
      if (expired && prev != true && mounted) {
        final liquidGlass = readLiquidGlassUi(ref);
        ScaffoldMessenger.of(context).showSnackBar(
          buildLiquidGlassSnackBar(
            context,
            liquidGlass: liquidGlass,
            message: l10nOf(context).sessionExpiredMessage,
            margin: _liquidGlassSnackBarMargin(liquidGlass),
          ),
        );
        ref.read(sessionExpiredProvider.notifier).clear();
      }
    });

    ref.listen<int>(openLoginRequestProvider, (prev, next) {
      if (prev != null && next != prev && mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        setState(() => _skippedLogin = false);
      }
    });

    ref.listen<bool>(settingsProvider.select((s) => s.offlineMode), (
      prev,
      next,
    ) {
      if (prev == true && next == false && mounted) {
        unawaited(
          ref.read(offlineMutationServiceProvider).flushPendingMutations(),
        );
      }
    });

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
              ref.read(janthinaPluginClientProvider).syncPodcasts().then((ok) {
                if (ok && mounted) {
                  ref.invalidate(podcastInboxProvider);
                }
              }),
            );
          });
        }
        final pausedMusic =
            prevKind == MediaKind.music && prevPlaying && !nextPlaying;
        final leftMusic = prevKind == MediaKind.music && prevId != nextId;
        if (pausedMusic || leftMusic) {
          _musicQueueSyncDebounce?.cancel();
          _musicQueueSyncDebounce = Timer(
            const Duration(milliseconds: 2500),
            () {
              if (!mounted || ref.read(settingsProvider).offlineMode) return;
              if (ref.read(authProvider) == null) return;
              unawaited(
                ref.read(janthinaPluginClientProvider).syncMusicQueues(),
              );
            },
          );
        }
      },
    );

    if (session == null && !_skippedLogin) {
      _warmedUp = false;
      return LoginScreen(onSkip: () => setState(() => _skippedLogin = true));
    }

    if (session != null) {
      _warmLibraryCache();
    }

    final padding = MediaQuery.paddingOf(context);
    final bottomInset = padding.bottom;
    final layout = AdaptiveLayout.of(context);
    final isLandscape = layout.isLandscape;
    final miniPlayerHeight = layout.miniPlayerHeight;
    final liquidGlass = watchLiquidGlassUi(ref);

    final tabStack = IndexedStack(
      index: _tabIndex,
      children: [
        _buildTabNavigator(
          0,
          HomeScreen(
            onOpenLogin: () => setState(() => _skippedLogin = false),
            resetTickListenable: _homeResetTickNotifier,
            isFilteredNotifier: _homeIsFilteredNotifier,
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
              isFilteredNotifier: _libraryIsFilteredNotifier,
            ),
          )
        else
          const SizedBox.shrink(),
      ],
    );

    final playerSheet = NowPlayingSheet(
      controller: _playerController,
      minHeight: miniPlayerHeight,
      bottomNavHeight: isLandscape
          ? 0
          : (liquidGlass
                ? (_navHeight + 4 + math.max(0.0, 10.0 - bottomInset))
                : _navHeight),
      onOpenAlbum: (album) => _pushInActiveTab(AlbumDetailScreen(album: album)),
      onOpenArtist: (artist) =>
          _pushInActiveTab(ArtistDetailScreen(artist: artist)),
      onOpenAuthor: (name, id) =>
          _pushInActiveTab(AuthorDetailScreen(authorName: name, authorId: id)),
      onOpenPodcastShow: (show) =>
          _pushInActiveTab(PodcastDetailScreen(show: show)),
      onOpenFavorites: () => _pushInActiveTab(const FavoritesDetailScreen()),
    );

    return ValueListenableBuilder<
      ({String url, String? title, MediaKind kind})?
    >(
      valueListenable: fullScreenArtworkNotifier,
      builder: (context, artworkPayload, child) {
        return ValueListenableBuilder<bool>(
          valueListenable: _homeIsFilteredNotifier,
          builder: (context, homeIsFiltered, _) {
            final canSystemPop =
                artworkPayload == null &&
                _tabIndex == 0 &&
                !_playerExpanded &&
                !_tabCanPop[0] &&
                !homeIsFiltered;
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
                if (_tabIndex == 2) {
                  if (_libraryIsFilteredNotifier.value) {
                    _libraryResetTickNotifier.value++;
                  } else {
                    _homeResetTickNotifier.value++;
                    setState(() => _tabIndex = 0);
                    _tabIndexNotifier.value = 0;
                  }
                  return;
                }
                if (_tabIndex == 0 && _homeIsFilteredNotifier.value) {
                  _homeResetTickNotifier.value++;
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
                          child: Stack(children: [tabStack, playerSheet]),
                        ),
                      ),
                      AnimatedBuilder(
                        animation: _playerController,
                        builder: (context, child) {
                          final railRightInset = liquidGlass
                              ? math.max(padding.right, 10.0)
                              : padding.right;
                          final totalW = layout.railWidth + railRightInset;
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

                  // YouTube Music–style compact bottom bar (always separate
                  // from the floating pill mini-player)
                  AnimatedBuilder(
                    animation: _playerController,
                    builder: (context, child) {
                      final navTotalHeight = liquidGlass
                          ? (_navHeight + 4 + math.max(bottomInset, 10.0))
                          : (_navHeight + bottomInset);
                      final slide = _playerController.value * navTotalHeight;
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

typedef _NavDestination = ({IconData icon, IconData activeIcon, String label});

List<_NavDestination> _navDestinations(AppLocalizations l10n) => [
  (
    icon: Icons.home_outlined,
    activeIcon: Icons.home_rounded,
    label: l10n.navHome,
  ),
  (
    icon: Icons.search_outlined,
    activeIcon: Icons.search_rounded,
    label: l10n.navSearch,
  ),
  (
    icon: Icons.library_music_outlined,
    activeIcon: Icons.library_music_rounded,
    label: l10n.navLibrary,
  ),
];

({Color bg, Color activeColor, Color inactiveColor, BoxDecoration decoration})
_resolveNavChrome(
  BuildContext context, {
  required bool offlineMode,
  required bool liquidGlass,
  required double glassRadius,
  required bool isRail,
}) {
  final scheme = Theme.of(context).colorScheme;
  final baseBg =
      Theme.of(context).navigationBarTheme.backgroundColor ??
      scheme.surfaceContainerLow;
  final solidBg = offlineMode
      ? Color.alphaBlend(
          scheme.primaryContainer.withValues(alpha: 0.24),
          baseBg,
        )
      : baseBg;
  final bg = liquidGlass ? solidBg.withValues(alpha: 0.60) : solidBg;
  final activeColor = (!isRail && offlineMode)
      ? scheme.primary
      : scheme.onSurface;
  final inactiveColor = scheme.onSurfaceVariant.withValues(
    alpha: isRail ? 0.78 : 0.72,
  );
  final borderSide = BorderSide(
    color: offlineMode
        ? scheme.primary
        : scheme.onSurface.withValues(alpha: 0.08),
    width: offlineMode ? 2.0 : 0.8,
  );
  final decoration = BoxDecoration(
    color: bg,
    borderRadius: liquidGlass ? BorderRadius.circular(glassRadius) : null,
    border: liquidGlass
        ? Border.all(
            color: offlineMode
                ? scheme.primary
                : AppTheme.glassTintLight.withValues(alpha: 0.16),
            width: offlineMode ? 1.8 : 0.9,
          )
        : (isRail ? Border(left: borderSide) : Border(top: borderSide)),
  );
  return (
    bg: bg,
    activeColor: activeColor,
    inactiveColor: inactiveColor,
    decoration: decoration,
  );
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
    final offlineMode = ref.watch(
      settingsProvider.select((s) => s.offlineMode),
    );
    final liquidGlass = watchLiquidGlassUi(ref);
    final l10n = l10nOf(context);
    final items = _navDestinations(l10n);

    if (liquidGlass) {
      return _buildLiquidGlassBottomBar(
        context,
        items: items,
        offlineMode: offlineMode,
      );
    }

    final chrome = _resolveNavChrome(
      context,
      offlineMode: offlineMode,
      liquidGlass: false,
      glassRadius: 28,
      isRail: false,
    );

    return Container(
      height: height + bottomInset,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: chrome.decoration,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: selectedIndex == i,
                    label: items[i].label,
                    child: InkWell(
                      onTap: () => onSelected(i),
                      splashColor: AppTheme.transparent,
                      highlightColor: AppTheme.transparent,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                selectedIndex == i
                                    ? items[i].activeIcon
                                    : items[i].icon,
                                size: 22,
                                color: selectedIndex == i
                                    ? chrome.activeColor
                                    : chrome.inactiveColor,
                              ),
                              const SizedBox(height: 1),
                              Text(
                                items[i].label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: selectedIndex == i
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: selectedIndex == i
                                      ? chrome.activeColor
                                      : chrome.inactiveColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Apple iOS 26 Liquid Glass split floating navigation cluster:
  /// - Main floating capsule (`Home` / `Library`) with a sliding fluid lens
  /// - Separate circular Search island beside it for one-handed reach
  Widget _buildLiquidGlassBottomBar(
    BuildContext context, {
    required List<({IconData icon, IconData activeIcon, String label})> items,
    required bool offlineMode,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = offlineMode ? scheme.primary : scheme.onSurface;
    final inactiveColor = scheme.onSurfaceVariant.withValues(alpha: 0.78);
    final isSearchActive = selectedIndex == 1;
    final primaryTabs = [(0, items[0]), (2, items[2])];
    final capsuleIndex = selectedIndex == 2 ? 1 : (selectedIndex == 0 ? 0 : -1);
    final barHeight = height + 4;
    final bottomPad = math.max(bottomInset, 10.0);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad),
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SizedBox(
            height: barHeight,
            child: Row(
              children: [
                Expanded(
                  child: LiquidGlassSurface(
                    radius: 30,
                    tintColor: offlineMode ? scheme.primary : null,
                    borderColor: offlineMode ? scheme.primary : null,
                    borderWidth: offlineMode ? 1.6 : 1.0,
                    child: SizedBox(
                      height: barHeight,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Stack(
                          children: [
                            if (capsuleIndex >= 0)
                              AnimatedAlign(
                                alignment: capsuleIndex == 0
                                    ? Alignment.centerLeft
                                    : Alignment.centerRight,
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOutBack,
                                child: FractionallySizedBox(
                                  widthFactor: 0.5,
                                  heightFactor: 1.0,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(26),
                                      color:
                                          (isDark ? Colors.white : scheme.primary)
                                              .withValues(alpha: 0.14),
                                      border: Border.all(
                                        color:
                                            (isDark
                                                    ? Colors.white
                                                    : scheme.primary)
                                                .withValues(
                                                  alpha: isDark ? 0.22 : 0.26,
                                                ),
                                        width: 0.7,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Row(
                              children: [
                                for (final (tabIdx, item) in primaryTabs)
                                  Expanded(
                                    child: Semantics(
                                      button: true,
                                      selected: selectedIndex == tabIdx,
                                      label: item.label,
                                      child: LiquidGlassInteractive(
                                        scaleOnPress: 0.94,
                                        onTap: () => onSelected(tabIdx),
                                        child: Center(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  selectedIndex == tabIdx
                                                      ? item.activeIcon
                                                      : item.icon,
                                                  size: 22,
                                                  color: selectedIndex == tabIdx
                                                      ? activeColor
                                                      : inactiveColor,
                                                ),
                                                const SizedBox(height: 1),
                                                Text(
                                                  item.label,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight:
                                                        selectedIndex == tabIdx
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                                    color: selectedIndex == tabIdx
                                                        ? activeColor
                                                        : inactiveColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Semantics(
                  button: true,
                  selected: isSearchActive,
                  label: items[1].label,
                  child: LiquidGlassInteractive(
                    scaleOnPress: 0.92,
                    onTap: () => onSelected(1),
                    child: LiquidGlassSurface(
                      radius: 30,
                      tintColor: isSearchActive
                          ? scheme.primary
                          : (offlineMode ? scheme.primary : null),
                      tintOpacity: isSearchActive ? 0.36 : null,
                      borderColor: isSearchActive
                          ? scheme.primary.withValues(alpha: 0.65)
                          : (offlineMode ? scheme.primary : null),
                      borderWidth: (isSearchActive || offlineMode) ? 1.4 : 1.0,
                      child: SizedBox(
                        width: barHeight,
                        height: barHeight,
                        child: Icon(
                          isSearchActive ? items[1].activeIcon : items[1].icon,
                          size: 23,
                          color: isSearchActive ? scheme.primary : activeColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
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
    final offlineMode = ref.watch(
      settingsProvider.select((s) => s.offlineMode),
    );
    final liquidGlass = watchLiquidGlassUi(ref);
    final l10n = l10nOf(context);
    final items = _navDestinations(l10n);
    final chrome = _resolveNavChrome(
      context,
      offlineMode: offlineMode,
      liquidGlass: liquidGlass,
      glassRadius: 26,
      isRail: true,
    );

    final rail = Container(
      width: liquidGlass ? width : width + rightInset,
      padding: liquidGlass
          ? EdgeInsets.zero
          : EdgeInsets.only(right: rightInset),
      decoration: liquidGlass ? null : chrome.decoration,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) SizedBox(height: compact ? 6 : 10),
            Semantics(
              button: true,
              selected: selectedIndex == i,
              label: items[i].label,
              child: LiquidGlassInteractive(
                scaleOnPress: liquidGlass ? 0.94 : 1.0,
                onTap: () => onSelected(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: compact ? 50 : 56,
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: EdgeInsets.symmetric(vertical: compact ? 7 : 10),
                  decoration: BoxDecoration(
                    color: (liquidGlass && selectedIndex == i)
                        ? (Theme.of(context).brightness == Brightness.dark
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.primary)
                              .withValues(alpha: 0.14)
                        : AppTheme.transparent,
                    border: (liquidGlass && selectedIndex == i)
                        ? Border.all(
                            color:
                                (Theme.of(context).brightness == Brightness.dark
                                        ? Colors.white
                                        : Theme.of(context).colorScheme.primary)
                                    .withValues(alpha: 0.24),
                            width: 0.7,
                          )
                        : null,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        selectedIndex == i
                            ? items[i].activeIcon
                            : items[i].icon,
                        size: compact ? 20 : 22,
                        color: selectedIndex == i
                            ? chrome.activeColor
                            : chrome.inactiveColor,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        items[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: selectedIndex == i
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: selectedIndex == i
                              ? chrome.activeColor
                              : chrome.inactiveColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    if (!liquidGlass) return rail;

    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSearchActive = selectedIndex == 1;
    final capsuleIndex = selectedIndex == 2 ? 1 : (selectedIndex == 0 ? 0 : -1);
    final capsuleW = compact ? 60.0 : 66.0;
    final capsuleH = compact ? 156.0 : 176.0;
    final searchSize = compact ? 58.0 : 64.0;
    final navIconSize = compact ? 26.0 : 28.0;
    final searchIconSize = compact ? 25.0 : 27.0;
    final primaryTabs = [(0, items[0]), (2, items[2])];

    return Padding(
      padding: EdgeInsets.only(right: math.max(rightInset, 10.0)),
      child: SizedBox(
        width: math.max(width, capsuleW),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LiquidGlassSurface(
                radius: capsuleW / 2,
                tintColor: offlineMode ? scheme.primary : null,
                borderColor: offlineMode ? scheme.primary : null,
                borderWidth: offlineMode ? 1.6 : 1.0,
                child: SizedBox(
                  width: capsuleW,
                  height: capsuleH,
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Stack(
                      children: [
                        if (capsuleIndex >= 0)
                          AnimatedAlign(
                            alignment: capsuleIndex == 0
                                ? Alignment.topCenter
                                : Alignment.bottomCenter,
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutBack,
                            child: FractionallySizedBox(
                              widthFactor: 1.0,
                              heightFactor: 0.5,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    (capsuleW - 10) / 2,
                                  ),
                                  color: (isDark ? Colors.white : scheme.primary)
                                      .withValues(alpha: 0.14),
                                  border: Border.all(
                                    color:
                                        (isDark ? Colors.white : scheme.primary)
                                            .withValues(
                                              alpha: isDark ? 0.22 : 0.26,
                                            ),
                                    width: 0.7,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Column(
                          children: [
                            for (final (tabIdx, item) in primaryTabs)
                              Expanded(
                                child: Tooltip(
                                  message: item.label,
                                  child: Semantics(
                                    button: true,
                                    selected: selectedIndex == tabIdx,
                                    label: item.label,
                                    child: LiquidGlassInteractive(
                                      scaleOnPress: 0.92,
                                      onTap: () => onSelected(tabIdx),
                                      child: Center(
                                        child: Icon(
                                          selectedIndex == tabIdx
                                              ? item.activeIcon
                                              : item.icon,
                                          size: navIconSize,
                                          color: selectedIndex == tabIdx
                                              ? chrome.activeColor
                                              : chrome.inactiveColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Tooltip(
                message: items[1].label,
                child: Semantics(
                  button: true,
                  selected: isSearchActive,
                  label: items[1].label,
                  child: LiquidGlassInteractive(
                    scaleOnPress: 0.92,
                    onTap: () => onSelected(1),
                    child: LiquidGlassSurface(
                      radius: searchSize / 2,
                      tintColor: isSearchActive
                          ? scheme.primary
                          : (offlineMode ? scheme.primary : null),
                      tintOpacity: isSearchActive ? 0.36 : null,
                      borderColor: isSearchActive
                          ? scheme.primary.withValues(alpha: 0.65)
                          : (offlineMode ? scheme.primary : null),
                      borderWidth: (isSearchActive || offlineMode) ? 1.4 : 1.0,
                      child: SizedBox(
                        width: searchSize,
                        height: searchSize,
                        child: Icon(
                          isSearchActive ? items[1].activeIcon : items[1].icon,
                          size: searchIconSize,
                          color: isSearchActive
                              ? scheme.primary
                              : chrome.activeColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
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
