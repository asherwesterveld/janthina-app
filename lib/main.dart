import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/api/jellyfin_client.dart';
import 'core/api/stream_resolver.dart';
import 'core/audio/app_audio_handler.dart';
import 'core/cast/cast_manager.dart';
import 'core/downloads/download_manager.dart';
import 'core/logging/app_logger.dart';
import 'core/plugin/janthina_plugin_client.dart';
import 'core/providers/app_providers.dart';
import 'core/storage/app_storage.dart';
import 'core/storage/library_db.dart';
import 'ui/shell/app_shell.dart';
import 'ui/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(AppLogger.instance.init());
  AppLogger.instance.log('Janthina starting');

  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final prefsFuture = SharedPreferences.getInstance();
  final dbFuture = LibraryDb.open();
  final pkgFuture = PackageInfo.fromPlatform().then<PackageInfo?>((v) => v).catchError((_) => null);
  final deviceNameFuture = () async {
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (!kIsWeb && Platform.isAndroid) {
        final info = await deviceInfo.androidInfo;
        if (info.model.isNotEmpty) return info.model;
      } else if (!kIsWeb && Platform.isIOS) {
        final info = await deviceInfo.iosInfo;
        if (info.name.isNotEmpty) return info.name;
      }
    } catch (_) {}
    return 'Janthina';
  }();
  final dynamicSeedFuture = () async {
    try {
      final palette = await DynamicColorPlugin.getCorePalette();
      if (palette != null) {
        return Color(palette.primary.get(80));
      }
      return await DynamicColorPlugin.getAccentColor();
    } catch (_) {
      return null;
    }
  }();

  final prefs = await prefsFuture;
  final storage = AppStorage(prefs);
  final sessionFuture = storage.loadSessionAsync();
  final libraryDb = await dbFuture;
  final downloadsFuture = DownloadManager.open(libraryDb);
  final castManager = CastManager();

  final pkg = await pkgFuture;
  final appVersion = (pkg != null && pkg.version.isNotEmpty) ? pkg.version : '1.0.0';
  final deviceName = await deviceNameFuture;
  final downloads = await downloadsFuture;
  final existingSession = await sessionFuture;

  final jellyfin = JellyfinClient(
    deviceName: deviceName,
    appVersion: appVersion,
  );
  AppLogger.instance.log('Device: $deviceName, version: $appVersion');
  if (existingSession != null) {
    jellyfin.setSession(existingSession);
    final cachedLibs = storage.loadCachedLibraryIds();
    jellyfin.seedLibraryIds(
      musicId: cachedLibs.musicId,
      audiobookId: cachedLibs.audiobookId,
    );
  }
  jellyfin.onLibraryIdsResolved = (m, b) {
    unawaited(storage.saveCachedLibraryIds(musicId: m, audiobookId: b));
  };
  final initialSettings = storage.loadSettings();
  jellyfin.setStreamingQuality(initialSettings.streamingQuality);

  final streamResolver = StreamResolver(
    jellyfin: jellyfin,
    downloads: downloads,
    qualityProvider: () => storage.loadSettings().streamingQuality,
  );
  downloads.setStreamResolver(streamResolver);
  castManager.setStreamResolver(streamResolver);

  final audioHandler = await AudioService.init(
    builder: () => AppAudioHandler(
      storage: storage,
      jellyfin: jellyfin,
      streamResolver: streamResolver,
      downloads: downloads,
      cast: castManager,
      libraryDb: libraryDb,
    ),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.janthina.player.audio',
      androidNotificationChannelName: 'Janthina Playback',
      androidNotificationIcon: 'mipmap/ic_launcher_monochrome',
      androidStopForegroundOnPause: false,
    ),
  );
  downloads.setActiveTrackIdProvider(
    () => audioHandler.snapshot.currentTrack?.id,
  );
  final pluginClient = JanthinaPluginClient(
    jellyfin: jellyfin,
    db: libraryDb,
    storage: storage,
  );
  audioHandler.onFetchAutoplayRadio = (seed) async {
    if (!jellyfin.isAuthenticated || storage.loadSettings().offlineMode) {
      return const [];
    }
    final disliked = storage.loadDislikedTrackIds();
    try {
      final res = await pluginClient.getInstantMix(seed.id);
      if (res != null && res.tracks.isNotEmpty) {
        return res.tracks.where((t) => !disliked.contains(t.id)).toList();
      }
    } catch (_) {}
    try {
      final tracks = await jellyfin.getInstantMix(seed.id);
      return tracks.where((t) => !disliked.contains(t.id)).toList();
    } catch (_) {
      return const [];
    }
  };

  // Listen for Android Home Screen Widget button taps & sync state updates
  const widgetChannel = MethodChannel('app.janthina.player/widget');
  widgetChannel.setMethodCallHandler((call) async {
    if (call.method == 'togglePlayPause') {
      if (audioHandler.snapshot.isPlaying) {
        await audioHandler.pause();
      } else {
        await audioHandler.play();
      }
    } else if (call.method == 'toggleFavorite') {
      await audioHandler.toggleCurrentTrackFavorite();
    } else if (call.method == 'skipNext') {
      await audioHandler.skipToNext();
    }
  });

  String? lastWidgetTrackId;
  bool? lastWidgetPlaying;
  bool? lastWidgetFavorite;
  audioHandler.snapshotNotifier.addListener(() {
    final snap = audioHandler.snapshotNotifier.value;
    final t = snap.currentTrack;
    if (t?.id == lastWidgetTrackId &&
        snap.isPlaying == lastWidgetPlaying &&
        (t?.isFavorite ?? false) == lastWidgetFavorite) {
      return;
    }
    lastWidgetTrackId = t?.id;
    lastWidgetPlaying = snap.isPlaying;
    lastWidgetFavorite = t?.isFavorite ?? false;
    unawaited(
      widgetChannel.invokeMethod<void>('updateWidget', {
        'title': t?.title ?? 'Janthina',
        'artist': t?.artist ?? 'Nothing playing',
        'artworkUrl': t?.artworkUrl ?? '',
        'isPlaying': snap.isPlaying,
        'isFavorite': t?.isFavorite ?? false,
      }).catchError((_) {}),
    );
  });

  final dynamicSeed = await dynamicSeedFuture;

  runApp(
    ProviderScope(
      overrides: [
        appStorageProvider.overrideWithValue(storage),
        downloadManagerProvider.overrideWithValue(downloads),
        castManagerProvider.overrideWithValue(castManager),
        libraryDbProvider.overrideWithValue(libraryDb),
        jellyfinClientProvider.overrideWithValue(jellyfin),
        janthinaPluginClientProvider.overrideWithValue(pluginClient),
        streamResolverProvider.overrideWithValue(streamResolver),
        audioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: JanthinaApp(dynamicSeed: dynamicSeed),
    ),
  );
}

class JanthinaApp extends ConsumerWidget {
  const JanthinaApp({super.key, this.dynamicSeed});

  final Color? dynamicSeed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final isLight = settings.themePreset.isLight;
    final theme = AppTheme.buildTheme(
      dynamicSeed,
      preset: settings.themePreset,
    );

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
        systemNavigationBarIconBrightness:
            isLight ? Brightness.dark : Brightness.light,
      ),
    );

    return MaterialApp(
      title: 'Janthina',
      debugShowCheckedModeBanner: false,
      themeMode: isLight ? ThemeMode.light : ThemeMode.dark,
      theme: theme,
      darkTheme: theme,
      home: const AppShell(),
    );
  }
}
