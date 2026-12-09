import 'package:audio_service/audio_service.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/api/jellyfin_client.dart';
import 'core/audio/app_audio_handler.dart';
import 'core/providers/app_providers.dart';
import 'core/storage/app_storage.dart';
import 'ui/shell/app_shell.dart';
import 'ui/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final prefs = await SharedPreferences.getInstance();
  final storage = AppStorage(prefs);
  final jellyfin = JellyfinClient();
  final existingSession = storage.loadSession();
  if (existingSession != null) {
    jellyfin.setSession(existingSession);
  }

  final audioHandler = await AudioService.init(
    builder: () => AppAudioHandler(storage: storage, jellyfin: jellyfin),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.janthina.player.audio',
      androidNotificationChannelName: 'Janthina Playback',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );

  Color? dynamicSeed;
  try {
    final palette = await DynamicColorPlugin.getCorePalette();
    if (palette != null) {
      dynamicSeed = Color(palette.primary.get(80));
    } else {
      dynamicSeed = await DynamicColorPlugin.getAccentColor();
    }
  } catch (_) {
    dynamicSeed = null;
  }

  runApp(
    ProviderScope(
      overrides: [
        appStorageProvider.overrideWithValue(storage),
        jellyfinClientProvider.overrideWithValue(jellyfin),
        audioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: JfMusicApp(dynamicSeed: dynamicSeed),
    ),
  );
}

class JfMusicApp extends StatelessWidget {
  const JfMusicApp({super.key, this.dynamicSeed});

  final Color? dynamicSeed;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Janthina',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: AppTheme.buildDarkTheme(dynamicSeed),
      home: const AppShell(),
    );
  }
}
