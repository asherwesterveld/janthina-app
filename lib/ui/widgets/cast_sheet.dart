import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cast/cast_manager.dart';
import '../../core/logging/app_logger.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/adaptive_layout.dart';
import '../theme/app_theme.dart';
import 'liquid_glass.dart';

const MethodChannel _airPlayChannel = MethodChannel(
  'app.janthina.player/airplay',
);

void showCastPickerSheet(BuildContext context, WidgetRef ref) {
  final isIos = !kIsWeb && Platform.isIOS;
  final castState = ref.read(castStateProvider);
  if (!castState.isSupported && !isIos) return;
  if (castState.isSupported) {
    unawaited(ref.read(castManagerProvider).scanDevices());
  }
  final liquidGlass = readLiquidGlassUi(ref);
  unawaited(
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      constraints: modalSheetConstraints(context),
      backgroundColor: liquidGlass ? AppTheme.transparent : null,
      elevation: liquidGlass ? 0 : null,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => LiquidGlassSheetContainer(
        enabled: liquidGlass,
        child: _CastPickerBody(sheetContext: sheetCtx),
      ),
    ),
  );
}

class _CastPickerBody extends ConsumerWidget {
  const _CastPickerBody({required this.sheetContext});

  final BuildContext sheetContext;

  IconData _iconForDevice(CastDeviceInfo d) {
    final lower = '${d.name} ${d.model}'.toLowerCase();
    if (lower.contains('group')) return Icons.speaker_group_rounded;
    if (lower.contains('tv') || lower.contains('chromecast')) {
      return Icons.tv_rounded;
    }
    if (lower.contains('clock') ||
        lower.contains('hub') ||
        lower.contains('display')) {
      return Icons.smart_display_outlined;
    }
    return Icons.speaker_rounded;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final castState = ref.watch(castStateProvider);
    final castMgr = ref.read(castManagerProvider);
    final audioHandler = ref.read(audioHandlerProvider);
    final scheme = Theme.of(context).colorScheme;
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.54;

    final availableDevices =
        castState.devices
            .where(
              (d) => !d.isSelected && d.name != castState.connectedDevice?.name,
            )
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );

    final connected = castState.connectedDevice;

    return MediaQuery.removePadding(
      context: context,
      removeLeft: true,
      removeRight: true,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        bottom: !liquidGlass,
        child: SizedBox(
          height: sheetHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      const Icon(Icons.cast_rounded),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.castToDevice,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (castState.isSupported) ...[
                        Builder(
                          builder: (context) {
                            final showLyrics = ref.watch(
                              settingsProvider.select(
                                (s) => s.showLyricsOnCast,
                              ),
                            );
                            if (liquidGlass) {
                              return LiquidGlassButton(
                                enabled: true,
                                style: showLyrics
                                    ? LiquidGlassButtonStyle.primary
                                    : LiquidGlassButtonStyle.tonal,
                                accentColor: showLyrics ? scheme.primary : null,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                onPressed: () async {
                                  final cur = ref.read(settingsProvider);
                                  await ref
                                      .read(settingsProvider.notifier)
                                      .update(
                                        cur.copyWith(
                                          showLyricsOnCast: !showLyrics,
                                        ),
                                      );
                                  ref
                                      .read(audioHandlerProvider)
                                      .syncCastReceiverOverlay();
                                },
                                icon: Icon(
                                  showLyrics
                                      ? Icons.lyrics_rounded
                                      : Icons.lyrics_outlined,
                                  size: 16,
                                ),
                                label: Text(
                                  l10n.castLyricsToggle,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              );
                            }
                            return FilledButton.tonalIcon(
                              onPressed: () async {
                                final cur = ref.read(settingsProvider);
                                await ref
                                    .read(settingsProvider.notifier)
                                    .update(
                                      cur.copyWith(
                                        showLyricsOnCast: !showLyrics,
                                      ),
                                    );
                                ref
                                    .read(audioHandlerProvider)
                                    .syncCastReceiverOverlay();
                              },
                              icon: Icon(
                                showLyrics
                                    ? Icons.lyrics_rounded
                                    : Icons.lyrics_outlined,
                                size: 16,
                              ),
                              label: Text(l10n.castLyricsToggle),
                              style: FilledButton.styleFrom(
                                shape: const StadiumBorder(),
                                visualDensity: VisualDensity.standard,
                                tapTargetSize: MaterialTapTargetSize.padded,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: const Size(48, 48),
                                textStyle: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                backgroundColor: showLyrics
                                    ? scheme.primary.withValues(alpha: 0.22)
                                    : scheme.surfaceContainerHighest,
                                foregroundColor: showLyrics
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 4),
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: castState.isScanning
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : LiquidGlassIconButton(
                                    enabled: liquidGlass,
                                    tooltip: l10n.castScanTooltip,
                                    icon: Icons.refresh_rounded,
                                    onPressed: () {
                                      unawaited(castMgr.scanDevices());
                                    },
                                  ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(height: 12),
                if (castState.isSupported && connected != null) ...[
                  ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.cast_connected_rounded,
                      color: scheme.primary,
                    ),
                    title: Text(
                      connected.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      connected.model.isNotEmpty
                          ? l10n.castConnectedModel(connected.model)
                          : l10n.accountConnected,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    trailing: liquidGlass
                        ? LiquidGlassButton(
                            enabled: true,
                            style: LiquidGlassButtonStyle.outlined,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                              unawaited(castMgr.disconnect());
                            },
                            label: Text(
                              l10n.castDisconnect,
                              style: const TextStyle(fontSize: 13),
                            ),
                          )
                        : TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                              unawaited(castMgr.disconnect());
                            },
                            child: Text(l10n.castDisconnect),
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        const Icon(Icons.volume_up_rounded, size: 20),
                        Expanded(
                          child: Slider(
                            value: castState.volume,
                            onChanged: castMgr.setVolume,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 8),
                ],
                if (castState.isSupported)
                  Expanded(
                    child: availableDevices.isEmpty
                        ? Center(
                            child: Text(
                              castState.isScanning
                                  ? l10n.castSearching
                                  : (connected != null
                                        ? l10n.castNoOtherDevices
                                        : l10n.castNoDevicesFound),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: scheme.onSurfaceVariant),
                            ),
                          )
                        : ListView.builder(
                            itemCount: availableDevices.length,
                            itemBuilder: (context, i) {
                              final device = availableDevices[i];
                              return ListTile(
                                leading: Icon(_iconForDevice(device)),
                                title: Text(
                                  device.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                subtitle: device.model.isNotEmpty
                                    ? Text(
                                        device.model,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      )
                                    : null,
                                onTap: () {
                                  // Read live position & queue at the exact moment of tap (never stale!)
                                  final liveSnap = ref.read(playbackProvider);
                                  Navigator.of(sheetContext).pop();
                                  unawaited(audioHandler.stopLocalForCast());
                                  unawaited(
                                    castMgr.connect(
                                      device,
                                      queue: liveSnap.queue,
                                      startIndex: liveSnap.currentIndex < 0
                                          ? 0
                                          : liveSnap.currentIndex,
                                      position: audioHandler.currentPosition,
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                  ),
                if (!kIsWeb && Platform.isIOS) ...[
                  const Divider(height: 8),
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.airplay_rounded),
                    title: Text(
                      l10n.castAirPlayTitle,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    subtitle: Text(
                      l10n.castAirPlaySubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(
                        _airPlayChannel
                            .invokeMethod<void>('showAirPlayPicker')
                            .catchError((Object e) {
                              AppLogger.instance.log(
                                'AirPlay picker failed: $e',
                                level: 'W',
                              );
                            }),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
