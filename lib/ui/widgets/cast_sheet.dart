import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/app_providers.dart';

void showCastPickerSheet(BuildContext context, WidgetRef ref) {
  ref.read(castManagerProvider).scanDevices();
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _CastPickerBody(),
  );
}

class _CastPickerBody extends ConsumerWidget {
  const _CastPickerBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final castState = ref.watch(castStateProvider);
    final castMgr = ref.read(castManagerProvider);
    final currentTrack = ref.read(playbackProvider).currentTrack;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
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
            const Divider(height: 16),
            if (castState.isConnected)
              ListTile(
                leading: Icon(
                  Icons.cast_connected_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(castState.connectedDevice!.name),
                subtitle: const Text('Connected'),
                trailing: TextButton(
                  onPressed: () {
                    castMgr.disconnect();
                    Navigator.pop(context);
                  },
                  child: const Text('Disconnect'),
                ),
              ),
            if (castState.devices.isEmpty && !castState.isScanning)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'No Chromecast devices found on this Wi-Fi network.',
                  textAlign: TextAlign.center,
                ),
              )
            else
              for (final device in castState.devices)
                if (device.name != castState.connectedDevice?.name)
                  ListTile(
                    leading: const Icon(Icons.speaker_rounded),
                    title: Text(device.name),
                    subtitle: Text('${device.host}:${device.port}'),
                    onTap: () async {
                      await castMgr.connect(
                        device,
                        currentTrack: currentTrack,
                      );
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
          ],
        ),
      ),
    );
  }
}
