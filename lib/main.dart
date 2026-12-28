import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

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
import 'core/audio/radio_service.dart';
import 'core/cast/cast_manager.dart';
import 'core/downloads/download_manager.dart';
import 'core/downloads/smart_download_service.dart';
import 'core/logging/app_logger.dart';
import 'core/models/app_settings.dart';
import 'core/models/media_models.dart';
import 'core/plugin/janthina_plugin_client.dart';
import 'core/podcasts/ad_skip_service.dart';
import 'core/podcasts/podcast_service.dart';
import 'core/providers/app_providers.dart';
import 'core/services/offline_mutation_service.dart';
import 'core/services/widget_sync_service.dart';
import 'core/storage/app_storage.dart';
import 'core/storage/library_db.dart';
import 'l10n/l10n.dart';
import 'ui/shell/app_shell.dart';
import 'ui/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(AppLogger.instance.init());
  AppLogger.instance.log('Janthina starting');

  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AppTheme.transparent,
      systemNavigationBarColor: AppTheme.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final prefsFuture = SharedPreferences.getInstance();
  final audioServiceFuture = AudioService.init(
    builder: () => SwitchAudioHandler(BaseAudioHandler()),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.janthina.player.audio',
      androidNotificationChannelName: 'Janthina Playback',
      androidNotificationIcon: 'mipmap/ic_launcher_monochrome',
      androidStopForegroundOnPause: false,
    ),
  );
  final pkgFuture = PackageInfo.fromPlatform()
      .then<PackageInfo?>((v) => v)
      .catchError((Object e) {
        AppLogger.instance.log(
          'PackageInfo.fromPlatform failed: $e',
          level: 'D',
        );
        return null;
      });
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
    } catch (e) {
      AppLogger.instance.log('DeviceInfo lookup failed: $e', level: 'D');
    }
    return 'Janthina';
  }();
  final dynamicSeedFuture = () async {
    try {
      final palette = await DynamicColorPlugin.getCorePalette();
      if (palette != null) {
        return Color(palette.primary.get(80));
      }
      return await DynamicColorPlugin.getAccentColor();
    } catch (e) {
      AppLogger.instance.log('DynamicColor lookup failed: $e', level: 'D');
      return null;
    }
  }();

  final initial = await AppStorage.restore(await prefsFuture);
  final pkg = await pkgFuture;
  final appVersion = (pkg != null && pkg.version.isNotEmpty)
      ? pkg.version
      : '1.0.0';
  final deviceName = await deviceNameFuture;
  final dynamicSeed = await dynamicSeedFuture;
  final service = await audioServiceFuture;

  final host = _RuntimeHost(service, deviceName, appVersion, dynamicSeed);
  await host.open(initial);
  runApp(
    ValueListenableBuilder<Widget>(
      valueListenable: host.root,
      builder: (_, root, _) => root,
    ),
  );
}

JellyfinClient createSessionClient(
  AppStorage storage,
  String deviceName,
  String appVersion,
) {
  final existingSession = storage.loadSession();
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
  return jellyfin;
}

// AudioService is process-wide. Everything behind its switch belongs to just
// one login, even when reauthenticating the same profile with a new token.
class _RuntimeHost {
  _RuntimeHost(
    this.service,
    this.deviceName,
    this.appVersion,
    this.dynamicSeed,
  );

  final SwitchAudioHandler service;
  final String deviceName;
  final String appVersion;
  final Color? dynamicSeed;
  final root = ValueNotifier<Widget>(const SizedBox.shrink());

