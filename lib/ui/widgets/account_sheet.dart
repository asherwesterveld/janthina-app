import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/app_providers.dart';
import '../screens/history_screen.dart';
import '../screens/logs_screen.dart';
import '../screens/settings_screen.dart';

/// Top-left account avatar button shared by Home and Library headers.
/// Shows a crossed-out cloud badge when [offlineMode] is enabled.
class AccountAvatarButton extends ConsumerWidget {
  const AccountAvatarButton({
    super.key,
    required this.onOpenLogin,
  });

  final VoidCallback onOpenLogin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authProvider);
    final offlineMode = ref.watch(
      settingsProvider.select((s) => s.offlineMode),
    );
    final scheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: () => showAccountSheet(
        context,
        ref,
        onOpenLogin: onOpenLogin,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: offlineMode ? scheme.primary : Colors.transparent,
                width: 1.8,
              ),
            ),
            child: CircleAvatar(
              radius: 15,
              backgroundColor: scheme.primaryContainer,
              child: Text(
                session != null && session.username.isNotEmpty
                    ? session.username[0].toUpperCase()
                    : 'J',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
          if (offlineMode)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: scheme.primary),
                ),
                child: Icon(
                  Icons.cloud_off_rounded,
                  size: 10,
                  color: scheme.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared Account modal sheet opened from the top-left avatar on Home and Library.
void showAccountSheet(
  BuildContext context,
  WidgetRef ref, {
  required VoidCallback onOpenLogin,
}) {
  final session = ref.read(authProvider);
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => Consumer(
      builder: (_, cRef, _) {
        final settings = cRef.watch(settingsProvider);
        final scheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: scheme.primaryContainer,
                    child: Text(
                      session != null && session.username.isNotEmpty
                          ? session.username[0].toUpperCase()
                          : 'J',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  title: Text(
                    session != null
                        ? '${session.username} @ ${session.serverName ?? 'Jellyfin'}'
                        : 'Not connected',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    settings.offlineMode
                        ? 'Offline mode active'
                        : (session != null ? 'Connected' : 'Local podcasts only'),
                  ),
                ),
                const Divider(height: 12),
                SwitchListTile(
                  secondary: Icon(
                    Icons.cloud_off_rounded,
                    color: settings.offlineMode ? scheme.primary : null,
                  ),
                  title: const Text('Offline mode'),
                  subtitle: const Text('Show downloaded items only'),
                  value: settings.offlineMode,
                  onChanged: (v) {
                    cRef
                        .read(settingsProvider.notifier)
                        .update(settings.copyWith(offlineMode: v));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.history_rounded),
                  title: const Text('History'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const HistoryScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Settings'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.article_outlined),
                  title: const Text('App logs'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const LogsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 12),
                if (session != null)
                  ListTile(
                    leading: const Icon(Icons.logout_rounded),
                    title: const Text('Sign out'),
                    onTap: () {
                      Navigator.pop(ctx);
                      ref.read(authProvider.notifier).logout();
                    },
                  )
                else
                  ListTile(
                    leading: const Icon(Icons.dns_rounded),
                    title: const Text('Connect Jellyfin server'),
                    onTap: () {
                      Navigator.pop(ctx);
                      onOpenLogin();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
