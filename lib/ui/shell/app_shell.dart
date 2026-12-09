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
    final jf = ref.read(jellyfinClientProvider);
    final db = ref.read(libraryDbProvider);
    if (!jf.isAuthenticated) return;

    unawaited(() async {
      try {
        final albums = await jf.getAlbums(limit: 500);
        await db.upsertAlbums(albums);
        final artists = await jf.getArtists(limit: 1000);
        await db.upsertArtists(artists);
        final playlists = await jf.getPlaylists(limit: 80);
        await db.upsertPlaylists(playlists);
        final books = await jf.getAudiobooks(limit: 100);
        await db.upsertAlbums(books);
        final songs = await jf.getSongs(limit: 200);
        await db.upsertTracks(songs);
      } catch (_) {}
    }());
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
          ],
        ),
      ),
    );
  }
}

class _YtmBottomBar extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = Theme.of(context).navigationBarTheme.backgroundColor ??
        scheme.surfaceContainerLow;
    final activeColor = scheme.onSurface;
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
            color: scheme.onSurface.withValues(alpha: 0.08),
            width: 0.8,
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
                    Text(
                      items[i].$3,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selectedIndex == i
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: selectedIndex == i ? activeColor : inactiveColor,
                      ),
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
