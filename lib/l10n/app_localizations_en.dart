// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Janthina';

  @override
  String get navHome => 'Home';

  @override
  String get navSearch => 'Search';

  @override
  String get navLibrary => 'Library';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonSaving => 'Saving...';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonClose => 'Close';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonClear => 'Clear';

  @override
  String get commonUndo => 'Undo';

  @override
  String get commonUndoCaps => 'UNDO';

  @override
  String get commonRemove => 'Remove';

  @override
  String get commonReset => 'Reset';

  @override
  String get commonSubmit => 'Submit';

  @override
  String get commonBack => 'Back';

  @override
  String get commonCopy => 'Copy';

  @override
  String get commonShare => 'Share';

  @override
  String get commonMoreOptions => 'More options';

  @override
  String get commonPlay => 'Play';

  @override
  String get commonPause => 'Pause';

  @override
  String get commonListen => 'Listen';

  @override
  String get commonShuffle => 'Shuffle';

  @override
  String get commonRequest => 'Request';

  @override
  String get commonRequested => 'Requested';

  @override
  String get commonOpen => 'Open';

  @override
  String get commonOpenInApp => 'Open in app';

  @override
  String get commonOpenInAnotherApp => 'Open in another app';

  @override
  String get commonSync => 'Sync';

  @override
  String get commonDetails => 'Details';

  @override
  String get commonView => 'View';

  @override
  String get commonRefresh => 'Refresh';

  @override
  String get commonUnavailable => 'Unavailable';

  @override
  String get commonOff => 'Off';

  @override
  String get commonActive => 'Active';

  @override
  String get commonInactive => 'Inactive';

  @override
  String get commonAll => 'All';

  @override
  String get commonMusic => 'Music';

  @override
  String get commonBooks => 'Books';

  @override
  String get commonPodcasts => 'Podcasts';

  @override
  String get commonSongs => 'Songs';

  @override
  String get commonAlbums => 'Albums';

  @override
  String get commonArtists => 'Artists';

  @override
  String get commonPlaylists => 'Playlists';

  @override
  String get commonAuthors => 'Authors';

  @override
  String get commonEpisodes => 'Episodes';

  @override
  String get commonAudiobooks => 'Audiobooks';

  @override
  String get sessionExpiredMessage => 'Session expired — please sign in again';

  @override
  String get appTagline => 'Music, audiobook & podcasts player for Jellyfin';

  @override
  String get accountAndSettings => 'Account and settings';

  @override
  String accountTitleAtServer(String username, String serverName) {
    return '$username @ $serverName';
  }

  @override
  String get accountNotConnected => 'Not connected';

  @override
  String get accountOfflineActive => 'Offline mode active';

  @override
  String get accountConnected => 'Connected';

  @override
  String get accountLocalPodcastsOnly => 'Local podcasts only';

  @override
  String get accountOfflineMode => 'Offline mode';

  @override
  String get accountOfflineModeSubtitle => 'Show downloaded items only';

  @override
  String get accountSignOut => 'Sign out';

  @override
  String get accountConnectServer => 'Connect Jellyfin server';

  @override
  String get accountHistory => 'History';

  @override
  String get accountSettings => 'Settings';

  @override
  String get accountAppLogs => 'App logs';

  @override
  String get loginServerAddressLabel => 'Server address';

  @override
  String get loginServerAddressHint =>
      'jellyfin.example.com or 192.168.1.10:8096';

  @override
  String get loginEnterServerError => 'Enter your Jellyfin server address.';

  @override
  String get loginConnect => 'Connect';

  @override
  String get loginContinuePodcastsOnly => 'Continue with Podcasts only';

  @override
  String get loginSelectUser => 'Select a user';

  @override
  String loginSelectUserSemantics(String username) {
    return 'Select user $username';
  }

  @override
  String get loginUsernameLabel => 'Username';

  @override
  String get loginPasswordLabel => 'Password';

  @override
  String get loginShowPassword => 'Show password';

  @override
  String get loginHidePassword => 'Hide password';

  @override
  String get loginEnterUsernameError => 'Select or enter a username.';

  @override
  String loginSignInFailed(String error) {
    return 'Sign in failed: $error';
  }

  @override
  String get loginSignIn => 'Sign In';

  @override
  String get loginQuickConnectButton => 'Sign in with Quick Connect';

  @override
  String get loginQuickConnectTitle => 'Quick Connect';

  @override
  String get loginQuickConnectInstructions =>
      'Open Jellyfin on another device, go to Profile → Quick Connect, and enter this code:';

  @override
  String get loginQuickConnectCopySemantics => 'Copy Quick Connect code';

  @override
  String get loginQuickConnectCopied => 'Quick Connect code copied';

  @override
  String get loginQuickConnectTapToCopy =>
      'Tap to copy • Waiting for approval...';

  @override
  String get loginQuickConnectLost =>
      'Quick Connect connection lost. Please try again.';

  @override
  String get loginDiscoveringServers => 'Scanning local network…';

  @override
  String get loginDiscoveredServers => 'Servers on your network';

  @override
  String get loginRescanServers => 'Rescan network';

  @override
  String loginQuickConnectStartFailed(String error) {
    return 'Could not start Quick Connect: $error';
  }

  @override
  String get loginUsePasswordInstead => 'Use password instead';

  @override
  String get castToDevice => 'Cast to device';

  @override
  String get castLyricsToggle => 'Lyrics';

  @override
  String get castScanTooltip => 'Scan for devices';

  @override
  String castConnectedModel(String model) {
    return '$model • Connected';
  }

  @override
  String get castDisconnect => 'Disconnect';

  @override
  String get castSearching => 'Searching for Cast devices...';

  @override
  String get castNoOtherDevices => 'No other Cast devices found.';

  @override
  String get castNoDevicesFound =>
      'No Cast devices found on this Wi-Fi network.';

  @override
  String get castAirPlayTitle => 'AirPlay / Audio Output';

  @override
  String get castAirPlaySubtitle => 'Stream to AirPlay or Bluetooth devices';

  @override
  String get castTooltip => 'Cast';

  @override
  String get playerMinimize => 'Minimize';

  @override
  String get playerExpand => 'Expand player';

  @override
  String playerNowPlayingSemantics(String title, String artist) {
    return 'Now playing: $title by $artist';
  }

  @override
  String get playerAddToPlaylist => 'Add to playlist';

  @override
  String get playerDislikeTooltip => 'Dislike (exclude from auto-mixes)';

  @override
  String get playerExcludedFromAutoMixes => 'Excluded from auto-mixes';

  @override
  String get playerRemovedDislike => 'Removed dislike';

  @override
  String get playerDislikesLabel => 'Dislikes';

  @override
  String get playerFavorite => 'Favorite';

  @override
  String get playerAddedToFavorites => 'Added to Favorites';

  @override
  String get playerRemovedFromFavorites => 'Removed from Favorites';

  @override
  String get playerSkipAd => 'Skip Ad';

  @override
  String get playerSkippedAd => 'Skipped ad';

  @override
  String get playerRemoveFromInbox => 'Remove from Inbox';

  @override
  String get playerAddToInbox => 'Add to Inbox';

  @override
  String get playerShuffleOn => 'Shuffle on';

  @override
  String get playerShuffleOff => 'Shuffle off';

  @override
  String get playerPreviousTrack => 'Previous track';

  @override
  String get playerNextTrack => 'Next track';

  @override
  String get playerRepeatOne => 'Repeat one';

  @override
  String get playerRepeatAll => 'Repeat all';

  @override
  String get playerRepeatOff => 'Repeat off';

  @override
  String get playerBack10Seconds => 'Back 10 seconds';

  @override
  String get playerForward30Seconds => 'Forward 30 seconds';

  @override
  String get playerSleepTimer => 'Sleep Timer';

  @override
  String get playerSleepEndOfTrack => 'End of current track / chapter';

  @override
  String playerSleepMinutes(int minutes) {
    return '$minutes minutes';
  }

  @override
  String get playerSleepCancelTimer => 'Cancel timer';

  @override
  String get playerSleepShort => 'Sleep';

  @override
  String get playerSleepEndShort => 'End';

  @override
  String playerSleepMinutesShort(int minutes) {
    return '${minutes}m';
  }

  @override
  String get playerPlaybackSpeed => 'Playback Speed';

  @override
  String playerSpeedPresetSemantics(String speed) {
    return '${speed}x speed';
  }

  @override
  String get playerTabInfo => 'INFO';

  @override
  String get playerTabChapters => 'CHAPTERS';

  @override
  String get playerTabMarks => 'MARKS';

  @override
  String get playerTabDetails => 'DETAILS';

  @override
  String get playerTabQueue => 'QUEUE';

  @override
  String get playerTabLyrics => 'LYRICS';

  @override
  String get playerExpandDrawer => 'Expand drawer';

  @override
  String get playerCollapseDrawer => 'Collapse drawer';

  @override
  String get playerAnalyzeForAds => 'Analyze for Ads';

  @override
  String get playerAnalyzingForAds => 'Analyzing for Ads...';

  @override
  String get playerAnalyzingEpisodeToast => 'Analyzing episode for ads...';

  @override
  String get playerAdAnalysisDiagnostics => 'Ad Analysis Diagnostics';

  @override
  String get playerMarkAsAd => 'Mark as Ad (-45s)';

  @override
  String get playerMarkedAsAdToast => 'Marked last 45s as ad';

  @override
  String get playerUpNextBadge => 'UP NEXT';

  @override
  String get playerFinishedBadge => 'FINISHED';

  @override
  String get playerDismiss => 'Dismiss';

  @override
  String get playerPlayNext => 'Play Next';

  @override
  String bookmarksCountHeader(int count) {
    return 'Bookmarks ($count)';
  }

  @override
  String bookmarkAtTimestamp(String timestamp) {
    return 'At $timestamp';
  }

  @override
  String get bookmarksEmpty => 'No bookmarks yet. Tap Add to save your spot.';

  @override
  String get bookmarkDefaultNote => 'Bookmark';

  @override
  String get bookmarkDeleteTooltip => 'Delete bookmark';

  @override
  String chaptersSeekTo(String timestamp) {
    return 'Seek to $timestamp';
  }

  @override
  String get chaptersNoneAudiobook =>
      'No embedded chapters found for this audiobook.';

  @override
  String get chaptersNonePodcast =>
      'No chapters or transcript available for this episode.';

  @override
  String get infoNoShowNotes => 'No show notes available for this episode.';

  @override
  String get infoShowNotesHeading => 'Show Notes';

  @override
  String get infoBookLabel => 'Book';

  @override
  String get infoAuthorLabel => 'Author';

  @override
  String get infoNarratorsLabel => 'Narrators';

  @override
  String get infoPublisherLabel => 'Publisher';

  @override
  String get infoYearLabel => 'Year';

  @override
  String get infoLanguageLabel => 'Language';

  @override
  String get infoDurationLabel => 'Duration';

  @override
  String get infoSizeLabel => 'Size';

  @override
  String get infoDescriptionHeading => 'Description';

  @override
  String get lyricsUnavailable => 'Lyrics unavailable';

  @override
  String get lyricsNoneFound => 'No lyrics found for this track';

  @override
  String lyricsSource(String source) {
    return 'Source: $source';
  }

  @override
  String lyricsSourceSynced(String source) {
    return 'Source: $source • Tap line to seek';
  }

  @override
  String lyricsSeekSemantics(String line) {
    return 'Seek to lyric: $line';
  }

  @override
  String get detailsQualityHiResLossless => 'Hi-Res Lossless';

  @override
  String get detailsQualityLossless => 'Lossless';

  @override
  String get detailsQualityLossy => 'Lossy';

  @override
  String get detailsDeliveryCastTranscode => 'Cast • Transcode';

  @override
  String get detailsDeliveryCastDirectPlay => 'Cast • Direct Play';

  @override
  String get detailsDeliveryLocalFile => 'Local File';

  @override
  String get detailsDeliveryTranscode => 'Transcode';

  @override
  String get detailsDeliveryDirectPlay => 'Direct Play';

  @override
  String get detailsDeliveryRssStream => 'RSS Stream';

  @override
  String get detailsDeliveryPreview30s => '30s Preview';

  @override
  String get detailsPlaybackCastTranscode => 'Cast (Transcode)';

  @override
  String get detailsPlaybackCastDirectPlay => 'Cast (Direct Play)';

  @override
  String get detailsPlaybackLocalSmart => 'Local File (Smart Download)';

  @override
  String get detailsPlaybackLocalDownloaded => 'Local File (Downloaded)';

  @override
  String get detailsPlaybackDirectOriginal => 'Direct Play (Original)';

  @override
  String detailsPlaybackTranscodeQuality(String quality) {
    return 'Transcode ($quality)';
  }

  @override
  String get detailsPlaybackDirectRss => 'Direct Stream (RSS)';

  @override
  String detailsQualityTranscoding(String detail) {
    return '$detail (Transcoding)';
  }

  @override
  String get detailsTitleLabel => 'Title';

  @override
  String get detailsArtistLabel => 'Artist';

  @override
  String get detailsAlbumLabel => 'Album';

  @override
  String get detailsPlaybackLabel => 'Playback';

  @override
  String get detailsReplayGainLabel => 'ReplayGain';

  @override
  String get detailsQualityLabel => 'Quality';

  @override
  String get detailsGenresLabel => 'Genres';

  @override
  String get detailsTrackLabel => 'Track';

  @override
  String detailsDiscTrack(int disc, int track) {
    return 'Disc $disc • #$track';
  }

  @override
  String get detailsCodecLabel => 'Codec';

  @override
  String get detailsContainerLabel => 'Container';

  @override
  String get detailsBitrateLabel => 'Bitrate';

  @override
  String get detailsSampleRateLabel => 'Sample Rate';

  @override
  String get detailsBitDepthLabel => 'Bit Depth';

  @override
  String get detailsChannelsLabel => 'Channels';

  @override
  String get detailsFileSizeLabel => 'File Size';

  @override
  String get detailsPlaysLabel => 'Plays';

  @override
  String detailsOpenFieldSemantics(String label, String value) {
    return 'Open $label: $value';
  }

  @override
  String detailsReplayGainValue(String gain, String state) {
    return '$gain dB ($state)';
  }

  @override
  String get detailsActiveState => 'Active';

  @override
  String get detailsOffState => 'Off';

  @override
  String get queueSaveAsPlaylistTitle => 'Save Queue as Playlist';

  @override
  String get playlistNameHint => 'Playlist name';

  @override
  String queueSavedPlaylist(String name) {
    return 'Saved playlist \"$name\"';
  }

  @override
  String queueSavedPlaylistOffline(String name) {
    return 'Saved offline — will create \"$name\" when connected';
  }

  @override
  String queueCouldNotSavePlaylist(String error) {
    return 'Could not save playlist: $error';
  }

  @override
  String get queueNoRadioTracks => 'No radio tracks available';

  @override
  String get queueRecreatedRadio => 'Recreated queue from radio';

  @override
  String get queueEmpty => 'Queue is empty';

  @override
  String get queueRecreateButton => 'Recreate';

  @override
  String get queueCouldNotReorder => 'Could not reorder queue';

  @override
  String get playNextLabel => 'Play next';

  @override
  String playingTrackNext(String title) {
    return 'Playing \"$title\" next';
  }

  @override
  String get addToQueueLabel => 'Add to queue';

  @override
  String addedTrackToQueue(String title) {
    return 'Added \"$title\" to queue';
  }

  @override
  String get downloadCancelTooltip => 'Cancel download';

  @override
  String get downloadSmartKeepTooltip =>
      'Smart download · tap to keep permanently';

  @override
  String get downloadRemoveTooltip => 'Remove download';

  @override
  String get downloadAction => 'Download';

  @override
  String get downloadAllTooltip => 'Download all';

  @override
  String get downloadBookTooltip => 'Download book';

  @override
  String get downloadPlaylistTooltip => 'Download playlist';

  @override
  String get downloadEpisodeTooltip => 'Download episode';

  @override
  String get downloadedLabel => 'Downloaded';

  @override
  String get downloadCancelledToast => 'Download cancelled';

  @override
  String get downloadKeptPermanentToast => 'Kept as permanent download';

  @override
  String get downloadKeepPermanently => 'Keep permanently';

  @override
  String downloadingTracksCount(int count) {
    return 'Downloading $count tracks...';
  }

  @override
  String downloadingBookToast(String title) {
    return 'Downloading \"$title\"...';
  }

  @override
  String get artworkCloseFullScreenSemantics => 'Close full-screen artwork';

  @override
  String get playlistNew => 'New playlist';

  @override
  String get playlistNewTitleCase => 'New Playlist';

  @override
  String playlistAddedTo(String name) {
    return 'Added to \"$name\"';
  }

  @override
  String playlistSavedOfflineSync(String name) {
    return 'Saved offline — will sync \"$name\" when connected';
  }

  @override
  String playlistSavedOfflineAdd(String name) {
    return 'Saved offline — will add to \"$name\" when connected';
  }

  @override
  String playlistCouldNotCreate(String error) {
    return 'Could not create playlist: $error';
  }

  @override
  String playlistCouldNotLoad(String error) {
    return 'Could not load playlists: $error';
  }

  @override
  String playlistCouldNotAdd(String error) {
    return 'Could not add to playlist: $error';
  }

  @override
  String playlistTrackCount(int count) {
    return '$count tracks';
  }

  @override
  String playlistCreatedToast(String name) {
    return 'Created playlist \"$name\"';
  }

  @override
  String requestDialogTitle(String title) {
    return 'Request \"$title\"';
  }

  @override
  String get requestNoteHint => 'Optional note (edition, narrator, format...)';

  @override
  String requestAddedToast(String title) {
    return 'Requested \"$title\"';
  }

  @override
  String requestRemovedToast(String title) {
    return 'Removed request for \"$title\"';
  }

  @override
  String requestFailedToast(String error) {
    return 'Request failed: $error';
  }

  @override
  String get radioStartedAudioMuse => 'Started radio • AudioMuse-AI';

  @override
  String get radioStarted => 'Started radio';

  @override
  String get episodePlay => 'Play Episode';

  @override
  String get menuAllowInSuggestions => 'Allow in suggestions';

  @override
  String get menuDontSuggest => 'Don\'t suggest';

  @override
  String get menuCouldNotUpdateRecommendations =>
      'Could not update recommendations. Check your connection and try again.';

  @override
  String get menuQueueNoTracksAdded => 'No tracks added to queue';

  @override
  String get menuQueueUnavailableSpokenWord =>
      'Queue actions are unavailable during spoken-word playback';

  @override
  String get menuAddedToPlayNext => 'Added to Play next';

  @override
  String get menuAddedToQueue => 'Added to queue';

  @override
  String get menuQueueCouldNotAdd => 'Could not add tracks to queue';

  @override
  String get menuCouldNotStartRadio => 'Could not start radio';

  @override
  String get menuStartRadio => 'Start radio';

  @override
  String get menuRemoveFromPlaylist => 'Remove from playlist';

  @override
  String get menuRemoveFromFavorites => 'Remove from Favorites';

  @override
  String get menuSavedOfflineSyncWhenConnected =>
      'Saved offline — will sync when connected';

  @override
  String get menuRemoveDislike => 'Remove dislike';

  @override
  String get menuDislike => 'Dislike';

  @override
  String get menuRestoreInRecommendations => 'Restore in recommendations';

  @override
  String get menuHidesFromMixes => 'Hides from mixes & recommendations';

  @override
  String get menuEditPlaylist => 'Edit playlist';

  @override
  String get menuFavoritedArtist => 'Favorited Artist';

  @override
  String get menuFavoriteArtist => 'Favorite Artist';

  @override
  String get menuArtistExternalSubtitle =>
      'No music in library · feeds New Releases';

  @override
  String get menuArtistJellyfinSubtitle =>
      'Synced with Jellyfin · feeds New Releases';

  @override
  String get menuRefreshMix => 'Refresh mix';

  @override
  String get menuWhyThisMix => 'Why this mix?';

  @override
  String get menuRemoveBookmark => 'Remove bookmark';

  @override
  String get menuBookmark => 'Bookmark';

  @override
  String get menuMarkAsUnplayed => 'Mark as unplayed';

  @override
  String get menuMarkAsPlayed => 'Mark as played';

  @override
  String get menuDownloadLatestEpisode => 'Download latest episode';

  @override
  String get menuUnsubscribe => 'Unsubscribe';

  @override
  String get menuSubscribe => 'Subscribe';

  @override
  String get menuSubscribed => 'Subscribed';

  @override
  String get menuRemoveFromInbox => 'Remove from inbox';

  @override
  String get menuAddToInbox => 'Add to inbox';

  @override
  String get menuGoToAlbum => 'Go to album';

  @override
  String get menuGoToArtist => 'Go to artist';

  @override
  String get menuGoToAuthor => 'Go to author';

  @override
  String get menuGoToPodcast => 'Go to podcast';

  @override
  String get menuShareRssLink => 'Share RSS link';

  @override
  String get menuOpenInEllipsis => 'Open in...';

  @override
  String get menuViewDetails => 'View details';

  @override
  String get menuUnpinFromForYou => 'Unpin from For You';

  @override
  String get menuPinToForYou => 'Pin to For You';

  @override
  String get tileRemovedFromInbox => 'Removed from inbox';

  @override
  String get tilePlayed => 'Played';

  @override
  String get tileUnplayed => 'Unplayed';

  @override
  String tileAdsBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ads blocked',
      one: '1 ad blocked',
    );
    return '$_temp0';
  }

  @override
  String get tileCheckedForAds => 'Checked for ads';

  @override
  String get dislikesScreenTitle => 'My dislikes';

  @override
  String get dislikesEmptyScreen =>
      'No disliked songs yet.\nTap thumbs down on any song in the player to exclude it from auto-generated mixes.';

  @override
  String trackFallbackTitle(String id) {
    return 'Track ($id)';
  }

  @override
  String get historyRefreshTooltip => 'Refresh history';

  @override
  String historyLoadError(String error) {
    return 'Could not load history: $error';
  }

  @override
  String get historyEmpty => 'No playback history yet.';

  @override
  String get logsTitle => 'App Logs';

  @override
  String get logsCopied => 'Copied logs to clipboard';

  @override
  String logsSavedTo(String path) {
    return 'Saved logs to $path';
  }

  @override
  String logsSaveFailed(String error) {
    return 'Failed to save logs: $error';
  }

  @override
  String get logsShareSubject => 'Janthina App Logs';

  @override
  String logsShareFailed(String error) {
    return 'Failed to share logs: $error';
  }

  @override
  String get logsCleared => 'Logs cleared';

  @override
  String get logsSaveTooltip => 'Save log file';

  @override
  String get logsClearTooltip => 'Clear logs';

  @override
  String get logsJumpToBottomTooltip => 'Jump to bottom';

  @override
  String get logsFilterHint => 'Filter logs…';

  @override
  String get logsClearFilterTooltip => 'Clear filter';

  @override
  String get logsCategoryErrors => 'Errors & Warnings';

  @override
  String get logsCategoryCast => 'Cast';

  @override
  String get logsCategoryPlayback => 'Playback';

  @override
  String get logsEmpty => 'No log entries';

  @override
  String get requestsTitle => 'Media Requests';

  @override
  String get requestsNew => 'New Request';

  @override
  String get requestsEdit => 'Edit Request';

  @override
  String get requestsTitleRequired => 'Title *';

  @override
  String get requestsArtistLabel => 'Artist';

  @override
  String get requestsAlbumLabel => 'Album';

  @override
  String get requestsNotesLabel => 'Notes (edition, quality, etc.)';

  @override
  String get requestsRefreshTooltip => 'Refresh requests';

  @override
  String get requestsPending => 'Pending';

  @override
  String get requestsFulfilled => 'Fulfilled';

  @override
  String get requestsApproved => 'Approved';

  @override
  String get requestsAvailable => 'Available';

  @override
  String requestsLoadError(String error) {
    return 'Error loading requests: $error';
  }

  @override
  String get requestsEmptyAll =>
      'No requests yet.\nTap + Request or request unowned music in Search.';

  @override
  String requestsEmptyFiltered(String filter) {
    return 'No $filter requests.';
  }

  @override
  String get settingsLibraryCacheSynced => 'Library cache synced!';

  @override
  String settingsSyncFailed(String error) {
    return 'Sync failed: $error';
  }

  @override
  String get settingsBadgeThisDevice => 'This device';

  @override
  String get settingsBadgeSynced => 'Synced';

  @override
  String get settingsBadgeMixed => 'Mixed';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsMaterialYouSuffix => ' • Material You';

  @override
  String get settingsBrandThemeSuffix => ' • Janthina Brand';

  @override
  String get settingsContentLibraries => 'Content & Libraries';

  @override
  String get settingsAudioStreaming => 'Audio & Streaming';

  @override
  String settingsAudioSubtitle(String quality, String replayGainState) {
    return '$quality • ReplayGain $replayGainState';
  }

  @override
  String get settingsStateOn => 'on';

  @override
  String get settingsStateOff => 'off';

  @override
  String get settingsDownloadsOffline => 'Downloads & Offline';

  @override
  String settingsDownloadsSummary(
    String offlinePrefix,
    int count,
    String size,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$offlinePrefix$_temp0 ($size)';
  }

  @override
  String get settingsOfflineModePrefix => 'Offline Mode • ';

  @override
  String get settingsPodcastsAdSkipping => 'Podcasts & Ad Skipping';

  @override
  String get settingsHiddenInContent => 'Hidden in Content & Libraries';

  @override
  String settingsPodcastsSummaryAndroid(int count, String adSkipState) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shows',
      one: '1 show',
    );
    return '$_temp0 • Ad Skip $adSkipState';
  }

  @override
  String settingsShowsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shows',
      one: '1 show',
    );
    return '$_temp0';
  }

  @override
  String get settingsPrivacyLookups => 'Privacy & External Lookups';

  @override
  String get settingsPrivacyBoth => 'Lyrics & discovery enabled';

  @override
  String get settingsPrivacySelfHosted => 'Self-hosted only';

  @override
  String get settingsPrivacyLyricsOnly => 'Online lyrics only';

  @override
  String get settingsPrivacyDiscoveryOnly => 'Music discovery only';

  @override
  String get settingsCompanionPluginTitle =>
      'Companion Plugin & Recommendations';

  @override
  String settingsPluginConnected(String version) {
    return 'v$version connected';
  }

  @override
  String get settingsPluginNotDetected => 'Not detected (optional)';

  @override
  String get settingsSectionLibraryCache => 'Library Cache';

  @override
  String get settingsRefreshSqliteCache => 'Refresh local SQLite cache';

  @override
  String get settingsRefreshSqliteCacheSubtitle =>
      'Rebuild local library mirror from Jellyfin';

  @override
  String get settingsSectionAboutSupport => 'About & Support';

  @override
  String get settingsAboutSubtitle =>
      'Open-source Jellyfin music, books & podcasts';

  @override
  String get settingsCopyPluginRepoUrl => 'Copy Companion Plugin Repo URL';

  @override
  String get settingsPluginRepoCopied => 'Plugin repository URL copied';

  @override
  String get settingsSourceCodeGitHub => 'Source code on GitHub';

  @override
  String get settingsReportIssue => 'Report an issue';

  @override
  String get settingsOpenGitHubIssues => 'Open GitHub Issues';

  @override
  String get settingsAppLogsSubtitle => 'View, copy, or share diagnostic logs';

  @override
  String get settingsThemeModeSection => 'Theme Mode • This device';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsMaterialYouTitle => 'Material You dynamic colors';

  @override
  String get settingsMaterialYouSubtitle =>
      'Use Android wallpaper colors instead of Janthina violet & blue';

  @override
  String get settingsLiquidGlassTitle => 'Liquid Glass';

  @override
  String get settingsLiquidGlassSubtitle =>
      'Floating glass navigation, Search island, translucent sheets & controls';

  @override
  String get settingsSectionPlayback => 'Playback';

  @override
  String get settingsStreamingQuality => 'Streaming Quality';

  @override
  String settingsStreamingQualitySubtitle(String quality) {
    return '$quality • This device';
  }

  @override
  String get settingsReplayGainTitle => 'ReplayGain Normalization';

  @override
  String get settingsReplayGainSubtitle =>
      'Balance volume across tracks using Jellyfin gain tags • This device';

  @override
  String get settingsAutoRewindTitle => 'Auto-rewind on resume';

  @override
  String get settingsAutoRewindOffSynced => 'Off • Synced';

  @override
  String settingsAutoRewindSecondsSynced(int seconds) {
    return 'Rewind ${seconds}s for Audiobooks & Podcasts • Synced';
  }

  @override
  String settingsSecondsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seconds',
      one: '1 second',
    );
    return '$_temp0';
  }

  @override
  String get settingsOfflineModeTitle => 'Offline Mode';

  @override
  String get settingsOfflineModeSubtitle =>
      'Downloaded media only — disable network requests';

  @override
  String get offlineModeActionBlocked =>
      'Turn off Offline Mode to perform this action.';

  @override
  String get settingsSmartDownloadsTitle => 'Smart Downloads';

  @override
  String get settingsSmartDownloadsSubtitle =>
      'Auto-download favorites & quick picks';

  @override
  String get settingsAutoDownloadInboxTitle =>
      'Auto-download inbox podcast episodes';

  @override
  String get settingsAutoDownloadInboxSubtitle =>
      'Automatically download all episodes in your podcast inbox';

  @override
  String get settingsRunSmartDownloads => 'Run smart downloads now';

  @override
  String get settingsRunSmartDownloadsRunning =>
      'Downloading recommended tracks & podcasts...';

  @override
  String get settingsRunSmartDownloadsIdle =>
      'Cache favorites, quick picks & subscribed podcasts';

  @override
  String settingsSmartDownloadsCached(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return 'Smart downloads cached $_temp0';
  }

  @override
  String get settingsSmartDownloadsUpToDate => 'Smart downloads up to date';

  @override
  String settingsSmartDownloadsCapReached(String used, String cap) {
    return 'Storage cap reached ($used / $cap) — increase cap to download more';
  }

  @override
  String get settingsStorageCapTitle => 'Smart Download Storage Cap';

  @override
  String get settingsStorageCapUnlimited => 'Unlimited';

  @override
  String settingsStorageCapUsed(String gb, String used) {
    return '$gb GB ($used used)';
  }

  @override
  String settingsStorageCapGb(int gb) {
    return '$gb GB';
  }

  @override
  String get settingsAutoDeletePlayedTitle => 'Auto-delete played podcasts';

  @override
  String get settingsAutoDeletePlayedSubtitle =>
      'Free space after finishing a downloaded episode • Synced';

  @override
  String get settingsClearAllDownloads => 'Clear all downloads';

  @override
  String settingsClearAllDownloadsSubtitle(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0 • $size';
  }

  @override
  String get settingsNoDownloadsToClear => 'No downloaded files to clear';

  @override
  String get settingsClearDownloadsDialogTitle => 'Clear all downloads?';

  @override
  String settingsClearDownloadsDialogBody(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count downloaded files',
      one: '1 downloaded file',
    );
    return 'This will remove $_temp0 ($size) from this device.';
  }

  @override
  String get settingsClearedDownloads => 'Cleared downloaded files';

  @override
  String get settingsSmartAdSkipSection => 'Smart Podcast Ad Skipping';

  @override
  String get settingsSmartAdSkipSectionPixel =>
      'Smart Podcast Ad Skipping (Pixel AI)';

  @override
  String get settingsAndroidOnlyTitle => 'Android only for now';

  @override
  String get settingsAndroidOnlyBody =>
      'On-device podcast ad skipping currently uses Android AICore and local audio fingerprints. iOS support is on the roadmap.';

  @override
  String get settingsSmartAdSkipSubtitle =>
      'Non-destructively skip intros, recycled ads, and sponsor reads on-device';

  @override
  String get settingsAnalyzeChargingOnlyTitle => 'Analyze only while charging';

  @override
  String get settingsAnalyzeChargingOnlySubtitle =>
      'Run background WorkManager audio analysis when plugged in';

  @override
  String get settingsAiCoreTitle => 'Gemini Nano (Android AICore)';

  @override
  String get settingsAiCoreAvailable =>
      'Ready on Tensor NPU — tap to run a quick test';

  @override
  String get settingsAiCoreDownloadable =>
      'Downloadable — tap to download via AICore';

  @override
  String get settingsAiCoreDownloading => 'Downloading Gemini Nano model...';

  @override
  String get settingsAiCoreChecking => 'Checking Android AICore...';

  @override
  String settingsAiCoreError(String detail) {
    return 'AICore error: $detail';
  }

  @override
  String get settingsAiCoreUnavailable =>
      'Unavailable — using local fingerprints & heuristics';

  @override
  String settingsAiCoreTestOk(String result) {
    return 'Gemini Nano OK ($result)';
  }

  @override
  String settingsAiCoreTestFailed(String error) {
    return 'Gemini Nano test failed: $error';
  }

  @override
  String get settingsAiCoreDownloaded => 'Gemini Nano downloaded';

  @override
  String get settingsAiCoreDownloadFailed => 'AICore download failed';

  @override
  String get settingsSmartAdSkipSectionApple =>
      'Smart Podcast Ad Skipping (On-Device)';

  @override
  String get settingsAppleAiTitle => 'Apple Intelligence (On-Device)';

  @override
  String get settingsAppleAiAvailable =>
      'Ready — tap to run a quick on-device test';

  @override
  String get settingsAppleAiDownloadable =>
      'Preparing model — enable Apple Intelligence in iOS Settings';

  @override
  String get settingsAppleAiChecking => 'Checking Apple Intelligence...';

  @override
  String get settingsAppleAiUnavailable =>
      'Unavailable on this device — using local audio & transcript heuristics';

  @override
  String get settingsResetAdDataTitle => 'Reset learned ad data';

  @override
  String get settingsResetAdDataSubtitle =>
      'Clear detected ad segments, few-shot examples, fingerprints, and show priors';

  @override
  String get settingsResetAdDataDialogTitle => 'Reset learned ad data?';

  @override
  String get settingsResetAdDataDialogBody =>
      'This removes all locally learned ad fingerprints and per-show examples.';

  @override
  String get settingsResetAdDataCleared => 'Learned ad data cleared';

  @override
  String get settingsOpmlSection => 'OPML Import / Export';

  @override
  String get settingsExportOpmlTitle => 'Export OPML to clipboard';

  @override
  String settingsExportOpmlSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count subscribed podcasts',
      one: '1 subscribed podcast',
    );
    return '$_temp0';
  }

  @override
  String get settingsOpmlCopied => 'OPML copied to clipboard';

  @override
  String get settingsImportOpmlTitle => 'Import OPML from clipboard';

  @override
  String get settingsImportOpmlSubtitle =>
      'Subscribe to all RSS feeds in copied OPML XML';

  @override
  String settingsOpmlImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count podcasts',
      one: '1 podcast',
    );
    return 'Imported $_temp0';
  }

  @override
  String settingsOpmlImportFailed(String error) {
    return 'OPML import failed: $error';
  }

  @override
  String get settingsCompanionPageTitle => 'Companion Plugin & Mixes';

  @override
  String get settingsChristmasWindowTitle => 'Christmas Mix Window';

  @override
  String get settingsChristmasWindowNote =>
      'Both dates are included. The window can cross New Year.';

  @override
  String settingsMonthDayField(String label) {
    return '$label (MM/DD)';
  }

  @override
  String get settingsMonthDayStart => 'Start';

  @override
  String get settingsMonthDayEnd => 'End';

  @override
  String get settingsInvalidMonthDay => 'Enter a valid month/day';

  @override
  String get settingsPluginNotDetectedToast => 'Janthina plugin not detected';

  @override
  String get settingsPluginSyncedToast => 'Companion plugin synced!';

  @override
  String settingsPluginSyncFailed(String error) {
    return 'Plugin sync failed: $error';
  }

  @override
  String get settingsRecommendationsSection =>
      'Recommendations & Seasonality • Synced';

  @override
  String get settingsKidsQuotaTitle => 'Kids Speed Dial Quota';

  @override
  String settingsKidsQuotaSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tiles max on Speed Dial',
      one: '1 tile max on Speed Dial',
    );
    return '$_temp0';
  }

  @override
  String get settingsCompanionSection => 'Companion Plugin';

  @override
  String settingsPluginVersionConnected(String version) {
    return 'Janthina Plugin v$version connected';
  }

  @override
  String get settingsInstallPluginHint =>
      'Install Jellyfin.Plugin.Janthina on your server for sync & mixes';

  @override
  String get settingsRecheckPluginTooltip => 'Re-check plugin';

  @override
  String get settingsUnlockPluginTitle => 'Unlock optional server features';

  @override
  String get settingsUnlockPluginBody =>
      'Add the Janthina plugin repository in Jellyfin Dashboard → Plugins → Repositories to enable cross-device podcast & preference sync, smart mixes, AudioMuse-AI, and media requests.';

  @override
  String get settingsCopyPluginRepoButton => 'Copy Plugin Repository URL';

  @override
  String get settingsSyncPodcastsPrefsNow => 'Sync podcasts & preferences now';

  @override
  String get settingsMediaRequestsTile => 'Media requests';

  @override
  String get settingsMediaRequestsSubtitle =>
      'View, edit, or sync requested items';

  @override
  String get settingsServerPluginSettingsTile => 'Server plugin settings';

  @override
  String get settingsServerPluginSettingsSubtitle =>
      'Admin only • Feature flags, genres & AudioMuse URL';

  @override
  String get settingsContentMinOneError =>
      'At least one media type must stay enabled';

  @override
  String get settingsVisibleMediaTypes => 'Visible Media Types • Synced';

  @override
  String get settingsVisibleMediaTypesNote =>
      'Hide Home carousels, filter chips, and Library tabs you do not use.';

  @override
  String get settingsMusicSubtitle =>
      'Songs, albums, artists, playlists & mixes';

  @override
  String get settingsAudiobooksSubtitle =>
      'Books, authors, chapters & bookmarks';

  @override
  String get settingsPodcastsSubtitle => 'RSS subscriptions, inbox & episodes';

  @override
  String get settingsZeroAnalytics => 'Zero Analytics';

  @override
  String get settingsNoTrackingTitle => 'No tracking or telemetry';

  @override
  String get settingsNoTrackingBody =>
      'Janthina never collects analytics, crash telemetry, or listening history outside your own Jellyfin server.';

  @override
  String get settingsThirdPartyLookups =>
      'Optional Third-Party Lookups • Synced';

  @override
  String get settingsOnlineLyricsTitle => 'Online lyrics fallback (LRCLIB)';

  @override
  String get settingsOnlineLyricsSubtitle =>
      'When off, only lyrics embedded or provided by Jellyfin are used';

  @override
  String get settingsDiscoveryTitle => 'Music discovery & previews';

  @override
  String get settingsDiscoverySubtitle =>
      'Uses Deezer, iTunes, and MusicBrainz for 30s previews, new releases, related artists, and concerts';

  @override
  String get settingsRestoreLookupsTitle => 'Restore default lookups';

  @override
  String get settingsStrictSelfHostedTitle => 'Enable Strict Self-Hosted Mode';

  @override
  String get settingsRestoreLookupsSubtitle =>
      'Re-enable optional LRCLIB lyrics and discovery previews';

  @override
  String get settingsStrictSelfHostedSubtitle =>
      'Disable all external lyrics and music discovery API calls';

  @override
  String get settingsAdminTitle => 'Server Plugin Settings';

  @override
  String get settingsAdminAccessRequired =>
      'Admin access required (or plugin needs updating to latest build).';

  @override
  String get settingsAdminSaved => 'Server plugin settings saved!';

  @override
  String get settingsAdminSaveFailed => 'Failed to save plugin settings';

  @override
  String get settingsAdminPodcastSync => 'Podcast sync';

  @override
  String get settingsAdminSmartMixes => 'Smart mixes & recommendations';

  @override
  String get settingsAdminPrefsSync => 'Preferences sync';

  @override
  String get settingsAdminMediaRequests => 'Media requests';

  @override
  String get settingsAdminAudioMuseUrl => 'AudioMuse-AI URL (optional)';

  @override
  String get settingsAdminChristmasGenres =>
      'Christmas genres (comma-separated)';

  @override
  String get settingsAdminKidsGenres => 'Kids genres (comma-separated)';

  @override
  String get settingsAdminSoundtrackGenres =>
      'Soundtrack genres (comma-separated)';

  @override
  String get homeNoMusicYet => 'No music tracks available yet';

  @override
  String get homeNoAlbumsYet => 'No albums available yet';

  @override
  String homeCouldNotLoadAlbumTracks(String title) {
    return 'Could not load tracks for \"$title\"';
  }

  @override
  String homePlayingAlbum(String title) {
    return 'Playing \"$title\"';
  }

  @override
  String homeCouldNotLoadFeed(String error) {
    return 'Could not load home feed: $error';
  }

  @override
  String get homeMoodEnergize => 'Energize';

  @override
  String get homeMoodChill => 'Chill';

  @override
  String get homeMoodFocus => 'Focus';

  @override
  String get homeMoodWorkout => 'Workout';

  @override
  String get homeMoodSad => 'Sad';

  @override
  String get homeMoodKids => 'Kids';

  @override
  String get homeMoodChristmas => 'Christmas';

  @override
  String get homeShuffleAll => 'Shuffle All';

  @override
  String get homeRandomAlbum => 'Random Album';

  @override
  String get homeClearMoodTooltip => 'Clear mood';

  @override
  String get homeForYou => 'For You';

  @override
  String get homeWhyThese => 'Why these?';

  @override
  String get homeRecentMusicAdditions => 'Recent music additions';

  @override
  String get homeContinueListening => 'Continue listening';

  @override
  String get homeBrowseAudiobooks => 'Browse audiobooks';

  @override
  String get homeYourShows => 'Your shows';

  @override
  String get homePodcastInbox => 'Podcast inbox';

  @override
  String get homeDownloadingAnalyzingInbox =>
      'Downloading & analyzing inbox episodes...';

  @override
  String get homeAnalyzingButton => 'Analyzing...';

  @override
  String get homeDownloadAnalyzeButton => 'Download & Analyze';

  @override
  String get homeSubscribeInSearchHint =>
      'Subscribe to podcasts in Search to see episodes here.';

  @override
  String get homeInboxEmpty => 'Your podcast inbox is empty.';

  @override
  String get homeNewReleases => 'New releases';

  @override
  String homeDownloadedCount(int count) {
    return '$count downloaded';
  }

  @override
  String get homeNotEnoughDownloaded => 'Not enough downloaded tracks.';

  @override
  String get homeMyMix => 'My Mix';

  @override
  String get homeLoadingRecommendations => 'Loading recommendations…';

  @override
  String homeNoDownloadedRecs(String label) {
    return 'No downloaded recommendations for $label.';
  }

  @override
  String homeRecsUnavailable(String label) {
    return 'Recommendations unavailable for $label.';
  }

  @override
  String homeNoRecsFor(String label) {
    return 'No recommendations for $label.';
  }

  @override
  String get homeLegacyPicks => 'Legacy picks';

  @override
  String homeCouldNotLoadTrack(String title) {
    return 'Could not load \"$title\"';
  }

  @override
  String homeUnpinnedToast(String title) {
    return 'Unpinned \"$title\"';
  }

  @override
  String get homeNoDownloadedItems => 'No downloaded items yet.';

  @override
  String get homeOfflineEmptyHint =>
      'Turn off offline mode in Account to stream or download music, books, and podcasts.';

  @override
  String get homeTurnOffOfflineMode => 'Turn off offline mode';

  @override
  String get homeDownloadedMusic => 'Downloaded music';

  @override
  String get homeDownloadedAlbums => 'Downloaded albums';

  @override
  String get homeDownloadedBooks => 'Downloaded books';

  @override
  String get homeDownloadedEpisodes => 'Downloaded episodes';

  @override
  String get homeWelcomeTitle => 'Welcome!';

  @override
  String get homeWelcomeBody =>
      'Connect your Jellyfin server for Music & Books, or head to Search to discover and subscribe to Podcasts.';

  @override
  String get homeConnectJellyfin => 'Connect Jellyfin';

  @override
  String get libraryNewFabTooltip => 'New Playlist or Podcast RSS';

  @override
  String get libraryScopeDownloads => 'Downloads';

  @override
  String get libraryScopeFavorites => 'Favorites';

  @override
  String get libraryScopeBookmarks => 'Bookmarks';

  @override
  String get libraryScopeRequests => 'Requests';

  @override
  String get libraryClearCategoryTooltip => 'Clear category';

  @override
  String librarySortBySemantics(String sortLabel) {
    return 'Sort by $sortLabel';
  }

  @override
  String get librarySongsOnly => 'Songs only';

  @override
  String get libraryListViewTooltip => 'List view';

  @override
  String get libraryGridViewTooltip => 'Grid view';

  @override
  String get librarySortRecentActivity => 'Recent activity';

  @override
  String get librarySortRecentlyAdded => 'Recently added';

  @override
  String get librarySortRecentlyPlayed => 'Recently played';

  @override
  String get librarySortAToZ => 'A–Z';

  @override
  String get librarySortZToA => 'Z–A';

  @override
  String get librarySortOldestFirst => 'Oldest first';

  @override
  String get librarySortNewestFirst => 'Newest first';

  @override
  String get librarySortReleaseYearNewest => 'Release year (newest)';

  @override
  String get librarySortReleaseYearOldest => 'Release year (oldest)';

  @override
  String get librarySortAuthorAToZ => 'Author A–Z';

  @override
  String get librarySortArtistAToZ => 'Artist A–Z';

  @override
  String get librarySortAlbumAToZ => 'Album A–Z';

  @override
  String get librarySortDurationLongest => 'Duration (longest)';

  @override
  String get librarySortDurationShortest => 'Duration (shortest)';

  @override
  String get librarySortMostAlbums => 'Most albums';

  @override
  String get librarySortMostBooks => 'Most books';

  @override
  String get librarySortMostSongs => 'Most songs';

  @override
  String get libraryUnknownAuthor => 'Unknown Author';

  @override
  String libraryCountFavorites(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'favorites',
      one: 'favorite',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryCountBookmarks(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'bookmarks',
      one: 'bookmark',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryCountRequests(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'requests',
      one: 'request',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryCountDislikes(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'dislikes',
      one: 'dislike',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryCountSongs(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'songs',
      one: 'song',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryCountAlbums(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'albums',
      one: 'album',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryCountArtists(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'artists',
      one: 'artist',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryCountPlaylists(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'playlists',
      one: 'playlist',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryCountBooks(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'books',
      one: 'book',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryCountAuthors(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'authors',
      one: 'author',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryCountShows(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'shows',
      one: 'show',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryCountEpisodes(String formattedCount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'episodes',
      one: 'episode',
    );
    return '$formattedCount $_temp0';
  }

  @override
  String libraryFavoritesAutoSubtitle(int count) {
    return '$count songs · Auto';
  }

  @override
  String get libraryAutoPlaylist => 'Auto playlist';

  @override
  String get libraryPlaylistFallback => 'Playlist';

  @override
  String get libraryArtistFallback => 'Artist';

  @override
  String get libraryPodcastFallback => 'Podcast';

  @override
  String get libraryNothingYet => 'Nothing in your library yet.';

  @override
  String get libraryNoSongsFound => 'No songs found.';

  @override
  String librarySongDownloadedSubtitle(String artist) {
    return '$artist · Downloaded';
  }

  @override
  String get libraryNoEpisodesInbox => 'No episodes in inbox.';

  @override
  String get libraryOfflineDialogTitle => 'Offline Mode Active';

  @override
  String libraryOfflineDialogBody(String targetDescription) {
    return 'You\'re in Offline Mode — Disable Offline Mode to $targetDescription';
  }

  @override
  String get libraryOfflineDescRequests => 'view and manage media requests?';

  @override
  String get libraryOfflineDescFullLibrary => 'browse your full library?';

  @override
  String get libraryGoOnline => 'Go Online';

  @override
  String get librarySortByTitle => 'Sort by';

  @override
  String get libraryNewPlaylistSubtitle =>
      'Create a playlist on your Jellyfin server';

  @override
  String get libraryAddPodcastRss => 'Add Podcast RSS';

  @override
  String get libraryAddPodcastRssSubtitle => 'Subscribe by RSS feed URL';

  @override
  String get libraryAddRssDialogTitle => 'Add Podcast RSS Feed';

  @override
  String get libraryAddRssDialogHint => 'https://feeds.example.com/podcast.xml';

  @override
  String get librarySubscribedPodcastToast => 'Subscribed to podcast!';

  @override
  String libraryRssParseFailed(String error) {
    return 'Failed to parse RSS: $error';
  }

  @override
  String get libraryRequestSong => 'Song';

  @override
  String get libraryRequestAlbum => 'Album';

  @override
  String get libraryRequestBook => 'Book';

  @override
  String get libraryNotesOptional => 'Notes (optional)';

  @override
  String get libraryRequestSubmitted => 'Request submitted';

  @override
  String get libraryArtistNoMusic => 'No music in library';

  @override
  String get libraryNoFavoritesYet => 'No favorites yet.';

  @override
  String libraryBookmarksLoadError(String error) {
    return 'Could not load bookmarks: $error';
  }

  @override
  String get libraryNoBookmarksYet =>
      'No bookmarks yet.\nBookmark Books or Podcast episodes from the player or menu.';

  @override
  String get libraryBookmarkRemovedUndo => 'Bookmark removed';

  @override
  String get libraryBookmarkSavedBadge => 'Saved';

  @override
  String get libraryNoRequestsYet => 'No requests yet.';

  @override
  String get libraryRequestCancelledUndo => 'Request cancelled';

  @override
  String get libraryNoDislikesYet =>
      'No disliked songs yet.\nTap thumbs down on any song to exclude it from mixes.';

  @override
  String get libraryDislikeRemovedUndo => 'Dislike removed';

  @override
  String get libraryDislikedSongFallback => 'Disliked song';

  @override
  String get searchHintLibraryOnly => 'Search your library...';

  @override
  String get searchHintAll => 'Search library, podcasts, or RSS...';

  @override
  String get searchClearTooltip => 'Clear search';

  @override
  String get searchLibraryOnlyActiveTooltip => 'Searching library only';

  @override
  String get searchLibraryOnlyTooltip => 'Search library only';

  @override
  String get searchSubscribeRssTitle => 'Subscribe to Podcast RSS';

  @override
  String searchSubscribedTo(String title) {
    return 'Subscribed to $title';
  }

  @override
  String searchCouldNotParseRss(String error) {
    return 'Could not parse RSS: $error';
  }

  @override
  String get searchClearFilterTooltip => 'Clear filter';

  @override
  String searchNoOfflineMatches(String query) {
    return 'No downloaded matches for \"$query\".';
  }

  @override
  String searchNoMatches(String query) {
    return 'No matches for \"$query\".';
  }

  @override
  String get searchEmptyPrompt =>
      'Search your Jellyfin library or discover podcasts';

  @override
  String get searchRecentSearches => 'Recent searches';

  @override
  String get searchFillTooltip => 'Fill search';

  @override
  String get searchRequestedToggleTooltip => 'Requested (tap to remove)';

  @override
  String searchNoCategoryMatches(String category, String query) {
    return 'No $category matched \"$query\".';
  }

  @override
  String searchSeeAllSemantics(String category) {
    return 'See all $category';
  }

  @override
  String get albumAboutBook => 'About this book';

  @override
  String get albumViewArtworkSemantics => 'View artwork';

  @override
  String get artistViewImageSemantics => 'View artist image';

  @override
  String get artistPlayTopSongs => 'Play Top Songs';

  @override
  String get artistSinglesAndEps => 'Singles & EPs';

  @override
  String get artistSimilarArtists => 'Similar Artists';

  @override
  String get artistNotInLibrary => 'Not in library';

  @override
  String get artistFavorited => 'Favorited';

  @override
  String get artistUpcomingConcerts => 'Upcoming Concerts';

  @override
  String artistCheckTourDates(String artist) {
    return 'Check tour dates for $artist:';
  }

  @override
  String get bookViewCoverSemantics => 'View cover';

  @override
  String get bookPublishYear => 'Publish Year';

  @override
  String get bookTagsLabel => 'Tags';

  @override
  String bookYourProgress(int percent) {
    return 'Your Progress: $percent%';
  }

  @override
  String bookRemainingDuration(String duration) {
    return '$duration remaining';
  }

  @override
  String get bookStartFromBeginning => 'Start';

  @override
  String get bookResume => 'Resume';

  @override
  String bookResumeWithRemaining(String remaining) {
    return 'Resume • $remaining';
  }

  @override
  String get bookMarkButton => 'Mark';

  @override
  String get bookShowLess => 'Show less';

  @override
  String get bookReadMore => 'Read more';

  @override
  String get bookChaptersHeading => 'Chapters';

  @override
  String get bookBookmarksHeading => 'Bookmarks';

  @override
  String get authorViewImageSemantics => 'View author image';

  @override
  String authorBooksInLibrary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books in library',
      one: '1 book in library',
    );
    return '$_temp0';
  }

  @override
  String authorNoBooksInLibrary(String author) {
    return 'No audiobooks by $author found in your library.';
  }

  @override
  String get authorFindInAnotherApp => 'Find in another app';

  @override
  String authorMoreBy(String author) {
    return 'More by $author';
  }

  @override
  String get mixesHubKidsTitle => 'Kids mixes';

  @override
  String get mixesHubTitle => 'Mixes for You';

  @override
  String get mixesHubRefreshTooltip => 'Refresh mixes';

  @override
  String mixesHubLoadError(String error) {
    return 'Could not load mixes: $error';
  }

  @override
  String get mixesHubPluginRequired =>
      'Mixes require an active connection to the Janthina Jellyfin plugin.';

  @override
  String get mixesHubNoKidsMixes => 'No Kids mixes available.';

  @override
  String get playlistDeleteDialogTitle => 'Delete playlist?';

  @override
  String playlistDeleteDialogBody(String name) {
    return 'Delete \"$name\" from Jellyfin?';
  }

  @override
  String playlistCouldNotDelete(String error) {
    return 'Could not delete: $error';
  }

  @override
  String get playlistCouldNotRemoveTrack =>
      'Could not remove track from playlist.';

  @override
  String get playlistSortDefaultOrder => 'Default order';

  @override
  String get playlistSortPlaylistOrder => 'Playlist order';

  @override
  String get playlistSortDateAdded => 'Date added';

  @override
  String get playlistSortDateReleased => 'Date released';

  @override
  String get playlistSortName => 'Name';

  @override
  String get playlistSortTooltip => 'Sort playlist';

  @override
  String get playlistDeleteTooltip => 'Delete playlist';

  @override
  String get playlistViewArtworkSemantics => 'View playlist artwork';

  @override
  String playlistSortChip(String sortLabel) {
    return 'Sort: $sortLabel';
  }

  @override
  String get playlistFavoritesEmpty =>
      'Tap the heart on any song to add it to Liked Music.';

  @override
  String get playlistEmpty => 'This playlist is empty.';

  @override
  String playlistRemovedUndo(String title) {
    return 'Removed “$title” from playlist';
  }

  @override
  String playlistTrackCountSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks',
      one: '1 track',
    );
    return '$_temp0';
  }

  @override
  String get podcastSettingsTooltip => 'Podcast settings';

  @override
  String get podcastViewShowArtworkSemantics => 'View show artwork';

  @override
  String get podcastExpandDescriptionSemantics => 'Expand show description';

  @override
  String get podcastCollapseDescriptionSemantics => 'Collapse show description';

  @override
  String get podcastLatestButton => 'Latest';

  @override
  String podcastAllCount(int count) {
    return 'All ($count)';
  }

  @override
  String podcastRssLoadError(String error) {
    return 'Could not load RSS feed:\n$error';
  }

  @override
  String get podcastNoMatchingEpisodes => 'No matching episodes.';

  @override
  String podcastAddedToInbox(String title) {
    return 'Added \"$title\" to Inbox';
  }

  @override
  String podcastRemovedFromInbox(String title) {
    return 'Removed \"$title\" from Inbox';
  }

  @override
  String podcastResumeDuration(String pos, String total) {
    return 'Resume $pos / $total';
  }

  @override
  String get podcastPlayEpisode => 'Play episode';

  @override
  String get podcastKeepLatest3Toast => 'Kept only latest 3 episodes in Inbox';

  @override
  String get podcastClearedInboxToast => 'Cleared show episodes from Inbox';

  @override
  String podcastSettingsTitle(String title) {
    return '$title Settings';
  }

  @override
  String get podcastAutoAddInboxTitle => 'Auto-add new episodes to Inbox';

  @override
  String get podcastDontAnalyzeAdsTitle => 'Don\'t analyze for ads';

  @override
  String get podcastDontAnalyzeAdsSubtitle =>
      'Skip automatic ad detection for ad-free shows';

  @override
  String get podcastDefaultSpeed => 'Default playback speed';

  @override
  String get podcastKeepLatest3 => 'Keep latest 3';

  @override
  String get podcastClearInbox => 'Clear Inbox';

  @override
  String get episodeViewArtworkSemantics => 'View episode artwork';

  @override
  String episodeDownloadedAdsBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ads blocked',
      one: '1 ad blocked',
    );
    return 'Downloaded • $_temp0';
  }

  @override
  String get episodeDownloadedCheckedAds => 'Downloaded • Checked for ads';

  @override
  String get episodeSmartAdCheck => 'Smart Ad Check';

  @override
  String episodeDetectedAdsCount(int count) {
    return 'Detected Ads ($count)';
  }

  @override
  String get episodeAdStatusUndone => 'Undone';

  @override
  String get episodeNotAnAdTooltip => 'Not an ad';

  @override
  String get episodeDynamicAdHeader =>
      'Dynamic Ad (heard in audio, not in RSS transcript):';

  @override
  String get episodeDynamicAdFallback =>
      'Spoken audio absent from RSS transcript.';

  @override
  String get episodeNoAdTranscript =>
      'No transcript text available for this segment.';

  @override
  String get episodeJumpToAd => 'Jump to ad';

  @override
  String get episodeReportCopied =>
      'Ad analysis report copied (also saved in Logs)';

  @override
  String get episodeCopyReport => 'Copy Report';

  @override
  String get inboxTitle => 'New Episodes';

  @override
  String get inboxRefreshTooltip => 'Refresh inbox';

  @override
  String inboxLoadError(String error) {
    return 'Error loading inbox: $error';
  }

  @override
  String get inboxEmptyPrompt =>
      'Subscribe to podcasts to see new episodes here.';

  @override
  String get smartMixOutsideChristmas => 'Outside your Christmas mix window.';

  @override
  String smartMixLoadError(String error) {
    return 'Could not load mix: $error';
  }

  @override
  String get smartMixNoTracks => 'No tracks available for this mix yet.';

  @override
  String get smartMixSourceAudioMuse => 'Powered by AudioMuse-AI';

  @override
  String get smartMixSourceHybrid => 'AudioMuse-AI + Jellyfin';

  @override
  String get smartMixSourceDownloaded => 'Downloaded tracks';

  @override
  String get smartMixSourceJanthina => 'Janthina Recommendations';

  @override
  String get smartMixSourceJellyfin => 'Jellyfin Smart Mix';

  @override
  String smartMixChipLabel(String source, int count) {
    return '$source • $count tracks';
  }

  @override
  String inspectorWhyTitle(String title) {
    return 'Why \"$title\"?';
  }

  @override
  String get inspectorTabFunnel => 'Funnel';

  @override
  String get inspectorTabIncluded => 'Included';

  @override
  String get inspectorTabDropped => 'Dropped';

  @override
  String get inspectorLocallyFilteredNote =>
      'This report shows the server selection before local dislikes.';

  @override
  String get inspectorNoReport =>
      'No report is available for this exact mix selection.';

  @override
  String get inspectorWhatMixGoingFor => 'What this mix is going for';

  @override
  String get inspectorHowItAchieves => 'How it achieves it';

  @override
  String get inspectorMetricsEvaluated => 'Metrics evaluated';

  @override
  String get inspectorRecipe => 'Recipe';

  @override
  String get inspectorLane => 'Lane';

  @override
  String get inspectorActiveTags => 'Active Tags';

  @override
  String get inspectorAudioMuseQuery => 'AudioMuse Query';

  @override
  String get inspectorGenerationTime => 'Generation Time';

  @override
  String inspectorGenerationTimeMs(int ms) {
    return '$ms ms';
  }

  @override
  String get inspectorCandidateFunnel => 'Candidate Funnel';

  @override
  String get inspectorFetched => 'Fetched';

  @override
  String get inspectorFiltered => 'Filtered';

  @override
  String get inspectorSelected => 'Selected';

  @override
  String get inspectorNoTrackBreakdown => 'No track breakdown available.';

  @override
  String inspectorForYouMoodTitle(String mood) {
    return 'Why these \"$mood\" suggestions?';
  }

  @override
  String get inspectorForYouTitle => 'Why these suggestions?';

  @override
  String get inspectorTabHowItWorks => 'How it works';

  @override
  String get inspectorTabRanked => 'Ranked';

  @override
  String inspectorLoadError(String error) {
    return 'Could not load explanation: $error';
  }

  @override
  String get inspectorOfflineUnavailable =>
      'No explanation is available while offline.';

  @override
  String get inspectorGoalHeading => 'Goal';

  @override
  String get inspectorForYouGoalBody =>
      'Fill your 3-page For You grid (up to 27 tiles) with a diverse blend of personalized mixes and single-song anchors tailored to the active tab or mood.';

  @override
  String get inspectorRankingRulesHeading => 'Ranking formula & rules';

  @override
  String inspectorRankingRulesBody(int quota) {
    return '• Score = 0.40×Affinity + 0.25×Recency + 0.20×Context − 0.15×Fatigue\n• Kids lane capped at your Kids quota ($quota slots)\n• Mixes deduplicated via Jaccard overlap ≤ 35%\n• Song anchors limited to 1 tile per artist';
  }

  @override
  String get inspectorNoSuggestions => 'No suggestions returned.';

  @override
  String get inspectorNoDropped => 'No dropped candidates recorded.';

  @override
  String menuPlaylistSongCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$_temp0';
  }

  @override
  String get menuArtistNoMusicInLibrary => 'Artist · No music in library';

  @override
  String menuArtistAlbumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count albums',
      one: '1 album',
    );
    return '$_temp0';
  }

  @override
  String audiobookByAuthor(String author) {
    return 'by $author';
  }

  @override
  String mediaTitleByCreator(String title, String creator) {
    return '$title by $creator';
  }

  @override
  String get playlistLikedMusicTitle => 'Liked Music';

  @override
  String get actionOpenAppError => 'Unable to open link';

  @override
  String libraryCancelRequestPrompt(String title) {
    return 'Cancel request for \"$title\"?';
  }

  @override
  String playerUndoSeek(String time) {
    return 'Back to $time';
  }

  @override
  String playerRemainingAtSpeed(String remaining, String speed) {
    return '$remaining left at ${speed}x';
  }

  @override
  String get playerSleepExtend => '+15m';

  @override
  String get bookmarkEditTooltip => 'Edit bookmark label';

  @override
  String get bookmarkLabelAction => 'Label';

  @override
  String get bookmarkLabelTitle => 'Bookmark label';

  @override
  String get bookmarkLabelHint => 'e.g. Recipe or Start of chapter';

  @override
  String get transcriptSearchHint => 'Search transcript…';

  @override
  String get transcriptSearchEmpty => 'No matching lines found';

  @override
  String get radioBiasFamiliar => 'Familiar';

  @override
  String get radioBiasBalanced => 'Balanced';

  @override
  String get radioBiasExplore => 'Explore';

  @override
  String get statsTitle => 'Listening Statistics';

  @override
  String get statsSubtitle =>
      'Top tracks, artists & listening time from plugin history';

  @override
  String get statsPeriodMonth => 'Month';

  @override
  String get statsPeriodYear => 'Year';

  @override
  String get statsPeriodAll => 'All time';

  @override
  String get statsPartialNote =>
      'Based on events recorded since the plugin started tracking';

  @override
  String get statsTotalPlays => 'Plays';

  @override
  String get statsTotalMinutes => 'Minutes';

  @override
  String get statsTopTracks => 'Top tracks';

  @override
  String get statsTopArtists => 'Top artists';

  @override
  String get statsEmpty => 'No listening history recorded for this period yet.';
}
