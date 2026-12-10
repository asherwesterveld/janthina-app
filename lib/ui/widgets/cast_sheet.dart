import 'package:cast_plus/cast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/cast/cast_manager.dart';
import '../../core/providers/app_providers.dart';

void showCastPickerSheet(BuildContext context, WidgetRef ref) {
  ref.read(castManagerProvider).scanDevices();
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetCtx) => _CastPickerBody(sheetContext: sheetCtx),
  );
}

class _CastPickerBody extends ConsumerWidget {
  const _CastPickerBody({required this.sheetContext});

  final BuildContext sheetContext;

  IconData _iconForDevice(CastDevice d) {
    final lower = d.name.toLowerCase();
    if (lower.contains('group')) return Icons.speaker_group_rounded;
    if (lower.contains('tv') || lower.contains('chromecast')) {
      return Icons.tv_rounded;
    }
    if (lower.contains('clock') || lower.contains('hub') || lower.contains('display')) {
      return Icons.smart_display_outlined;
    }
    return Icons.speaker_rounded;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final castState = ref.watch(castStateProvider);
    final castMgr = ref.read(castManagerProvider);
    final audioHandler = ref.read(audioHandlerProvider);
    final playback = ref.read(playbackProvider);
    final currentTrack = playback.currentTrack;
    final currentPos = playback.position;
    final isLocalPlaying = playback.isPlaying && !castState.isConnected;
    final scheme = Theme.of(context).colorScheme;
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.54;

    final availableDevices = castState.devices
        .where((d) => d.name != castState.connectedDevice?.name)
        .toList()
      ..sort((a, b) => parseCastDeviceName(a.name)
          .$1
          .toLowerCase()
          .compareTo(parseCastDeviceName(b.name).$1.toLowerCase()));

    final connectedParsed = castState.connectedDevice != null
        ? parseCastDeviceName(castState.connectedDevice!.name)
        : null;

    return SafeArea(
      child: SizedBox(
        height: sheetHeight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            children: [
              SizedBox(
                height: 44,
                child: Row(
                  children: [
                    const Icon(Icons.cast_rounded),
                    const SizedBox(width: 10),
                    const Text(
                      'Cast to device',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: Center(
                        child: castState.isScanning
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : IconButton(
                                icon: const Icon(Icons.refresh_rounded, size: 20),
                                onPressed: castMgr.scanDevices,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 12),
              if (castState.isConnected && connectedParsed != null) ...[
                ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.cast_connected_rounded,
                    color: scheme.primary,
                  ),
                  title: Text(
                    connectedParsed.$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    connectedParsed.$2 != null
                        ? '${connectedParsed.$2} • Connected'
                        : 'Connected',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: TextButton(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      castMgr.disconnect();
                    },
                    child: const Text('Disconnect'),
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
              Expanded(
                child: availableDevices.isEmpty
                    ? Center(
                        child: Text(
                          castState.isScanning
                              ? 'Searching for Cast devices...'
                              : (castState.isConnected
                                  ? 'No other Cast devices found.'
                                  : 'No Cast devices found on this Wi-Fi network.'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      )
                    : ListView.builder(
                        itemCount: availableDevices.length,
                        itemBuilder: (context, i) {
                          final device = availableDevices[i];
                          final (friendlyName, modelName) =
                              parseCastDeviceName(device.name);
                          return ListTile(
                            leading: Icon(_iconForDevice(device)),
                            title: Text(
                              friendlyName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w500),
                            ),
                            subtitle: modelName != null
                                ? Text(
                                    modelName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  )
                                : null,
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              audioHandler.stopLocalForCast();
                              castMgr.connect(
                                device,
                                currentTrack: currentTrack,
                                position: currentPos,
                                isLocalPlaying: isLocalPlaying,
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
