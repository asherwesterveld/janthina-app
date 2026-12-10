import 'package:cast_plus/cast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    final currentTrack = ref.read(playbackProvider).currentTrack;
    final currentPos = ref.read(playbackProvider).position;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.58;

    final availableDevices = castState.devices
        .where((d) => d.name != castState.connectedDevice?.name)
        .toList();

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.cast_rounded),
                  const SizedBox(width: 10),
                  const Text(
                    'Cast to device',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  if (castState.isScanning)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                      onPressed: castMgr.scanDevices,
                    ),
                ],
              ),
              const Divider(height: 12),
              if (castState.isConnected) ...[
                ListTile(
                  leading: Icon(
                    Icons.cast_connected_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(castState.connectedDevice!.name),
                  subtitle: const Text('Connected'),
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
              if (availableDevices.isEmpty && !castState.isScanning && !castState.isConnected)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Text(
                    'No Cast devices found on this Wi-Fi network.',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: availableDevices.length,
                    itemBuilder: (context, i) {
                      final device = availableDevices[i];
                      return ListTile(
                        leading: Icon(_iconForDevice(device)),
                        title: Text(
                          device.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () {
                          // Close sheet safely BEFORE async connect & stop local phone audio
                          Navigator.of(sheetContext).pop();
                          audioHandler.stopLocalForCast();
                          castMgr.connect(
                            device,
                            currentTrack: currentTrack,
                            position: currentPos,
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
