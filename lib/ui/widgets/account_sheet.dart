import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/jellyfin_client.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/adaptive_layout.dart';
import 'liquid_glass.dart';
import '../theme/app_theme.dart';
import '../screens/history_screen.dart';
import '../screens/listening_stats_screen.dart';
import '../screens/logs_screen.dart';
import '../screens/settings_screen.dart';

class _UserAvatarCircle extends StatelessWidget {
  const _UserAvatarCircle({
    required this.session,
    required this.jellyfin,
    required this.offlineMode,
    required this.radius,
  });

  final JellyfinSession? session;
  final JellyfinClient jellyfin;
  final bool offlineMode;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      child: Text(
        session != null && session!.username.isNotEmpty
            ? session!.username[0].toUpperCase()
            : 'J',
        style: TextStyle(
          fontSize: radius * 0.85,
          fontWeight: FontWeight.w700,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
    final url = (!offlineMode && session != null)
        ? jellyfin.userAvatarUrl(session!.userId)
        : null;
    if (url == null || url.isEmpty) return fallback;
    final size = radius * 2;
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: url,
        httpHeaders: jellyfin.streamHeaders,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, _) => fallback,
        errorWidget: (_, _, _) => fallback,
      ),
    );
  }
}

/// Top-left account avatar button shared by Home and Library headers.
/// Shows a crossed-out cloud badge when [offlineMode] is enabled.
class AccountAvatarButton extends ConsumerWidget {
  const AccountAvatarButton({super.key, required this.onOpenLogin});

  final VoidCallback onOpenLogin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authProvider);
    final offlineMode = ref.watch(
      settingsProvider.select((s) => s.offlineMode),
    );
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      label: l10nOf(context).accountAndSettings,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showAccountSheet(context, ref, onOpenLogin: onOpenLogin),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: offlineMode
                          ? scheme.primary
                          : AppTheme.transparent,
                      width: 1.8,
                    ),
                  ),
                  child: _UserAvatarCircle(
                    session: session,
                    jellyfin: ref.watch(jellyfinClientProvider),
                    offlineMode: offlineMode,
                    radius: 15,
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
          ),
        ),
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
  final liquidGlass = readLiquidGlassUi(ref);
  unawaited(
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      constraints: modalSheetConstraints(context),
      backgroundColor: liquidGlass ? AppTheme.transparent : null,
      elevation: liquidGlass ? 0 : null,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer(
        builder: (_, cRef, _) {
          final settings = cRef.watch(settingsProvider);
          final isGlass = watchLiquidGlassUi(cRef);
          final scheme = Theme.of(ctx).colorScheme;
          final l10n = l10nOf(ctx);
          final dividerColor = isGlass
              ? scheme.onSurface.withValues(alpha: 0.10)
              : null;
          return LiquidGlassSheetContainer(
            enabled: isGlass,
            child: MediaQuery.removePadding(
              context: ctx,
              removeLeft: true,
              removeRight: true,
              child: SafeArea(
                top: false,
                left: false,
                right: false,
                bottom: !isGlass,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: _UserAvatarCircle(
                          session: session,
                          jellyfin: cRef.watch(jellyfinClientProvider),
                          offlineMode: settings.offlineMode,
                          radius: 20,
                        ),
                        title: Text(
                          session != null
                              ? l10n.accountTitleAtServer(
                                  session.username,
                                  session.serverName ?? 'Jellyfin',
                                )
                              : l10n.accountNotConnected,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          settings.offlineMode
                              ? l10n.accountOfflineActive
                              : (session != null
                                    ? l10n.accountConnected
                                    : l10n.accountLocalPodcastsOnly),
                        ),
                        trailing: session == null
                            ? (isGlass
                                  ? LiquidGlassButton(
                                      enabled: true,
                                      style: LiquidGlassButtonStyle.tonal,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        onOpenLogin();
                                      },
                                      label: Text(l10n.loginConnect),
                                    )
                                  : FilledButton.tonal(
                                      style: FilledButton.styleFrom(
                                        shape: const StadiumBorder(),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        onOpenLogin();
                                      },
                                      child: Text(l10n.loginConnect),
                                    ))
                            : (isGlass
                                  ? LiquidGlassButton(
                                      enabled: true,
                                      style: LiquidGlassButtonStyle.tonal,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        unawaited(
                                          ref
                                              .read(authProvider.notifier)
                                              .logout(),
                                        );
                                      },
                                      label: Text(l10n.accountSignOut),
                                    )
                                  : FilledButton.tonal(
                                      style: FilledButton.styleFrom(
                                        shape: const StadiumBorder(),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        unawaited(
                                          ref
                                              .read(authProvider.notifier)
                                              .logout(),
                                        );
                                      },
                                      child: Text(l10n.accountSignOut),
                                    )),
                      ),
                      Divider(height: 12, color: dividerColor),
                      SwitchListTile.adaptive(
                        secondary: Icon(
                          Icons.cloud_off_rounded,
                          color: settings.offlineMode ? scheme.primary : null,
                        ),
                        title: Text(l10n.accountOfflineMode),
                        subtitle: Text(l10n.accountOfflineModeSubtitle),
                        value: settings.offlineMode,
                        onChanged: (v) {
                          unawaited(
                            cRef
                                .read(settingsProvider.notifier)
                                .update(settings.copyWith(offlineMode: v)),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.history_rounded),
                        title: Text(l10n.accountHistory),
                        onTap: () {
                          Navigator.pop(ctx);
                          unawaited(
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const HistoryScreen(),
                              ),
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.bar_chart_rounded),
                        title: Text(l10n.statsTitle),
                        onTap: () {
                          Navigator.pop(ctx);
                          unawaited(
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const ListeningStatsScreen(),
                              ),
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.settings_outlined),
                        title: Text(l10n.accountSettings),
                        onTap: () {
                          Navigator.pop(ctx);
                          unawaited(
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const SettingsScreen(),
                              ),
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.article_outlined),
                        title: Text(l10n.accountAppLogs),
                        onTap: () {
                          Navigator.pop(ctx);
                          unawaited(
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const LogsScreen(),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
