import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/app_providers.dart';
import '../player/now_playing_sheet.dart';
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
  late final AnimationController _playerController;

  static const double _navHeight = 68;
  static const double _miniPlayerHeight = 66;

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

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider);

    ref.listen(playbackProvider, (prev, next) {
      final err = next.value?.lastError;
      final prevErr = prev?.value?.lastError;
      if (err != null && err != prevErr && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    });

    if (session == null && !_skippedLogin) {
      return LoginScreen(
        onSkip: () => setState(() => _skippedLogin = true),
      );
    }

    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: _playerController.value < 0.1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _playerController.value >= 0.1) {
          _playerController.animateTo(
            0.0,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
          );
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            // Main tab content
            IndexedStack(
              index: _tabIndex,
              children: [
                HomeScreen(
                  onOpenLogin: () => setState(() => _skippedLogin = false),
                ),
                const SearchScreen(),
                const LibraryScreen(),
              ],
            ),

            // Expandable YTM-style Mini-Player / Full Now Playing Sheet
            NowPlayingSheet(
              controller: _playerController,
              minHeight: _miniPlayerHeight,
              bottomNavHeight: _navHeight,
            ),

            // Bottom Navigation Bar that smoothly slides down as player expands
            AnimatedBuilder(
              animation: _playerController,
              builder: (context, child) {
                final slide = _playerController.value * (_navHeight + bottomInset + 16);
                return Positioned(
                  left: 0,
                  right: 0,
                  bottom: -slide,
                  child: child!,
                );
              },
              child: NavigationBar(
                selectedIndex: _tabIndex,
                onDestinationSelected: (i) => setState(() => _tabIndex = i),
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.search_outlined),
                    selectedIcon: Icon(Icons.search_rounded),
                    label: 'Search',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.library_music_outlined),
                    selectedIcon: Icon(Icons.library_music_rounded),
                    label: 'Library',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
