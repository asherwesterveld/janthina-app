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

  final List<GlobalKey<NavigatorState>> _tabNavKeys = [
    GlobalKey<NavigatorState>(),
    GlobalKey<NavigatorState>(),
    GlobalKey<NavigatorState>(),
  ];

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
      // Tapping active tab pops back to its root, just like YTM
      _tabNavKeys[index].currentState?.popUntil((r) => r.isFirst);
    } else {
      setState(() => _tabIndex = index);
    }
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
      return LoginScreen(
        onSkip: () => setState(() => _skippedLogin = true),
      );
    }

    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        // 1. Collapse Now Playing if expanded
        if (_playerController.value >= 0.1) {
          _playerController.animateTo(
            0.0,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
          );
          return;
        }
        // 2. Pop active tab's nested navigator if possible
        final nav = _tabNavKeys[_tabIndex].currentState;
        if (nav != null && nav.canPop()) {
          nav.pop();
          return;
        }
        // 3. Return to Home tab before exiting
        if (_tabIndex != 0) {
          setState(() => _tabIndex = 0);
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            // Nested navigators per tab so detail screens stay UNDER the
            // persistent Mini-Player / Now Playing sheet & Bottom Nav Bar!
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

            // Bottom Navigation Bar that smoothly slides down as player expands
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
              child: NavigationBar(
                selectedIndex: _tabIndex,
                onDestinationSelected: _onTabSelected,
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

            // Persistent Expandable YTM-style Mini-Player / Full Now Playing Sheet
            // Placed LAST in Stack so it always renders above the nav bar and every screen!
            NowPlayingSheet(
              controller: _playerController,
              minHeight: _miniPlayerHeight,
              bottomNavHeight: _navHeight,
            ),
          ],
        ),
      ),
    );
  }
}
