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

  static const double _navHeight = 56;
  static const double _miniPlayerHeight = 62;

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
        final albums = await jf.getAlbums(limit: 60);
        await db.upsertAlbums(albums);
        final artists = await jf.getArtists(limit: 60);
        await db.upsertArtists(artists);
        final playlists = await jf.getPlaylists(limit: 40);
        await db.upsertPlaylists(playlists);
        final books = await jf.getAudiobooks(limit: 40);
        await db.upsertAlbums(books);
        final songs = await jf.getSongs(limit: 80);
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

            // Compact Bottom Navigation Bar (no extra top safe-area padding)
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
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: NavigationBar(
                  selectedIndex: _tabIndex,
                  onDestinationSelected: _onTabSelected,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined, size: 22),
                      selectedIcon: Icon(Icons.home_rounded, size: 22),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.search_outlined, size: 22),
                      selectedIcon: Icon(Icons.search_rounded, size: 22),
                      label: 'Search',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.library_music_outlined, size: 22),
                      selectedIcon: Icon(Icons.library_music_rounded, size: 22),
                      label: 'Library',
                    ),
                  ],
                ),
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
            ),
          ],
        ),
      ),
    );
  }
}
