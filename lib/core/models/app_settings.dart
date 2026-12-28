import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

enum AppThemeMode {
  system,
  light,
  dark;

  String get label => switch (this) {
    AppThemeMode.system => 'System',
    AppThemeMode.light => 'Light',
    AppThemeMode.dark => 'Dark',
  };
}

enum StreamingQuality {
  original,
  high320,
  medium192,
  low128;

  String get label => switch (this) {
    StreamingQuality.original => 'Original (Direct Play)',
    StreamingQuality.high320 => 'High (320 kbps)',
    StreamingQuality.medium192 => 'Balanced (192 kbps)',
    StreamingQuality.low128 => 'Data Saver (128 kbps)',
  };

  int get maxBitrate => switch (this) {
    StreamingQuality.original => 140000000,
    StreamingQuality.high320 => 320000,
    StreamingQuality.medium192 => 192000,
    StreamingQuality.low128 => 128000,
  };
}

class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.system,
    this.useMaterialYou = false,
    this.customAccentColor,
    this.customSecondaryColor,
    this.customSurfaceColor,
    this.streamingQuality = StreamingQuality.original,
    this.meteredStreamingQuality = StreamingQuality.medium192,
    this.replayGainEnabled = true,
    this.autoRewindSeconds = 5,
    this.offlineMode = false,
    this.autoOfflineOnMetered = false,
    this.smartDownloadsEnabled = true,
    this.smartDownloadCapMb = 2048,
    this.autoDownloadPodcastInbox = true,
    this.autoDeletePlayedPodcasts = false,
    this.smartAdSkipEnabled = true,
    this.adSkipChargingOnly = true,
    this.retainAdHistory = false,
    this.showLyricsOnCast = true,
    this.kidsSpeedDialQuota = 2,
    this.christmasStartMonth = 11,
    this.christmasStartDay = 25,
    this.christmasEndMonth = 12,
    this.christmasEndDay = 26,
    this.liquidGlassUi = false,
    this.showMusic = true,
    this.showAudiobooks = true,
    this.showPodcasts = true,
    this.enableExternalLyrics = true,
    this.enableExternalDiscovery = true,
    this.notifyNewReleases = true,
    this.notifyCompletedRequests = true,
  });

  final AppThemeMode themeMode;
  final bool useMaterialYou;
  final int? customAccentColor;
  final int? customSecondaryColor;
  final int? customSurfaceColor;
  final StreamingQuality streamingQuality;
  final StreamingQuality meteredStreamingQuality;
  final bool replayGainEnabled;
  final int autoRewindSeconds;
  final bool offlineMode;
  final bool autoOfflineOnMetered;
  final bool smartDownloadsEnabled;
  final int smartDownloadCapMb;
  final bool autoDownloadPodcastInbox;
  final bool autoDeletePlayedPodcasts;
  final bool smartAdSkipEnabled;
  final bool adSkipChargingOnly;
  final bool retainAdHistory;
  final bool showLyricsOnCast;
  final int kidsSpeedDialQuota;
  final int christmasStartMonth;
  final int christmasStartDay;
  final int christmasEndMonth;
  final int christmasEndDay;
  final bool liquidGlassUi;
  final bool showMusic;
  final bool showAudiobooks;
  final bool showPodcasts;
  final bool enableExternalLyrics;
  final bool enableExternalDiscovery;
  final bool notifyNewReleases;
  final bool notifyCompletedRequests;

  /// Encodes the Christmas window as `MMDD-MMDD` for the plugin API.
  String get christmasWindowParam {
    final sm = christmasStartMonth.toString().padLeft(2, '0');
    final sd = christmasStartDay.toString().padLeft(2, '0');
    final em = christmasEndMonth.toString().padLeft(2, '0');
    final ed = christmasEndDay.toString().padLeft(2, '0');
    return '$sm$sd-$em$ed';
  }

  /// True if [now] falls inside the configured Christmas calendar window.
  bool isChristmasWindowActive([DateTime? now]) {
    final d = now ?? DateTime.now();
    final cur = d.month * 100 + d.day;
    final start = christmasStartMonth * 100 + christmasStartDay;
    final end = christmasEndMonth * 100 + christmasEndDay;
    if (start <= end) return cur >= start && cur <= end;
    return cur >= start || cur <= end;
  }

  AppSettings copyWith({
    AppThemeMode? themeMode,
    bool? useMaterialYou,
    int? customAccentColor,
    bool clearCustomAccentColor = false,
    int? customSecondaryColor,
    bool clearCustomSecondaryColor = false,
    int? customSurfaceColor,
    bool clearCustomSurfaceColor = false,
    StreamingQuality? streamingQuality,
    StreamingQuality? meteredStreamingQuality,
    bool? replayGainEnabled,
    int? autoRewindSeconds,
    bool? offlineMode,
    bool? autoOfflineOnMetered,
    bool? smartDownloadsEnabled,
    int? smartDownloadCapMb,
    bool? autoDownloadPodcastInbox,
    bool? autoDeletePlayedPodcasts,
    bool? smartAdSkipEnabled,
    bool? adSkipChargingOnly,
    bool? retainAdHistory,
    bool? showLyricsOnCast,
    int? kidsSpeedDialQuota,
    int? christmasStartMonth,
    int? christmasStartDay,
    int? christmasEndMonth,
    int? christmasEndDay,
    bool? liquidGlassUi,
    bool? showMusic,
    bool? showAudiobooks,
    bool? showPodcasts,
    bool? enableExternalLyrics,
    bool? enableExternalDiscovery,
    bool? notifyNewReleases,
    bool? notifyCompletedRequests,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      useMaterialYou: useMaterialYou ?? this.useMaterialYou,
      customAccentColor: clearCustomAccentColor
          ? null
          : (customAccentColor ?? this.customAccentColor),
      customSecondaryColor: clearCustomSecondaryColor
          ? null
          : (customSecondaryColor ?? this.customSecondaryColor),
      customSurfaceColor: clearCustomSurfaceColor
          ? null
          : (customSurfaceColor ?? this.customSurfaceColor),
      streamingQuality: streamingQuality ?? this.streamingQuality,
      meteredStreamingQuality:
          meteredStreamingQuality ?? this.meteredStreamingQuality,
      replayGainEnabled: replayGainEnabled ?? this.replayGainEnabled,
      autoRewindSeconds: autoRewindSeconds ?? this.autoRewindSeconds,
      offlineMode: offlineMode ?? this.offlineMode,
      autoOfflineOnMetered: autoOfflineOnMetered ?? this.autoOfflineOnMetered,
      smartDownloadsEnabled:
          smartDownloadsEnabled ?? this.smartDownloadsEnabled,
      smartDownloadCapMb: smartDownloadCapMb ?? this.smartDownloadCapMb,
      autoDownloadPodcastInbox:
          autoDownloadPodcastInbox ?? this.autoDownloadPodcastInbox,
      autoDeletePlayedPodcasts:
          autoDeletePlayedPodcasts ?? this.autoDeletePlayedPodcasts,
      smartAdSkipEnabled: smartAdSkipEnabled ?? this.smartAdSkipEnabled,
      adSkipChargingOnly: adSkipChargingOnly ?? this.adSkipChargingOnly,
      retainAdHistory: retainAdHistory ?? this.retainAdHistory,
      showLyricsOnCast: showLyricsOnCast ?? this.showLyricsOnCast,
      kidsSpeedDialQuota: (kidsSpeedDialQuota ?? this.kidsSpeedDialQuota).clamp(
        0,
        4,
      ),
      christmasStartMonth: christmasStartMonth ?? this.christmasStartMonth,
      christmasStartDay: christmasStartDay ?? this.christmasStartDay,
      christmasEndMonth: christmasEndMonth ?? this.christmasEndMonth,
      christmasEndDay: christmasEndDay ?? this.christmasEndDay,
      liquidGlassUi: liquidGlassUi ?? this.liquidGlassUi,
      showMusic: showMusic ?? this.showMusic,
      showAudiobooks: showAudiobooks ?? this.showAudiobooks,
      showPodcasts: showPodcasts ?? this.showPodcasts,
      enableExternalLyrics: enableExternalLyrics ?? this.enableExternalLyrics,
      enableExternalDiscovery:
          enableExternalDiscovery ?? this.enableExternalDiscovery,
      notifyNewReleases: notifyNewReleases ?? this.notifyNewReleases,
      notifyCompletedRequests:
          notifyCompletedRequests ?? this.notifyCompletedRequests,
    );
  }

  Map<String, dynamic> toSyncedJson() => {
    'autoRewindSeconds': autoRewindSeconds,
    'autoDeletePlayedPodcasts': autoDeletePlayedPodcasts,
    'kidsSpeedDialQuota': kidsSpeedDialQuota,
    'christmasStartMonth': christmasStartMonth,
    'christmasStartDay': christmasStartDay,
    'christmasEndMonth': christmasEndMonth,
    'christmasEndDay': christmasEndDay,
    'showMusic': showMusic,
    'showAudiobooks': showAudiobooks,
    'showPodcasts': showPodcasts,
    'enableExternalLyrics': enableExternalLyrics,
    'enableExternalDiscovery': enableExternalDiscovery,
    'notifyNewReleases': notifyNewReleases,
    'notifyCompletedRequests': notifyCompletedRequests,
  };

  AppSettings mergeSyncedJson(Map<String, dynamic> json) {
    final nextShowMusic = (json['showMusic'] as bool?) ?? showMusic;
    final nextShowAudiobooks =
        (json['showAudiobooks'] as bool?) ?? showAudiobooks;
    final nextShowPodcasts = (json['showPodcasts'] as bool?) ?? showPodcasts;
    final anyMediaEnabled =
        nextShowMusic || nextShowAudiobooks || nextShowPodcasts;
    return copyWith(
      autoRewindSeconds: (json['autoRewindSeconds'] as int?),
      autoDeletePlayedPodcasts: (json['autoDeletePlayedPodcasts'] as bool?),
      kidsSpeedDialQuota: (json['kidsSpeedDialQuota'] as int?),
      showMusic: anyMediaEnabled ? nextShowMusic : showMusic,
      showAudiobooks: anyMediaEnabled ? nextShowAudiobooks : showAudiobooks,
      showPodcasts: anyMediaEnabled ? nextShowPodcasts : showPodcasts,
      enableExternalLyrics: (json['enableExternalLyrics'] as bool?),
      enableExternalDiscovery: (json['enableExternalDiscovery'] as bool?),
    )._withWindow(json);
  }

  static bool validMonthDay(int month, int day) =>
      month >= 1 &&
      month <= 12 &&
      day >= 1 &&
      day <= DateTime.utc(2000, month + 1, 0).day;

  AppSettings _withWindow(Map<String, dynamic> json) {
    final sm = json['christmasStartMonth'] ?? christmasStartMonth;
    final sd = json['christmasStartDay'] ?? christmasStartDay;
    final em = json['christmasEndMonth'] ?? christmasEndMonth;
    final ed = json['christmasEndDay'] ?? christmasEndDay;
    // Annual windows can include leap day. Reject malformed pairs together.
    if (sm is! int ||
        sd is! int ||
        em is! int ||
        ed is! int ||
        !validMonthDay(sm, sd) ||
        !validMonthDay(em, ed)) {
      return this;
    }
    return copyWith(
      christmasStartMonth: sm,
      christmasStartDay: sd,
      christmasEndMonth: em,
      christmasEndDay: ed,
    );
  }

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.name,
    'useMaterialYou': useMaterialYou,
    'customAccentColor': customAccentColor,
    'customSecondaryColor': customSecondaryColor,
    'customSurfaceColor': customSurfaceColor,
    'streamingQuality': streamingQuality.name,
    'meteredStreamingQuality': meteredStreamingQuality.name,
    'replayGainEnabled': replayGainEnabled,
    'autoRewindSeconds': autoRewindSeconds,
    'offlineMode': offlineMode,
    'autoOfflineOnMetered': autoOfflineOnMetered,
    'smartDownloadsEnabled': smartDownloadsEnabled,
    'smartDownloadCapMb': smartDownloadCapMb,
    'autoDownloadPodcastInbox': autoDownloadPodcastInbox,
    'autoDeletePlayedPodcasts': autoDeletePlayedPodcasts,
    'smartAdSkipEnabled': smartAdSkipEnabled,
    'adSkipChargingOnly': adSkipChargingOnly,
    'retainAdHistory': retainAdHistory,
    'showLyricsOnCast': showLyricsOnCast,
    'kidsSpeedDialQuota': kidsSpeedDialQuota,
    'christmasStartMonth': christmasStartMonth,
    'christmasStartDay': christmasStartDay,
    'christmasEndMonth': christmasEndMonth,
    'christmasEndDay': christmasEndDay,
    'liquidGlassUi': liquidGlassUi,
    'showMusic': showMusic,
    'showAudiobooks': showAudiobooks,
    'showPodcasts': showPodcasts,
    'enableExternalLyrics': enableExternalLyrics,
    'enableExternalDiscovery': enableExternalDiscovery,
    'notifyNewReleases': notifyNewReleases,
    'notifyCompletedRequests': notifyCompletedRequests,
  };

  /// Defaults to `true` on iOS/iPadOS so Liquid Glass feels native out of the
  /// box, and `false` on Android/other platforms (still toggleable on both).
  static bool get defaultLiquidGlassUi =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  factory AppSettings.defaultsForPlatform() =>
      AppSettings(liquidGlassUi: defaultLiquidGlassUi);

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final legacyPreset = json['themePreset'] as String?;
    final rawMode = json['themeMode'];
    final mode = rawMode != null
        ? AppThemeMode.values.firstWhere(
            (e) => e.name == rawMode,
            orElse: () => AppThemeMode.system,
          )
        : (legacyPreset != null
              ? (legacyPreset.toLowerCase().endsWith('light')
                    ? AppThemeMode.light
                    : AppThemeMode.dark)
              : AppThemeMode.system);
    final materialYou =
        (json['useMaterialYou'] as bool?) ??
        (legacyPreset == 'materialYou' || legacyPreset == 'materialYouLight');
    return AppSettings(
      themeMode: mode,
      useMaterialYou: materialYou,
      customAccentColor: json['customAccentColor'] as int?,
      customSecondaryColor: json['customSecondaryColor'] as int?,
      customSurfaceColor: json['customSurfaceColor'] as int?,
      streamingQuality: StreamingQuality.values.firstWhere(
        (e) => e.name == json['streamingQuality'],
        orElse: () => StreamingQuality.original,
      ),
      meteredStreamingQuality: StreamingQuality.values.firstWhere(
        (e) => e.name == json['meteredStreamingQuality'],
        orElse: () => StreamingQuality.medium192,
      ),
      replayGainEnabled: (json['replayGainEnabled'] as bool?) ?? true,
      autoRewindSeconds: (json['autoRewindSeconds'] as int?) ?? 5,
      offlineMode: (json['offlineMode'] as bool?) ?? false,
      autoOfflineOnMetered: (json['autoOfflineOnMetered'] as bool?) ?? false,
      smartDownloadsEnabled: (json['smartDownloadsEnabled'] as bool?) ?? true,
      smartDownloadCapMb: (json['smartDownloadCapMb'] as int?) ?? 2048,
      autoDownloadPodcastInbox:
          (json['autoDownloadPodcastInbox'] as bool?) ?? true,
      autoDeletePlayedPodcasts:
          (json['autoDeletePlayedPodcasts'] as bool?) ?? false,
      smartAdSkipEnabled: (json['smartAdSkipEnabled'] as bool?) ?? true,
      adSkipChargingOnly: (json['adSkipChargingOnly'] as bool?) ?? true,
      retainAdHistory: (json['retainAdHistory'] as bool?) ?? false,
      showLyricsOnCast: (json['showLyricsOnCast'] as bool?) ?? true,
      kidsSpeedDialQuota: ((json['kidsSpeedDialQuota'] as int?) ?? 2).clamp(
        0,
        4,
      ),
      liquidGlassUi:
          (json['liquidGlassUi'] as bool?) ?? defaultLiquidGlassUi,
      showMusic: (json['showMusic'] as bool?) ?? true,
      showAudiobooks: (json['showAudiobooks'] as bool?) ?? true,
      showPodcasts: (json['showPodcasts'] as bool?) ?? true,
      enableExternalLyrics: (json['enableExternalLyrics'] as bool?) ?? true,
      enableExternalDiscovery:
          (json['enableExternalDiscovery'] as bool?) ?? true,
      notifyNewReleases: (json['notifyNewReleases'] as bool?) ?? true,
      notifyCompletedRequests:
          (json['notifyCompletedRequests'] as bool?) ?? true,
    )._withWindow(json);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettings &&
          themeMode == other.themeMode &&
          useMaterialYou == other.useMaterialYou &&
          customAccentColor == other.customAccentColor &&
          customSecondaryColor == other.customSecondaryColor &&
          customSurfaceColor == other.customSurfaceColor &&
          streamingQuality == other.streamingQuality &&
          meteredStreamingQuality == other.meteredStreamingQuality &&
          replayGainEnabled == other.replayGainEnabled &&
          autoRewindSeconds == other.autoRewindSeconds &&
          offlineMode == other.offlineMode &&
          autoOfflineOnMetered == other.autoOfflineOnMetered &&
          smartDownloadsEnabled == other.smartDownloadsEnabled &&
          smartDownloadCapMb == other.smartDownloadCapMb &&
          autoDownloadPodcastInbox == other.autoDownloadPodcastInbox &&
          autoDeletePlayedPodcasts == other.autoDeletePlayedPodcasts &&
          smartAdSkipEnabled == other.smartAdSkipEnabled &&
          adSkipChargingOnly == other.adSkipChargingOnly &&
          retainAdHistory == other.retainAdHistory &&
          showLyricsOnCast == other.showLyricsOnCast &&
          kidsSpeedDialQuota == other.kidsSpeedDialQuota &&
          christmasStartMonth == other.christmasStartMonth &&
          christmasStartDay == other.christmasStartDay &&
          christmasEndMonth == other.christmasEndMonth &&
          christmasEndDay == other.christmasEndDay &&
          liquidGlassUi == other.liquidGlassUi &&
          showMusic == other.showMusic &&
          showAudiobooks == other.showAudiobooks &&
          showPodcasts == other.showPodcasts &&
          enableExternalLyrics == other.enableExternalLyrics &&
          enableExternalDiscovery == other.enableExternalDiscovery &&
          notifyNewReleases == other.notifyNewReleases &&
          notifyCompletedRequests == other.notifyCompletedRequests;

  @override
  int get hashCode => Object.hashAll([
    themeMode,
    useMaterialYou,
    customAccentColor,
    customSecondaryColor,
    customSurfaceColor,
    streamingQuality,
    meteredStreamingQuality,
    replayGainEnabled,
    autoRewindSeconds,
    offlineMode,
    autoOfflineOnMetered,
    smartDownloadsEnabled,
    smartDownloadCapMb,
    autoDownloadPodcastInbox,
    autoDeletePlayedPodcasts,
    smartAdSkipEnabled,
    adSkipChargingOnly,
    retainAdHistory,
    showLyricsOnCast,
    kidsSpeedDialQuota,
    christmasStartMonth,
    christmasStartDay,
    christmasEndMonth,
    christmasEndDay,
    liquidGlassUi,
    showMusic,
    showAudiobooks,
    showPodcasts,
    enableExternalLyrics,
    enableExternalDiscovery,
    notifyNewReleases,
    notifyCompletedRequests,
  ]);
}
