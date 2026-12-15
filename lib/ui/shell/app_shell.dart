import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/app_providers.dart';
import '../player/now_playing_sheet.dart';
import '../screens/detail_screens.dart';
import '../screens/home_screen.dart';
import '../screens/library_screen.dart';
import '../screens/login_screen.dart';
import '../screens/search_screen.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with SingleTickerProviderStateMixin {
  int _tabIndex = 0;
  bool _skippedLogin = false;
  bool _warmedUp = false;
  late final AnimationController _playerController;

  final List<GlobalKey<NavigatorState>> _tabNavKeys = [
    GlobalKey<NavigatorState>(),
    GlobalKey<NavigatorState>(),
    GlobalKey<NavigatorState>(),
  ];

  static const double _navHeight = 54;
  static const double _miniPlayerHeight = 68;

  @override
  void initState() {
    super.initState();
    _playerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void dispose() {
    _playerController.dispose();
    super.dispose();
  }

  void _warmLibraryCache() {
    if (_warmedUp) return;
    _warmedUp = true;
    unawaited(
      ref.read(libraryRepositoryProvider).warmSync().then((_) async {
        if (mounted) ref.invalidate(audiobooksProvider);
        if (mounted && !ref.read(settingsProvider).offlineMode) {
          unawaited(_syncCompanionPlugin());
        }
        await Future<void>.delayed(const Duration(seconds: 3));
        if (!mounted) return;
        final settings = ref.read(settingsProvider);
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
    } catch (_) {}
  }

  Widget _buildTabNavigator(int index, Widget root) {
    return Navigator(
      key: _tabNavKeys[index],
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) => root,
      ),
    );
  }

  void _onTabSelected(int index) {
    if (index == _tabIndex) {
      _tabNavKeys[index].currentState?.popUntil((r) => r.isFirst);
    } else {
      setState(() => _tabIndex = index);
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

    if (session == null && !_skippedLogin) {
      _warmedUp = false;
      return LoginScreen(
        onSkip: () => setState(() => _skippedLogin = true),
      );
    }

    if (session != null) {
      _warmLibraryCache();
    }

    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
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
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            IndexedStack(
              index: _tabIndex,
              children: [
                _buildTabNavigator(
                  0,
                  HomeScreen(
                    onOpenLogin: () => setState(() => _skippedLogin = false),
                  ),
                ),
                _buildTabNavigator(1, const SearchScreen()),
                _buildTabNavigator(2, const LibraryScreen()),
              ],
            ),

            // YouTube Music–style compact bottom bar
            AnimatedBuilder(
              animation: _playerController,
              builder: (context, child) {
                final slide =
                    _playerController.value * (_navHeight + bottomInset + 16);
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
            NowPlayingSheet(
              controller: _playerController,
              minHeight: _miniPlayerHeight,
              bottomNavHeight: _navHeight,
              onOpenAlbum: (album) =>
                  _pushInActiveTab(AlbumDetailScreen(album: album)),
              onOpenArtist: (artist) =>
                  _pushInActiveTab(ArtistDetailScreen(artist: artist)),
              onOpenFavorites: () =>
                  _pushInActiveTab(const FavoritesDetailScreen()),
            ),

            const _CastVolumeHudOverlay(),
          ],
        ),
      ),
    );
  }
}

class _CastVolumeHudOverlay extends ConsumerStatefulWidget {
  const _CastVolumeHudOverlay();

  @override
  ConsumerState<_CastVolumeHudOverlay> createState() =>
      _CastVolumeHudOverlayState();
}

class _CastVolumeHudOverlayState extends ConsumerState<_CastVolumeHudOverlay> {
  Timer? _hideTimer;
  bool _visible = false;
  int _lastSeq = -1;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _visible = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final castMgr = ref.watch(castManagerProvider);
    return ValueListenableBuilder<({double volume, String deviceName, int seq})?>(
      valueListenable: castMgr.volumeHudNotifier,
      builder: (context, hud, _) {
        if (hud == null) return const SizedBox.shrink();
        if (hud.seq != _lastSeq) {
          _lastSeq = hud.seq;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (!_visible) setState(() => _visible = true);
            _scheduleHide();
          });
        }
        final topPad = MediaQuery.paddingOf(context).top;
        final scheme = Theme.of(context).colorScheme;
        final pct = (hud.volume * 100).round();

        return Positioned(
          top: topPad + 10,
          left: 24,
          right: 24,
          child: IgnorePointer(
            ignoring: !_visible,
            child: AnimatedOpacity(
              opacity: _visible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 180),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Material(
                    elevation: 8,
                    borderRadius: BorderRadius.circular(24),
                    color: scheme.surfaceContainerHigh,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.cast_connected_rounded,
                                size: 18,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  hud.deviceName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '$pct%',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 14,
                              ),
                            ),
                            child: Slider(
                              value: hud.volume.clamp(0.0, 1.0),
                              onChanged: (v) {
                                castMgr.setVolume(v);
                                _scheduleHide();
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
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
    final scheme = Theme.of(context).colorScheme;
    final baseBg = Theme.of(context).navigationBarTheme.backgroundColor ??
        scheme.surfaceContainerLow;
    final bg = offlineMode
        ? Color.alphaBlend(
            scheme.primaryContainer.withValues(alpha: 0.24),
            baseBg,
          )
        : baseBg;
    final activeColor = offlineMode ? scheme.primary : scheme.onSurface;
    final inactiveColor = scheme.onSurfaceVariant.withValues(alpha: 0.72);

    const items = [
      (Icons.home_outlined, Icons.home_rounded, 'Home'),
      (Icons.search_outlined, Icons.search_rounded, 'Search'),
      (Icons.library_music_outlined, Icons.library_music_rounded, 'Library'),
    ];

    return Container(
      height: height + bottomInset,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          top: BorderSide(
            color: offlineMode
                ? scheme.primary
                : scheme.onSurface.withValues(alpha: 0.08),
            width: offlineMode ? 2.0 : 0.8,
          ),
        ),
      ),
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
                      color: selectedIndex == i ? activeColor : inactiveColor,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          items[i].$3,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: selectedIndex == i
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color:
                                selectedIndex == i ? activeColor : inactiveColor,
                          ),
                        ),
                        if (offlineMode && i == 2) ...[
                          const SizedBox(width: 3),
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 11,
                            color: scheme.primary,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
