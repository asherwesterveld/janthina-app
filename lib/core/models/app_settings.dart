enum AppThemePreset {
  materialYou,
  materialYouLight,
  amoled,
  gruvbox,
  gruvboxLight;

  bool get isLight => this == materialYouLight || this == gruvboxLight;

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
    this.streamingQuality = StreamingQuality.original,
    this.replayGainEnabled = true,
    this.autoRewindSeconds = 5,
    this.offlineMode = false,
    this.smartDownloadsEnabled = true,
    this.smartDownloadCapMb = 2048,
    this.autoDeletePlayedPodcasts = true,
  });

  final AppThemePreset themePreset;
  final StreamingQuality streamingQuality;
  final bool replayGainEnabled;
  final int autoRewindSeconds;
  final bool offlineMode;
  final bool smartDownloadsEnabled;
  final int smartDownloadCapMb;
  final bool autoDeletePlayedPodcasts;

  AppSettings copyWith({
    AppThemePreset? themePreset,
    StreamingQuality? streamingQuality,
    bool? replayGainEnabled,
    int? autoRewindSeconds,
    bool? offlineMode,
    bool? smartDownloadsEnabled,
    int? smartDownloadCapMb,
    bool? autoDeletePlayedPodcasts,
  }) {
    return AppSettings(
      themePreset: themePreset ?? this.themePreset,
      streamingQuality: streamingQuality ?? this.streamingQuality,
      replayGainEnabled: replayGainEnabled ?? this.replayGainEnabled,
      autoRewindSeconds: autoRewindSeconds ?? this.autoRewindSeconds,
      offlineMode: offlineMode ?? this.offlineMode,
      smartDownloadsEnabled:
          smartDownloadsEnabled ?? this.smartDownloadsEnabled,
      smartDownloadCapMb: smartDownloadCapMb ?? this.smartDownloadCapMb,
      autoDeletePlayedPodcasts:
          autoDeletePlayedPodcasts ?? this.autoDeletePlayedPodcasts,
    );
  }

  Map<String, dynamic> toSyncedJson() => {
        'themePreset': themePreset.name,
        'autoRewindSeconds': autoRewindSeconds,
        'autoDeletePlayedPodcasts': autoDeletePlayedPodcasts,
      };

  AppSettings mergeSyncedJson(Map<String, dynamic> json) {
    return copyWith(
      themePreset: json['themePreset'] != null
          ? AppThemePreset.values.firstWhere(
              (e) => e.name == json['themePreset'],
              orElse: () => themePreset,
            )
          : null,
      autoRewindSeconds: (json['autoRewindSeconds'] as int?),
      autoDeletePlayedPodcasts: (json['autoDeletePlayedPodcasts'] as bool?),
    );
  }

  Map<String, dynamic> toJson() => {
        'themePreset': themePreset.name,
        'streamingQuality': streamingQuality.name,
        'replayGainEnabled': replayGainEnabled,
        'autoRewindSeconds': autoRewindSeconds,
        'offlineMode': offlineMode,
        'smartDownloadsEnabled': smartDownloadsEnabled,
        'smartDownloadCapMb': smartDownloadCapMb,
        'autoDeletePlayedPodcasts': autoDeletePlayedPodcasts,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      themePreset: AppThemePreset.values.firstWhere(
        (e) => e.name == json['themePreset'],
        orElse: () => AppThemePreset.materialYou,
      ),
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
      autoDeletePlayedPodcasts:
          (json['autoDeletePlayedPodcasts'] as bool?) ?? true,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettings &&
          themePreset == other.themePreset &&
          streamingQuality == other.streamingQuality &&
          replayGainEnabled == other.replayGainEnabled &&
          autoRewindSeconds == other.autoRewindSeconds &&
          offlineMode == other.offlineMode &&
          smartDownloadsEnabled == other.smartDownloadsEnabled &&
          smartDownloadCapMb == other.smartDownloadCapMb &&
          autoDeletePlayedPodcasts == other.autoDeletePlayedPodcasts;

  @override
  int get hashCode => Object.hash(
        themePreset,
        streamingQuality,
        replayGainEnabled,
        autoRewindSeconds,
        offlineMode,
        smartDownloadsEnabled,
        smartDownloadCapMb,
        autoDeletePlayedPodcasts,
      );
}