  Future<void> open(AppStorage storage, {bool expired = false}) async {
    unawaited(storage.cleanupLegacyArtifacts());
    final libraryDb = await LibraryDb.open(
      databaseName: storage.scope.databaseName,
    );
    final downloads = await DownloadManager.open(
      libraryDb,
      scope: storage.scope,
    );
    final castManager = CastManager();

    final jellyfin = createSessionClient(storage, deviceName, appVersion);

    final streamResolver = StreamResolver(
      jellyfin: jellyfin,
      downloads: downloads,
      qualityProvider: () => jellyfin.streamingQuality,
    );
    downloads.setStreamResolver(streamResolver);
    castManager.setStreamResolver(streamResolver);

    final audioHandler = AppAudioHandler(
      storage: storage,
      jellyfin: jellyfin,
      streamResolver: streamResolver,
      downloads: downloads,
      cast: castManager,
      libraryDb: libraryDb,
    );
    final offlineMutations = OfflineMutationService(
      jellyfin: jellyfin,
      db: libraryDb,
      isOfflineMode: () => storage.loadSettings().offlineMode,
    );
    audioHandler.attachOfflineMutationService(offlineMutations);
    service.inner = audioHandler;
    downloads.setActiveTrackIdProvider(
      () => audioHandler.snapshot.currentTrack?.id,
    );
    final pluginClient = JanthinaPluginClient(
      jellyfin: jellyfin,
      db: libraryDb,
      storage: storage,
    );
    final radioService = RadioService(
      jellyfin: jellyfin,
      pluginClient: pluginClient,
      libraryDb: libraryDb,
      storage: storage,
      isDownloaded: (id) {
        final path = downloads.getLocalPath(id);
        // A cast target cannot play a download from this device.
        return !castManager.state.isConnected &&
            path != null &&
            File(path).existsSync();
      },
    );
    audioHandler.onFetchAutoplayRadio = radioService.fetchAutoplayTracks;
    audioHandler.onFetchMixTracks = (mixId) async {
      final mix = await pluginClient.getRecommendationMix(mixId);
      return mix?.tracks ?? const [];
    };
    audioHandler.onRadioCompletion = radioService.recordCompletion;

    final podcastService = PodcastService();
    final adSkipService = AdSkipService(libraryDb: libraryDb);
    adSkipService
        .onChargingSweepRequested = ({bool ignoreCharging = false}) async {
      final cfg = storage.loadSettings();
      if (!ignoreCharging && !cfg.smartAdSkipEnabled) return;
      if (!ignoreCharging &&
          cfg.adSkipChargingOnly &&
          !await adSkipService.isCharging()) {
        return;
      }
      AppLogger.instance.log(
        ignoreCharging
            ? 'AdSkip manual download & analyze started'
            : 'AdSkip charging sweep started',
      );
      await adSkipService.updateAnalysisNotification(
        title: 'Podcast inbox sync',
        body: 'Refreshing feeds & downloads...',
      );
      try {
        final shows = await libraryDb.getPodcasts();
        final showSettings = await libraryDb.getAllShowSettings();
        final epStates = await libraryDb.getEpisodeStates();
        final disabledFeeds = storage.getAdSkipDisabledFeeds();
        final enabledFeeds = shows
            .where((s) => showSettings[s.feedUrl]?.autoAddToInbox ?? true)
            .map((s) => s.feedUrl)
            .toList();
        for (final feedUrl in enabledFeeds) {
          try {
            await podcastService.refreshFeedIntoDb(feedUrl, libraryDb);
          } catch (e) {
            AppLogger.instance.log(
              'AdSkip sweep feed refresh failed ($feedUrl): $e',
              level: 'D',
            );
          }
        }
        final inboxEps = enabledFeeds.isEmpty
            ? <AudioTrack>[]
            : (await libraryDb
                      .watchCachedInboxEpisodes(
                        enabledFeeds,
                        episodeStates: epStates,
                      )
                      .first)
                  .where((ep) => !(epStates[ep.id]?.played ?? false))
                  .toList();
        if (ignoreCharging || cfg.autoDownloadPodcastInbox) {
          final missing = inboxEps
              .where((ep) => !downloads.state.isDownloaded(ep.id))
              .toList();
          for (var i = 0; i < missing.length; i++) {
            await adSkipService.updateAnalysisNotification(
              title: 'Downloading inbox (${i + 1}/${missing.length})',
              body: missing[i].title,
              current: i,
              total: missing.length,
            );
            try {
              await downloads.downloadTrack(
                missing[i],
                maxCapMb: cfg.smartDownloadCapMb,
              );
            } catch (e) {
              AppLogger.instance.log(
                'AdSkip sweep inbox download failed (${missing[i].id}): $e',
                level: 'W',
              );
            }
          }
        }
        final inboxIds = inboxEps.map((e) => e.id).toSet();
        final analyzedIds = await libraryDb.getAdAnalyzedEpisodeIds();
        final showsByTitle = {for (final s in shows) s.title.toLowerCase(): s};
        final pending = downloads.state.items.values.where((d) {
          if (d.kind.name != 'podcast') return false;
          if (!inboxIds.contains(d.trackId)) return false;
          if (analyzedIds.contains(d.trackId)) return false;
          final ep = d.toAudioTrack();
          final show = showsByTitle[ep.artist.toLowerCase()];
          final feedUrl = show?.feedUrl ?? ep.albumId ?? '';
          return !disabledFeeds.contains(feedUrl);
        }).toList();
        final maxSweepCount =
            (!ignoreCharging &&
                !kIsWeb &&
                defaultTargetPlatform == TargetPlatform.iOS)
            ? math.min(2, pending.length)
            : pending.length;
        for (var i = 0; i < maxSweepCount; i++) {
          final dl = pending[i];
          if (!ignoreCharging &&
              cfg.adSkipChargingOnly &&
              !await adSkipService.isCharging()) {
            AppLogger.instance.log('AdSkip charging sweep paused (unplugged)');
            break;
          }
          final ep = dl.toAudioTrack();
          await adSkipService.updateAnalysisNotification(
            title: 'Analyzing ads (${i + 1}/$maxSweepCount)',
            body: ep.title,
            current: i,
            total: maxSweepCount,
          );
          final show = showsByTitle[ep.artist.toLowerCase()];
          Podcast20Extras? extras;
          List<TranscriptCue> cues = const [];
          if (show != null) {
            try {
              extras = await podcastService.fetchEpisodeExtras(show, ep.id);
              cues = await podcastService.fetchTranscript(extras);
            } catch (e) {
              AppLogger.instance.log(
                'AdSkip sweep extras/transcript fetch failed (${ep.id}): $e',
                level: 'D',
              );
            }
          }
          await adSkipService.analyzeEpisodeDetailed(
            ep,
            localFilePath: dl.localPath,
            cues: cues,
            description: extras?.formattedDescription ?? ep.description,
            forceImmediate: true,
            manageNotification: false,
            notificationPrefix: '(${i + 1}/${pending.length}) ',
          );
        }
      } catch (e) {
        AppLogger.instance.log('AdSkip charging sweep error: $e');
      } finally {
        await adSkipService.stopAnalysisNotification();
      }
      AppLogger.instance.log('AdSkip charging sweep finished');
    };
    adSkipService.onSmartDownloadRequested = () async {
      final cfg = storage.loadSettings();
      if (cfg.offlineMode || !cfg.smartDownloadsEnabled) return;
      if (!await adSkipService.isUnmeteredNetwork()) {
        AppLogger.instance.log('Smart Downloads skipped (metered network)');
        return;
      }
      final smartSvc = SmartDownloadService(
        downloadManager: downloads,
        jellyfin: jellyfin,
        podcastService: podcastService,
        db: libraryDb,
        storage: storage,
        pluginClient: pluginClient,
      );
      try {
        final shows = await libraryDb.getPodcasts();
        final added = await smartSvc.run(
          settings: cfg,
          podcasts: shows,
          onProgress:
              ({
                required String title,
                required String body,
                int current = 0,
                int total = 0,
              }) => adSkipService.updateSmartDownloadNotification(
                title: title,
                body: body,
                current: current,
                total: total,
              ),
        );
        AppLogger.instance.log('Smart Downloads sweep finished (added $added)');
        if (cfg.notifyCompletedRequests && jellyfin.isAuthenticated) {
          try {
            final reqs = await pluginClient.getMediaRequests();
            final fulfilled = reqs.where((r) => r.isFulfilled).toList();
            if (!storage.hasSeededRequestAlerts) {
              await storage.markFulfilledRequestsNotified(
                fulfilled.map((r) => r.id),
              );
            } else {
              final seen = storage.loadNotifiedFulfilledRequestIds();
              final fresh = fulfilled
                  .where((r) => !seen.contains(r.id))
                  .toList();
              for (final r in fresh.take(3)) {
                await adSkipService.showAlertNotification(
                  id: 6100 + (r.id.hashCode.abs() % 500),
                  title: 'Request ready in your library',
                  body: r.artist.isNotEmpty
                      ? '${r.title} — ${r.artist}'
                      : r.title,
                );
              }
              if (fresh.isNotEmpty) {
                await storage.markFulfilledRequestsNotified(
                  fresh.map((r) => r.id),
                );
              }
            }
          } catch (e) {
            AppLogger.instance.log(
              'Background request alerts check failed: $e',
              level: 'D',
            );
          }
        }
      } catch (e) {
        AppLogger.instance.log('Smart Downloads sweep error: $e');
      } finally {
        await adSkipService.stopSmartDownloadNotification();
      }
    };
    adSkipService.startListening();
    if (!adSkipService.sweepRunningNotifier.value) {
      unawaited(adSkipService.stopAnalysisNotification());
    }
    unawaited(
      adSkipService.schedulePeriodicSmartDownloads(
        enabled: storage.loadSettings().smartDownloadsEnabled,
      ),
    );
    audioHandler.attachAdSkipService(adSkipService);
    downloads.onPodcastDownloadCompleted = (item, localPath) {
      final feedUrl = item.albumId ?? '';
      if (storage.isAdSkipDisabledForFeed(feedUrl)) return;
      unawaited(
        adSkipService.onPodcastDownloaded(
          item.toAudioTrack(),
          localPath,
          chargingOnly: storage.loadSettings().adSkipChargingOnly,
        ),
      );
    };

    final widgets = WidgetSyncService(audioHandler)
      ..onPlayForYouTile = (kind, itemId, title) async {
        try {
          if (kind == 'mix') {
            final res = await pluginClient.getRecommendationMix(itemId);
            if (res != null && res.tracks.isNotEmpty) {
              await audioHandler.playQueue(res.tracks);
            }
          } else if (kind == 'song') {
            final tracks = await jellyfin.getTracksByIds([itemId]);
            if (tracks.isNotEmpty) {
              await audioHandler.playQueue(tracks);
            }
          }
        } catch (e) {
          AppLogger.instance.log(
            'Widget tile playback failed ($kind/$itemId): $e',
          );
        }
      }
      ..start();

    Future<void> replace(AppStorage next, bool expired) async {
      root.value = const SizedBox.shrink();
      service.inner = BaseAudioHandler();
      await Future.wait([
        widgets.detach(),
        castManager.detach(),
        audioHandler.disposeHandler(),
        downloads.detach(),
      ]);
      // Wait for provider disposal before closing Drift or publishing new routes.
      await WidgetsBinding.instance.endOfFrame;
      await libraryDb.close();
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
      await open(next, expired: expired);
    }

    final appKey = GlobalKey();
    root.value = ProviderScope(
      key: UniqueKey(),
      overrides: [
        replaceRuntimeProvider.overrideWithValue(replace),
        appStorageProvider.overrideWithValue(storage),
        downloadManagerProvider.overrideWithValue(downloads),
        castManagerProvider.overrideWithValue(castManager),
        libraryDbProvider.overrideWithValue(libraryDb),
        jellyfinClientProvider.overrideWithValue(jellyfin),
        janthinaPluginClientProvider.overrideWithValue(pluginClient),
        streamResolverProvider.overrideWithValue(streamResolver),
        offlineMutationServiceProvider.overrideWithValue(offlineMutations),
        audioHandlerProvider.overrideWithValue(audioHandler),
        radioServiceProvider.overrideWithValue(radioService),
        widgetSyncServiceProvider.overrideWithValue(widgets),
        adSkipServiceProvider.overrideWithValue(adSkipService),
      ],
      child: JanthinaApp(key: appKey, dynamicSeed: dynamicSeed),
    );
    if (expired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = appKey.currentContext;
        if (context == null) return;
        ProviderScope.containerOf(
          context,
          listen: false,
        ).read(sessionExpiredProvider.notifier).markExpired();
      });
    }
  }
}

