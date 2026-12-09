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
  });

  final AppThemePreset themePreset;
  final StreamingQuality streamingQuality;
  final bool replayGainEnabled;
  final int autoRewindSeconds;

  AppSettings copyWith({
    AppThemePreset? themePreset,
    StreamingQuality? streamingQuality,
    bool? replayGainEnabled,
    int? autoRewindSeconds,
  }) {
    return AppSettings(
      themePreset: themePreset ?? this.themePreset,
      streamingQuality: streamingQuality ?? this.streamingQuality,
      replayGainEnabled: replayGainEnabled ?? this.replayGainEnabled,
      autoRewindSeconds: autoRewindSeconds ?? this.autoRewindSeconds,
    );
  }

  Map<String, dynamic> toJson() => {
        'themePreset': themePreset.name,
        'streamingQuality': streamingQuality.name,
        'replayGainEnabled': replayGainEnabled,
        'autoRewindSeconds': autoRewindSeconds,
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
    );
  }
}
