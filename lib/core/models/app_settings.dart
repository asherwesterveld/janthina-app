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

enum AppThemePreset {
  materialYou,
  materialYouLight,
  amoled,
  gruvbox,
  gruvboxLight;

  bool get isLight => this == materialYouLight || this == gruvboxLight;

  AppThemePreset get darkVariant => switch (this) {
        AppThemePreset.materialYouLight => AppThemePreset.materialYou,
        AppThemePreset.gruvboxLight => AppThemePreset.gruvbox,
        _ => this,
      };

  AppThemePreset get lightVariant => switch (this) {
        AppThemePreset.gruvbox => AppThemePreset.gruvboxLight,
        AppThemePreset.amoled ||
        AppThemePreset.materialYou =>
          AppThemePreset.materialYouLight,
        _ => this,
      };

  String get familyLabel => switch (this) {
        AppThemePreset.materialYou ||
        AppThemePreset.materialYouLight =>
          'Material You',
        AppThemePreset.amoled => 'AMOLED Black',
        AppThemePreset.gruvbox || AppThemePreset.gruvboxLight => 'Gruvbox',
      };

  String get label => switch (this) {
        AppThemePreset.materialYou => 'Material You Dark',
        AppThemePreset.materialYouLight => 'Material You Light',
        AppThemePreset.amoled => 'AMOLED Pitch Black',
        AppThemePreset.gruvbox => 'Gruvbox Dark Hard',
        AppThemePreset.gruvboxLight => 'Gruvbox Light Hard',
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
    this.themePreset = AppThemePreset.materialYou,
    this.themeMode = AppThemeMode.system,
    this.streamingQuality = StreamingQuality.original,
    this.replayGainEnabled = true,
    this.autoRewindSeconds = 5,
    this.offlineMode = false,
    this.smartDownloadsEnabled = true,
    this.smartDownloadCapMb = 2048,
    this.autoDownloadPodcastInbox = false,
    this.autoDeletePlayedPodcasts = true,
    this.smartAdSkipEnabled = true,
    this.adSkipChargingOnly = true,
    this.showLyricsOnCast = true,
    this.kidsSpeedDialQuota = 2,
    this.christmasStartMonth = 11,
    this.christmasStartDay = 25,
    this.christmasEndMonth = 12,
    this.christmasEndDay = 26,
    this.liquidGlassUi = false,
  });

  final AppThemePreset themePreset;
  final AppThemeMode themeMode;
  final StreamingQuality streamingQuality;
  final bool replayGainEnabled;
  final int autoRewindSeconds;
  final bool offlineMode;
  final bool smartDownloadsEnabled;
  final int smartDownloadCapMb;
  final bool autoDownloadPodcastInbox;
  final bool autoDeletePlayedPodcasts;
  final bool smartAdSkipEnabled;
  final bool adSkipChargingOnly;
  final bool showLyricsOnCast;
  final int kidsSpeedDialQuota;
  final int christmasStartMonth;
  final int christmasStartDay;
  final int christmasEndMonth;
  final int christmasEndDay;
  final bool liquidGlassUi;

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
    AppThemePreset? themePreset,
    AppThemeMode? themeMode,
    StreamingQuality? streamingQuality,
    bool? replayGainEnabled,
    int? autoRewindSeconds,
    bool? offlineMode,
    bool? smartDownloadsEnabled,
    int? smartDownloadCapMb,
    bool? autoDownloadPodcastInbox,
    bool? autoDeletePlayedPodcasts,
    bool? smartAdSkipEnabled,
    bool? adSkipChargingOnly,
    bool? showLyricsOnCast,
    int? kidsSpeedDialQuota,
    int? christmasStartMonth,
    int? christmasStartDay,
    int? christmasEndMonth,
    int? christmasEndDay,
    bool? liquidGlassUi,
  }) {
    return AppSettings(
      themePreset: themePreset ?? this.themePreset,
      themeMode: themeMode ?? this.themeMode,
      streamingQuality: streamingQuality ?? this.streamingQuality,
      replayGainEnabled: replayGainEnabled ?? this.replayGainEnabled,
      autoRewindSeconds: autoRewindSeconds ?? this.autoRewindSeconds,
      offlineMode: offlineMode ?? this.offlineMode,
      smartDownloadsEnabled:
          smartDownloadsEnabled ?? this.smartDownloadsEnabled,
      smartDownloadCapMb: smartDownloadCapMb ?? this.smartDownloadCapMb,
      autoDownloadPodcastInbox:
          autoDownloadPodcastInbox ?? this.autoDownloadPodcastInbox,
      autoDeletePlayedPodcasts:
          autoDeletePlayedPodcasts ?? this.autoDeletePlayedPodcasts,
      smartAdSkipEnabled: smartAdSkipEnabled ?? this.smartAdSkipEnabled,
      adSkipChargingOnly: adSkipChargingOnly ?? this.adSkipChargingOnly,
      showLyricsOnCast: showLyricsOnCast ?? this.showLyricsOnCast,
      kidsSpeedDialQuota:
          (kidsSpeedDialQuota ?? this.kidsSpeedDialQuota).clamp(0, 4),
      christmasStartMonth: christmasStartMonth ?? this.christmasStartMonth,
      christmasStartDay: christmasStartDay ?? this.christmasStartDay,
      christmasEndMonth: christmasEndMonth ?? this.christmasEndMonth,
      christmasEndDay: christmasEndDay ?? this.christmasEndDay,
      liquidGlassUi: liquidGlassUi ?? this.liquidGlassUi,
    );
  }

  Map<String, dynamic> toSyncedJson() => {
        'themePreset': themePreset.name,
        'themeMode': themeMode.name,
        'autoRewindSeconds': autoRewindSeconds,
        'autoDeletePlayedPodcasts': autoDeletePlayedPodcasts,
        'kidsSpeedDialQuota': kidsSpeedDialQuota,
        'christmasStartMonth': christmasStartMonth,
        'christmasStartDay': christmasStartDay,
        'christmasEndMonth': christmasEndMonth,
        'christmasEndDay': christmasEndDay,
        'liquidGlassUi': liquidGlassUi,
      };

  AppSettings mergeSyncedJson(Map<String, dynamic> json) {
    return copyWith(
      themePreset: json['themePreset'] != null
          ? AppThemePreset.values.firstWhere(
              (e) => e.name == json['themePreset'],
              orElse: () => themePreset,
            )
          : null,
      themeMode: json['themeMode'] != null
          ? AppThemeMode.values.firstWhere(
              (e) => e.name == json['themeMode'],
              orElse: () => themeMode,
            )
          : null,
      autoRewindSeconds: (json['autoRewindSeconds'] as int?),
      autoDeletePlayedPodcasts: (json['autoDeletePlayedPodcasts'] as bool?),
      kidsSpeedDialQuota: (json['kidsSpeedDialQuota'] as int?),
    )._withWindow(json);
  }

  static bool validMonthDay(int month, int day) => month >= 1 && month <= 12 &&
      day >= 1 && day <= DateTime.utc(2000, month + 1, 0).day;

  AppSettings _withWindow(Map<String, dynamic> json) {
    final sm = json['christmasStartMonth'] ?? christmasStartMonth;
    final sd = json['christmasStartDay'] ?? christmasStartDay;
    final em = json['christmasEndMonth'] ?? christmasEndMonth;
    final ed = json['christmasEndDay'] ?? christmasEndDay;
    // Annual windows can include leap day. Reject malformed pairs together.
    if (sm is! int || sd is! int || em is! int || ed is! int ||
        !validMonthDay(sm, sd) || !validMonthDay(em, ed)) {
      return this;
    }
    return copyWith(
      christmasStartMonth: sm, christmasStartDay: sd,
      christmasEndMonth: em, christmasEndDay: ed,
    );
  }

  Map<String, dynamic> toJson() => {
        'themePreset': themePreset.name,
        'themeMode': themeMode.name,
        'streamingQuality': streamingQuality.name,
        'replayGainEnabled': replayGainEnabled,
        'autoRewindSeconds': autoRewindSeconds,
        'offlineMode': offlineMode,
        'smartDownloadsEnabled': smartDownloadsEnabled,
        'smartDownloadCapMb': smartDownloadCapMb,
        'autoDownloadPodcastInbox': autoDownloadPodcastInbox,
        'autoDeletePlayedPodcasts': autoDeletePlayedPodcasts,
        'smartAdSkipEnabled': smartAdSkipEnabled,
        'adSkipChargingOnly': adSkipChargingOnly,
        'showLyricsOnCast': showLyricsOnCast,
        'kidsSpeedDialQuota': kidsSpeedDialQuota,
        'christmasStartMonth': christmasStartMonth,
        'christmasStartDay': christmasStartDay,
        'christmasEndMonth': christmasEndMonth,
        'christmasEndDay': christmasEndDay,
        'liquidGlassUi': liquidGlassUi,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final preset = AppThemePreset.values.firstWhere(
      (e) => e.name == json['themePreset'],
      orElse: () => AppThemePreset.materialYou,
    );
    final rawMode = json['themeMode'];
    final mode = rawMode != null
        ? AppThemeMode.values.firstWhere(
            (e) => e.name == rawMode,
            orElse: () => AppThemeMode.system,
          )
        : (json.containsKey('themePreset')
            ? (preset.isLight ? AppThemeMode.light : AppThemeMode.dark)
            : AppThemeMode.system);
    return AppSettings(
      themePreset: preset,
      themeMode: mode,
      streamingQuality: StreamingQuality.values.firstWhere(
        (e) => e.name == json['streamingQuality'],
        orElse: () => StreamingQuality.original,
      ),
      replayGainEnabled: (json['replayGainEnabled'] as bool?) ?? true,
      autoRewindSeconds: (json['autoRewindSeconds'] as int?) ?? 5,
      offlineMode: (json['offlineMode'] as bool?) ?? false,
      smartDownloadsEnabled:
          (json['smartDownloadsEnabled'] as bool?) ?? true,
      smartDownloadCapMb: (json['smartDownloadCapMb'] as int?) ?? 2048,
      autoDownloadPodcastInbox:
          (json['autoDownloadPodcastInbox'] as bool?) ?? false,
      autoDeletePlayedPodcasts:
          (json['autoDeletePlayedPodcasts'] as bool?) ?? true,
      smartAdSkipEnabled: (json['smartAdSkipEnabled'] as bool?) ?? true,
      adSkipChargingOnly: (json['adSkipChargingOnly'] as bool?) ?? true,
      showLyricsOnCast: (json['showLyricsOnCast'] as bool?) ?? true,
      kidsSpeedDialQuota:
          ((json['kidsSpeedDialQuota'] as int?) ?? 2).clamp(0, 4),
      liquidGlassUi: (json['liquidGlassUi'] as bool?) ?? false,
    )._withWindow(json);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettings &&
          themePreset == other.themePreset &&
          themeMode == other.themeMode &&
          streamingQuality == other.streamingQuality &&
          replayGainEnabled == other.replayGainEnabled &&
          autoRewindSeconds == other.autoRewindSeconds &&
          offlineMode == other.offlineMode &&
          smartDownloadsEnabled == other.smartDownloadsEnabled &&
          smartDownloadCapMb == other.smartDownloadCapMb &&
          autoDownloadPodcastInbox == other.autoDownloadPodcastInbox &&
          autoDeletePlayedPodcasts == other.autoDeletePlayedPodcasts &&
          smartAdSkipEnabled == other.smartAdSkipEnabled &&
          adSkipChargingOnly == other.adSkipChargingOnly &&
          showLyricsOnCast == other.showLyricsOnCast &&
          kidsSpeedDialQuota == other.kidsSpeedDialQuota &&
          christmasStartMonth == other.christmasStartMonth &&
          christmasStartDay == other.christmasStartDay &&
          christmasEndMonth == other.christmasEndMonth &&
          christmasEndDay == other.christmasEndDay &&
          liquidGlassUi == other.liquidGlassUi;

  @override
  int get hashCode => Object.hash(
        themePreset,
        themeMode,
        streamingQuality,
        replayGainEnabled,
        autoRewindSeconds,
        offlineMode,
        smartDownloadsEnabled,
        smartDownloadCapMb,
        autoDownloadPodcastInbox,
        autoDeletePlayedPodcasts,
        smartAdSkipEnabled,
        adSkipChargingOnly,
        showLyricsOnCast,
        kidsSpeedDialQuota,
        christmasStartMonth,
        christmasStartDay,
        christmasEndMonth,
        christmasEndDay,
        liquidGlassUi,
      );
}