class JanthinaApp extends ConsumerWidget {
  const JanthinaApp({super.key, this.dynamicSeed});

  final Color? dynamicSeed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final themeMode = switch (settings.themeMode) {
      AppThemeMode.system => ThemeMode.system,
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.dark => ThemeMode.dark,
    };
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final isLight = switch (settings.themeMode) {
      AppThemeMode.light => true,
      AppThemeMode.dark => false,
      AppThemeMode.system => platformBrightness == Brightness.light,
    };
    final customAccent = settings.customAccentColor != null
        ? Color(settings.customAccentColor!)
        : null;
    final customSecondary = settings.customSecondaryColor != null
        ? Color(settings.customSecondaryColor!)
        : null;
    final customSurface = settings.customSurfaceColor != null
        ? Color(settings.customSurfaceColor!)
        : null;
    final lightTheme = AppTheme.buildTheme(
      dynamicSeed,
      customAccentColor: customAccent,
      customSecondaryColor: customSecondary,
      customSurfaceColor: customSurface,
      brightness: Brightness.light,
      useMaterialYou: settings.useMaterialYou,
      liquidGlass: settings.liquidGlassUi,
    );
    final darkTheme = AppTheme.buildTheme(
      dynamicSeed,
      customAccentColor: customAccent,
      customSecondaryColor: customSecondary,
      customSurfaceColor: customSurface,
      useMaterialYou: settings.useMaterialYou,
      liquidGlass: settings.liquidGlassUi,
    );

    final overlayStyle = AppTheme.systemOverlayStyleFor(
      isLight ? Brightness.light : Brightness.dark,
    );

    return MaterialApp(
      onGenerateTitle: (context) => l10nOf(context).appTitle,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: lightTheme,
      darkTheme: darkTheme,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const AppShell(),
    );
  }
}
