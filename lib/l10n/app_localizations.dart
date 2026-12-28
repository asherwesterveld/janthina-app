import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// Application title
  ///
  /// In en, this message translates to:
  /// **'Janthina'**
  String get appTitle;

  /// Home navigation tab label
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Search navigation tab label
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// Library navigation tab label
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get navLibrary;

  /// Cancel action
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// Save action
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// Saving in-progress label
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get commonSaving;

  /// Create action
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get commonCreate;

  /// Add action
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get commonAdd;

  /// Close action
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// Retry action
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// Delete action
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// Edit action
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// Clear action
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get commonClear;

  /// Undo action
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get commonUndo;

  /// Uppercase undo button label in inline swipe bar
  ///
  /// In en, this message translates to:
  /// **'UNDO'**
  String get commonUndoCaps;

  /// Remove action
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get commonRemove;

  /// Reset action
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get commonReset;

  /// Submit action
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get commonSubmit;

  /// Back navigation tooltip
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// Copy tooltip
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get commonCopy;

  /// Share tooltip
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get commonShare;

  /// More options menu button tooltip
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get commonMoreOptions;

  /// Play action
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get commonPlay;

  /// Pause action
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get commonPause;

  /// Listen action for audiobooks
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get commonListen;

  /// Shuffle action
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get commonShuffle;

  /// Request media action
  ///
  /// In en, this message translates to:
  /// **'Request'**
  String get commonRequest;

  /// Already requested status label
  ///
  /// In en, this message translates to:
  /// **'Requested'**
  String get commonRequested;

  /// Open action
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get commonOpen;

  /// Open in external app button label
  ///
  /// In en, this message translates to:
  /// **'Open in app'**
  String get commonOpenInApp;

  /// Open in another app sheet/tooltip label
  ///
  /// In en, this message translates to:
  /// **'Open in another app'**
  String get commonOpenInAnotherApp;

  /// Re-sync scroll position button label
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get commonSync;

  /// Details action label
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get commonDetails;

  /// View action label
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get commonView;

  /// Refresh action
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get commonRefresh;

  /// Unavailable value placeholder
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get commonUnavailable;

  /// Off state label
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get commonOff;

  /// Active state label
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get commonActive;

  /// Inactive state label
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get commonInactive;

  /// All filter label
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get commonAll;

  /// Music category label
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get commonMusic;

  /// Books category label
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get commonBooks;

  /// Podcasts category label
  ///
  /// In en, this message translates to:
  /// **'Podcasts'**
  String get commonPodcasts;

  /// Songs category label
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get commonSongs;

  /// Albums category label
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get commonAlbums;

  /// Artists category label
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get commonArtists;

  /// Playlists category label
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get commonPlaylists;

  /// Authors category label
  ///
  /// In en, this message translates to:
  /// **'Authors'**
  String get commonAuthors;

  /// Episodes category label
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get commonEpisodes;

  /// Audiobooks label
  ///
  /// In en, this message translates to:
  /// **'Audiobooks'**
  String get commonAudiobooks;

  /// Snackbar shown when Jellyfin session expires
  ///
  /// In en, this message translates to:
  /// **'Session expired — please sign in again'**
  String get sessionExpiredMessage;

  /// Login screen tagline
  ///
  /// In en, this message translates to:
  /// **'Music, audiobook & podcasts player for Jellyfin'**
  String get appTagline;

  /// Semantics label for account avatar button
  ///
  /// In en, this message translates to:
  /// **'Account and settings'**
  String get accountAndSettings;

  /// Account sheet header title
  ///
  /// In en, this message translates to:
  /// **'{username} @ {serverName}'**
  String accountTitleAtServer(String username, String serverName);

  /// Account sheet title when signed out
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get accountNotConnected;

  /// Account sheet subtitle when offline mode is on
  ///
  /// In en, this message translates to:
  /// **'Offline mode active'**
  String get accountOfflineActive;

  /// Account sheet / cast connected status
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get accountConnected;

  /// Account sheet subtitle when signed out
  ///
  /// In en, this message translates to:
  /// **'Local podcasts only'**
  String get accountLocalPodcastsOnly;

  /// Offline mode toggle title in account sheet
  ///
  /// In en, this message translates to:
  /// **'Offline mode'**
  String get accountOfflineMode;

  /// Offline mode toggle subtitle in account sheet
  ///
  /// In en, this message translates to:
  /// **'Show downloaded items only'**
  String get accountOfflineModeSubtitle;

  /// Sign out tile label
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get accountSignOut;

  /// Connect Jellyfin server tile label
  ///
  /// In en, this message translates to:
  /// **'Connect Jellyfin server'**
  String get accountConnectServer;

  /// History menu item
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get accountHistory;

  /// Settings menu item
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get accountSettings;

  /// App logs menu item
  ///
  /// In en, this message translates to:
  /// **'App logs'**
  String get accountAppLogs;

  /// Server URL field label
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get loginServerAddressLabel;

  /// Server URL field hint
  ///
  /// In en, this message translates to:
  /// **'jellyfin.example.com or 192.168.1.10:8096'**
  String get loginServerAddressHint;

  /// Validation message when server field is empty
  ///
  /// In en, this message translates to:
  /// **'Enter your Jellyfin server address.'**
  String get loginEnterServerError;

  /// Connect button label
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get loginConnect;

  /// Skip Jellyfin login button
  ///
  /// In en, this message translates to:
  /// **'Continue with Podcasts only'**
  String get loginContinuePodcastsOnly;

  /// Public users section label
  ///
  /// In en, this message translates to:
  /// **'Select a user'**
  String get loginSelectUser;

  /// Semantics label for public user tile
  ///
  /// In en, this message translates to:
  /// **'Select user {username}'**
  String loginSelectUserSemantics(String username);

  /// Username field label
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get loginUsernameLabel;

  /// Password field label
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get loginPasswordLabel;

  /// Tooltip for showing password
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get loginShowPassword;

  /// Tooltip for hiding password
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get loginHidePassword;

  /// Validation message when username is empty
  ///
  /// In en, this message translates to:
  /// **'Select or enter a username.'**
  String get loginEnterUsernameError;

  /// Sign in error message
  ///
  /// In en, this message translates to:
  /// **'Sign in failed: {error}'**
  String loginSignInFailed(String error);

  /// Sign in button label
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get loginSignIn;

  /// Quick Connect sign in button
  ///
  /// In en, this message translates to:
  /// **'Sign in with Quick Connect'**
  String get loginQuickConnectButton;

  /// Quick Connect step heading
  ///
  /// In en, this message translates to:
  /// **'Quick Connect'**
  String get loginQuickConnectTitle;

  /// Quick Connect instructions
  ///
  /// In en, this message translates to:
  /// **'Open Jellyfin on another device, go to Profile → Quick Connect, and enter this code:'**
  String get loginQuickConnectInstructions;

  /// Semantics label for Quick Connect code card
  ///
  /// In en, this message translates to:
  /// **'Copy Quick Connect code'**
  String get loginQuickConnectCopySemantics;

  /// Snackbar when Quick Connect code is copied
  ///
  /// In en, this message translates to:
  /// **'Quick Connect code copied'**
  String get loginQuickConnectCopied;

  /// Quick Connect card helper text
  ///
  /// In en, this message translates to:
  /// **'Tap to copy • Waiting for approval...'**
  String get loginQuickConnectTapToCopy;

  /// Quick Connect polling failure message
  ///
  /// In en, this message translates to:
  /// **'Quick Connect connection lost. Please try again.'**
  String get loginQuickConnectLost;

  /// Status text while discovering Jellyfin servers on LAN
  ///
  /// In en, this message translates to:
  /// **'Scanning local network…'**
  String get loginDiscoveringServers;

  /// Heading for discovered Jellyfin servers on LAN
  ///
  /// In en, this message translates to:
  /// **'Servers on your network'**
  String get loginDiscoveredServers;

  /// Tooltip for button to re-run LAN server discovery
  ///
  /// In en, this message translates to:
  /// **'Rescan network'**
  String get loginRescanServers;

  /// Quick Connect initiation failure
  ///
  /// In en, this message translates to:
  /// **'Could not start Quick Connect: {error}'**
  String loginQuickConnectStartFailed(String error);

  /// Button to return from Quick Connect to password login
  ///
  /// In en, this message translates to:
  /// **'Use password instead'**
  String get loginUsePasswordInstead;

  /// Cast picker sheet title
  ///
  /// In en, this message translates to:
  /// **'Cast to device'**
  String get castToDevice;

  /// Cast sheet lyrics toggle button
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get castLyricsToggle;

  /// Cast sheet refresh/scan tooltip
  ///
  /// In en, this message translates to:
  /// **'Scan for devices'**
  String get castScanTooltip;

  /// Cast connected device subtitle with model
  ///
  /// In en, this message translates to:
  /// **'{model} • Connected'**
  String castConnectedModel(String model);

  /// Cast disconnect button
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get castDisconnect;

  /// Empty state while scanning for Cast devices
  ///
  /// In en, this message translates to:
  /// **'Searching for Cast devices...'**
  String get castSearching;

  /// Empty state when connected and no other Cast devices found
  ///
  /// In en, this message translates to:
  /// **'No other Cast devices found.'**
  String get castNoOtherDevices;

  /// Empty state when no Cast devices found
  ///
  /// In en, this message translates to:
  /// **'No Cast devices found on this Wi-Fi network.'**
  String get castNoDevicesFound;

  /// iOS AirPlay option title
  ///
  /// In en, this message translates to:
  /// **'AirPlay / Audio Output'**
  String get castAirPlayTitle;

  /// iOS AirPlay option subtitle
  ///
  /// In en, this message translates to:
  /// **'Stream to AirPlay or Bluetooth devices'**
  String get castAirPlaySubtitle;

  /// Cast button tooltip in player
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get castTooltip;

  /// Minimize player tooltip
  ///
  /// In en, this message translates to:
  /// **'Minimize'**
  String get playerMinimize;

  /// Expand mini-player semantics label
  ///
  /// In en, this message translates to:
  /// **'Expand player'**
  String get playerExpand;

  /// Mini-player semantics label
  ///
  /// In en, this message translates to:
  /// **'Now playing: {title} by {artist}'**
  String playerNowPlayingSemantics(String title, String artist);

  /// Add to playlist action/tooltip
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get playerAddToPlaylist;

  /// Dislike icon button tooltip in player
  ///
  /// In en, this message translates to:
  /// **'Dislike (exclude from auto-mixes)'**
  String get playerDislikeTooltip;

  /// Toast when track is disliked
  ///
  /// In en, this message translates to:
  /// **'Excluded from auto-mixes'**
  String get playerExcludedFromAutoMixes;

  /// Toast when track dislike is removed
  ///
  /// In en, this message translates to:
  /// **'Removed dislike'**
  String get playerRemovedDislike;

  /// Dislikes action/scope label
  ///
  /// In en, this message translates to:
  /// **'Dislikes'**
  String get playerDislikesLabel;

  /// Favorite icon tooltip / menu label
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get playerFavorite;

  /// Toast when favorited
  ///
  /// In en, this message translates to:
  /// **'Added to Favorites'**
  String get playerAddedToFavorites;

  /// Toast when unfavorited
  ///
  /// In en, this message translates to:
  /// **'Removed from Favorites'**
  String get playerRemovedFromFavorites;

  /// Manual skip ad pill label
  ///
  /// In en, this message translates to:
  /// **'Skip Ad'**
  String get playerSkipAd;

  /// Toast when ad was auto-skipped
  ///
  /// In en, this message translates to:
  /// **'Skipped ad'**
  String get playerSkippedAd;

  /// Remove episode from Inbox
  ///
  /// In en, this message translates to:
  /// **'Remove from Inbox'**
  String get playerRemoveFromInbox;

  /// Add episode to Inbox
  ///
  /// In en, this message translates to:
  /// **'Add to Inbox'**
  String get playerAddToInbox;

  /// Shuffle enabled tooltip
  ///
  /// In en, this message translates to:
  /// **'Shuffle on'**
  String get playerShuffleOn;

  /// Shuffle disabled tooltip
  ///
  /// In en, this message translates to:
  /// **'Shuffle off'**
  String get playerShuffleOff;

  /// Previous track tooltip
  ///
  /// In en, this message translates to:
  /// **'Previous track'**
  String get playerPreviousTrack;

  /// Next track tooltip
  ///
  /// In en, this message translates to:
  /// **'Next track'**
  String get playerNextTrack;

  /// Repeat one tooltip
  ///
  /// In en, this message translates to:
  /// **'Repeat one'**
  String get playerRepeatOne;

  /// Repeat all tooltip
  ///
  /// In en, this message translates to:
  /// **'Repeat all'**
  String get playerRepeatAll;

  /// Repeat off tooltip
  ///
  /// In en, this message translates to:
  /// **'Repeat off'**
  String get playerRepeatOff;

  /// Rewind 10 seconds tooltip
  ///
  /// In en, this message translates to:
  /// **'Back 10 seconds'**
  String get playerBack10Seconds;

  /// Forward 30 seconds tooltip
  ///
  /// In en, this message translates to:
  /// **'Forward 30 seconds'**
  String get playerForward30Seconds;

  /// Sleep timer tooltip and sheet title
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer'**
  String get playerSleepTimer;

  /// Sleep timer end of track option
  ///
  /// In en, this message translates to:
  /// **'End of current track / chapter'**
  String get playerSleepEndOfTrack;

  /// Sleep timer duration option
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String playerSleepMinutes(int minutes);

  /// Cancel sleep timer option
  ///
  /// In en, this message translates to:
  /// **'Cancel timer'**
  String get playerSleepCancelTimer;

  /// Short sleep pill button label
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get playerSleepShort;

  /// Short label when sleep timer is set to end of track
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get playerSleepEndShort;

  /// Short remaining minutes label for sleep timer
  ///
  /// In en, this message translates to:
  /// **'{minutes}m'**
  String playerSleepMinutesShort(int minutes);

  /// Playback speed sheet title
  ///
  /// In en, this message translates to:
  /// **'Playback Speed'**
  String get playerPlaybackSpeed;

  /// Semantics label for speed preset
  ///
  /// In en, this message translates to:
  /// **'{speed}x speed'**
  String playerSpeedPresetSemantics(String speed);

  /// Long-form player INFO tab
  ///
  /// In en, this message translates to:
  /// **'INFO'**
  String get playerTabInfo;

  /// Long-form player CHAPTERS tab
  ///
  /// In en, this message translates to:
  /// **'CHAPTERS'**
  String get playerTabChapters;

  /// Long-form player MARKS tab
  ///
  /// In en, this message translates to:
  /// **'MARKS'**
  String get playerTabMarks;

  /// Music player DETAILS tab
  ///
  /// In en, this message translates to:
  /// **'DETAILS'**
  String get playerTabDetails;

  /// Music player QUEUE tab
  ///
  /// In en, this message translates to:
  /// **'QUEUE'**
  String get playerTabQueue;

  /// Music player LYRICS tab
  ///
  /// In en, this message translates to:
  /// **'LYRICS'**
  String get playerTabLyrics;

  /// Expand player drawer semantics label
  ///
  /// In en, this message translates to:
  /// **'Expand drawer'**
  String get playerExpandDrawer;

  /// Collapse player drawer semantics label
  ///
  /// In en, this message translates to:
  /// **'Collapse drawer'**
  String get playerCollapseDrawer;

  /// Analyze podcast episode for ads button
  ///
  /// In en, this message translates to:
  /// **'Analyze for Ads'**
  String get playerAnalyzeForAds;

  /// Analyzing podcast episode in-progress button label
  ///
  /// In en, this message translates to:
  /// **'Analyzing for Ads...'**
  String get playerAnalyzingForAds;

  /// Toast while analyzing episode
  ///
  /// In en, this message translates to:
  /// **'Analyzing episode for ads...'**
  String get playerAnalyzingEpisodeToast;

  /// Dialog title for ad analysis diagnostic text
  ///
  /// In en, this message translates to:
  /// **'Ad Analysis Diagnostics'**
  String get playerAdAnalysisDiagnostics;

  /// Button to mark last 45s as ad
  ///
  /// In en, this message translates to:
  /// **'Mark as Ad (-45s)'**
  String get playerMarkAsAd;

  /// Toast after marking ad window
  ///
  /// In en, this message translates to:
  /// **'Marked last 45s as ad'**
  String get playerMarkedAsAdToast;

  /// Suggested next long-form badge
  ///
  /// In en, this message translates to:
  /// **'UP NEXT'**
  String get playerUpNextBadge;

  /// Finished long-form badge
  ///
  /// In en, this message translates to:
  /// **'FINISHED'**
  String get playerFinishedBadge;

  /// Dismiss suggested next overlay
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get playerDismiss;

  /// Play next button label
  ///
  /// In en, this message translates to:
  /// **'Play Next'**
  String get playerPlayNext;

  /// Bookmarks panel header with count
  ///
  /// In en, this message translates to:
  /// **'Bookmarks ({count})'**
  String bookmarksCountHeader(int count);

  /// Default note for timestamped bookmark
  ///
  /// In en, this message translates to:
  /// **'At {timestamp}'**
  String bookmarkAtTimestamp(String timestamp);

  /// Empty bookmarks panel message
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet. Tap Add to save your spot.'**
  String get bookmarksEmpty;

  /// Fallback bookmark note
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get bookmarkDefaultNote;

  /// Delete bookmark tooltip
  ///
  /// In en, this message translates to:
  /// **'Delete bookmark'**
  String get bookmarkDeleteTooltip;

  /// Semantics label for chapter or transcript cue seek
  ///
  /// In en, this message translates to:
  /// **'Seek to {timestamp}'**
  String chaptersSeekTo(String timestamp);

  /// Empty chapters state for audiobook
  ///
  /// In en, this message translates to:
  /// **'No embedded chapters found for this audiobook.'**
  String get chaptersNoneAudiobook;

  /// Empty chapters/transcript state for podcast
  ///
  /// In en, this message translates to:
  /// **'No chapters or transcript available for this episode.'**
  String get chaptersNonePodcast;

  /// Fallback when podcast episode has no show notes
  ///
  /// In en, this message translates to:
  /// **'No show notes available for this episode.'**
  String get infoNoShowNotes;

  /// Show notes heading
  ///
  /// In en, this message translates to:
  /// **'Show Notes'**
  String get infoShowNotesHeading;

  /// Book metadata row label
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get infoBookLabel;

  /// Author metadata row label
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get infoAuthorLabel;

  /// Narrators metadata row label
  ///
  /// In en, this message translates to:
  /// **'Narrators'**
  String get infoNarratorsLabel;

  /// Publisher metadata row label
  ///
  /// In en, this message translates to:
  /// **'Publisher'**
  String get infoPublisherLabel;

  /// Year metadata row label
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get infoYearLabel;

  /// Language metadata row label
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get infoLanguageLabel;

  /// Duration metadata row label
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get infoDurationLabel;

  /// Size metadata row label
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get infoSizeLabel;

  /// Description heading
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get infoDescriptionHeading;

  /// Error state in lyrics panel
  ///
  /// In en, this message translates to:
  /// **'Lyrics unavailable'**
  String get lyricsUnavailable;

  /// Empty lyrics state
  ///
  /// In en, this message translates to:
  /// **'No lyrics found for this track'**
  String get lyricsNoneFound;

  /// Lyrics source caption
  ///
  /// In en, this message translates to:
  /// **'Source: {source}'**
  String lyricsSource(String source);

  /// Lyrics source caption when synced
  ///
  /// In en, this message translates to:
  /// **'Source: {source} • Tap line to seek'**
  String lyricsSourceSynced(String source);

  /// Semantics label for tappable lyric line
  ///
  /// In en, this message translates to:
  /// **'Seek to lyric: {line}'**
  String lyricsSeekSemantics(String line);

  /// Hi-Res Lossless quality tier
  ///
  /// In en, this message translates to:
  /// **'Hi-Res Lossless'**
  String get detailsQualityHiResLossless;

  /// Lossless quality tier
  ///
  /// In en, this message translates to:
  /// **'Lossless'**
  String get detailsQualityLossless;

  /// Lossy quality tier
  ///
  /// In en, this message translates to:
  /// **'Lossy'**
  String get detailsQualityLossy;

  /// Delivery badge for transcoded cast
  ///
  /// In en, this message translates to:
  /// **'Cast • Transcode'**
  String get detailsDeliveryCastTranscode;

  /// Delivery badge for direct play cast
  ///
  /// In en, this message translates to:
  /// **'Cast • Direct Play'**
  String get detailsDeliveryCastDirectPlay;

  /// Delivery badge for downloaded track
  ///
  /// In en, this message translates to:
  /// **'Local File'**
  String get detailsDeliveryLocalFile;

  /// Delivery badge for transcoded stream
  ///
  /// In en, this message translates to:
  /// **'Transcode'**
  String get detailsDeliveryTranscode;

  /// Delivery badge for direct play stream
  ///
  /// In en, this message translates to:
  /// **'Direct Play'**
  String get detailsDeliveryDirectPlay;

  /// Delivery badge for podcast RSS stream
  ///
  /// In en, this message translates to:
  /// **'RSS Stream'**
  String get detailsDeliveryRssStream;

  /// Delivery badge for 30s preview
  ///
  /// In en, this message translates to:
  /// **'30s Preview'**
  String get detailsDeliveryPreview30s;

  /// Playback mode for transcoded cast
  ///
  /// In en, this message translates to:
  /// **'Cast (Transcode)'**
  String get detailsPlaybackCastTranscode;

  /// Playback mode for direct play cast
  ///
  /// In en, this message translates to:
  /// **'Cast (Direct Play)'**
  String get detailsPlaybackCastDirectPlay;

  /// Playback mode for smart download
  ///
  /// In en, this message translates to:
  /// **'Local File (Smart Download)'**
  String get detailsPlaybackLocalSmart;

  /// Playback mode for manual download
  ///
  /// In en, this message translates to:
  /// **'Local File (Downloaded)'**
  String get detailsPlaybackLocalDownloaded;

  /// Playback mode for original direct play
  ///
  /// In en, this message translates to:
  /// **'Direct Play (Original)'**
  String get detailsPlaybackDirectOriginal;

  /// Playback mode for transcoded stream
  ///
  /// In en, this message translates to:
  /// **'Transcode ({quality})'**
  String detailsPlaybackTranscodeQuality(String quality);

  /// Playback mode for podcast RSS stream
  ///
  /// In en, this message translates to:
  /// **'Direct Stream (RSS)'**
  String get detailsPlaybackDirectRss;

  /// Quality summary suffix when transcoding
  ///
  /// In en, this message translates to:
  /// **'{detail} (Transcoding)'**
  String detailsQualityTranscoding(String detail);

  /// Track title metadata label
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get detailsTitleLabel;

  /// Track artist metadata label
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get detailsArtistLabel;

  /// Track album metadata label
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get detailsAlbumLabel;

  /// Playback mode metadata label
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get detailsPlaybackLabel;

  /// ReplayGain metadata label
  ///
  /// In en, this message translates to:
  /// **'ReplayGain'**
  String get detailsReplayGainLabel;

  /// Quality metadata label
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get detailsQualityLabel;

  /// Genres metadata label
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get detailsGenresLabel;

  /// Track number metadata label
  ///
  /// In en, this message translates to:
  /// **'Track'**
  String get detailsTrackLabel;

  /// Disc and track number value
  ///
  /// In en, this message translates to:
  /// **'Disc {disc} • #{track}'**
  String detailsDiscTrack(int disc, int track);

  /// Codec metadata label
  ///
  /// In en, this message translates to:
  /// **'Codec'**
  String get detailsCodecLabel;

  /// Container metadata label
  ///
  /// In en, this message translates to:
  /// **'Container'**
  String get detailsContainerLabel;

  /// Bitrate metadata label
  ///
  /// In en, this message translates to:
  /// **'Bitrate'**
  String get detailsBitrateLabel;

  /// Sample rate metadata label
  ///
  /// In en, this message translates to:
  /// **'Sample Rate'**
  String get detailsSampleRateLabel;

  /// Bit depth metadata label
  ///
  /// In en, this message translates to:
  /// **'Bit Depth'**
  String get detailsBitDepthLabel;

  /// Audio channels metadata label
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get detailsChannelsLabel;

  /// File size metadata label
  ///
  /// In en, this message translates to:
  /// **'File Size'**
  String get detailsFileSizeLabel;

  /// Play count metadata label
  ///
  /// In en, this message translates to:
  /// **'Plays'**
  String get detailsPlaysLabel;

  /// Semantics label for tappable artist/album field in details panel
  ///
  /// In en, this message translates to:
  /// **'Open {label}: {value}'**
  String detailsOpenFieldSemantics(String label, String value);

  /// ReplayGain formatted value
  ///
  /// In en, this message translates to:
  /// **'{gain} dB ({state})'**
  String detailsReplayGainValue(String gain, String state);

  /// ReplayGain active state
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get detailsActiveState;

  /// ReplayGain off state
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get detailsOffState;

  /// Dialog title for saving queue as playlist
  ///
  /// In en, this message translates to:
  /// **'Save Queue as Playlist'**
  String get queueSaveAsPlaylistTitle;

  /// Playlist name input hint/label
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get playlistNameHint;

  /// Snackbar after saving queue as playlist
  ///
  /// In en, this message translates to:
  /// **'Saved playlist \"{name}\"'**
  String queueSavedPlaylist(String name);

  /// Snackbar after queuing playlist creation offline
  ///
  /// In en, this message translates to:
  /// **'Saved offline — will create \"{name}\" when connected'**
  String queueSavedPlaylistOffline(String name);

  /// Error snackbar when saving queue as playlist fails
  ///
  /// In en, this message translates to:
  /// **'Could not save playlist: {error}'**
  String queueCouldNotSavePlaylist(String error);

  /// Snackbar when recreating radio returns empty
  ///
  /// In en, this message translates to:
  /// **'No radio tracks available'**
  String get queueNoRadioTracks;

  /// Snackbar when queue is recreated from radio
  ///
  /// In en, this message translates to:
  /// **'Recreated queue from radio'**
  String get queueRecreatedRadio;

  /// Empty queue message
  ///
  /// In en, this message translates to:
  /// **'Queue is empty'**
  String get queueEmpty;

  /// Recreate radio pill label
  ///
  /// In en, this message translates to:
  /// **'Recreate'**
  String get queueRecreateButton;

  /// Snackbar when queue reorder fails
  ///
  /// In en, this message translates to:
  /// **'Could not reorder queue'**
  String get queueCouldNotReorder;

  /// Play next action / swipe label
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get playNextLabel;

  /// Toast when track is queued next
  ///
  /// In en, this message translates to:
  /// **'Playing \"{title}\" next'**
  String playingTrackNext(String title);

  /// Add to queue action / swipe label
  ///
  /// In en, this message translates to:
  /// **'Add to queue'**
  String get addToQueueLabel;

  /// Toast when track is added to queue
  ///
  /// In en, this message translates to:
  /// **'Added \"{title}\" to queue'**
  String addedTrackToQueue(String title);

  /// Cancel download tooltip
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get downloadCancelTooltip;

  /// Tooltip for smart-downloaded item
  ///
  /// In en, this message translates to:
  /// **'Smart download · tap to keep permanently'**
  String get downloadSmartKeepTooltip;

  /// Remove download tooltip/label
  ///
  /// In en, this message translates to:
  /// **'Remove download'**
  String get downloadRemoveTooltip;

  /// Download action/tooltip
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get downloadAction;

  /// Download all tracks tooltip
  ///
  /// In en, this message translates to:
  /// **'Download all'**
  String get downloadAllTooltip;

  /// Download audiobook tooltip
  ///
  /// In en, this message translates to:
  /// **'Download book'**
  String get downloadBookTooltip;

  /// Download playlist tooltip
  ///
  /// In en, this message translates to:
  /// **'Download playlist'**
  String get downloadPlaylistTooltip;

  /// Download podcast episode tooltip
  ///
  /// In en, this message translates to:
  /// **'Download episode'**
  String get downloadEpisodeTooltip;

  /// Downloaded state label/tooltip
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get downloadedLabel;

  /// Toast when download is cancelled
  ///
  /// In en, this message translates to:
  /// **'Download cancelled'**
  String get downloadCancelledToast;

  /// Toast when smart download is promoted to manual
  ///
  /// In en, this message translates to:
  /// **'Kept as permanent download'**
  String get downloadKeptPermanentToast;

  /// Menu label to promote smart download
  ///
  /// In en, this message translates to:
  /// **'Keep permanently'**
  String get downloadKeepPermanently;

  /// Toast when batch downloading tracks
  ///
  /// In en, this message translates to:
  /// **'Downloading {count} tracks...'**
  String downloadingTracksCount(int count);

  /// Snackbar when downloading audiobook
  ///
  /// In en, this message translates to:
  /// **'Downloading \"{title}\"...'**
  String downloadingBookToast(String title);

  /// Semantics label for full-screen artwork backdrop
  ///
  /// In en, this message translates to:
  /// **'Close full-screen artwork'**
  String get artworkCloseFullScreenSemantics;

  /// New playlist title
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get playlistNew;

  /// New Playlist dialog/sheet title
  ///
  /// In en, this message translates to:
  /// **'New Playlist'**
  String get playlistNewTitleCase;

  /// Snackbar after adding track to playlist
  ///
  /// In en, this message translates to:
  /// **'Added to \"{name}\"'**
  String playlistAddedTo(String name);

  /// Snackbar after creating playlist offline
  ///
  /// In en, this message translates to:
  /// **'Saved offline — will sync \"{name}\" when connected'**
  String playlistSavedOfflineSync(String name);

  /// Snackbar after adding to playlist offline
  ///
  /// In en, this message translates to:
  /// **'Saved offline — will add to \"{name}\" when connected'**
  String playlistSavedOfflineAdd(String name);

  /// Error snackbar when playlist creation fails
  ///
  /// In en, this message translates to:
  /// **'Could not create playlist: {error}'**
  String playlistCouldNotCreate(String error);

  /// Error text when loading playlists fails
  ///
  /// In en, this message translates to:
  /// **'Could not load playlists: {error}'**
  String playlistCouldNotLoad(String error);

  /// Error snackbar when adding track to playlist fails
  ///
  /// In en, this message translates to:
  /// **'Could not add to playlist: {error}'**
  String playlistCouldNotAdd(String error);

  /// Track count subtitle for playlist
  ///
  /// In en, this message translates to:
  /// **'{count} tracks'**
  String playlistTrackCount(int count);

  /// Toast when playlist created
  ///
  /// In en, this message translates to:
  /// **'Created playlist \"{name}\"'**
  String playlistCreatedToast(String name);

  /// Media request dialog title
  ///
  /// In en, this message translates to:
  /// **'Request \"{title}\"'**
  String requestDialogTitle(String title);

  /// Media request note input hint
  ///
  /// In en, this message translates to:
  /// **'Optional note (edition, narrator, format...)'**
  String get requestNoteHint;

  /// Toast when request is submitted
  ///
  /// In en, this message translates to:
  /// **'Requested \"{title}\"'**
  String requestAddedToast(String title);

  /// Toast when request is removed
  ///
  /// In en, this message translates to:
  /// **'Removed request for \"{title}\"'**
  String requestRemovedToast(String title);

  /// Toast when request fails
  ///
  /// In en, this message translates to:
  /// **'Request failed: {error}'**
  String requestFailedToast(String error);

  /// Snackbar when AudioMuse radio starts
  ///
  /// In en, this message translates to:
  /// **'Started radio • AudioMuse-AI'**
  String get radioStartedAudioMuse;

  /// Snackbar when radio starts
  ///
  /// In en, this message translates to:
  /// **'Started radio'**
  String get radioStarted;

  /// Play podcast episode button
  ///
  /// In en, this message translates to:
  /// **'Play Episode'**
  String get episodePlay;

  /// Remove recommendation exclusion
  ///
  /// In en, this message translates to:
  /// **'Allow in suggestions'**
  String get menuAllowInSuggestions;

  /// Exclude item from suggestions
  ///
  /// In en, this message translates to:
  /// **'Don\'t suggest'**
  String get menuDontSuggest;

  /// Snackbar when updating recommendation exclusions fails
  ///
  /// In en, this message translates to:
  /// **'Could not update recommendations. Check your connection and try again.'**
  String get menuCouldNotUpdateRecommendations;

  /// Toast when no tracks were added to queue
  ///
  /// In en, this message translates to:
  /// **'No tracks added to queue'**
  String get menuQueueNoTracksAdded;

  /// Toast when trying to queue music during audiobook/podcast playback
  ///
  /// In en, this message translates to:
  /// **'Queue actions are unavailable during spoken-word playback'**
  String get menuQueueUnavailableSpokenWord;

  /// Toast when added to play next
  ///
  /// In en, this message translates to:
  /// **'Added to Play next'**
  String get menuAddedToPlayNext;

  /// Toast when added to queue
  ///
  /// In en, this message translates to:
  /// **'Added to queue'**
  String get menuAddedToQueue;

  /// Toast when adding tracks to queue fails
  ///
  /// In en, this message translates to:
  /// **'Could not add tracks to queue'**
  String get menuQueueCouldNotAdd;

  /// Toast when starting radio fails
  ///
  /// In en, this message translates to:
  /// **'Could not start radio'**
  String get menuCouldNotStartRadio;

  /// Context menu Start radio item
  ///
  /// In en, this message translates to:
  /// **'Start radio'**
  String get menuStartRadio;

  /// Context menu Remove from playlist item
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist'**
  String get menuRemoveFromPlaylist;

  /// Context menu Remove from Favorites item
  ///
  /// In en, this message translates to:
  /// **'Remove from Favorites'**
  String get menuRemoveFromFavorites;

  /// Toast when mutation queued offline
  ///
  /// In en, this message translates to:
  /// **'Saved offline — will sync when connected'**
  String get menuSavedOfflineSyncWhenConnected;

  /// Remove dislike action/tooltip
  ///
  /// In en, this message translates to:
  /// **'Remove dislike'**
  String get menuRemoveDislike;

  /// Dislike menu title
  ///
  /// In en, this message translates to:
  /// **'Dislike'**
  String get menuDislike;

  /// Subtitle for removing dislike
  ///
  /// In en, this message translates to:
  /// **'Restore in recommendations'**
  String get menuRestoreInRecommendations;

  /// Subtitle for disliking track
  ///
  /// In en, this message translates to:
  /// **'Hides from mixes & recommendations'**
  String get menuHidesFromMixes;

  /// Context menu Edit playlist
  ///
  /// In en, this message translates to:
  /// **'Edit playlist'**
  String get menuEditPlaylist;

  /// Menu label when artist is favorited
  ///
  /// In en, this message translates to:
  /// **'Favorited Artist'**
  String get menuFavoritedArtist;

  /// Menu label to favorite artist
  ///
  /// In en, this message translates to:
  /// **'Favorite Artist'**
  String get menuFavoriteArtist;

  /// Subtitle for external artist favorite toggle
  ///
  /// In en, this message translates to:
  /// **'No music in library · feeds New Releases'**
  String get menuArtistExternalSubtitle;

  /// Subtitle for Jellyfin artist favorite toggle
  ///
  /// In en, this message translates to:
  /// **'Synced with Jellyfin · feeds New Releases'**
  String get menuArtistJellyfinSubtitle;

  /// Refresh mix menu/tooltip label
  ///
  /// In en, this message translates to:
  /// **'Refresh mix'**
  String get menuRefreshMix;

  /// Why this mix menu/tooltip label
  ///
  /// In en, this message translates to:
  /// **'Why this mix?'**
  String get menuWhyThisMix;

  /// Remove whole-item bookmark
  ///
  /// In en, this message translates to:
  /// **'Remove bookmark'**
  String get menuRemoveBookmark;

  /// Add whole-item bookmark
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get menuBookmark;

  /// Mark item as unplayed
  ///
  /// In en, this message translates to:
  /// **'Mark as unplayed'**
  String get menuMarkAsUnplayed;

  /// Mark item as played
  ///
  /// In en, this message translates to:
  /// **'Mark as played'**
  String get menuMarkAsPlayed;

  /// Download latest podcast episode menu item
  ///
  /// In en, this message translates to:
  /// **'Download latest episode'**
  String get menuDownloadLatestEpisode;

  /// Unsubscribe from podcast
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe'**
  String get menuUnsubscribe;

  /// Subscribe to podcast
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get menuSubscribe;

  /// Subscribed button label
  ///
  /// In en, this message translates to:
  /// **'Subscribed'**
  String get menuSubscribed;

  /// Remove episode from inbox (lowercase)
  ///
  /// In en, this message translates to:
  /// **'Remove from inbox'**
  String get menuRemoveFromInbox;

  /// Add episode to inbox (lowercase)
  ///
  /// In en, this message translates to:
  /// **'Add to inbox'**
  String get menuAddToInbox;

  /// Navigate to album
  ///
  /// In en, this message translates to:
  /// **'Go to album'**
  String get menuGoToAlbum;

  /// Navigate to artist
  ///
  /// In en, this message translates to:
  /// **'Go to artist'**
  String get menuGoToArtist;

  /// Navigate to author
  ///
  /// In en, this message translates to:
  /// **'Go to author'**
  String get menuGoToAuthor;

  /// Navigate to podcast
  ///
  /// In en, this message translates to:
  /// **'Go to podcast'**
  String get menuGoToPodcast;

  /// Share podcast RSS link
  ///
  /// In en, this message translates to:
  /// **'Share RSS link'**
  String get menuShareRssLink;

  /// Open in external app menu item
  ///
  /// In en, this message translates to:
  /// **'Open in...'**
  String get menuOpenInEllipsis;

  /// View details menu item
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get menuViewDetails;

  /// Unpin tooltip
  ///
  /// In en, this message translates to:
  /// **'Unpin from For You'**
  String get menuUnpinFromForYou;

  /// Pin tooltip
  ///
  /// In en, this message translates to:
  /// **'Pin to For You'**
  String get menuPinToForYou;

  /// Undo label when removing episode from inbox
  ///
  /// In en, this message translates to:
  /// **'Removed from inbox'**
  String get tileRemovedFromInbox;

  /// Played state / swipe label
  ///
  /// In en, this message translates to:
  /// **'Played'**
  String get tilePlayed;

  /// Unplayed state / swipe label
  ///
  /// In en, this message translates to:
  /// **'Unplayed'**
  String get tileUnplayed;

  /// Tooltip showing number of ads blocked in podcast episode
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 ad blocked} other{{count} ads blocked}}'**
  String tileAdsBlocked(int count);

  /// Tooltip when episode was analyzed and 0 ads found
  ///
  /// In en, this message translates to:
  /// **'Checked for ads'**
  String get tileCheckedForAds;

  /// Dislikes screen title
  ///
  /// In en, this message translates to:
  /// **'My dislikes'**
  String get dislikesScreenTitle;

  /// Empty state on Dislikes screen
  ///
  /// In en, this message translates to:
  /// **'No disliked songs yet.\nTap thumbs down on any song in the player to exclude it from auto-generated mixes.'**
  String get dislikesEmptyScreen;

  /// Fallback track title when track metadata isn't resolved
  ///
  /// In en, this message translates to:
  /// **'Track ({id})'**
  String trackFallbackTitle(String id);

  /// Refresh history tooltip
  ///
  /// In en, this message translates to:
  /// **'Refresh history'**
  String get historyRefreshTooltip;

  /// History load error
  ///
  /// In en, this message translates to:
  /// **'Could not load history: {error}'**
  String historyLoadError(String error);

  /// Empty history state
  ///
  /// In en, this message translates to:
  /// **'No playback history yet.'**
  String get historyEmpty;

  /// App Logs screen title
  ///
  /// In en, this message translates to:
  /// **'App Logs'**
  String get logsTitle;

  /// Snackbar when logs copied
  ///
  /// In en, this message translates to:
  /// **'Copied logs to clipboard'**
  String get logsCopied;

  /// Snackbar when logs saved to file
  ///
  /// In en, this message translates to:
  /// **'Saved logs to {path}'**
  String logsSavedTo(String path);

  /// Snackbar when saving logs fails
  ///
  /// In en, this message translates to:
  /// **'Failed to save logs: {error}'**
  String logsSaveFailed(String error);

  /// Share sheet subject for logs
  ///
  /// In en, this message translates to:
  /// **'Janthina App Logs'**
  String get logsShareSubject;

  /// Snackbar when sharing logs fails
  ///
  /// In en, this message translates to:
  /// **'Failed to share logs: {error}'**
  String logsShareFailed(String error);

  /// Snackbar when logs cleared
  ///
  /// In en, this message translates to:
  /// **'Logs cleared'**
  String get logsCleared;

  /// Save log file tooltip
  ///
  /// In en, this message translates to:
  /// **'Save log file'**
  String get logsSaveTooltip;

  /// Clear logs tooltip
  ///
  /// In en, this message translates to:
  /// **'Clear logs'**
  String get logsClearTooltip;

  /// Jump to bottom FAB tooltip
  ///
  /// In en, this message translates to:
  /// **'Jump to bottom'**
  String get logsJumpToBottomTooltip;

  /// Logs filter search hint
  ///
  /// In en, this message translates to:
  /// **'Filter logs…'**
  String get logsFilterHint;

  /// Clear filter icon tooltip
  ///
  /// In en, this message translates to:
  /// **'Clear filter'**
  String get logsClearFilterTooltip;

  /// Logs errors chip
  ///
  /// In en, this message translates to:
  /// **'Errors & Warnings'**
  String get logsCategoryErrors;

  /// Logs cast chip
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get logsCategoryCast;

  /// Logs playback chip
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get logsCategoryPlayback;

  /// Empty logs state
  ///
  /// In en, this message translates to:
  /// **'No log entries'**
  String get logsEmpty;

  /// Media Requests screen title
  ///
  /// In en, this message translates to:
  /// **'Media Requests'**
  String get requestsTitle;

  /// New Request dialog title
  ///
  /// In en, this message translates to:
  /// **'New Request'**
  String get requestsNew;

  /// Edit Request dialog title
  ///
  /// In en, this message translates to:
  /// **'Edit Request'**
  String get requestsEdit;

  /// Required title field label
  ///
  /// In en, this message translates to:
  /// **'Title *'**
  String get requestsTitleRequired;

  /// Artist field label
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get requestsArtistLabel;

  /// Album field label
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get requestsAlbumLabel;

  /// Notes field label
  ///
  /// In en, this message translates to:
  /// **'Notes (edition, quality, etc.)'**
  String get requestsNotesLabel;

  /// Refresh requests tooltip
  ///
  /// In en, this message translates to:
  /// **'Refresh requests'**
  String get requestsRefreshTooltip;

  /// Pending request status
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get requestsPending;

  /// Fulfilled request status
  ///
  /// In en, this message translates to:
  /// **'Fulfilled'**
  String get requestsFulfilled;

  /// Approved request status
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get requestsApproved;

  /// Available request status
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get requestsAvailable;

  /// Error loading requests
  ///
  /// In en, this message translates to:
  /// **'Error loading requests: {error}'**
  String requestsLoadError(String error);

  /// Empty requests screen message
  ///
  /// In en, this message translates to:
  /// **'No requests yet.\nTap + Request or request unowned music in Search.'**
  String get requestsEmptyAll;

  /// Empty filtered requests message
  ///
  /// In en, this message translates to:
  /// **'No {filter} requests.'**
  String requestsEmptyFiltered(String filter);

  /// Snackbar after syncing local library cache
  ///
  /// In en, this message translates to:
  /// **'Library cache synced!'**
  String get settingsLibraryCacheSynced;

  /// Snackbar when library cache sync fails
  ///
  /// In en, this message translates to:
  /// **'Sync failed: {error}'**
  String settingsSyncFailed(String error);

  /// Device-local settings badge
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get settingsBadgeThisDevice;

  /// Synced settings badge
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get settingsBadgeSynced;

  /// Mixed device-local and synced settings badge
  ///
  /// In en, this message translates to:
  /// **'Mixed'**
  String get settingsBadgeMixed;

  /// Appearance settings title
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// Appearance subtitle suffix when Material You is on
  ///
  /// In en, this message translates to:
  /// **' • Material You'**
  String get settingsMaterialYouSuffix;

  /// Appearance subtitle suffix when using Janthina Brand theme
  ///
  /// In en, this message translates to:
  /// **' • Janthina Brand'**
  String get settingsBrandThemeSuffix;

  /// Content & Libraries settings title
  ///
  /// In en, this message translates to:
  /// **'Content & Libraries'**
  String get settingsContentLibraries;

  /// Audio & Streaming settings title
  ///
  /// In en, this message translates to:
  /// **'Audio & Streaming'**
  String get settingsAudioStreaming;

  /// Audio & Streaming summary subtitle
  ///
  /// In en, this message translates to:
  /// **'{quality} • ReplayGain {replayGainState}'**
  String settingsAudioSubtitle(String quality, String replayGainState);

  /// Lowercase on state
  ///
  /// In en, this message translates to:
  /// **'on'**
  String get settingsStateOn;

  /// Lowercase off state
  ///
  /// In en, this message translates to:
  /// **'off'**
  String get settingsStateOff;

  /// Downloads & Offline settings title
  ///
  /// In en, this message translates to:
  /// **'Downloads & Offline'**
  String get settingsDownloadsOffline;

  /// Downloads & Offline summary subtitle
  ///
  /// In en, this message translates to:
  /// **'{offlinePrefix}{count, plural, =1{1 file} other{{count} files}} ({size})'**
  String settingsDownloadsSummary(String offlinePrefix, int count, String size);

  /// Offline mode prefix in Downloads summary
  ///
  /// In en, this message translates to:
  /// **'Offline Mode • '**
  String get settingsOfflineModePrefix;

  /// Podcasts & Ad Skipping settings title
  ///
  /// In en, this message translates to:
  /// **'Podcasts & Ad Skipping'**
  String get settingsPodcastsAdSkipping;

  /// Subtitle when podcasts are hidden
  ///
  /// In en, this message translates to:
  /// **'Hidden in Content & Libraries'**
  String get settingsHiddenInContent;

  /// Podcasts summary on Android
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 show} other{{count} shows}} • Ad Skip {adSkipState}'**
  String settingsPodcastsSummaryAndroid(int count, String adSkipState);

  /// Podcast show count
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 show} other{{count} shows}}'**
  String settingsShowsCount(int count);

  /// Privacy & External Lookups settings title
  ///
  /// In en, this message translates to:
  /// **'Privacy & External Lookups'**
  String get settingsPrivacyLookups;

  /// Privacy summary when both external lookups are enabled
  ///
  /// In en, this message translates to:
  /// **'Lyrics & discovery enabled'**
  String get settingsPrivacyBoth;

  /// Privacy summary when all external lookups are disabled
  ///
  /// In en, this message translates to:
  /// **'Self-hosted only'**
  String get settingsPrivacySelfHosted;

  /// Privacy summary when only online lyrics are enabled
  ///
  /// In en, this message translates to:
  /// **'Online lyrics only'**
  String get settingsPrivacyLyricsOnly;

  /// Privacy summary when only music discovery is enabled
  ///
  /// In en, this message translates to:
  /// **'Music discovery only'**
  String get settingsPrivacyDiscoveryOnly;

  /// Companion plugin settings hub title
  ///
  /// In en, this message translates to:
  /// **'Companion Plugin & Recommendations'**
  String get settingsCompanionPluginTitle;

  /// Companion plugin connected subtitle
  ///
  /// In en, this message translates to:
  /// **'v{version} connected'**
  String settingsPluginConnected(String version);

  /// Companion plugin not detected label
  ///
  /// In en, this message translates to:
  /// **'Not detected (optional)'**
  String get settingsPluginNotDetected;

  /// Library Cache settings section
  ///
  /// In en, this message translates to:
  /// **'Library Cache'**
  String get settingsSectionLibraryCache;

  /// Refresh SQLite cache title
  ///
  /// In en, this message translates to:
  /// **'Refresh local SQLite cache'**
  String get settingsRefreshSqliteCache;

  /// Refresh SQLite cache subtitle
  ///
  /// In en, this message translates to:
  /// **'Rebuild local library mirror from Jellyfin'**
  String get settingsRefreshSqliteCacheSubtitle;

  /// About & Support settings section
  ///
  /// In en, this message translates to:
  /// **'About & Support'**
  String get settingsSectionAboutSupport;

  /// About Janthina subtitle
  ///
  /// In en, this message translates to:
  /// **'Open-source Jellyfin music, books & podcasts'**
  String get settingsAboutSubtitle;

  /// Copy companion plugin repo URL title
  ///
  /// In en, this message translates to:
  /// **'Copy Companion Plugin Repo URL'**
  String get settingsCopyPluginRepoUrl;

  /// Snackbar when plugin repo URL is copied
  ///
  /// In en, this message translates to:
  /// **'Plugin repository URL copied'**
  String get settingsPluginRepoCopied;

  /// GitHub source code title
  ///
  /// In en, this message translates to:
  /// **'Source code on GitHub'**
  String get settingsSourceCodeGitHub;

  /// Report issue title
  ///
  /// In en, this message translates to:
  /// **'Report an issue'**
  String get settingsReportIssue;

  /// Report issue subtitle
  ///
  /// In en, this message translates to:
  /// **'Open GitHub Issues'**
  String get settingsOpenGitHubIssues;

  /// App logs settings subtitle
  ///
  /// In en, this message translates to:
  /// **'View, copy, or share diagnostic logs'**
  String get settingsAppLogsSubtitle;

  /// Theme Mode section header
  ///
  /// In en, this message translates to:
  /// **'Theme Mode • This device'**
  String get settingsThemeModeSection;

  /// System theme segment
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystem;

  /// Light theme segment
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// Dark theme segment
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// Material You toggle title
  ///
  /// In en, this message translates to:
  /// **'Material You dynamic colors'**
  String get settingsMaterialYouTitle;

  /// Material You toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'Use Android wallpaper colors instead of Janthina violet & blue'**
  String get settingsMaterialYouSubtitle;

  /// Liquid Glass toggle title
  ///
  /// In en, this message translates to:
  /// **'Liquid Glass'**
  String get settingsLiquidGlassTitle;

  /// Liquid Glass toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'Floating glass navigation, Search island, translucent sheets & controls'**
  String get settingsLiquidGlassSubtitle;

  /// Playback settings section
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get settingsSectionPlayback;

  /// Streaming Quality title
  ///
  /// In en, this message translates to:
  /// **'Streaming Quality'**
  String get settingsStreamingQuality;

  /// Streaming quality subtitle
  ///
  /// In en, this message translates to:
  /// **'{quality} • This device'**
  String settingsStreamingQualitySubtitle(String quality);

  /// ReplayGain toggle title
  ///
  /// In en, this message translates to:
  /// **'ReplayGain Normalization'**
  String get settingsReplayGainTitle;

  /// ReplayGain toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'Balance volume across tracks using Jellyfin gain tags • This device'**
  String get settingsReplayGainSubtitle;

  /// Auto-rewind setting title
  ///
  /// In en, this message translates to:
  /// **'Auto-rewind on resume'**
  String get settingsAutoRewindTitle;

  /// Auto-rewind subtitle when off
  ///
  /// In en, this message translates to:
  /// **'Off • Synced'**
  String get settingsAutoRewindOffSynced;

  /// Auto-rewind subtitle when enabled
  ///
  /// In en, this message translates to:
  /// **'Rewind {seconds}s for Audiobooks & Podcasts • Synced'**
  String settingsAutoRewindSecondsSynced(int seconds);

  /// Seconds option label
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 second} other{{count} seconds}}'**
  String settingsSecondsCount(int count);

  /// Offline Mode title
  ///
  /// In en, this message translates to:
  /// **'Offline Mode'**
  String get settingsOfflineModeTitle;

  /// Offline Mode subtitle
  ///
  /// In en, this message translates to:
  /// **'Downloaded media only — disable network requests'**
  String get settingsOfflineModeSubtitle;

  /// Toast or snackbar shown when a manual network action is blocked in Offline Mode
  ///
  /// In en, this message translates to:
  /// **'Turn off Offline Mode to perform this action.'**
  String get offlineModeActionBlocked;

  /// Smart Downloads toggle title
  ///
  /// In en, this message translates to:
  /// **'Smart Downloads'**
  String get settingsSmartDownloadsTitle;

  /// Smart Downloads toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'Auto-download favorites & quick picks'**
  String get settingsSmartDownloadsSubtitle;

  /// Auto-download inbox episodes title
  ///
  /// In en, this message translates to:
  /// **'Auto-download inbox podcast episodes'**
  String get settingsAutoDownloadInboxTitle;

  /// Auto-download inbox episodes subtitle
  ///
  /// In en, this message translates to:
  /// **'Automatically download all episodes in your podcast inbox'**
  String get settingsAutoDownloadInboxSubtitle;

  /// Run smart downloads button title
  ///
  /// In en, this message translates to:
  /// **'Run smart downloads now'**
  String get settingsRunSmartDownloads;

  /// Run smart downloads active subtitle
  ///
  /// In en, this message translates to:
  /// **'Downloading recommended tracks & podcasts...'**
  String get settingsRunSmartDownloadsRunning;

  /// Run smart downloads idle subtitle
  ///
  /// In en, this message translates to:
  /// **'Cache favorites, quick picks & subscribed podcasts'**
  String get settingsRunSmartDownloadsIdle;

  /// Snackbar after smart downloads complete
  ///
  /// In en, this message translates to:
  /// **'Smart downloads cached {count, plural, =1{1 item} other{{count} items}}'**
  String settingsSmartDownloadsCached(int count);

  /// Snackbar when smart downloads added 0 items
  ///
  /// In en, this message translates to:
  /// **'Smart downloads up to date'**
  String get settingsSmartDownloadsUpToDate;

  /// Snackbar when smart downloads stopped because the storage cap is full
  ///
  /// In en, this message translates to:
  /// **'Storage cap reached ({used} / {cap}) — increase cap to download more'**
  String settingsSmartDownloadsCapReached(String used, String cap);

  /// Storage cap title
  ///
  /// In en, this message translates to:
  /// **'Smart Download Storage Cap'**
  String get settingsStorageCapTitle;

  /// Unlimited storage cap
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get settingsStorageCapUnlimited;

  /// Storage cap subtitle with used size
  ///
  /// In en, this message translates to:
  /// **'{gb} GB ({used} used)'**
  String settingsStorageCapUsed(String gb, String used);

  /// Storage cap option label
  ///
  /// In en, this message translates to:
  /// **'{gb} GB'**
  String settingsStorageCapGb(int gb);

  /// Auto-delete played podcasts title
  ///
  /// In en, this message translates to:
  /// **'Auto-delete played podcasts'**
  String get settingsAutoDeletePlayedTitle;

  /// Auto-delete played podcasts subtitle
  ///
  /// In en, this message translates to:
  /// **'Free space after finishing a downloaded episode • Synced'**
  String get settingsAutoDeletePlayedSubtitle;

  /// Clear all downloads title
  ///
  /// In en, this message translates to:
  /// **'Clear all downloads'**
  String get settingsClearAllDownloads;

  /// Clear all downloads subtitle
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}} • {size}'**
  String settingsClearAllDownloadsSubtitle(int count, String size);

  /// Snackbar when no downloaded files exist
  ///
  /// In en, this message translates to:
  /// **'No downloaded files to clear'**
  String get settingsNoDownloadsToClear;

  /// Confirmation dialog title
  ///
  /// In en, this message translates to:
  /// **'Clear all downloads?'**
  String get settingsClearDownloadsDialogTitle;

  /// Confirmation dialog body
  ///
  /// In en, this message translates to:
  /// **'This will remove {count, plural, =1{1 downloaded file} other{{count} downloaded files}} ({size}) from this device.'**
  String settingsClearDownloadsDialogBody(int count, String size);

  /// Snackbar after clearing downloads
  ///
  /// In en, this message translates to:
  /// **'Cleared downloaded files'**
  String get settingsClearedDownloads;

  /// Smart Podcast Ad Skipping section
  ///
  /// In en, this message translates to:
  /// **'Smart Podcast Ad Skipping'**
  String get settingsSmartAdSkipSection;

  /// Smart Podcast Ad Skipping Android section
  ///
  /// In en, this message translates to:
  /// **'Smart Podcast Ad Skipping (Pixel AI)'**
  String get settingsSmartAdSkipSectionPixel;

  /// iOS ad skip notice title
  ///
  /// In en, this message translates to:
  /// **'Android only for now'**
  String get settingsAndroidOnlyTitle;

  /// iOS ad skip notice subtitle
  ///
  /// In en, this message translates to:
  /// **'On-device podcast ad skipping currently uses Android AICore and local audio fingerprints. iOS support is on the roadmap.'**
  String get settingsAndroidOnlyBody;

  /// Smart ad skip toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'Non-destructively skip intros, recycled ads, and sponsor reads on-device'**
  String get settingsSmartAdSkipSubtitle;

  /// Charging only toggle title
  ///
  /// In en, this message translates to:
  /// **'Analyze only while charging'**
  String get settingsAnalyzeChargingOnlyTitle;

  /// Charging only toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'Run background WorkManager audio analysis when plugged in'**
  String get settingsAnalyzeChargingOnlySubtitle;

  /// Gemini Nano tile title
  ///
  /// In en, this message translates to:
  /// **'Gemini Nano (Android AICore)'**
  String get settingsAiCoreTitle;

  /// AICore available status
  ///
  /// In en, this message translates to:
  /// **'Ready on Tensor NPU — tap to run a quick test'**
  String get settingsAiCoreAvailable;

  /// AICore downloadable status
  ///
  /// In en, this message translates to:
  /// **'Downloadable — tap to download via AICore'**
  String get settingsAiCoreDownloadable;

  /// AICore downloading status
  ///
  /// In en, this message translates to:
  /// **'Downloading Gemini Nano model...'**
  String get settingsAiCoreDownloading;

  /// AICore checking status
  ///
  /// In en, this message translates to:
  /// **'Checking Android AICore...'**
  String get settingsAiCoreChecking;

  /// AICore error status
  ///
  /// In en, this message translates to:
  /// **'AICore error: {detail}'**
  String settingsAiCoreError(String detail);

  /// AICore unavailable status
  ///
  /// In en, this message translates to:
  /// **'Unavailable — using local fingerprints & heuristics'**
  String get settingsAiCoreUnavailable;

  /// Gemini Nano test success snackbar
  ///
  /// In en, this message translates to:
  /// **'Gemini Nano OK ({result})'**
  String settingsAiCoreTestOk(String result);

  /// Gemini Nano test failure snackbar
  ///
  /// In en, this message translates to:
  /// **'Gemini Nano test failed: {error}'**
  String settingsAiCoreTestFailed(String error);

  /// AICore download success snackbar
  ///
  /// In en, this message translates to:
  /// **'Gemini Nano downloaded'**
  String get settingsAiCoreDownloaded;

  /// AICore download failure snackbar
  ///
  /// In en, this message translates to:
  /// **'AICore download failed'**
  String get settingsAiCoreDownloadFailed;

  /// Smart Podcast Ad Skipping iOS section
  ///
  /// In en, this message translates to:
  /// **'Smart Podcast Ad Skipping (On-Device)'**
  String get settingsSmartAdSkipSectionApple;

  /// Apple Intelligence tile title
  ///
  /// In en, this message translates to:
  /// **'Apple Intelligence (On-Device)'**
  String get settingsAppleAiTitle;

  /// Apple Intelligence available status
  ///
  /// In en, this message translates to:
  /// **'Ready — tap to run a quick on-device test'**
  String get settingsAppleAiAvailable;

  /// Apple Intelligence downloading status
  ///
  /// In en, this message translates to:
  /// **'Preparing model — enable Apple Intelligence in iOS Settings'**
  String get settingsAppleAiDownloadable;

  /// Apple Intelligence checking status
  ///
  /// In en, this message translates to:
  /// **'Checking Apple Intelligence...'**
  String get settingsAppleAiChecking;

  /// Apple Intelligence unavailable status
  ///
  /// In en, this message translates to:
  /// **'Unavailable on this device — using local audio & transcript heuristics'**
  String get settingsAppleAiUnavailable;

  /// Reset ad data title
  ///
  /// In en, this message translates to:
  /// **'Reset learned ad data'**
  String get settingsResetAdDataTitle;

  /// Reset ad data subtitle
  ///
  /// In en, this message translates to:
  /// **'Clear detected ad segments, few-shot examples, fingerprints, and show priors'**
  String get settingsResetAdDataSubtitle;

  /// Reset ad data confirmation title
  ///
  /// In en, this message translates to:
  /// **'Reset learned ad data?'**
  String get settingsResetAdDataDialogTitle;

  /// Reset ad data confirmation body
  ///
  /// In en, this message translates to:
  /// **'This removes all locally learned ad fingerprints and per-show examples.'**
  String get settingsResetAdDataDialogBody;

  /// Snackbar after clearing learned ad data
  ///
  /// In en, this message translates to:
  /// **'Learned ad data cleared'**
  String get settingsResetAdDataCleared;

  /// OPML section header
  ///
  /// In en, this message translates to:
  /// **'OPML Import / Export'**
  String get settingsOpmlSection;

  /// Export OPML title
  ///
  /// In en, this message translates to:
  /// **'Export OPML to clipboard'**
  String get settingsExportOpmlTitle;

  /// Export OPML subtitle
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 subscribed podcast} other{{count} subscribed podcasts}}'**
  String settingsExportOpmlSubtitle(int count);

  /// Snackbar when OPML copied
  ///
  /// In en, this message translates to:
  /// **'OPML copied to clipboard'**
  String get settingsOpmlCopied;

  /// Import OPML title
  ///
  /// In en, this message translates to:
  /// **'Import OPML from clipboard'**
  String get settingsImportOpmlTitle;

  /// Import OPML subtitle
  ///
  /// In en, this message translates to:
  /// **'Subscribe to all RSS feeds in copied OPML XML'**
  String get settingsImportOpmlSubtitle;

  /// Snackbar after importing OPML
  ///
  /// In en, this message translates to:
  /// **'Imported {count, plural, =1{1 podcast} other{{count} podcasts}}'**
  String settingsOpmlImported(int count);

  /// Snackbar when OPML import fails
  ///
  /// In en, this message translates to:
  /// **'OPML import failed: {error}'**
  String settingsOpmlImportFailed(String error);

  /// Companion plugin settings page title
  ///
  /// In en, this message translates to:
  /// **'Companion Plugin & Mixes'**
  String get settingsCompanionPageTitle;

  /// Christmas Mix Window dialog & tile title
  ///
  /// In en, this message translates to:
  /// **'Christmas Mix Window'**
  String get settingsChristmasWindowTitle;

  /// Christmas Mix Window helper note
  ///
  /// In en, this message translates to:
  /// **'Both dates are included. The window can cross New Year.'**
  String get settingsChristmasWindowNote;

  /// Month/day input label
  ///
  /// In en, this message translates to:
  /// **'{label} (MM/DD)'**
  String settingsMonthDayField(String label);

  /// Start date label
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get settingsMonthDayStart;

  /// End date label
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get settingsMonthDayEnd;

  /// Validation message for MM/DD field
  ///
  /// In en, this message translates to:
  /// **'Enter a valid month/day'**
  String get settingsInvalidMonthDay;

  /// Snackbar when plugin capabilities probe returns null
  ///
  /// In en, this message translates to:
  /// **'Janthina plugin not detected'**
  String get settingsPluginNotDetectedToast;

  /// Snackbar after manual plugin sync
  ///
  /// In en, this message translates to:
  /// **'Companion plugin synced!'**
  String get settingsPluginSyncedToast;

  /// Snackbar when manual plugin sync fails
  ///
  /// In en, this message translates to:
  /// **'Plugin sync failed: {error}'**
  String settingsPluginSyncFailed(String error);

  /// Recommendations & Seasonality section
  ///
  /// In en, this message translates to:
  /// **'Recommendations & Seasonality • Synced'**
  String get settingsRecommendationsSection;

  /// Kids Speed Dial quota tile title
  ///
  /// In en, this message translates to:
  /// **'Kids Speed Dial Quota'**
  String get settingsKidsQuotaTitle;

  /// Kids Speed Dial quota subtitle
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 tile max on Speed Dial} other{{count} tiles max on Speed Dial}}'**
  String settingsKidsQuotaSubtitle(int count);

  /// Companion Plugin section header
  ///
  /// In en, this message translates to:
  /// **'Companion Plugin'**
  String get settingsCompanionSection;

  /// Connected plugin title with version
  ///
  /// In en, this message translates to:
  /// **'Janthina Plugin v{version} connected'**
  String settingsPluginVersionConnected(String version);

  /// Subtitle when plugin is not detected
  ///
  /// In en, this message translates to:
  /// **'Install Jellyfin.Plugin.Janthina on your server for sync & mixes'**
  String get settingsInstallPluginHint;

  /// Re-check plugin tooltip
  ///
  /// In en, this message translates to:
  /// **'Re-check plugin'**
  String get settingsRecheckPluginTooltip;

  /// Plugin promo card title
  ///
  /// In en, this message translates to:
  /// **'Unlock optional server features'**
  String get settingsUnlockPluginTitle;

  /// Plugin promo card body
  ///
  /// In en, this message translates to:
  /// **'Add the Janthina plugin repository in Jellyfin Dashboard → Plugins → Repositories to enable cross-device podcast & preference sync, smart mixes, AudioMuse-AI, and media requests.'**
  String get settingsUnlockPluginBody;

  /// Button to copy plugin repository URL
  ///
  /// In en, this message translates to:
  /// **'Copy Plugin Repository URL'**
  String get settingsCopyPluginRepoButton;

  /// Manual plugin sync tile
  ///
  /// In en, this message translates to:
  /// **'Sync podcasts & preferences now'**
  String get settingsSyncPodcastsPrefsNow;

  /// Media requests tile in companion plugin settings
  ///
  /// In en, this message translates to:
  /// **'Media requests'**
  String get settingsMediaRequestsTile;

  /// Media requests tile subtitle
  ///
  /// In en, this message translates to:
  /// **'View, edit, or sync requested items'**
  String get settingsMediaRequestsSubtitle;

  /// Admin plugin settings tile
  ///
  /// In en, this message translates to:
  /// **'Server plugin settings'**
  String get settingsServerPluginSettingsTile;

  /// Admin plugin settings tile subtitle
  ///
  /// In en, this message translates to:
  /// **'Admin only • Feature flags, genres & AudioMuse URL'**
  String get settingsServerPluginSettingsSubtitle;

  /// Snackbar when user tries to disable the last media type
  ///
  /// In en, this message translates to:
  /// **'At least one media type must stay enabled'**
  String get settingsContentMinOneError;

  /// Visible Media Types section header
  ///
  /// In en, this message translates to:
  /// **'Visible Media Types • Synced'**
  String get settingsVisibleMediaTypes;

  /// Visible Media Types helper text
  ///
  /// In en, this message translates to:
  /// **'Hide Home carousels, filter chips, and Library tabs you do not use.'**
  String get settingsVisibleMediaTypesNote;

  /// Music toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'Songs, albums, artists, playlists & mixes'**
  String get settingsMusicSubtitle;

  /// Audiobooks toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'Books, authors, chapters & bookmarks'**
  String get settingsAudiobooksSubtitle;

  /// Podcasts toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'RSS subscriptions, inbox & episodes'**
  String get settingsPodcastsSubtitle;

  /// Zero Analytics section
  ///
  /// In en, this message translates to:
  /// **'Zero Analytics'**
  String get settingsZeroAnalytics;

  /// Zero tracking card title
  ///
  /// In en, this message translates to:
  /// **'No tracking or telemetry'**
  String get settingsNoTrackingTitle;

  /// Zero tracking card subtitle
  ///
  /// In en, this message translates to:
  /// **'Janthina never collects analytics, crash telemetry, or listening history outside your own Jellyfin server.'**
  String get settingsNoTrackingBody;

  /// Optional Third-Party Lookups section
  ///
  /// In en, this message translates to:
  /// **'Optional Third-Party Lookups • Synced'**
  String get settingsThirdPartyLookups;

  /// Online lyrics toggle title
  ///
  /// In en, this message translates to:
  /// **'Online lyrics fallback (LRCLIB)'**
  String get settingsOnlineLyricsTitle;

  /// Online lyrics toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'When off, only lyrics embedded or provided by Jellyfin are used'**
  String get settingsOnlineLyricsSubtitle;

  /// Music discovery toggle title
  ///
  /// In en, this message translates to:
  /// **'Music discovery & previews'**
  String get settingsDiscoveryTitle;

  /// Music discovery toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'Uses Deezer, iTunes, and MusicBrainz for 30s previews, new releases, related artists, and concerts'**
  String get settingsDiscoverySubtitle;

  /// Restore lookups tile title
  ///
  /// In en, this message translates to:
  /// **'Restore default lookups'**
  String get settingsRestoreLookupsTitle;

  /// Strict self-hosted mode tile title
  ///
  /// In en, this message translates to:
  /// **'Enable Strict Self-Hosted Mode'**
  String get settingsStrictSelfHostedTitle;

  /// Restore lookups tile subtitle
  ///
  /// In en, this message translates to:
  /// **'Re-enable optional LRCLIB lyrics and discovery previews'**
  String get settingsRestoreLookupsSubtitle;

  /// Strict self-hosted mode tile subtitle
  ///
  /// In en, this message translates to:
  /// **'Disable all external lyrics and music discovery API calls'**
  String get settingsStrictSelfHostedSubtitle;

  /// Admin plugin config screen title
  ///
  /// In en, this message translates to:
  /// **'Server Plugin Settings'**
  String get settingsAdminTitle;

  /// Admin config error message
  ///
  /// In en, this message translates to:
  /// **'Admin access required (or plugin needs updating to latest build).'**
  String get settingsAdminAccessRequired;

  /// Admin config saved snackbar
  ///
  /// In en, this message translates to:
  /// **'Server plugin settings saved!'**
  String get settingsAdminSaved;

  /// Admin config save failure snackbar
  ///
  /// In en, this message translates to:
  /// **'Failed to save plugin settings'**
  String get settingsAdminSaveFailed;

  /// Admin podcast sync switch
  ///
  /// In en, this message translates to:
  /// **'Podcast sync'**
  String get settingsAdminPodcastSync;

  /// Admin smart mixes switch
  ///
  /// In en, this message translates to:
  /// **'Smart mixes & recommendations'**
  String get settingsAdminSmartMixes;

  /// Admin preferences sync switch
  ///
  /// In en, this message translates to:
  /// **'Preferences sync'**
  String get settingsAdminPrefsSync;

  /// Admin media requests switch
  ///
  /// In en, this message translates to:
  /// **'Media requests'**
  String get settingsAdminMediaRequests;

  /// Admin AudioMuse URL field
  ///
  /// In en, this message translates to:
  /// **'AudioMuse-AI URL (optional)'**
  String get settingsAdminAudioMuseUrl;

  /// Admin Christmas genres field
  ///
  /// In en, this message translates to:
  /// **'Christmas genres (comma-separated)'**
  String get settingsAdminChristmasGenres;

  /// Admin Kids genres field
  ///
  /// In en, this message translates to:
  /// **'Kids genres (comma-separated)'**
  String get settingsAdminKidsGenres;

  /// Admin Soundtrack genres field
  ///
  /// In en, this message translates to:
  /// **'Soundtrack genres (comma-separated)'**
  String get settingsAdminSoundtrackGenres;

  /// Toast when Shuffle All has no music tracks
  ///
  /// In en, this message translates to:
  /// **'No music tracks available yet'**
  String get homeNoMusicYet;

  /// Toast when Random Album has no albums
  ///
  /// In en, this message translates to:
  /// **'No albums available yet'**
  String get homeNoAlbumsYet;

  /// Toast when Random Album fails to load tracks
  ///
  /// In en, this message translates to:
  /// **'Could not load tracks for \"{title}\"'**
  String homeCouldNotLoadAlbumTracks(String title);

  /// Toast when Random Album starts playing
  ///
  /// In en, this message translates to:
  /// **'Playing \"{title}\"'**
  String homePlayingAlbum(String title);

  /// Home feed error message
  ///
  /// In en, this message translates to:
  /// **'Could not load home feed: {error}'**
  String homeCouldNotLoadFeed(String error);

  /// Energize mood chip
  ///
  /// In en, this message translates to:
  /// **'Energize'**
  String get homeMoodEnergize;

  /// Chill mood chip
  ///
  /// In en, this message translates to:
  /// **'Chill'**
  String get homeMoodChill;

  /// Focus mood chip
  ///
  /// In en, this message translates to:
  /// **'Focus'**
  String get homeMoodFocus;

  /// Workout mood chip
  ///
  /// In en, this message translates to:
  /// **'Workout'**
  String get homeMoodWorkout;

  /// Sad mood chip
  ///
  /// In en, this message translates to:
  /// **'Sad'**
  String get homeMoodSad;

  /// Kids mood chip
  ///
  /// In en, this message translates to:
  /// **'Kids'**
  String get homeMoodKids;

  /// Christmas mood chip
  ///
  /// In en, this message translates to:
  /// **'Christmas'**
  String get homeMoodChristmas;

  /// Shuffle All quick launch card
  ///
  /// In en, this message translates to:
  /// **'Shuffle All'**
  String get homeShuffleAll;

  /// Random Album quick launch card
  ///
  /// In en, this message translates to:
  /// **'Random Album'**
  String get homeRandomAlbum;

  /// Clear mood button tooltip
  ///
  /// In en, this message translates to:
  /// **'Clear mood'**
  String get homeClearMoodTooltip;

  /// For You section title
  ///
  /// In en, this message translates to:
  /// **'For You'**
  String get homeForYou;

  /// For You inspector button label
  ///
  /// In en, this message translates to:
  /// **'Why these?'**
  String get homeWhyThese;

  /// Recent music additions carousel title
  ///
  /// In en, this message translates to:
  /// **'Recent music additions'**
  String get homeRecentMusicAdditions;

  /// Continue listening section title
  ///
  /// In en, this message translates to:
  /// **'Continue listening'**
  String get homeContinueListening;

  /// Browse audiobooks carousel title
  ///
  /// In en, this message translates to:
  /// **'Browse audiobooks'**
  String get homeBrowseAudiobooks;

  /// Your shows carousel title
  ///
  /// In en, this message translates to:
  /// **'Your shows'**
  String get homeYourShows;

  /// Podcast inbox section title
  ///
  /// In en, this message translates to:
  /// **'Podcast inbox'**
  String get homePodcastInbox;

  /// Toast when manual inbox download & analyze starts
  ///
  /// In en, this message translates to:
  /// **'Downloading & analyzing inbox episodes...'**
  String get homeDownloadingAnalyzingInbox;

  /// Inbox analyze button active label
  ///
  /// In en, this message translates to:
  /// **'Analyzing...'**
  String get homeAnalyzingButton;

  /// Inbox analyze button idle label
  ///
  /// In en, this message translates to:
  /// **'Download & Analyze'**
  String get homeDownloadAnalyzeButton;

  /// Empty podcast inbox when no shows subscribed
  ///
  /// In en, this message translates to:
  /// **'Subscribe to podcasts in Search to see episodes here.'**
  String get homeSubscribeInSearchHint;

  /// Empty podcast inbox when shows are subscribed
  ///
  /// In en, this message translates to:
  /// **'Your podcast inbox is empty.'**
  String get homeInboxEmpty;

  /// New releases section title
  ///
  /// In en, this message translates to:
  /// **'New releases'**
  String get homeNewReleases;

  /// Offline mix downloaded track count subtitle
  ///
  /// In en, this message translates to:
  /// **'{count} downloaded'**
  String homeDownloadedCount(int count);

  /// Toast when offline mix lacks tracks
  ///
  /// In en, this message translates to:
  /// **'Not enough downloaded tracks.'**
  String get homeNotEnoughDownloaded;

  /// Display title for supermix
  ///
  /// In en, this message translates to:
  /// **'My Mix'**
  String get homeMyMix;

  /// Status while loading speed dial
  ///
  /// In en, this message translates to:
  /// **'Loading recommendations…'**
  String get homeLoadingRecommendations;

  /// Offline empty recommendations status
  ///
  /// In en, this message translates to:
  /// **'No downloaded recommendations for {label}.'**
  String homeNoDownloadedRecs(String label);

  /// Unavailable recommendations status
  ///
  /// In en, this message translates to:
  /// **'Recommendations unavailable for {label}.'**
  String homeRecsUnavailable(String label);

  /// Empty recommendations status
  ///
  /// In en, this message translates to:
  /// **'No recommendations for {label}.'**
  String homeNoRecsFor(String label);

  /// Fallback section title when speed dial is unavailable
  ///
  /// In en, this message translates to:
  /// **'Legacy picks'**
  String get homeLegacyPicks;

  /// Toast when recommendation song fails to load
  ///
  /// In en, this message translates to:
  /// **'Could not load \"{title}\"'**
  String homeCouldNotLoadTrack(String title);

  /// Toast when unpinning missing podcast
  ///
  /// In en, this message translates to:
  /// **'Unpinned \"{title}\"'**
  String homeUnpinnedToast(String title);

  /// Offline empty state title
  ///
  /// In en, this message translates to:
  /// **'No downloaded items yet.'**
  String get homeNoDownloadedItems;

  /// Offline empty state body
  ///
  /// In en, this message translates to:
  /// **'Turn off offline mode in Account to stream or download music, books, and podcasts.'**
  String get homeOfflineEmptyHint;

  /// Button to turn off offline mode
  ///
  /// In en, this message translates to:
  /// **'Turn off offline mode'**
  String get homeTurnOffOfflineMode;

  /// Offline downloaded music section
  ///
  /// In en, this message translates to:
  /// **'Downloaded music'**
  String get homeDownloadedMusic;

  /// Offline downloaded albums section
  ///
  /// In en, this message translates to:
  /// **'Downloaded albums'**
  String get homeDownloadedAlbums;

  /// Offline downloaded books section
  ///
  /// In en, this message translates to:
  /// **'Downloaded books'**
  String get homeDownloadedBooks;

  /// Offline downloaded episodes section
  ///
  /// In en, this message translates to:
  /// **'Downloaded episodes'**
  String get homeDownloadedEpisodes;

  /// Welcome banner title
  ///
  /// In en, this message translates to:
  /// **'Welcome!'**
  String get homeWelcomeTitle;

  /// Welcome banner body
  ///
  /// In en, this message translates to:
  /// **'Connect your Jellyfin server for Music & Books, or head to Search to discover and subscribe to Podcasts.'**
  String get homeWelcomeBody;

  /// Welcome banner Connect Jellyfin button
  ///
  /// In en, this message translates to:
  /// **'Connect Jellyfin'**
  String get homeConnectJellyfin;

  /// Library FAB tooltip
  ///
  /// In en, this message translates to:
  /// **'New Playlist or Podcast RSS'**
  String get libraryNewFabTooltip;

  /// Downloads scope pill
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get libraryScopeDownloads;

  /// Favorites scope pill
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get libraryScopeFavorites;

  /// Bookmarks scope pill
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get libraryScopeBookmarks;

  /// Requests scope pill
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get libraryScopeRequests;

  /// Clear category filter tooltip
  ///
  /// In en, this message translates to:
  /// **'Clear category'**
  String get libraryClearCategoryTooltip;

  /// Semantics label for library sort button
  ///
  /// In en, this message translates to:
  /// **'Sort by {sortLabel}'**
  String librarySortBySemantics(String sortLabel);

  /// Dislikes scope count fallback
  ///
  /// In en, this message translates to:
  /// **'Songs only'**
  String get librarySongsOnly;

  /// Switch to list view tooltip
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get libraryListViewTooltip;

  /// Switch to grid view tooltip
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get libraryGridViewTooltip;

  /// Sort option: Recent activity
  ///
  /// In en, this message translates to:
  /// **'Recent activity'**
  String get librarySortRecentActivity;

  /// Sort option: Recently added
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get librarySortRecentlyAdded;

  /// Sort option: Recently played
  ///
  /// In en, this message translates to:
  /// **'Recently played'**
  String get librarySortRecentlyPlayed;

  /// Sort option: A-Z
  ///
  /// In en, this message translates to:
  /// **'A–Z'**
  String get librarySortAToZ;

  /// Sort option: Z-A
  ///
  /// In en, this message translates to:
  /// **'Z–A'**
  String get librarySortZToA;

  /// Sort option: Oldest first
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get librarySortOldestFirst;

  /// Sort option: Newest first
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get librarySortNewestFirst;

  /// Sort option: Release year newest
  ///
  /// In en, this message translates to:
  /// **'Release year (newest)'**
  String get librarySortReleaseYearNewest;

  /// Sort option: Release year oldest
  ///
  /// In en, this message translates to:
  /// **'Release year (oldest)'**
  String get librarySortReleaseYearOldest;

  /// Sort option: Author A-Z
  ///
  /// In en, this message translates to:
  /// **'Author A–Z'**
  String get librarySortAuthorAToZ;

  /// Sort option: Artist A-Z
  ///
  /// In en, this message translates to:
  /// **'Artist A–Z'**
  String get librarySortArtistAToZ;

  /// Sort option: Album A-Z
  ///
  /// In en, this message translates to:
  /// **'Album A–Z'**
  String get librarySortAlbumAToZ;

  /// Sort option: Duration longest
  ///
  /// In en, this message translates to:
  /// **'Duration (longest)'**
  String get librarySortDurationLongest;

  /// Sort option: Duration shortest
  ///
  /// In en, this message translates to:
  /// **'Duration (shortest)'**
  String get librarySortDurationShortest;

  /// Sort option: Most albums
  ///
  /// In en, this message translates to:
  /// **'Most albums'**
  String get librarySortMostAlbums;

  /// Sort option: Most books
  ///
  /// In en, this message translates to:
  /// **'Most books'**
  String get librarySortMostBooks;

  /// Sort option: Most songs
  ///
  /// In en, this message translates to:
  /// **'Most songs'**
  String get librarySortMostSongs;

  /// Fallback author name
  ///
  /// In en, this message translates to:
  /// **'Unknown Author'**
  String get libraryUnknownAuthor;

  /// Count label for favorites
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{favorite} other{favorites}}'**
  String libraryCountFavorites(String formattedCount, int count);

  /// Count label for bookmarks
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{bookmark} other{bookmarks}}'**
  String libraryCountBookmarks(String formattedCount, int count);

  /// Count label for requests
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{request} other{requests}}'**
  String libraryCountRequests(String formattedCount, int count);

  /// Count label for dislikes
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{dislike} other{dislikes}}'**
  String libraryCountDislikes(String formattedCount, int count);

  /// Count label for songs
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{song} other{songs}}'**
  String libraryCountSongs(String formattedCount, int count);

  /// Count label for albums
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{album} other{albums}}'**
  String libraryCountAlbums(String formattedCount, int count);

  /// Count label for artists
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{artist} other{artists}}'**
  String libraryCountArtists(String formattedCount, int count);

  /// Count label for playlists
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{playlist} other{playlists}}'**
  String libraryCountPlaylists(String formattedCount, int count);

  /// Count label for books
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{book} other{books}}'**
  String libraryCountBooks(String formattedCount, int count);

  /// Count label for authors
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{author} other{authors}}'**
  String libraryCountAuthors(String formattedCount, int count);

  /// Count label for podcast shows
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{show} other{shows}}'**
  String libraryCountShows(String formattedCount, int count);

  /// Count label for episodes
  ///
  /// In en, this message translates to:
  /// **'{formattedCount} {count, plural, =1{episode} other{episodes}}'**
  String libraryCountEpisodes(String formattedCount, int count);

  /// Virtual favorites playlist subtitle
  ///
  /// In en, this message translates to:
  /// **'{count} songs · Auto'**
  String libraryFavoritesAutoSubtitle(int count);

  /// Empty virtual favorites playlist subtitle
  ///
  /// In en, this message translates to:
  /// **'Auto playlist'**
  String get libraryAutoPlaylist;

  /// Playlist subtitle fallback
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get libraryPlaylistFallback;

  /// Artist subtitle fallback
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get libraryArtistFallback;

  /// Podcast subtitle fallback
  ///
  /// In en, this message translates to:
  /// **'Podcast'**
  String get libraryPodcastFallback;

  /// Empty library message
  ///
  /// In en, this message translates to:
  /// **'Nothing in your library yet.'**
  String get libraryNothingYet;

  /// Empty songs tab message
  ///
  /// In en, this message translates to:
  /// **'No songs found.'**
  String get libraryNoSongsFound;

  /// Downloaded song subtitle in library
  ///
  /// In en, this message translates to:
  /// **'{artist} · Downloaded'**
  String librarySongDownloadedSubtitle(String artist);

  /// Empty episodes tab message
  ///
  /// In en, this message translates to:
  /// **'No episodes in inbox.'**
  String get libraryNoEpisodesInbox;

  /// Dialog title when tapping online-only scope in offline mode
  ///
  /// In en, this message translates to:
  /// **'Offline Mode Active'**
  String get libraryOfflineDialogTitle;

  /// Dialog body prompting to go online
  ///
  /// In en, this message translates to:
  /// **'You\'re in Offline Mode — Disable Offline Mode to {targetDescription}'**
  String libraryOfflineDialogBody(String targetDescription);

  /// Clause for requests scope
  ///
  /// In en, this message translates to:
  /// **'view and manage media requests?'**
  String get libraryOfflineDescRequests;

  /// Clause for full library scope
  ///
  /// In en, this message translates to:
  /// **'browse your full library?'**
  String get libraryOfflineDescFullLibrary;

  /// Go Online button label
  ///
  /// In en, this message translates to:
  /// **'Go Online'**
  String get libraryGoOnline;

  /// Sort bottom sheet title
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get librarySortByTitle;

  /// New Playlist sheet item subtitle
  ///
  /// In en, this message translates to:
  /// **'Create a playlist on your Jellyfin server'**
  String get libraryNewPlaylistSubtitle;

  /// Add Podcast RSS sheet item title
  ///
  /// In en, this message translates to:
  /// **'Add Podcast RSS'**
  String get libraryAddPodcastRss;

  /// Add Podcast RSS sheet item subtitle
  ///
  /// In en, this message translates to:
  /// **'Subscribe by RSS feed URL'**
  String get libraryAddPodcastRssSubtitle;

  /// Add RSS feed dialog title
  ///
  /// In en, this message translates to:
  /// **'Add Podcast RSS Feed'**
  String get libraryAddRssDialogTitle;

  /// Add RSS feed dialog hint
  ///
  /// In en, this message translates to:
  /// **'https://feeds.example.com/podcast.xml'**
  String get libraryAddRssDialogHint;

  /// Toast after RSS subscription
  ///
  /// In en, this message translates to:
  /// **'Subscribed to podcast!'**
  String get librarySubscribedPodcastToast;

  /// Toast when RSS parse fails
  ///
  /// In en, this message translates to:
  /// **'Failed to parse RSS: {error}'**
  String libraryRssParseFailed(String error);

  /// Song segment in new request dialog
  ///
  /// In en, this message translates to:
  /// **'Song'**
  String get libraryRequestSong;

  /// Album segment in new request dialog
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get libraryRequestAlbum;

  /// Book segment in new request dialog
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get libraryRequestBook;

  /// Notes optional field label
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get libraryNotesOptional;

  /// Toast when request submitted
  ///
  /// In en, this message translates to:
  /// **'Request submitted'**
  String get libraryRequestSubmitted;

  /// Subtitle for followed artist without library music
  ///
  /// In en, this message translates to:
  /// **'No music in library'**
  String get libraryArtistNoMusic;

  /// Empty favorites scope message
  ///
  /// In en, this message translates to:
  /// **'No favorites yet.'**
  String get libraryNoFavoritesYet;

  /// Error loading bookmarks
  ///
  /// In en, this message translates to:
  /// **'Could not load bookmarks: {error}'**
  String libraryBookmarksLoadError(String error);

  /// Empty bookmarks scope message
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet.\nBookmark Books or Podcast episodes from the player or menu.'**
  String get libraryNoBookmarksYet;

  /// Undo label when removing bookmark
  ///
  /// In en, this message translates to:
  /// **'Bookmark removed'**
  String get libraryBookmarkRemovedUndo;

  /// Badge for whole-item bookmark
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get libraryBookmarkSavedBadge;

  /// Empty requests scope message
  ///
  /// In en, this message translates to:
  /// **'No requests yet.'**
  String get libraryNoRequestsYet;

  /// Undo label when cancelling request
  ///
  /// In en, this message translates to:
  /// **'Request cancelled'**
  String get libraryRequestCancelledUndo;

  /// Empty dislikes scope message
  ///
  /// In en, this message translates to:
  /// **'No disliked songs yet.\nTap thumbs down on any song to exclude it from mixes.'**
  String get libraryNoDislikesYet;

  /// Undo label when removing dislike
  ///
  /// In en, this message translates to:
  /// **'Dislike removed'**
  String get libraryDislikeRemovedUndo;

  /// Fallback subtitle for disliked song
  ///
  /// In en, this message translates to:
  /// **'Disliked song'**
  String get libraryDislikedSongFallback;

  /// Search bar hint when library-only toggle is active
  ///
  /// In en, this message translates to:
  /// **'Search your library...'**
  String get searchHintLibraryOnly;

  /// Search bar hint in normal mode
  ///
  /// In en, this message translates to:
  /// **'Search library, podcasts, or RSS...'**
  String get searchHintAll;

  /// Clear search tooltip
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get searchClearTooltip;

  /// Tooltip when library-only search is enabled
  ///
  /// In en, this message translates to:
  /// **'Searching library only'**
  String get searchLibraryOnlyActiveTooltip;

  /// Tooltip when library-only search is disabled
  ///
  /// In en, this message translates to:
  /// **'Search library only'**
  String get searchLibraryOnlyTooltip;

  /// Direct RSS URL card title in Search
  ///
  /// In en, this message translates to:
  /// **'Subscribe to Podcast RSS'**
  String get searchSubscribeRssTitle;

  /// Snackbar after subscribing to podcast from Search
  ///
  /// In en, this message translates to:
  /// **'Subscribed to {title}'**
  String searchSubscribedTo(String title);

  /// Snackbar when RSS parse fails in Search
  ///
  /// In en, this message translates to:
  /// **'Could not parse RSS: {error}'**
  String searchCouldNotParseRss(String error);

  /// Clear category filter tooltip in Search
  ///
  /// In en, this message translates to:
  /// **'Clear filter'**
  String get searchClearFilterTooltip;

  /// Empty offline search results
  ///
  /// In en, this message translates to:
  /// **'No downloaded matches for \"{query}\".'**
  String searchNoOfflineMatches(String query);

  /// Empty online search results
  ///
  /// In en, this message translates to:
  /// **'No matches for \"{query}\".'**
  String searchNoMatches(String query);

  /// Search screen empty recent searches prompt
  ///
  /// In en, this message translates to:
  /// **'Search your Jellyfin library or discover podcasts'**
  String get searchEmptyPrompt;

  /// Recent searches heading
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchRecentSearches;

  /// Fill search query from history tooltip
  ///
  /// In en, this message translates to:
  /// **'Fill search'**
  String get searchFillTooltip;

  /// Tooltip for already-requested item button
  ///
  /// In en, this message translates to:
  /// **'Requested (tap to remove)'**
  String get searchRequestedToggleTooltip;

  /// Empty filtered category results in Search
  ///
  /// In en, this message translates to:
  /// **'No {category} matched \"{query}\".'**
  String searchNoCategoryMatches(String category, String query);

  /// Semantics label for Search category header
  ///
  /// In en, this message translates to:
  /// **'See all {category}'**
  String searchSeeAllSemantics(String category);

  /// Unowned book overview heading
  ///
  /// In en, this message translates to:
  /// **'About this book'**
  String get albumAboutBook;

  /// View artwork semantics label
  ///
  /// In en, this message translates to:
  /// **'View artwork'**
  String get albumViewArtworkSemantics;

  /// View artist image semantics label
  ///
  /// In en, this message translates to:
  /// **'View artist image'**
  String get artistViewImageSemantics;

  /// Play Top Songs button label
  ///
  /// In en, this message translates to:
  /// **'Play Top Songs'**
  String get artistPlayTopSongs;

  /// Singles & EPs carousel heading
  ///
  /// In en, this message translates to:
  /// **'Singles & EPs'**
  String get artistSinglesAndEps;

  /// Similar Artists carousel heading
  ///
  /// In en, this message translates to:
  /// **'Similar Artists'**
  String get artistSimilarArtists;

  /// Badge/text for unowned release
  ///
  /// In en, this message translates to:
  /// **'Not in library'**
  String get artistNotInLibrary;

  /// Favorited artist button label
  ///
  /// In en, this message translates to:
  /// **'Favorited'**
  String get artistFavorited;

  /// Upcoming Concerts section heading
  ///
  /// In en, this message translates to:
  /// **'Upcoming Concerts'**
  String get artistUpcomingConcerts;

  /// Prompt above Bandsintown/Songkick chips
  ///
  /// In en, this message translates to:
  /// **'Check tour dates for {artist}:'**
  String artistCheckTourDates(String artist);

  /// View cover semantics label
  ///
  /// In en, this message translates to:
  /// **'View cover'**
  String get bookViewCoverSemantics;

  /// Publish Year metadata label
  ///
  /// In en, this message translates to:
  /// **'Publish Year'**
  String get bookPublishYear;

  /// Tags metadata label
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get bookTagsLabel;

  /// Audiobook progress percent label
  ///
  /// In en, this message translates to:
  /// **'Your Progress: {percent}%'**
  String bookYourProgress(int percent);

  /// Audiobook remaining time label
  ///
  /// In en, this message translates to:
  /// **'{duration} remaining'**
  String bookRemainingDuration(String duration);

  /// Start from beginning button
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get bookStartFromBeginning;

  /// Resume button
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get bookResume;

  /// Resume button with remaining duration
  ///
  /// In en, this message translates to:
  /// **'Resume • {remaining}'**
  String bookResumeWithRemaining(String remaining);

  /// Mark as played button
  ///
  /// In en, this message translates to:
  /// **'Mark'**
  String get bookMarkButton;

  /// Collapse overview button
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get bookShowLess;

  /// Expand overview button
  ///
  /// In en, this message translates to:
  /// **'Read more'**
  String get bookReadMore;

  /// Chapters section heading
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get bookChaptersHeading;

  /// Bookmarks section heading
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get bookBookmarksHeading;

  /// View author image semantics label
  ///
  /// In en, this message translates to:
  /// **'View author image'**
  String get authorViewImageSemantics;

  /// Author header book count
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book in library} other{{count} books in library}}'**
  String authorBooksInLibrary(int count);

  /// Empty author screen message
  ///
  /// In en, this message translates to:
  /// **'No audiobooks by {author} found in your library.'**
  String authorNoBooksInLibrary(String author);

  /// Find in another app button
  ///
  /// In en, this message translates to:
  /// **'Find in another app'**
  String get authorFindInAnotherApp;

  /// Other discovered books by author heading
  ///
  /// In en, this message translates to:
  /// **'More by {author}'**
  String authorMoreBy(String author);

  /// Kids mixes hub title
  ///
  /// In en, this message translates to:
  /// **'Kids mixes'**
  String get mixesHubKidsTitle;

  /// Mixes hub title
  ///
  /// In en, this message translates to:
  /// **'Mixes for You'**
  String get mixesHubTitle;

  /// Refresh mixes tooltip
  ///
  /// In en, this message translates to:
  /// **'Refresh mixes'**
  String get mixesHubRefreshTooltip;

  /// Mixes hub error
  ///
  /// In en, this message translates to:
  /// **'Could not load mixes: {error}'**
  String mixesHubLoadError(String error);

  /// Mixes hub empty message when plugin missing
  ///
  /// In en, this message translates to:
  /// **'Mixes require an active connection to the Janthina Jellyfin plugin.'**
  String get mixesHubPluginRequired;

  /// Empty Kids mixes message
  ///
  /// In en, this message translates to:
  /// **'No Kids mixes available.'**
  String get mixesHubNoKidsMixes;

  /// Delete playlist dialog title
  ///
  /// In en, this message translates to:
  /// **'Delete playlist?'**
  String get playlistDeleteDialogTitle;

  /// Delete playlist dialog body
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\" from Jellyfin?'**
  String playlistDeleteDialogBody(String name);

  /// Delete playlist failure toast
  ///
  /// In en, this message translates to:
  /// **'Could not delete: {error}'**
  String playlistCouldNotDelete(String error);

  /// Playlist track removal error
  ///
  /// In en, this message translates to:
  /// **'Could not remove track from playlist.'**
  String get playlistCouldNotRemoveTrack;

  /// Playlist sort default order
  ///
  /// In en, this message translates to:
  /// **'Default order'**
  String get playlistSortDefaultOrder;

  /// Playlist sort menu item: Playlist order
  ///
  /// In en, this message translates to:
  /// **'Playlist order'**
  String get playlistSortPlaylistOrder;

  /// Playlist sort menu item: Date added
  ///
  /// In en, this message translates to:
  /// **'Date added'**
  String get playlistSortDateAdded;

  /// Playlist sort menu item: Date released
  ///
  /// In en, this message translates to:
  /// **'Date released'**
  String get playlistSortDateReleased;

  /// Playlist sort menu item: Name
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get playlistSortName;

  /// Sort playlist tooltip
  ///
  /// In en, this message translates to:
  /// **'Sort playlist'**
  String get playlistSortTooltip;

  /// Delete playlist tooltip
  ///
  /// In en, this message translates to:
  /// **'Delete playlist'**
  String get playlistDeleteTooltip;

  /// View playlist artwork semantics label
  ///
  /// In en, this message translates to:
  /// **'View playlist artwork'**
  String get playlistViewArtworkSemantics;

  /// Active playlist sort chip
  ///
  /// In en, this message translates to:
  /// **'Sort: {sortLabel}'**
  String playlistSortChip(String sortLabel);

  /// Empty Liked Music playlist message
  ///
  /// In en, this message translates to:
  /// **'Tap the heart on any song to add it to Liked Music.'**
  String get playlistFavoritesEmpty;

  /// Empty playlist message
  ///
  /// In en, this message translates to:
  /// **'This playlist is empty.'**
  String get playlistEmpty;

  /// Undo label when removing track from playlist
  ///
  /// In en, this message translates to:
  /// **'Removed “{title}” from playlist'**
  String playlistRemovedUndo(String title);

  /// Playlist header track count
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 track} other{{count} tracks}}'**
  String playlistTrackCountSubtitle(int count);

  /// Podcast settings tooltip
  ///
  /// In en, this message translates to:
  /// **'Podcast settings'**
  String get podcastSettingsTooltip;

  /// View show artwork semantics label
  ///
  /// In en, this message translates to:
  /// **'View show artwork'**
  String get podcastViewShowArtworkSemantics;

  /// Expand show description semantics label
  ///
  /// In en, this message translates to:
  /// **'Expand show description'**
  String get podcastExpandDescriptionSemantics;

  /// Collapse show description semantics label
  ///
  /// In en, this message translates to:
  /// **'Collapse show description'**
  String get podcastCollapseDescriptionSemantics;

  /// Play latest episode button
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get podcastLatestButton;

  /// All episodes filter chip with count
  ///
  /// In en, this message translates to:
  /// **'All ({count})'**
  String podcastAllCount(int count);

  /// Podcast RSS load error
  ///
  /// In en, this message translates to:
  /// **'Could not load RSS feed:\n{error}'**
  String podcastRssLoadError(String error);

  /// Empty filtered podcast episodes message
  ///
  /// In en, this message translates to:
  /// **'No matching episodes.'**
  String get podcastNoMatchingEpisodes;

  /// Snackbar when episode added to inbox
  ///
  /// In en, this message translates to:
  /// **'Added \"{title}\" to Inbox'**
  String podcastAddedToInbox(String title);

  /// Snackbar when episode removed from inbox
  ///
  /// In en, this message translates to:
  /// **'Removed \"{title}\" from Inbox'**
  String podcastRemovedFromInbox(String title);

  /// Podcast row resume time label
  ///
  /// In en, this message translates to:
  /// **'Resume {pos} / {total}'**
  String podcastResumeDuration(String pos, String total);

  /// Play episode tooltip/fallback
  ///
  /// In en, this message translates to:
  /// **'Play episode'**
  String get podcastPlayEpisode;

  /// Toast after keeping latest 3 episodes
  ///
  /// In en, this message translates to:
  /// **'Kept only latest 3 episodes in Inbox'**
  String get podcastKeepLatest3Toast;

  /// Toast after clearing show inbox
  ///
  /// In en, this message translates to:
  /// **'Cleared show episodes from Inbox'**
  String get podcastClearedInboxToast;

  /// Per-show podcast settings sheet title
  ///
  /// In en, this message translates to:
  /// **'{title} Settings'**
  String podcastSettingsTitle(String title);

  /// Auto-add episodes to inbox switch
  ///
  /// In en, this message translates to:
  /// **'Auto-add new episodes to Inbox'**
  String get podcastAutoAddInboxTitle;

  /// Disable ad skip switch
  ///
  /// In en, this message translates to:
  /// **'Don\'t analyze for ads'**
  String get podcastDontAnalyzeAdsTitle;

  /// Disable ad skip switch subtitle
  ///
  /// In en, this message translates to:
  /// **'Skip automatic ad detection for ad-free shows'**
  String get podcastDontAnalyzeAdsSubtitle;

  /// Default playback speed label
  ///
  /// In en, this message translates to:
  /// **'Default playback speed'**
  String get podcastDefaultSpeed;

  /// Keep latest 3 button
  ///
  /// In en, this message translates to:
  /// **'Keep latest 3'**
  String get podcastKeepLatest3;

  /// Clear Inbox button
  ///
  /// In en, this message translates to:
  /// **'Clear Inbox'**
  String get podcastClearInbox;

  /// View episode artwork semantics label
  ///
  /// In en, this message translates to:
  /// **'View episode artwork'**
  String get episodeViewArtworkSemantics;

  /// Download tooltip when ads blocked
  ///
  /// In en, this message translates to:
  /// **'Downloaded • {count, plural, =1{1 ad blocked} other{{count} ads blocked}}'**
  String episodeDownloadedAdsBlocked(int count);

  /// Download tooltip when checked for ads with 0 ads
  ///
  /// In en, this message translates to:
  /// **'Downloaded • Checked for ads'**
  String get episodeDownloadedCheckedAds;

  /// Ad check card title when 0 segments
  ///
  /// In en, this message translates to:
  /// **'Smart Ad Check'**
  String get episodeSmartAdCheck;

  /// Detected ads card title with count
  ///
  /// In en, this message translates to:
  /// **'Detected Ads ({count})'**
  String episodeDetectedAdsCount(int count);

  /// Undone ad segment status
  ///
  /// In en, this message translates to:
  /// **'Undone'**
  String get episodeAdStatusUndone;

  /// Not an ad button tooltip
  ///
  /// In en, this message translates to:
  /// **'Not an ad'**
  String get episodeNotAnAdTooltip;

  /// Dynamic ad transcript diff header
  ///
  /// In en, this message translates to:
  /// **'Dynamic Ad (heard in audio, not in RSS transcript):'**
  String get episodeDynamicAdHeader;

  /// Dynamic ad fallback description
  ///
  /// In en, this message translates to:
  /// **'Spoken audio absent from RSS transcript.'**
  String get episodeDynamicAdFallback;

  /// Fallback when ad segment has no transcript
  ///
  /// In en, this message translates to:
  /// **'No transcript text available for this segment.'**
  String get episodeNoAdTranscript;

  /// Jump to ad button
  ///
  /// In en, this message translates to:
  /// **'Jump to ad'**
  String get episodeJumpToAd;

  /// Snackbar when ad analysis report copied
  ///
  /// In en, this message translates to:
  /// **'Ad analysis report copied (also saved in Logs)'**
  String get episodeReportCopied;

  /// Copy ad analysis report button
  ///
  /// In en, this message translates to:
  /// **'Copy Report'**
  String get episodeCopyReport;

  /// Podcast inbox screen title
  ///
  /// In en, this message translates to:
  /// **'New Episodes'**
  String get inboxTitle;

  /// Refresh inbox tooltip
  ///
  /// In en, this message translates to:
  /// **'Refresh inbox'**
  String get inboxRefreshTooltip;

  /// Inbox load error
  ///
  /// In en, this message translates to:
  /// **'Error loading inbox: {error}'**
  String inboxLoadError(String error);

  /// Empty podcast inbox screen prompt
  ///
  /// In en, this message translates to:
  /// **'Subscribe to podcasts to see new episodes here.'**
  String get inboxEmptyPrompt;

  /// Message when opening Christmas mix out of season
  ///
  /// In en, this message translates to:
  /// **'Outside your Christmas mix window.'**
  String get smartMixOutsideChristmas;

  /// Smart mix load error
  ///
  /// In en, this message translates to:
  /// **'Could not load mix: {error}'**
  String smartMixLoadError(String error);

  /// Empty smart mix message
  ///
  /// In en, this message translates to:
  /// **'No tracks available for this mix yet.'**
  String get smartMixNoTracks;

  /// AudioMuse-AI mix source badge
  ///
  /// In en, this message translates to:
  /// **'Powered by AudioMuse-AI'**
  String get smartMixSourceAudioMuse;

  /// Hybrid mix source badge
  ///
  /// In en, this message translates to:
  /// **'AudioMuse-AI + Jellyfin'**
  String get smartMixSourceHybrid;

  /// Offline downloaded tracks mix source badge
  ///
  /// In en, this message translates to:
  /// **'Downloaded tracks'**
  String get smartMixSourceDownloaded;

  /// Janthina recommendations mix source badge
  ///
  /// In en, this message translates to:
  /// **'Janthina Recommendations'**
  String get smartMixSourceJanthina;

  /// Jellyfin smart mix source badge
  ///
  /// In en, this message translates to:
  /// **'Jellyfin Smart Mix'**
  String get smartMixSourceJellyfin;

  /// Smart mix source and track count chip
  ///
  /// In en, this message translates to:
  /// **'{source} • {count} tracks'**
  String smartMixChipLabel(String source, int count);

  /// Mix inspector sheet title
  ///
  /// In en, this message translates to:
  /// **'Why \"{title}\"?'**
  String inspectorWhyTitle(String title);

  /// Mix inspector Funnel tab
  ///
  /// In en, this message translates to:
  /// **'Funnel'**
  String get inspectorTabFunnel;

  /// Mix inspector Included tab
  ///
  /// In en, this message translates to:
  /// **'Included'**
  String get inspectorTabIncluded;

  /// Mix inspector Dropped tab
  ///
  /// In en, this message translates to:
  /// **'Dropped'**
  String get inspectorTabDropped;

  /// Note when mix tracks were locally filtered by dislikes
  ///
  /// In en, this message translates to:
  /// **'This report shows the server selection before local dislikes.'**
  String get inspectorLocallyFilteredNote;

  /// Message when mix debug report is unavailable
  ///
  /// In en, this message translates to:
  /// **'No report is available for this exact mix selection.'**
  String get inspectorNoReport;

  /// Mix guide goal heading
  ///
  /// In en, this message translates to:
  /// **'What this mix is going for'**
  String get inspectorWhatMixGoingFor;

  /// Mix guide how-it-works heading
  ///
  /// In en, this message translates to:
  /// **'How it achieves it'**
  String get inspectorHowItAchieves;

  /// Mix guide metrics heading
  ///
  /// In en, this message translates to:
  /// **'Metrics evaluated'**
  String get inspectorMetricsEvaluated;

  /// Recipe stat label
  ///
  /// In en, this message translates to:
  /// **'Recipe'**
  String get inspectorRecipe;

  /// Lane stat label
  ///
  /// In en, this message translates to:
  /// **'Lane'**
  String get inspectorLane;

  /// Active Tags stat label
  ///
  /// In en, this message translates to:
  /// **'Active Tags'**
  String get inspectorActiveTags;

  /// AudioMuse Query stat label
  ///
  /// In en, this message translates to:
  /// **'AudioMuse Query'**
  String get inspectorAudioMuseQuery;

  /// Generation Time stat label
  ///
  /// In en, this message translates to:
  /// **'Generation Time'**
  String get inspectorGenerationTime;

  /// Generation time value in milliseconds
  ///
  /// In en, this message translates to:
  /// **'{ms} ms'**
  String inspectorGenerationTimeMs(int ms);

  /// Candidate Funnel section heading
  ///
  /// In en, this message translates to:
  /// **'Candidate Funnel'**
  String get inspectorCandidateFunnel;

  /// Fetched candidate funnel bar
  ///
  /// In en, this message translates to:
  /// **'Fetched'**
  String get inspectorFetched;

  /// Filtered candidate funnel bar
  ///
  /// In en, this message translates to:
  /// **'Filtered'**
  String get inspectorFiltered;

  /// Selected candidate funnel bar
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get inspectorSelected;

  /// Empty Included tab message
  ///
  /// In en, this message translates to:
  /// **'No track breakdown available.'**
  String get inspectorNoTrackBreakdown;

  /// For You inspector sheet title with mood
  ///
  /// In en, this message translates to:
  /// **'Why these \"{mood}\" suggestions?'**
  String inspectorForYouMoodTitle(String mood);

  /// For You inspector sheet title
  ///
  /// In en, this message translates to:
  /// **'Why these suggestions?'**
  String get inspectorForYouTitle;

  /// For You inspector How it works tab
  ///
  /// In en, this message translates to:
  /// **'How it works'**
  String get inspectorTabHowItWorks;

  /// For You inspector Ranked tab
  ///
  /// In en, this message translates to:
  /// **'Ranked'**
  String get inspectorTabRanked;

  /// For You inspector load error
  ///
  /// In en, this message translates to:
  /// **'Could not load explanation: {error}'**
  String inspectorLoadError(String error);

  /// For You inspector offline message
  ///
  /// In en, this message translates to:
  /// **'No explanation is available while offline.'**
  String get inspectorOfflineUnavailable;

  /// For You inspector Goal heading
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get inspectorGoalHeading;

  /// For You inspector goal description
  ///
  /// In en, this message translates to:
  /// **'Fill your 3-page For You grid (up to 27 tiles) with a diverse blend of personalized mixes and single-song anchors tailored to the active tab or mood.'**
  String get inspectorForYouGoalBody;

  /// For You inspector ranking rules heading
  ///
  /// In en, this message translates to:
  /// **'Ranking formula & rules'**
  String get inspectorRankingRulesHeading;

  /// For You inspector ranking rules body
  ///
  /// In en, this message translates to:
  /// **'• Score = 0.40×Affinity + 0.25×Recency + 0.20×Context − 0.15×Fatigue\n• Kids lane capped at your Kids quota ({quota} slots)\n• Mixes deduplicated via Jaccard overlap ≤ 35%\n• Song anchors limited to 1 tile per artist'**
  String inspectorRankingRulesBody(int quota);

  /// Empty Ranked tab message
  ///
  /// In en, this message translates to:
  /// **'No suggestions returned.'**
  String get inspectorNoSuggestions;

  /// Empty Dropped tab message
  ///
  /// In en, this message translates to:
  /// **'No dropped candidates recorded.'**
  String get inspectorNoDropped;

  /// Playlist song count subtitle in context menu
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song} other{{count} songs}}'**
  String menuPlaylistSongCount(int count);

  /// External artist subtitle in context menu
  ///
  /// In en, this message translates to:
  /// **'Artist · No music in library'**
  String get menuArtistNoMusicInLibrary;

  /// Artist album count subtitle in context menu
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 album} other{{count} albums}}'**
  String menuArtistAlbumCount(int count);

  /// Audiobook author attribution label
  ///
  /// In en, this message translates to:
  /// **'by {author}'**
  String audiobookByAuthor(String author);

  /// Accessibility label combining media title and creator
  ///
  /// In en, this message translates to:
  /// **'{title} by {creator}'**
  String mediaTitleByCreator(String title, String creator);

  /// Title for the Liked Music favorites playlist
  ///
  /// In en, this message translates to:
  /// **'Liked Music'**
  String get playlistLikedMusicTitle;

  /// Error shown when opening an external link fails
  ///
  /// In en, this message translates to:
  /// **'Unable to open link'**
  String get actionOpenAppError;

  /// Confirmation prompt before cancelling a pending media request
  ///
  /// In en, this message translates to:
  /// **'Cancel request for \"{title}\"?'**
  String libraryCancelRequestPrompt(String title);

  /// Chip label to undo an accidental seek or chapter jump
  ///
  /// In en, this message translates to:
  /// **'Back to {time}'**
  String playerUndoSeek(String time);

  /// Remaining listening time adjusted for playback speed
  ///
  /// In en, this message translates to:
  /// **'{remaining} left at {speed}x'**
  String playerRemainingAtSpeed(String remaining, String speed);

  /// Button to extend active sleep timer by 15 minutes
  ///
  /// In en, this message translates to:
  /// **'+15m'**
  String get playerSleepExtend;

  /// Tooltip for editing a bookmark note
  ///
  /// In en, this message translates to:
  /// **'Edit bookmark label'**
  String get bookmarkEditTooltip;

  /// Snackbar action to add a label to a new bookmark
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get bookmarkLabelAction;

  /// Dialog title for naming a bookmark
  ///
  /// In en, this message translates to:
  /// **'Bookmark label'**
  String get bookmarkLabelTitle;

  /// Hint text for bookmark label input
  ///
  /// In en, this message translates to:
  /// **'e.g. Recipe or Start of chapter'**
  String get bookmarkLabelHint;

  /// Hint text for searching the current podcast transcript
  ///
  /// In en, this message translates to:
  /// **'Search transcript…'**
  String get transcriptSearchHint;

  /// Shown when transcript search returns no results
  ///
  /// In en, this message translates to:
  /// **'No matching lines found'**
  String get transcriptSearchEmpty;

  /// Radio preset favoring well-known tracks
  ///
  /// In en, this message translates to:
  /// **'Familiar'**
  String get radioBiasFamiliar;

  /// Default radio ranking preset
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get radioBiasBalanced;

  /// Radio preset favoring lesser-played tracks
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get radioBiasExplore;

  /// Title for the listening statistics screen
  ///
  /// In en, this message translates to:
  /// **'Listening Statistics'**
  String get statsTitle;

  /// Subtitle for settings tile linking to listening statistics
  ///
  /// In en, this message translates to:
  /// **'Top tracks, artists & listening time from plugin history'**
  String get statsSubtitle;

  /// Monthly listening stats period
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get statsPeriodMonth;

  /// Yearly listening stats period
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get statsPeriodYear;

  /// All-time listening stats period
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get statsPeriodAll;

  /// Note shown when stats cover a partial period
  ///
  /// In en, this message translates to:
  /// **'Based on events recorded since the plugin started tracking'**
  String get statsPartialNote;

  /// Label for total play count
  ///
  /// In en, this message translates to:
  /// **'Plays'**
  String get statsTotalPlays;

  /// Label for estimated listening minutes
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get statsTotalMinutes;

  /// Section header for top tracks
  ///
  /// In en, this message translates to:
  /// **'Top tracks'**
  String get statsTopTracks;

  /// Section header for top artists
  ///
  /// In en, this message translates to:
  /// **'Top artists'**
  String get statsTopArtists;

  /// Empty state for listening statistics
  ///
  /// In en, this message translates to:
  /// **'No listening history recorded for this period yet.'**
  String get statsEmpty;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
