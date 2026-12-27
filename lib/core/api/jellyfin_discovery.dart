import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../logging/app_logger.dart';

class DiscoveredJellyfinServer {
  const DiscoveredJellyfinServer({
    required this.id,
    required this.name,
    required this.address,
  });

  final String id;
  final String name;
  final String address;
}

/// Discovers Jellyfin servers on the local network via UDP broadcast on port 7359.
Future<List<DiscoveredJellyfinServer>> discoverJellyfinServers({
  Duration timeout = const Duration(milliseconds: 2500),
}) async {
  RawDatagramSocket? socket;
  StreamSubscription<RawSocketEvent>? sub;
  final found = <String, DiscoveredJellyfinServer>{};

  try {
    socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    socket.broadcastEnabled = true;

    sub = socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = socket?.receive();
      if (datagram == null) return;
      try {
        final raw = utf8.decode(datagram.data, allowMalformed: true).trim();
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) return;
        final address = (decoded['Address'] as String?)?.trim() ?? '';
        final id = (decoded['Id'] as String?)?.trim() ?? address;
        final name = (decoded['Name'] as String?)?.trim() ?? '';
        if (address.isEmpty) return;
        found[id] = DiscoveredJellyfinServer(
          id: id,
          name: name.isEmpty ? 'Jellyfin' : name,
          address: address,
        );
      } catch (e) {
        AppLogger.instance.log(
          'Ignoring invalid Jellyfin discovery reply: $e',
          level: 'D',
        );
      }
    });

    final payload = utf8.encode('who is JellyfinServer?');
    socket.send(payload, InternetAddress('255.255.255.255'), 7359);

    await Future<void>.delayed(timeout);
  } catch (e) {
    AppLogger.instance.log(
      'LAN Jellyfin discovery unavailable: $e',
      level: 'D',
    );
  } finally {
    await sub?.cancel();
    socket?.close();
  }

  final servers = found.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return servers;
}
