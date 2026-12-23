import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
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
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @readerImagePreview.
  ///
  /// In en, this message translates to:
  /// **'View image'**
  String get readerImagePreview;

  /// No description provided for @readerFootnote.
  ///
  /// In en, this message translates to:
  /// **'Footnote {number}'**
  String readerFootnote(String number);

  /// No description provided for @localBookContents.
  ///
  /// In en, this message translates to:
  /// **'Book contents'**
  String get localBookContents;

  /// No description provided for @localNavigationCover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get localNavigationCover;

  /// No description provided for @localNavigationTitlePage.
  ///
  /// In en, this message translates to:
  /// **'Title page'**
  String get localNavigationTitlePage;

  /// No description provided for @localNavigationCredits.
  ///
  /// In en, this message translates to:
  /// **'Credits'**
  String get localNavigationCredits;

  /// No description provided for @localNavigationSynopsis.
  ///
  /// In en, this message translates to:
  /// **'Synopsis'**
  String get localNavigationSynopsis;

  /// No description provided for @localNavigationAuthor.
  ///
  /// In en, this message translates to:
  /// **'About the author'**
  String get localNavigationAuthor;

  /// No description provided for @localNavigationIllustrator.
  ///
  /// In en, this message translates to:
  /// **'About the illustrator'**
  String get localNavigationIllustrator;

  /// No description provided for @localNavigationIllustrations.
  ///
  /// In en, this message translates to:
  /// **'Illustrations'**
  String get localNavigationIllustrations;

  /// No description provided for @localNavigationContents.
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get localNavigationContents;

  /// No description provided for @localNavigationPreface.
  ///
  /// In en, this message translates to:
  /// **'Preface'**
  String get localNavigationPreface;

  /// No description provided for @localNavigationDedication.
  ///
  /// In en, this message translates to:
  /// **'Dedication'**
  String get localNavigationDedication;

  /// No description provided for @readerLocateChapter.
  ///
  /// In en, this message translates to:
  /// **'Locate current chapter'**
  String get readerLocateChapter;

  /// No description provided for @articleContents.
  ///
  /// In en, this message translates to:
  /// **'In-volume contents'**
  String get articleContents;

  /// No description provided for @articleContentsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No in-volume contents. Use the volume list instead.'**
  String get articleContentsEmpty;

  /// No description provided for @volumesTitle.
  ///
  /// In en, this message translates to:
  /// **'Volumes'**
  String get volumesTitle;

  /// No description provided for @volumesLoad.
  ///
  /// In en, this message translates to:
  /// **'Browse volumes and chapters'**
  String get volumesLoad;

  /// No description provided for @volumesDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose a volume or chapter to start reading.'**
  String get volumesDescription;

  /// No description provided for @discoverTagline.
  ///
  /// In en, this message translates to:
  /// **'Find your next chapter.'**
  String get discoverTagline;

  /// No description provided for @offlineEnvironment.
  ///
  /// In en, this message translates to:
  /// **'Offline demo · sample books only'**
  String get offlineEnvironment;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Reading history'**
  String get historyTitle;

  /// No description provided for @historyClear.
  ///
  /// In en, this message translates to:
  /// **'Clear this reading history'**
  String get historyClear;

  /// No description provided for @chapterFallback.
  ///
  /// In en, this message translates to:
  /// **'The saved chapter is no longer listed. Opened a nearby chapter.'**
  String get chapterFallback;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No reading history yet.'**
  String get historyEmpty;

  /// No description provided for @shelfTitle.
  ///
  /// In en, this message translates to:
  /// **'Bookshelf'**
  String get shelfTitle;

  /// No description provided for @noSources.
  ///
  /// In en, this message translates to:
  /// **'No sources available. Saved books remain on your bookshelf.'**
  String get noSources;

  /// No description provided for @discoverEmpty.
  ///
  /// In en, this message translates to:
  /// **'No recommendations available.'**
  String get discoverEmpty;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Import book'**
  String get importTitle;

  /// No description provided for @importPending.
  ///
  /// In en, this message translates to:
  /// **'TXT / EPUB import and Open with Shiori are planned and still in development.'**
  String get importPending;

  /// No description provided for @discoverUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This source has no recommendations. Use Search to find a novel.'**
  String get discoverUnsupported;

  /// No description provided for @discoverTitle.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get discoverTitle;

  /// No description provided for @shelfEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your bookshelf is empty.'**
  String get shelfEmpty;

  /// No description provided for @shelfLayout.
  ///
  /// In en, this message translates to:
  /// **'Switch bookshelf layout'**
  String get shelfLayout;

  /// No description provided for @nextChapter.
  ///
  /// In en, this message translates to:
  /// **'Next chapter'**
  String get nextChapter;

  /// No description provided for @previousChapter.
  ///
  /// In en, this message translates to:
  /// **'Previous chapter'**
  String get previousChapter;

  /// No description provided for @catalogUnnamedVolume.
  ///
  /// In en, this message translates to:
  /// **'Untitled volume'**
  String get catalogUnnamedVolume;

  /// No description provided for @catalogStale.
  ///
  /// In en, this message translates to:
  /// **'Saved contents may be out of date.'**
  String get catalogStale;

  /// No description provided for @catalogEmpty.
  ///
  /// In en, this message translates to:
  /// **'No chapters available.'**
  String get catalogEmpty;

  /// No description provided for @detailRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh details'**
  String get detailRefresh;

  /// No description provided for @detailStale.
  ///
  /// In en, this message translates to:
  /// **'Saved details may be out of date.'**
  String get detailStale;

  /// No description provided for @detailStart.
  ///
  /// In en, this message translates to:
  /// **'Start reading'**
  String get detailStart;

  /// No description provided for @detailContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get detailContinue;

  /// No description provided for @homeLastRead.
  ///
  /// In en, this message translates to:
  /// **'Last read {time}'**
  String homeLastRead(String time);

  /// No description provided for @homeYesterdayAt.
  ///
  /// In en, this message translates to:
  /// **'yesterday at {time}'**
  String homeYesterdayAt(String time);

  /// No description provided for @detailAddShelf.
  ///
  /// In en, this message translates to:
  /// **'Add to bookshelf'**
  String get detailAddShelf;

  /// No description provided for @detailRemoveShelf.
  ///
  /// In en, this message translates to:
  /// **'Remove from bookshelf'**
  String get detailRemoveShelf;

  /// No description provided for @shelfDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get shelfDelete;

  /// No description provided for @onlineRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove from bookshelf?'**
  String get onlineRemoveTitle;

  /// No description provided for @onlineRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get onlineRemoveConfirm;

  /// No description provided for @localDeleteBook.
  ///
  /// In en, this message translates to:
  /// **'Delete local book'**
  String get localDeleteBook;

  /// No description provided for @onlineRemoveMessage.
  ///
  /// In en, this message translates to:
  /// **'This also clears the book’s cache, reading progress and bookmarks. Next time you’ll start from the beginning.'**
  String get onlineRemoveMessage;

  /// No description provided for @onlineBookRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed from bookshelf'**
  String get onlineBookRemoved;

  /// No description provided for @onlineRemovePartial.
  ///
  /// In en, this message translates to:
  /// **'The cache was cleared, but the book couldn’t be removed from your bookshelf.'**
  String get onlineRemovePartial;

  /// No description provided for @bookDeleteAndRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get bookDeleteAndRemove;

  /// No description provided for @bookBatchMixedAction.
  ///
  /// In en, this message translates to:
  /// **'Delete and remove'**
  String get bookBatchMixedAction;

  /// No description provided for @detailActionsPending.
  ///
  /// In en, this message translates to:
  /// **'Unavailable reading and bookshelf actions are still in development.'**
  String get detailActionsPending;

  /// No description provided for @detailSynopsis.
  ///
  /// In en, this message translates to:
  /// **'Synopsis'**
  String get detailSynopsis;

  /// No description provided for @detailOnShelf.
  ///
  /// In en, this message translates to:
  /// **'In bookshelf'**
  String get detailOnShelf;

  /// No description provided for @detailShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get detailShowMore;

  /// No description provided for @detailShowLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get detailShowLess;

  /// No description provided for @detailNoSynopsis.
  ///
  /// In en, this message translates to:
  /// **'No synopsis available.'**
  String get detailNoSynopsis;

  /// No description provided for @detailCover.
  ///
  /// In en, this message translates to:
  /// **'Book cover'**
  String get detailCover;

  /// No description provided for @detailStatusUnknown.
  ///
  /// In en, this message translates to:
  /// **'Publication status unavailable'**
  String get detailStatusUnknown;

  /// No description provided for @detailStatusOngoing.
  ///
  /// In en, this message translates to:
  /// **'Ongoing'**
  String get detailStatusOngoing;

  /// No description provided for @detailStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get detailStatusCompleted;

  /// No description provided for @detailStatusHiatus.
  ///
  /// In en, this message translates to:
  /// **'On hiatus'**
  String get detailStatusHiatus;

  /// No description provided for @searchKeyword.
  ///
  /// In en, this message translates to:
  /// **'Title or keyword'**
  String get searchKeyword;

  /// No description provided for @searchInitial.
  ///
  /// In en, this message translates to:
  /// **'Recent searches will appear here.'**
  String get searchInitial;

  /// No description provided for @searchRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchRecent;

  /// No description provided for @searchClearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get searchClearHistory;

  /// No description provided for @searchClearHistoryBody.
  ///
  /// In en, this message translates to:
  /// **'This removes all recent searches from this device.'**
  String get searchClearHistoryBody;

  /// No description provided for @searchClearHistoryConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get searchClearHistoryConfirm;

  /// No description provided for @searchClearHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear recent searches?'**
  String get searchClearHistoryTitle;

  /// No description provided for @searchHistoryReadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load recent searches.'**
  String get searchHistoryReadError;

  /// No description provided for @searchHistoryWriteError.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save changes to recent searches.'**
  String get searchHistoryWriteError;

  /// No description provided for @searchRemoveQuery.
  ///
  /// In en, this message translates to:
  /// **'Remove “{query}” from recent searches'**
  String searchRemoveQuery(String query);

  /// No description provided for @searchResults.
  ///
  /// In en, this message translates to:
  /// **'Search results'**
  String get searchResults;

  /// No description provided for @searchLoaded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book loaded} other{{count} books loaded}}'**
  String searchLoaded(int count);

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No novels found. Try another keyword.'**
  String get searchNoResults;

  /// No description provided for @searchNoMore.
  ///
  /// In en, this message translates to:
  /// **'All results shown'**
  String get searchNoMore;

  /// No description provided for @searchDraftNotice.
  ///
  /// In en, this message translates to:
  /// **'Your keywords have changed. Choose Search to update the results.'**
  String get searchDraftNotice;

  /// No description provided for @searchResultsFor.
  ///
  /// In en, this message translates to:
  /// **'Results for “{query}”'**
  String searchResultsFor(String query);

  /// No description provided for @devSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline search'**
  String get devSearchTitle;

  /// No description provided for @devSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search “a” to try pagination and view offline novel details.'**
  String get devSearchHint;

  /// No description provided for @readerImageNotCached.
  ///
  /// In en, this message translates to:
  /// **'Image not cached'**
  String get readerImageNotCached;

  /// No description provided for @readerImageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load image'**
  String get readerImageLoadFailed;

  /// No description provided for @readerImageInvalid.
  ///
  /// In en, this message translates to:
  /// **'Can’t display this image'**
  String get readerImageInvalid;

  /// No description provided for @readerNotCached.
  ///
  /// In en, this message translates to:
  /// **'Not cached'**
  String get readerNotCached;

  /// No description provided for @readerPaused.
  ///
  /// In en, this message translates to:
  /// **'Reading paused'**
  String get readerPaused;

  /// No description provided for @readerRemoved.
  ///
  /// In en, this message translates to:
  /// **'Book removed from shelf'**
  String get readerRemoved;

  /// No description provided for @readerRemovedDetails.
  ///
  /// In en, this message translates to:
  /// **'The cache, reading progress and bookmarks for this book have been cleared.'**
  String get readerRemovedDetails;

  /// No description provided for @readerImagePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Illustration'**
  String get readerImagePlaceholder;

  /// No description provided for @readerAudioPlay.
  ///
  /// In en, this message translates to:
  /// **'Play audio'**
  String get readerAudioPlay;

  /// No description provided for @readerAudioPause.
  ///
  /// In en, this message translates to:
  /// **'Pause audio'**
  String get readerAudioPause;

  /// No description provided for @readerAudioUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Audio unavailable'**
  String get readerAudioUnavailable;

  /// No description provided for @readerAudioFailed.
  ///
  /// In en, this message translates to:
  /// **'Audio playback failed. Tap to retry.'**
  String get readerAudioFailed;

  /// No description provided for @hideReaderControls.
  ///
  /// In en, this message translates to:
  /// **'Hide reading controls'**
  String get hideReaderControls;

  /// No description provided for @showReaderControls.
  ///
  /// In en, this message translates to:
  /// **'Show reading controls'**
  String get showReaderControls;

  /// No description provided for @readerExperimentAction.
  ///
  /// In en, this message translates to:
  /// **'Viewport experiment'**
  String get readerExperimentAction;

  /// No description provided for @accessRestrictedMessage.
  ///
  /// In en, this message translates to:
  /// **'Access to this content is restricted.'**
  String get accessRestrictedMessage;

  /// No description provided for @detailChapterCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 chapter} other{{count} chapters}}'**
  String detailChapterCount(int count);

  /// No description provided for @detailEntryCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry} other{{count} entries}}'**
  String detailEntryCount(int count);

  /// No description provided for @detailCurrentChapter.
  ///
  /// In en, this message translates to:
  /// **'Last read: {title}'**
  String detailCurrentChapter(String title);

  /// No description provided for @catalogTitle.
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get catalogTitle;

  /// No description provided for @catalogRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh contents'**
  String get catalogRefresh;

  /// No description provided for @catalogLastFetched.
  ///
  /// In en, this message translates to:
  /// **'Last fetched: {time}'**
  String catalogLastFetched(String time);

  /// No description provided for @loadMoreAction.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get loadMoreAction;

  /// No description provided for @openReaderAction.
  ///
  /// In en, this message translates to:
  /// **'Open reader'**
  String get openReaderAction;

  /// No description provided for @pagedReading.
  ///
  /// In en, this message translates to:
  /// **'Paged'**
  String get pagedReading;

  /// No description provided for @scrollReading.
  ///
  /// In en, this message translates to:
  /// **'Scroll'**
  String get scrollReading;

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Shiori'**
  String get appTitle;

  /// No description provided for @appClosing.
  ///
  /// In en, this message translates to:
  /// **'Closing Shiori…'**
  String get appClosing;

  /// No description provided for @backAction.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get backAction;

  /// No description provided for @connectionFailureMessage.
  ///
  /// In en, this message translates to:
  /// **'Unable to connect. Check your network and try again.'**
  String get connectionFailureMessage;

  /// No description provided for @databaseFailureMessage.
  ///
  /// In en, this message translates to:
  /// **'Could not read or save local data. The operation did not finish.'**
  String get databaseFailureMessage;

  /// No description provided for @featurePending.
  ///
  /// In en, this message translates to:
  /// **'This feature is still in development.'**
  String get featurePending;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @loadingSettings.
  ///
  /// In en, this message translates to:
  /// **'Loading settings'**
  String get loadingSettings;

  /// No description provided for @notFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'This content could not be found.'**
  String get notFoundMessage;

  /// No description provided for @novelDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Novel details'**
  String get novelDetailsTitle;

  /// No description provided for @parseFailureMessage.
  ///
  /// In en, this message translates to:
  /// **'Could not read the content returned by the source.'**
  String get parseFailureMessage;

  /// No description provided for @rateLimitedMessage.
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Please try again later.'**
  String get rateLimitedMessage;

  /// No description provided for @readCacheAction.
  ///
  /// In en, this message translates to:
  /// **'Read cached content'**
  String get readCacheAction;

  /// No description provided for @readerTitle.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get readerTitle;

  /// No description provided for @readingFeaturesPending.
  ///
  /// In en, this message translates to:
  /// **'Reading features are coming soon.'**
  String get readingFeaturesPending;

  /// No description provided for @libraryReload.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get libraryReload;

  /// No description provided for @shelfLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load your bookshelf'**
  String get shelfLoadFailed;

  /// No description provided for @localBooksLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load your local books'**
  String get localBooksLoadFailed;

  /// No description provided for @libraryRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t refresh. Showing the last available list.'**
  String get libraryRefreshFailed;

  /// No description provided for @importViewDetails.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get importViewDetails;

  /// No description provided for @offlineEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No offline content yet'**
  String get offlineEmptyTitle;

  /// No description provided for @offlineEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Chapters cached while you read online will appear here.'**
  String get offlineEmptyHint;

  /// No description provided for @retryCountdown.
  ///
  /// In en, this message translates to:
  /// **'Retry in {seconds}s'**
  String retryCountdown(int seconds);

  /// No description provided for @retryAction.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryAction;

  /// No description provided for @searchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchTitle;

  /// No description provided for @sessionFailureMessage.
  ///
  /// In en, this message translates to:
  /// **'Could not access the source. Try again later.'**
  String get sessionFailureMessage;

  /// No description provided for @sourceUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'The content service is temporarily unavailable. Try again later.'**
  String get sourceUnavailableMessage;

  /// No description provided for @tooLargeMessage.
  ///
  /// In en, this message translates to:
  /// **'This content is too large to process.'**
  String get tooLargeMessage;

  /// No description provided for @unsupportedMessage.
  ///
  /// In en, this message translates to:
  /// **'This feature is not supported yet.'**
  String get unsupportedMessage;

  /// No description provided for @unrecognizedSourceResponseMessage.
  ///
  /// In en, this message translates to:
  /// **'The source could not complete this request.'**
  String get unrecognizedSourceResponseMessage;

  /// No description provided for @readerSettings.
  ///
  /// In en, this message translates to:
  /// **'Reading settings'**
  String get readerSettings;

  /// No description provided for @readerFontSize.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get readerFontSize;

  /// No description provided for @readerLineHeight.
  ///
  /// In en, this message translates to:
  /// **'Line height'**
  String get readerLineHeight;

  /// No description provided for @readerParagraphSpacing.
  ///
  /// In en, this message translates to:
  /// **'Paragraph spacing'**
  String get readerParagraphSpacing;

  /// No description provided for @readerHorizontalPadding.
  ///
  /// In en, this message translates to:
  /// **'Side margins'**
  String get readerHorizontalPadding;

  /// No description provided for @readerThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get readerThemeSystem;

  /// No description provided for @readerThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get readerThemeLight;

  /// No description provided for @readerThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get readerThemeDark;

  /// No description provided for @readerSettingsFailure.
  ///
  /// In en, this message translates to:
  /// **'Could not load or save reading settings.'**
  String get readerSettingsFailure;

  /// No description provided for @readerReset.
  ///
  /// In en, this message translates to:
  /// **'Reset defaults'**
  String get readerReset;

  /// No description provided for @readerProgressNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved'**
  String get readerProgressNotSaved;

  /// No description provided for @readerProgressSavingPaused.
  ///
  /// In en, this message translates to:
  /// **'Saving paused'**
  String get readerProgressSavingPaused;

  /// No description provided for @readerRetrySaveProgress.
  ///
  /// In en, this message translates to:
  /// **'Retry saving progress'**
  String get readerRetrySaveProgress;

  /// No description provided for @readerRetryReadProgress.
  ///
  /// In en, this message translates to:
  /// **'Retry reading progress'**
  String get readerRetryReadProgress;

  /// No description provided for @readerProgressUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Reading progress not saved. Tap to retry.'**
  String get readerProgressUnsaved;

  /// No description provided for @labTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme Lab'**
  String get labTitle;

  /// No description provided for @labNotice.
  ///
  /// In en, this message translates to:
  /// **'Offline visual prototype · no library changes'**
  String get labNotice;

  /// No description provided for @labShelf.
  ///
  /// In en, this message translates to:
  /// **'Bookshelf'**
  String get labShelf;

  /// No description provided for @labDetail.
  ///
  /// In en, this message translates to:
  /// **'Book details'**
  String get labDetail;

  /// No description provided for @labReader.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get labReader;

  /// No description provided for @labContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get labContinue;

  /// No description provided for @labMyBooks.
  ///
  /// In en, this message translates to:
  /// **'My books'**
  String get labMyBooks;

  /// No description provided for @labDiscover.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get labDiscover;

  /// No description provided for @labChapter.
  ///
  /// In en, this message translates to:
  /// **'Chapter 1 · The last train'**
  String get labChapter;

  /// No description provided for @labProgress.
  ///
  /// In en, this message translates to:
  /// **'Chapter 36%'**
  String get labProgress;

  /// No description provided for @labAuthor.
  ///
  /// In en, this message translates to:
  /// **'Shiori Studio'**
  String get labAuthor;

  /// No description provided for @labBook1.
  ///
  /// In en, this message translates to:
  /// **'The Station Beyond Summer'**
  String get labBook1;

  /// No description provided for @labBook2.
  ///
  /// In en, this message translates to:
  /// **'Letters to the Moon'**
  String get labBook2;

  /// No description provided for @labBook3.
  ///
  /// In en, this message translates to:
  /// **'A City in the Rain'**
  String get labBook3;

  /// No description provided for @labBook4.
  ///
  /// In en, this message translates to:
  /// **'Where the Sea Begins'**
  String get labBook4;

  /// No description provided for @labLongTitle.
  ///
  /// In en, this message translates to:
  /// **'The day we followed the last train beyond summer, and found a letter addressed to tomorrow'**
  String get labLongTitle;

  /// No description provided for @labSynopsis.
  ///
  /// In en, this message translates to:
  /// **'At a station with no name, a letter arrives every summer. This time, its sender is someone who has not yet been born. A quiet journey through seaside towns, small promises, and the space between two departures.'**
  String get labSynopsis;

  /// No description provided for @labParagraph.
  ///
  /// In en, this message translates to:
  /// **'The platform was quiet. Beyond the tracks, the sea held the last light of the afternoon. She opened the envelope carefully, as though the summer itself might slip out.\nThe letter began with a date from tomorrow. Somewhere behind her, a bell rang once.'**
  String get labParagraph;

  /// No description provided for @labCatalog.
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get labCatalog;

  /// No description provided for @labSave.
  ///
  /// In en, this message translates to:
  /// **'Add to bookshelf'**
  String get labSave;

  /// No description provided for @labSaved.
  ///
  /// In en, this message translates to:
  /// **'On your bookshelf'**
  String get labSaved;

  /// No description provided for @labEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your next story is waiting.'**
  String get labEmpty;

  /// No description provided for @labSearch.
  ///
  /// In en, this message translates to:
  /// **'Find a book'**
  String get labSearch;

  /// No description provided for @labImport.
  ///
  /// In en, this message translates to:
  /// **'Import a file'**
  String get labImport;

  /// No description provided for @labNormal.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get labNormal;

  /// No description provided for @labLong.
  ///
  /// In en, this message translates to:
  /// **'Long titles'**
  String get labLong;

  /// No description provided for @labMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing cover'**
  String get labMissing;

  /// No description provided for @labEmptyState.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get labEmptyState;

  /// No description provided for @labLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get labLoading;

  /// No description provided for @labError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get labError;

  /// No description provided for @labPreviewAction.
  ///
  /// In en, this message translates to:
  /// **'Preview only — this action will be connected in the feature task.'**
  String get labPreviewAction;

  /// No description provided for @labSize.
  ///
  /// In en, this message translates to:
  /// **'Canvas width'**
  String get labSize;

  /// No description provided for @labScale.
  ///
  /// In en, this message translates to:
  /// **'Text scale'**
  String get labScale;

  /// No description provided for @labNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get labNight;

  /// No description provided for @labIllustration.
  ///
  /// In en, this message translates to:
  /// **'Original geometric cover illustration'**
  String get labIllustration;

  /// No description provided for @labSettings.
  ///
  /// In en, this message translates to:
  /// **'Reading settings'**
  String get labSettings;

  /// No description provided for @labFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen preview'**
  String get labFullscreen;

  /// No description provided for @readerRestoreNearby.
  ///
  /// In en, this message translates to:
  /// **'Content changed. Restored to a nearby position.'**
  String get readerRestoreNearby;

  /// No description provided for @readerRestoreReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load saved progress. Saving is paused. Tap to retry.'**
  String get readerRestoreReadFailed;

  /// No description provided for @appAppearance.
  ///
  /// In en, this message translates to:
  /// **'App appearance'**
  String get appAppearance;

  /// No description provided for @appAppearanceDescription.
  ///
  /// In en, this message translates to:
  /// **'Reader paper and light or dark mode are set separately.'**
  String get appAppearanceDescription;

  /// No description provided for @readerColors.
  ///
  /// In en, this message translates to:
  /// **'Reading colors'**
  String get readerColors;

  /// No description provided for @readerPaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get readerPaper;

  /// No description provided for @readerWarm.
  ///
  /// In en, this message translates to:
  /// **'Warm paper'**
  String get readerWarm;

  /// No description provided for @readerNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get readerNight;

  /// No description provided for @readerPageTurn.
  ///
  /// In en, this message translates to:
  /// **'Page turn'**
  String get readerPageTurn;

  /// No description provided for @readerPageTurnCurl.
  ///
  /// In en, this message translates to:
  /// **'Curl'**
  String get readerPageTurnCurl;

  /// No description provided for @readerPageTurnCover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get readerPageTurnCover;

  /// No description provided for @readerPageTurnSlide.
  ///
  /// In en, this message translates to:
  /// **'Slide'**
  String get readerPageTurnSlide;

  /// No description provided for @readerPageTurnNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get readerPageTurnNone;

  /// No description provided for @readerControlsHint.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get readerControlsHint;

  /// No description provided for @readerSwipeHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe to turn pages'**
  String get readerSwipeHint;

  /// No description provided for @readerTurnHint.
  ///
  /// In en, this message translates to:
  /// **'Turn pages'**
  String get readerTurnHint;

  /// No description provided for @readerWheelHint.
  ///
  /// In en, this message translates to:
  /// **'Scroll to turn pages'**
  String get readerWheelHint;

  /// No description provided for @readerToggleHint.
  ///
  /// In en, this message translates to:
  /// **'Toggle controls'**
  String get readerToggleHint;

  /// No description provided for @readerGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get readerGotIt;

  /// No description provided for @readerPreviousPage.
  ///
  /// In en, this message translates to:
  /// **'Prev'**
  String get readerPreviousPage;

  /// No description provided for @readerNextPage.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get readerNextPage;

  /// No description provided for @readerChapterProgress.
  ///
  /// In en, this message translates to:
  /// **'Chapter {percent}%'**
  String readerChapterProgress(String percent);

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get moreActions;

  /// No description provided for @readerProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get readerProgressLabel;

  /// No description provided for @readerShortcutTooltip.
  ///
  /// In en, this message translates to:
  /// **'{action} ({shortcut})'**
  String readerShortcutTooltip(String action, String shortcut);

  /// No description provided for @shelfGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get shelfGrid;

  /// No description provided for @shelfList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get shelfList;

  /// No description provided for @homeShelf.
  ///
  /// In en, this message translates to:
  /// **'My bookshelf'**
  String get homeShelf;

  /// No description provided for @homeNavigation.
  ///
  /// In en, this message translates to:
  /// **'Main navigation'**
  String get homeNavigation;

  /// No description provided for @homeSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get homeSettingsTitle;

  /// No description provided for @homeSettingsStorage.
  ///
  /// In en, this message translates to:
  /// **'Books and storage'**
  String get homeSettingsStorage;

  /// No description provided for @homeSettingsLocalBooksDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage imported books'**
  String get homeSettingsLocalBooksDescription;

  /// No description provided for @homeSettingsOfflineDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage cached reading content'**
  String get homeSettingsOfflineDescription;

  /// No description provided for @allChapters.
  ///
  /// In en, this message translates to:
  /// **'All chapters'**
  String get allChapters;

  /// No description provided for @onlineSource.
  ///
  /// In en, this message translates to:
  /// **'Online source'**
  String get onlineSource;

  /// No description provided for @shelfDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get shelfDetails;

  /// No description provided for @shelfRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get shelfRemove;

  /// No description provided for @shelfBookCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}}'**
  String shelfBookCount(int count);

  /// No description provided for @launchTagline.
  ///
  /// In en, this message translates to:
  /// **'Your story continues'**
  String get launchTagline;

  /// No description provided for @launchLoading.
  ///
  /// In en, this message translates to:
  /// **'Preparing your library…'**
  String get launchLoading;

  /// No description provided for @cacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline content'**
  String get cacheTitle;

  /// No description provided for @cacheTextSize.
  ///
  /// In en, this message translates to:
  /// **'Text and book details {size}'**
  String cacheTextSize(String size);

  /// No description provided for @cacheImageSize.
  ///
  /// In en, this message translates to:
  /// **'Images {size}'**
  String cacheImageSize(String size);

  /// No description provided for @cacheUntitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled book'**
  String get cacheUntitled;

  /// No description provided for @cacheRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get cacheRefresh;

  /// No description provided for @cacheOfflineHint.
  ///
  /// In en, this message translates to:
  /// **'Cached chapters are available offline. You need an internet connection to load missing illustrations.\n\nThe app may clear cached content to free up space.'**
  String get cacheOfflineHint;

  /// No description provided for @cacheChapterStatus.
  ///
  /// In en, this message translates to:
  /// **'Illustrations cached: {saved}/{total}'**
  String cacheChapterStatus(int saved, int total);

  /// No description provided for @cacheStored.
  ///
  /// In en, this message translates to:
  /// **'Storage used'**
  String get cacheStored;

  /// No description provided for @cacheBooks.
  ///
  /// In en, this message translates to:
  /// **'Available offline'**
  String get cacheBooks;

  /// No description provided for @cacheCounts.
  ///
  /// In en, this message translates to:
  /// **'{books, plural, =1{1 book} other{{books} books}} · {chapters, plural, =1{1 chapter} other{{chapters} chapters}}'**
  String cacheCounts(int books, int chapters);

  /// No description provided for @cacheAbout.
  ///
  /// In en, this message translates to:
  /// **'About offline reading'**
  String get cacheAbout;

  /// No description provided for @cacheTextOnly.
  ///
  /// In en, this message translates to:
  /// **'Text only'**
  String get cacheTextOnly;

  /// No description provided for @cacheAllImages.
  ///
  /// In en, this message translates to:
  /// **'All illustrations cached'**
  String get cacheAllImages;

  /// No description provided for @cacheNoImages.
  ///
  /// In en, this message translates to:
  /// **'No illustrations'**
  String get cacheNoImages;

  /// No description provided for @cacheChapterCount.
  ///
  /// In en, this message translates to:
  /// **'{chapters, plural, =1{1 chapter} other{{chapters} chapters}}'**
  String cacheChapterCount(int chapters);

  /// No description provided for @cacheNoChapters.
  ///
  /// In en, this message translates to:
  /// **'Metadata only · No offline chapters'**
  String get cacheNoChapters;

  /// No description provided for @cacheClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all cache'**
  String get cacheClearAll;

  /// No description provided for @cacheEmpty.
  ///
  /// In en, this message translates to:
  /// **'No cached chapters yet'**
  String get cacheEmpty;

  /// No description provided for @cacheClearTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear all cache?'**
  String get cacheClearTitle;

  /// No description provided for @cacheClearBookTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear this book’s cache?'**
  String get cacheClearBookTitle;

  /// No description provided for @cacheUnnamedBook.
  ///
  /// In en, this message translates to:
  /// **'This book'**
  String get cacheUnnamedBook;

  /// No description provided for @cacheClearBookCount.
  ///
  /// In en, this message translates to:
  /// **'{chapters, plural, =1{1 offline chapter} other{{chapters} offline chapters}}'**
  String cacheClearBookCount(int chapters);

  /// No description provided for @cacheClearAllCount.
  ///
  /// In en, this message translates to:
  /// **'{books, plural, =1{1 offline book} other{{books} offline books}} · {chapters, plural, =1{1 chapter} other{{chapters} chapters}}'**
  String cacheClearAllCount(int books, int chapters);

  /// No description provided for @cacheClearAllExplanation.
  ///
  /// In en, this message translates to:
  /// **'This clears cached chapters, tables of contents, book details and images for all online books. You may need to reconnect to read them again.\n\nLocal books, your bookshelf, progress and bookmarks won’t be affected.'**
  String get cacheClearAllExplanation;

  /// No description provided for @cacheClearExplanation.
  ///
  /// In en, this message translates to:
  /// **'You may need an internet connection to read this book again. Your bookshelf, progress and bookmarks will be kept.'**
  String get cacheClearExplanation;

  /// No description provided for @cacheBookCleared.
  ///
  /// In en, this message translates to:
  /// **'Book cache cleared'**
  String get cacheBookCleared;

  /// No description provided for @cacheAllCleared.
  ///
  /// In en, this message translates to:
  /// **'All cache cleared'**
  String get cacheAllCleared;

  /// No description provided for @cacheClearBook.
  ///
  /// In en, this message translates to:
  /// **'Clear book cache'**
  String get cacheClearBook;

  /// No description provided for @cacheCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cacheCancel;

  /// No description provided for @cacheClear.
  ///
  /// In en, this message translates to:
  /// **'Clear cache'**
  String get cacheClear;

  /// No description provided for @prefetchTitle.
  ///
  /// In en, this message translates to:
  /// **'Reading cache'**
  String get prefetchTitle;

  /// No description provided for @prefetchSettings.
  ///
  /// In en, this message translates to:
  /// **'Cache settings'**
  String get prefetchSettings;

  /// No description provided for @prefetchGlobal.
  ///
  /// In en, this message translates to:
  /// **'Both settings apply to all online books.'**
  String get prefetchGlobal;

  /// No description provided for @prefetchCurrent.
  ///
  /// In en, this message translates to:
  /// **'Cache images in this chapter'**
  String get prefetchCurrent;

  /// No description provided for @prefetchNext.
  ///
  /// In en, this message translates to:
  /// **'Cache the next chapter in advance'**
  String get prefetchNext;

  /// No description provided for @prefetchChoose.
  ///
  /// In en, this message translates to:
  /// **'Chapter to cache'**
  String get prefetchChoose;

  /// No description provided for @prefetchAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get prefetchAutomatic;

  /// No description provided for @prefetchFollow.
  ///
  /// In en, this message translates to:
  /// **'Auto-cache next chapter'**
  String get prefetchFollow;

  /// No description provided for @prefetchManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get prefetchManual;

  /// No description provided for @prefetchManualPick.
  ///
  /// In en, this message translates to:
  /// **'Choose manually'**
  String get prefetchManualPick;

  /// No description provided for @prefetchNone.
  ///
  /// In en, this message translates to:
  /// **'Off for this chapter'**
  String get prefetchNone;

  /// No description provided for @prefetchAutoTarget.
  ///
  /// In en, this message translates to:
  /// **'Auto-cache'**
  String get prefetchAutoTarget;

  /// No description provided for @prefetchWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to preload'**
  String get prefetchWaiting;

  /// No description provided for @prefetchNoNext.
  ///
  /// In en, this message translates to:
  /// **'Last chapter reached'**
  String get prefetchNoNext;

  /// No description provided for @prefetchOrderPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for contents'**
  String get prefetchOrderPending;

  /// No description provided for @prefetchAutoHint.
  ///
  /// In en, this message translates to:
  /// **'Caches the full text and first 4 images of the next chapter.'**
  String get prefetchAutoHint;

  /// No description provided for @prefetchManualHint.
  ///
  /// In en, this message translates to:
  /// **'Caches the full text and all images of the selected chapter.'**
  String get prefetchManualHint;

  /// No description provided for @prefetchScopeHint.
  ///
  /// In en, this message translates to:
  /// **'Includes all text and images. Reading order stays the same.'**
  String get prefetchScopeHint;

  /// No description provided for @prefetchNotice.
  ///
  /// In en, this message translates to:
  /// **'Preloading may use data: next chapter and first 4 images.'**
  String get prefetchNotice;

  /// No description provided for @prefetchTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Stop preloading'**
  String get prefetchTurnOff;

  /// No description provided for @prefetchPick.
  ///
  /// In en, this message translates to:
  /// **'Choose a chapter'**
  String get prefetchPick;

  /// No description provided for @prefetchReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get prefetchReading;

  /// No description provided for @prefetchNoTarget.
  ///
  /// In en, this message translates to:
  /// **'Off for this chapter'**
  String get prefetchNoTarget;

  /// No description provided for @prefetchNoOptions.
  ///
  /// In en, this message translates to:
  /// **'No other chapters available'**
  String get prefetchNoOptions;

  /// No description provided for @prefetchUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Selected chapter unavailable'**
  String get prefetchUnavailable;

  /// No description provided for @prefetchNextOff.
  ///
  /// In en, this message translates to:
  /// **'Preloading off'**
  String get prefetchNextOff;

  /// No description provided for @prefetchOff.
  ///
  /// In en, this message translates to:
  /// **'Automatic caching is off'**
  String get prefetchOff;

  /// No description provided for @prefetchPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get prefetchPause;

  /// No description provided for @prefetchResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get prefetchResume;

  /// No description provided for @prefetchMore.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get prefetchMore;

  /// No description provided for @prefetchIdle.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get prefetchIdle;

  /// No description provided for @prefetchRunning.
  ///
  /// In en, this message translates to:
  /// **'Caching'**
  String get prefetchRunning;

  /// No description provided for @prefetchImages.
  ///
  /// In en, this message translates to:
  /// **'Images in this chapter'**
  String get prefetchImages;

  /// No description provided for @prefetchTarget.
  ///
  /// In en, this message translates to:
  /// **'Next chapter'**
  String get prefetchTarget;

  /// No description provided for @prefetchSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected chapter'**
  String get prefetchSelected;

  /// No description provided for @prefetchWithSelected.
  ///
  /// In en, this message translates to:
  /// **'Current images and selected chapter'**
  String get prefetchWithSelected;

  /// No description provided for @prefetchBoth.
  ///
  /// In en, this message translates to:
  /// **'Images in this chapter and the next chapter'**
  String get prefetchBoth;

  /// No description provided for @prefetchPaused.
  ///
  /// In en, this message translates to:
  /// **'Caching paused'**
  String get prefetchPaused;

  /// No description provided for @prefetchBudget.
  ///
  /// In en, this message translates to:
  /// **'Cache limit reached'**
  String get prefetchBudget;

  /// No description provided for @prefetchPartial.
  ///
  /// In en, this message translates to:
  /// **'Some content could not be cached'**
  String get prefetchPartial;

  /// No description provided for @prefetchFailures.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item failed} other{{count} items failed}}'**
  String prefetchFailures(int count);

  /// No description provided for @prefetchComplete.
  ///
  /// In en, this message translates to:
  /// **'Caching complete'**
  String get prefetchComplete;

  /// No description provided for @prefetchSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save your choice. Please retry.'**
  String get prefetchSaveFailed;

  /// No description provided for @cacheFailureMessage.
  ///
  /// In en, this message translates to:
  /// **'The cache is unavailable. Content may not have been saved locally.'**
  String get cacheFailureMessage;

  /// No description provided for @cacheMissMessage.
  ///
  /// In en, this message translates to:
  /// **'No cached content is available. Connect to the internet and try again.'**
  String get cacheMissMessage;

  /// No description provided for @importReceivedOne.
  ///
  /// In en, this message translates to:
  /// **'Received “{title}”'**
  String importReceivedOne(String title);

  /// No description provided for @importReceivedCount.
  ///
  /// In en, this message translates to:
  /// **'Received {count} files'**
  String importReceivedCount(int count);

  /// No description provided for @importReceivedTotal.
  ///
  /// In en, this message translates to:
  /// **'{added} new · {total} files pending'**
  String importReceivedTotal(int added, int total);

  /// No description provided for @importAlreadyPending.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{This file is already awaiting import.} other{All {count} files are already awaiting import.}}'**
  String importAlreadyPending(int count);

  /// No description provided for @importDuplicatesSkipped.
  ///
  /// In en, this message translates to:
  /// **'Received {added} · Skipped {skipped} {skipped, plural, =1{duplicate} other{duplicates}}'**
  String importDuplicatesSkipped(int added, int skipped);

  /// No description provided for @importDeliveryBusy.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Review the pending file first.} other{Review the {count} pending files first.}}'**
  String importDeliveryBusy(int count);

  /// No description provided for @importReceiveUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read the file. Share or open it again.'**
  String get importReceiveUnreadable;

  /// No description provided for @importReceiveUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Only TXT and EPUB files are supported.'**
  String get importReceiveUnsupported;

  /// No description provided for @importReceiveUncertain.
  ///
  /// In en, this message translates to:
  /// **'Files may have arrived. Check pending imports first.'**
  String get importReceiveUncertain;

  /// No description provided for @importReceiveFull.
  ///
  /// In en, this message translates to:
  /// **'The inbox is full. Review pending files first.'**
  String get importReceiveFull;

  /// No description provided for @importReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get importReview;

  /// No description provided for @importCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get importCancel;

  /// No description provided for @importReceiving.
  ///
  /// In en, this message translates to:
  /// **'Copying file…'**
  String get importReceiving;

  /// No description provided for @importProcessing.
  ///
  /// In en, this message translates to:
  /// **'Importing book'**
  String get importProcessing;

  /// No description provided for @importFileReading.
  ///
  /// In en, this message translates to:
  /// **'Reading file…'**
  String get importFileReading;

  /// No description provided for @importBookProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing book…'**
  String get importBookProcessing;

  /// No description provided for @importSuccess.
  ///
  /// In en, this message translates to:
  /// **'Book imported'**
  String get importSuccess;

  /// No description provided for @importShelfHint.
  ///
  /// In en, this message translates to:
  /// **'The book will be added to your shelf. The original file won’t change.'**
  String get importShelfHint;

  /// No description provided for @importAddedToShelf.
  ///
  /// In en, this message translates to:
  /// **'Added to shelf'**
  String get importAddedToShelf;

  /// No description provided for @importPartial.
  ///
  /// In en, this message translates to:
  /// **'Import incomplete'**
  String get importPartial;

  /// No description provided for @importFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Import failed'**
  String get importFailedTitle;

  /// No description provided for @importStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get importStopping;

  /// No description provided for @importDiscarding.
  ///
  /// In en, this message translates to:
  /// **'Removing temporary copies…'**
  String get importDiscarding;

  /// No description provided for @importHint.
  ///
  /// In en, this message translates to:
  /// **'Supports TXT (≤16 MiB) and EPUB (≤64 MiB).'**
  String get importHint;

  /// No description provided for @importChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get importChoose;

  /// No description provided for @importStart.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importStart;

  /// No description provided for @importRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get importRetry;

  /// No description provided for @importDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get importDone;

  /// No description provided for @importImportAll.
  ///
  /// In en, this message translates to:
  /// **'Import all'**
  String get importImportAll;

  /// No description provided for @importRetryFailed.
  ///
  /// In en, this message translates to:
  /// **'Retry failed'**
  String get importRetryFailed;

  /// No description provided for @importResume.
  ///
  /// In en, this message translates to:
  /// **'Continue importing'**
  String get importResume;

  /// No description provided for @importStop.
  ///
  /// In en, this message translates to:
  /// **'Stop importing'**
  String get importStop;

  /// No description provided for @importStopReceiving.
  ///
  /// In en, this message translates to:
  /// **'Stop receiving'**
  String get importStopReceiving;

  /// No description provided for @importDiscardFiles.
  ///
  /// In en, this message translates to:
  /// **'Discard import'**
  String get importDiscardFiles;

  /// No description provided for @importDiscardRemaining.
  ///
  /// In en, this message translates to:
  /// **'Discard remaining files'**
  String get importDiscardRemaining;

  /// No description provided for @importDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Discard this file?} other{Discard these {count} files?}}'**
  String importDiscardTitle(int count);

  /// No description provided for @importDiscardMessage.
  ///
  /// In en, this message translates to:
  /// **'Shiori will remove the temporary copies. Your original files and books already imported will be kept.'**
  String get importDiscardMessage;

  /// No description provided for @importKeepFiles.
  ///
  /// In en, this message translates to:
  /// **'Keep files'**
  String get importKeepFiles;

  /// No description provided for @importWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get importWaiting;

  /// No description provided for @importItemImporting.
  ///
  /// In en, this message translates to:
  /// **'Importing'**
  String get importItemImporting;

  /// No description provided for @importItemImported.
  ///
  /// In en, this message translates to:
  /// **'Imported'**
  String get importItemImported;

  /// No description provided for @importAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'Already in your library'**
  String get importAlreadyExists;

  /// No description provided for @importItemExisting.
  ///
  /// In en, this message translates to:
  /// **'Already in library'**
  String get importItemExisting;

  /// No description provided for @importBooksTitle.
  ///
  /// In en, this message translates to:
  /// **'Import books'**
  String get importBooksTitle;

  /// No description provided for @importHandleLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get importHandleLater;

  /// No description provided for @importBatchReady.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String importBatchReady(int count);

  /// No description provided for @importBatchProgress.
  ///
  /// In en, this message translates to:
  /// **'Importing {current} of {total}'**
  String importBatchProgress(int current, int total);

  /// No description provided for @importBatchComplete.
  ///
  /// In en, this message translates to:
  /// **'Import finished'**
  String get importBatchComplete;

  /// No description provided for @importBatchCreated.
  ///
  /// In en, this message translates to:
  /// **'{count} added'**
  String importBatchCreated(int count);

  /// No description provided for @importBatchStopped.
  ///
  /// In en, this message translates to:
  /// **'Import stopped'**
  String get importBatchStopped;

  /// No description provided for @importBatchExisting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 already exists} other{{count} already exist}}'**
  String importBatchExisting(int count);

  /// No description provided for @importBatchFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String importBatchFailed(int count);

  /// No description provided for @importBatchAllExisting.
  ///
  /// In en, this message translates to:
  /// **'{count} already exist. No books were added.'**
  String importBatchAllExisting(int count);

  /// No description provided for @importBatchRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count} not imported yet'**
  String importBatchRemaining(int count);

  /// No description provided for @importTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file exceeds 128 MiB. Choose a smaller file.'**
  String get importTooLarge;

  /// No description provided for @importBatchLimit.
  ///
  /// In en, this message translates to:
  /// **'The selection exceeds the batch import limit. Choose fewer or smaller files.'**
  String get importBatchLimit;

  /// No description provided for @importMultiple.
  ///
  /// In en, this message translates to:
  /// **'Only one file can be received at a time. Select again.'**
  String get importMultiple;

  /// No description provided for @importBusy.
  ///
  /// In en, this message translates to:
  /// **'Receiving other files. Try again shortly, or review pending imports.'**
  String get importBusy;

  /// No description provided for @importUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Choose a TXT or EPUB file. Web links cannot be imported.'**
  String get importUnsupported;

  /// No description provided for @importInvalid.
  ///
  /// In en, this message translates to:
  /// **'The file is empty or its contents do not match the format.'**
  String get importInvalid;

  /// No description provided for @importParserUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This version cannot read this format. The file was not imported.'**
  String get importParserUnavailable;

  /// No description provided for @importStorage.
  ///
  /// In en, this message translates to:
  /// **'The file could not be saved. Check available space and retry.'**
  String get importStorage;

  /// No description provided for @importCancelled.
  ///
  /// In en, this message translates to:
  /// **'Import cancelled. The book was not saved.'**
  String get importCancelled;

  /// No description provided for @importUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The file could not be read. Check access and choose it again.'**
  String get importUnreadable;

  /// No description provided for @importEncodingHint.
  ///
  /// In en, this message translates to:
  /// **'Choose the preview that reads correctly.'**
  String get importEncodingHint;

  /// No description provided for @importUseText.
  ///
  /// In en, this message translates to:
  /// **'Use this text'**
  String get importUseText;

  /// No description provided for @importEncodingAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get importEncodingAuto;

  /// No description provided for @importEncodingInvalid.
  ///
  /// In en, this message translates to:
  /// **'Could not read all the text. Check the original file or save a copy as UTF-8 text and try again.'**
  String get importEncodingInvalid;

  /// No description provided for @importDrm.
  ///
  /// In en, this message translates to:
  /// **'This EPUB is protected. Choose an unencrypted edition.'**
  String get importDrm;

  /// No description provided for @importFixedLayout.
  ///
  /// In en, this message translates to:
  /// **'Fixed-layout EPUB is not supported. Use a reflowable edition.'**
  String get importFixedLayout;

  /// No description provided for @importParseLimit.
  ///
  /// In en, this message translates to:
  /// **'The book file or its contents are too large to import.'**
  String get importParseLimit;

  /// No description provided for @importParseStructureLimit.
  ///
  /// In en, this message translates to:
  /// **'This TXT has too many paragraphs or chapters. Split it into volumes before importing.'**
  String get importParseStructureLimit;

  /// No description provided for @importParseTimeout.
  ///
  /// In en, this message translates to:
  /// **'Processing this book took too long and was stopped. Try again, or split it into volumes before importing.'**
  String get importParseTimeout;

  /// No description provided for @localBooksCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}}'**
  String localBooksCount(int count);

  /// No description provided for @localBooksImportedOn.
  ///
  /// In en, this message translates to:
  /// **'Imported {date}'**
  String localBooksImportedOn(String date);

  /// No description provided for @localBooksTitle.
  ///
  /// In en, this message translates to:
  /// **'Local files'**
  String get localBooksTitle;

  /// No description provided for @localBooksHint.
  ///
  /// In en, this message translates to:
  /// **'Manage your imported EPUB and TXT books.'**
  String get localBooksHint;

  /// No description provided for @localBooksEmpty.
  ///
  /// In en, this message translates to:
  /// **'No local books imported yet.'**
  String get localBooksEmpty;

  /// No description provided for @localDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete local book?'**
  String get localDeleteTitle;

  /// No description provided for @localDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'This deletes the copy in the app, your reading progress and bookmarks. The original file won’t be affected.'**
  String get localDeleteMessage;

  /// No description provided for @localDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete book'**
  String get localDeleteConfirm;

  /// No description provided for @localDeleted.
  ///
  /// In en, this message translates to:
  /// **'Local book deleted'**
  String get localDeleted;

  /// No description provided for @localCleanupPending.
  ///
  /// In en, this message translates to:
  /// **'Book and progress removed. Remaining files will be cleaned up at the next launch.'**
  String get localCleanupPending;

  /// No description provided for @localReadNow.
  ///
  /// In en, this message translates to:
  /// **'Read now'**
  String get localReadNow;

  /// No description provided for @appAccentTitle.
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get appAccentTitle;

  /// No description provided for @appAccentTeal.
  ///
  /// In en, this message translates to:
  /// **'Soft teal'**
  String get appAccentTeal;

  /// No description provided for @appAccentBlueGrey.
  ///
  /// In en, this message translates to:
  /// **'Blue grey'**
  String get appAccentBlueGrey;

  /// No description provided for @appAccentWarmBrown.
  ///
  /// In en, this message translates to:
  /// **'Warm brown'**
  String get appAccentWarmBrown;

  /// No description provided for @appAccentSoftPink.
  ///
  /// In en, this message translates to:
  /// **'Soft pink'**
  String get appAccentSoftPink;

  /// No description provided for @readerOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening book…'**
  String get readerOpening;

  /// No description provided for @readerOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open the book'**
  String get readerOpenFailed;

  /// No description provided for @readerChapterUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open this chapter'**
  String get readerChapterUnavailable;

  /// No description provided for @readerChapterNotCached.
  ///
  /// In en, this message translates to:
  /// **'Chapter not cached'**
  String get readerChapterNotCached;

  /// No description provided for @readerOfflineHint.
  ///
  /// In en, this message translates to:
  /// **'Choose a cached chapter from the contents, or reopen the book from your shelf when online.'**
  String get readerOfflineHint;

  /// No description provided for @readerOfflineReopen.
  ///
  /// In en, this message translates to:
  /// **'Reopen this book from your shelf when you’re online.'**
  String get readerOfflineReopen;

  /// No description provided for @readerOfflineTurnFailed.
  ///
  /// In en, this message translates to:
  /// **'That chapter isn’t cached. You’re still on the same page.'**
  String get readerOfflineTurnFailed;

  /// No description provided for @readerChapterLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the chapter. Your current page is still available.'**
  String get readerChapterLoadFailed;

  /// No description provided for @localReparseAll.
  ///
  /// In en, this message translates to:
  /// **'Reparse all'**
  String get localReparseAll;

  /// No description provided for @localFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get localFilterAll;

  /// No description provided for @localReparseAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Reparse all {count} local books one at a time and restore reading positions where possible. Failures keep the previous content and do not stop other books. You can stop at any time.'**
  String localReparseAllConfirm(int count);

  /// No description provided for @localReparseAllProgress.
  ///
  /// In en, this message translates to:
  /// **'Reparsing {current} of {total}: {title}'**
  String localReparseAllProgress(int current, int total, String title);

  /// No description provided for @localReparseStop.
  ///
  /// In en, this message translates to:
  /// **'Stop reparsing'**
  String get localReparseStop;

  /// No description provided for @localReparseAllSummary.
  ///
  /// In en, this message translates to:
  /// **'Succeeded: {succeeded} · Failed: {failed} · Not processed: {remaining}'**
  String localReparseAllSummary(int succeeded, int failed, int remaining);

  /// No description provided for @localReparseAllApproximate.
  ///
  /// In en, this message translates to:
  /// **'Restored nearby positions for {count} books. Please check them when you resume reading.'**
  String localReparseAllApproximate(int count);

  /// No description provided for @localReparse.
  ///
  /// In en, this message translates to:
  /// **'Reparse'**
  String get localReparse;

  /// No description provided for @localTextDisplay.
  ///
  /// In en, this message translates to:
  /// **'Fix text display'**
  String get localTextDisplay;

  /// No description provided for @localTextReviewHint.
  ///
  /// In en, this message translates to:
  /// **'Preview the saved file before updating this book.'**
  String get localTextReviewHint;

  /// No description provided for @localTextPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview text'**
  String get localTextPreview;

  /// No description provided for @localTextAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced options'**
  String get localTextAdvanced;

  /// No description provided for @localTextDecodeFailure.
  ///
  /// In en, this message translates to:
  /// **'Could not read all the text this way. Check the original file.'**
  String get localTextDecodeFailure;

  /// No description provided for @localParseTimeout.
  ///
  /// In en, this message translates to:
  /// **'Processing took too long and was stopped. Your previous content was kept.'**
  String get localParseTimeout;

  /// No description provided for @localReparseTitle.
  ///
  /// In en, this message translates to:
  /// **'Reparse this book?'**
  String get localReparseTitle;

  /// No description provided for @localReparseConfirm.
  ///
  /// In en, this message translates to:
  /// **'Shiori will reparse the original file and try to keep your reading position. If parsing fails or you cancel, the current content stays unchanged.'**
  String get localReparseConfirm;

  /// No description provided for @localReparseDone.
  ///
  /// In en, this message translates to:
  /// **'Reparsed. Your reading position is preserved.'**
  String get localReparseDone;

  /// No description provided for @localReparseApproximate.
  ///
  /// In en, this message translates to:
  /// **'Reparsed. Restored a nearby position; please check the current text.'**
  String get localReparseApproximate;

  /// No description provided for @localReparseReaderClosed.
  ///
  /// In en, this message translates to:
  /// **'This book is being reparsed. Return to the library and reopen it.'**
  String get localReparseReaderClosed;

  /// No description provided for @readerLinks.
  ///
  /// In en, this message translates to:
  /// **'Chapter notes'**
  String get readerLinks;

  /// No description provided for @readerNotesFootnotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get readerNotesFootnotes;

  /// No description provided for @readerNotesLinks.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get readerNotesLinks;

  /// No description provided for @readerLinkHere.
  ///
  /// In en, this message translates to:
  /// **'In this chapter'**
  String get readerLinkHere;

  /// No description provided for @readerLinkElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Elsewhere in this book'**
  String get readerLinkElsewhere;

  /// No description provided for @readerPreviousLocation.
  ///
  /// In en, this message translates to:
  /// **'Back to previous location'**
  String get readerPreviousLocation;

  /// No description provided for @readerLinkReturn.
  ///
  /// In en, this message translates to:
  /// **'Return to reading'**
  String get readerLinkReturn;

  /// No description provided for @readerLinkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Cannot open this link. Only links to documents or positions within this book are supported.'**
  String get readerLinkUnavailable;

  /// No description provided for @readerLinkDepth.
  ///
  /// In en, this message translates to:
  /// **'Too many book links are open. Return to the previous location first.'**
  String get readerLinkDepth;

  /// No description provided for @readerMarginVeryNarrow.
  ///
  /// In en, this message translates to:
  /// **'Narrowest'**
  String get readerMarginVeryNarrow;

  /// No description provided for @readerMarginNarrow.
  ///
  /// In en, this message translates to:
  /// **'Narrow'**
  String get readerMarginNarrow;

  /// No description provided for @readerMarginMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get readerMarginMedium;

  /// No description provided for @readerMarginWide.
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get readerMarginWide;

  /// No description provided for @readerMarginVeryWide.
  ///
  /// In en, this message translates to:
  /// **'Widest'**
  String get readerMarginVeryWide;

  /// No description provided for @readerFollowSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get readerFollowSystem;

  /// No description provided for @readerFollowSystemHint.
  ///
  /// In en, this message translates to:
  /// **'Switches to Night while the system is dark'**
  String get readerFollowSystemHint;

  /// No description provided for @readerUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get readerUndo;

  /// No description provided for @readerDecrease.
  ///
  /// In en, this message translates to:
  /// **'Decrease {label}'**
  String readerDecrease(String label);

  /// No description provided for @readerIncrease.
  ///
  /// In en, this message translates to:
  /// **'Increase {label}'**
  String readerIncrease(String label);

  /// No description provided for @bookFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get bookFinished;

  /// No description provided for @bookCaughtUp.
  ///
  /// In en, this message translates to:
  /// **'Caught up'**
  String get bookCaughtUp;

  /// No description provided for @bookCurrentEnd.
  ///
  /// In en, this message translates to:
  /// **'End of available chapters'**
  String get bookCurrentEnd;

  /// No description provided for @bookProgressPercent.
  ///
  /// In en, this message translates to:
  /// **'Reading progress {percent}%'**
  String bookProgressPercent(String percent);

  /// No description provided for @readerChapterPercent.
  ///
  /// In en, this message translates to:
  /// **'Chapter {percent}%'**
  String readerChapterPercent(String percent);

  /// No description provided for @readerReadingProgress.
  ///
  /// In en, this message translates to:
  /// **'Reading progress'**
  String get readerReadingProgress;

  /// No description provided for @readerBookProgress.
  ///
  /// In en, this message translates to:
  /// **'Book progress'**
  String get readerBookProgress;

  /// No description provided for @readerBackToShelf.
  ///
  /// In en, this message translates to:
  /// **'Back to bookshelf'**
  String get readerBackToShelf;

  /// No description provided for @readerViewCatalog.
  ///
  /// In en, this message translates to:
  /// **'View contents'**
  String get readerViewCatalog;

  /// No description provided for @readerRestart.
  ///
  /// In en, this message translates to:
  /// **'Read again'**
  String get readerRestart;

  /// No description provided for @bookOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get bookOnline;

  /// No description provided for @updateTitle.
  ///
  /// In en, this message translates to:
  /// **'About & updates'**
  String get updateTitle;

  /// No description provided for @updateInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed: {version}'**
  String updateInstalled(String version);

  /// No description provided for @updateDevelopment.
  ///
  /// In en, this message translates to:
  /// **'Development builds do not check for release updates.'**
  String get updateDevelopment;

  /// No description provided for @updateUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Update using your original installation method. For a self-signed IPA, sign and install the new version.'**
  String get updateUnsupported;

  /// No description provided for @updateInvalidIdentity.
  ///
  /// In en, this message translates to:
  /// **'Unable to verify the installed version. Update checks are unavailable.'**
  String get updateInvalidIdentity;

  /// No description provided for @updateAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Check automatically'**
  String get updateAutomatic;

  /// No description provided for @updateAutomaticHint.
  ///
  /// In en, this message translates to:
  /// **'You choose when to download and install updates.'**
  String get updateAutomaticHint;

  /// No description provided for @updateCheckOnlyAutomaticHint.
  ///
  /// In en, this message translates to:
  /// **'Notify me when a new release is available.'**
  String get updateCheckOnlyAutomaticHint;

  /// No description provided for @updateManualInstallHint.
  ///
  /// In en, this message translates to:
  /// **'Install the new version using your original signing method, such as AltStore or another signing tool.'**
  String get updateManualInstallHint;

  /// No description provided for @updateOpenReleasePage.
  ///
  /// In en, this message translates to:
  /// **'Open release page'**
  String get updateOpenReleasePage;

  /// No description provided for @updateAboutDescription.
  ///
  /// In en, this message translates to:
  /// **'Open-source light novel reader'**
  String get updateAboutDescription;

  /// No description provided for @updateInstalledVersion.
  ///
  /// In en, this message translates to:
  /// **'Installed version'**
  String get updateInstalledVersion;

  /// No description provided for @updateTestFlightHint.
  ///
  /// In en, this message translates to:
  /// **'Check TestFlight for new builds.'**
  String get updateTestFlightHint;

  /// No description provided for @updateChannel.
  ///
  /// In en, this message translates to:
  /// **'Update channel'**
  String get updateChannel;

  /// No description provided for @updateStable.
  ///
  /// In en, this message translates to:
  /// **'Stable'**
  String get updateStable;

  /// No description provided for @updateBeta.
  ///
  /// In en, this message translates to:
  /// **'Beta'**
  String get updateBeta;

  /// No description provided for @updateChannelHint.
  ///
  /// In en, this message translates to:
  /// **'Switching channels will not downgrade the app.'**
  String get updateChannelHint;

  /// No description provided for @updateNeverChecked.
  ///
  /// In en, this message translates to:
  /// **'Not checked yet'**
  String get updateNeverChecked;

  /// No description provided for @updateLastChecked.
  ///
  /// In en, this message translates to:
  /// **'Last checked: {time}'**
  String updateLastChecked(String time);

  /// No description provided for @updateCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get updateCheck;

  /// No description provided for @updateCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get updateCancel;

  /// No description provided for @updateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get updateChecking;

  /// No description provided for @updateNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Could not connect. Check your connection and try again.'**
  String get updateNetworkError;

  /// No description provided for @updateRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Request limit reached. Try again after {time}.'**
  String updateRateLimited(String time);

  /// No description provided for @updateIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Release files are incomplete. Check again later.'**
  String get updateIncomplete;

  /// No description provided for @updateVerificationError.
  ///
  /// In en, this message translates to:
  /// **'Update verification failed. Check for updates again.'**
  String get updateVerificationError;

  /// No description provided for @updatePackageInvalid.
  ///
  /// In en, this message translates to:
  /// **'The downloaded package is no longer valid. Download it again.'**
  String get updatePackageInvalid;

  /// No description provided for @updateStorageError.
  ///
  /// In en, this message translates to:
  /// **'Could not access update files. Check free space and folder permissions, then retry.'**
  String get updateStorageError;

  /// No description provided for @updateCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get updateCancelled;

  /// No description provided for @updateNoUpdate.
  ///
  /// In en, this message translates to:
  /// **'No newer release is available on this channel.'**
  String get updateNoUpdate;

  /// No description provided for @updateSize.
  ///
  /// In en, this message translates to:
  /// **'Download size: {size} MB'**
  String updateSize(String size);

  /// No description provided for @updateProgress.
  ///
  /// In en, this message translates to:
  /// **'{percent}% downloaded'**
  String updateProgress(int percent);

  /// No description provided for @updateDownload.
  ///
  /// In en, this message translates to:
  /// **'Download update'**
  String get updateDownload;

  /// No description provided for @updateVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying update package…'**
  String get updateVerifying;

  /// No description provided for @updateDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Download verified. Visit the release page for installation instructions.'**
  String get updateDownloaded;

  /// No description provided for @updateExpandNotes.
  ///
  /// In en, this message translates to:
  /// **'Read full notes'**
  String get updateExpandNotes;

  /// No description provided for @updateCollapseNotes.
  ///
  /// In en, this message translates to:
  /// **'Collapse notes'**
  String get updateCollapseNotes;

  /// No description provided for @updateLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Could not open the browser. Link copied.'**
  String get updateLinkCopied;

  /// No description provided for @updateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update available: {version}'**
  String updateAvailable(String version);

  /// No description provided for @updateView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get updateView;

  /// No description provided for @updateInstall.
  ///
  /// In en, this message translates to:
  /// **'Install update'**
  String get updateInstall;

  /// No description provided for @updateInstallHint.
  ///
  /// In en, this message translates to:
  /// **'Shiori will close to install the update. Your bookshelf, reading position and settings will be kept.'**
  String get updateInstallHint;

  /// No description provided for @updateInstallPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow Shiori to install app updates. Return to this page after granting permission, then tap Install update.'**
  String get updateInstallPermission;

  /// No description provided for @updateInstallSettings.
  ///
  /// In en, this message translates to:
  /// **'Open installation settings'**
  String get updateInstallSettings;

  /// No description provided for @updateInstalling.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the system installer. Confirm or cancel in the system dialog.'**
  String get updateInstalling;

  /// No description provided for @updateInstallCancelled.
  ///
  /// In en, this message translates to:
  /// **'Installation cancelled. The downloaded package is kept for retry.'**
  String get updateInstallCancelled;

  /// No description provided for @updateInstallFailed.
  ///
  /// In en, this message translates to:
  /// **'The system could not complete installation. Check free space and installation permission, then retry.'**
  String get updateInstallFailed;

  /// No description provided for @updateRestartInstall.
  ///
  /// In en, this message translates to:
  /// **'Restart to update'**
  String get updateRestartInstall;

  /// No description provided for @updateInstallFailedMacOS.
  ///
  /// In en, this message translates to:
  /// **'The update did not finish. Retry, or download the complete app from GitHub and replace Shiori. Reading data is stored separately.'**
  String get updateInstallFailedMacOS;

  /// No description provided for @updateInstallLocationMacOS.
  ///
  /// In en, this message translates to:
  /// **'Updates are unavailable at this location. Quit Shiori, move the complete app to a writable Applications folder (such as ~/Applications), then open it again.'**
  String get updateInstallLocationMacOS;

  /// No description provided for @updateInstallHintWindows.
  ///
  /// In en, this message translates to:
  /// **'Shiori will close, update its program files and restart. Your bookshelf, reading position and settings will be kept.'**
  String get updateInstallHintWindows;

  /// No description provided for @updateRestarting.
  ///
  /// In en, this message translates to:
  /// **'Closing Shiori to install the update. It will start again when installation finishes.'**
  String get updateRestarting;

  /// No description provided for @updateInstallFailedWindows.
  ///
  /// In en, this message translates to:
  /// **'Update did not finish. Retry, or download the full package from the release page: run the EXE for an installed edition, or extract the ZIP for a portable edition. Reading data is stored separately.'**
  String get updateInstallFailedWindows;

  /// No description provided for @updateInstallInstances.
  ///
  /// In en, this message translates to:
  /// **'Close other Shiori windows, then retry.'**
  String get updateInstallInstances;

  /// No description provided for @updateInstallLocation.
  ///
  /// In en, this message translates to:
  /// **'Cannot update in this folder. For the installed edition, reinstall from the release page. For the portable edition, extract the full ZIP to a writable folder on a local drive.'**
  String get updateInstallLocation;

  /// No description provided for @updateWorkspaceConflict.
  ///
  /// In en, this message translates to:
  /// **'The .update folder beside Shiori cannot be used safely. If it contains an unfinished update or backup, complete recovery first. Alternatively, quit Shiori, keep and move that folder aside, then manually install the complete new version. Do not delete its contents.'**
  String get updateWorkspaceConflict;

  /// No description provided for @updateInstallBusy.
  ///
  /// In en, this message translates to:
  /// **'Wait for the current operation to finish before installing.'**
  String get updateInstallBusy;

  /// No description provided for @updateReturnToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Return to your bookshelf and finish importing, then open About & updates.'**
  String get updateReturnToLibrary;

  /// No description provided for @updatePreferencesTitle.
  ///
  /// In en, this message translates to:
  /// **'Update preferences'**
  String get updatePreferencesTitle;

  /// No description provided for @updateSection.
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get updateSection;

  /// No description provided for @updateStarHint.
  ///
  /// In en, this message translates to:
  /// **'Enjoying Shiori? Give it a star on GitHub.'**
  String get updateStarHint;

  /// No description provided for @updateProject.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get updateProject;

  /// No description provided for @updateChooseChannel.
  ///
  /// In en, this message translates to:
  /// **'Choose update channel'**
  String get updateChooseChannel;

  /// No description provided for @updateStableHint.
  ///
  /// In en, this message translates to:
  /// **'Receive stable releases only'**
  String get updateStableHint;

  /// No description provided for @updateBetaHint.
  ///
  /// In en, this message translates to:
  /// **'Receive beta and stable releases'**
  String get updateBetaHint;

  /// No description provided for @updateNewVersion.
  ///
  /// In en, this message translates to:
  /// **'New version available'**
  String get updateNewVersion;

  /// No description provided for @updateLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get updateLicenses;

  /// No description provided for @licensesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search packages'**
  String get licensesSearchHint;

  /// No description provided for @licensesPackageCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 package} other{{count} packages}}'**
  String licensesPackageCount(int count);

  /// No description provided for @licensesEntryCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 license} other{{count} licenses}}'**
  String licensesEntryCount(int count);

  /// No description provided for @licensesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching packages'**
  String get licensesEmpty;

  /// No description provided for @licensesSection.
  ///
  /// In en, this message translates to:
  /// **'License {index} of {total}'**
  String licensesSection(int index, int total);

  /// No description provided for @updateCopyVersion.
  ///
  /// In en, this message translates to:
  /// **'Copy version info'**
  String get updateCopyVersion;

  /// No description provided for @updateVersionCopied.
  ///
  /// In en, this message translates to:
  /// **'Version info copied'**
  String get updateVersionCopied;

  /// No description provided for @imageExportSave.
  ///
  /// In en, this message translates to:
  /// **'Save original image'**
  String get imageExportSave;

  /// No description provided for @imageExportSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving image…'**
  String get imageExportSaving;

  /// No description provided for @imageExportSavedPhotos.
  ///
  /// In en, this message translates to:
  /// **'Saved to Photos / Gallery'**
  String get imageExportSavedPhotos;

  /// No description provided for @imageExportSavedFile.
  ///
  /// In en, this message translates to:
  /// **'Saved to file'**
  String get imageExportSavedFile;

  /// No description provided for @imageExportPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Photo access was denied. You can allow adding photos in system settings.'**
  String get imageExportPermissionDenied;

  /// No description provided for @imageExportUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Photos / Gallery does not support this original format. You can save it as a file.'**
  String get imageExportUnsupported;

  /// No description provided for @imageExportAsFile.
  ///
  /// In en, this message translates to:
  /// **'Save as file'**
  String get imageExportAsFile;

  /// No description provided for @imageExportInvalidFormat.
  ///
  /// In en, this message translates to:
  /// **'The original image format could not be verified. Keep the original file extension when saving.'**
  String get imageExportInvalidFormat;

  /// No description provided for @imageExportStorageFailure.
  ///
  /// In en, this message translates to:
  /// **'Could not write the image. Check available space and the save location, then retry.'**
  String get imageExportStorageFailure;

  /// No description provided for @imageExportSourceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The original image is unavailable. Check that it is downloaded, then retry.'**
  String get imageExportSourceUnavailable;

  /// No description provided for @imageExportExists.
  ///
  /// In en, this message translates to:
  /// **'A file already exists at this location. Please choose a different name.'**
  String get imageExportExists;

  /// No description provided for @imageExportUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Image saving is currently unavailable. Please try again.'**
  String get imageExportUnavailable;

  /// No description provided for @importRemoveFile.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from import'**
  String importRemoveFile(String name);

  /// No description provided for @importRemovedFile.
  ///
  /// In en, this message translates to:
  /// **'Removed “{name}”'**
  String importRemovedFile(String name);

  /// No description provided for @importRemovedFiles.
  ///
  /// In en, this message translates to:
  /// **'Removed {count} files'**
  String importRemovedFiles(int count);

  /// No description provided for @importRemovalFailed.
  ///
  /// In en, this message translates to:
  /// **'Some files could not be removed. Review the restored files and try again.'**
  String get importRemovalFailed;

  /// No description provided for @importFailedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file failed to import} other{{count} files failed to import}}'**
  String importFailedCount(int count);

  /// No description provided for @importPendingMixed.
  ///
  /// In en, this message translates to:
  /// **'{count} pending · {failed} failed'**
  String importPendingMixed(int count, int failed);

  /// No description provided for @importReceiveStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped receiving files'**
  String get importReceiveStopped;

  /// No description provided for @importStoppedSaved.
  ///
  /// In en, this message translates to:
  /// **'Import stopped. Pending files were kept.'**
  String get importStoppedSaved;

  /// No description provided for @importStopAdded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book imported} other{{count} books imported}}'**
  String importStopAdded(int count);

  /// No description provided for @importStopRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file pending} other{{count} files pending}}'**
  String importStopRemaining(int count);

  /// No description provided for @importTxtTooLarge.
  ///
  /// In en, this message translates to:
  /// **'TXT files must be 16 MiB or smaller. Split the book and select the files again.'**
  String get importTxtTooLarge;

  /// No description provided for @importEpubTooLarge.
  ///
  /// In en, this message translates to:
  /// **'EPUB files must be 64 MiB or smaller. Choose a smaller file.'**
  String get importEpubTooLarge;

  /// No description provided for @importPendingCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file awaiting import} other{{count} files awaiting import}}'**
  String importPendingCount(int count);

  /// No description provided for @importInboxFull.
  ///
  /// In en, this message translates to:
  /// **'The inbox is full (64 files / 512 MiB). Import or discard pending files in Shiori, then share again.'**
  String get importInboxFull;

  /// No description provided for @importPublicationUncertain.
  ///
  /// In en, this message translates to:
  /// **'Files may have been received. Check pending files in Shiori before sharing again.'**
  String get importPublicationUncertain;

  /// No description provided for @importLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get importLater;

  /// No description provided for @readerChapterProgressLoading.
  ///
  /// In en, this message translates to:
  /// **'Chapter progress loading'**
  String get readerChapterProgressLoading;

  /// No description provided for @readerCurrentDocument.
  ///
  /// In en, this message translates to:
  /// **'Current document'**
  String get readerCurrentDocument;

  /// No description provided for @readerDocumentPercent.
  ///
  /// In en, this message translates to:
  /// **'Document {percent}%'**
  String readerDocumentPercent(String percent);

  /// No description provided for @bookMultiSelect.
  ///
  /// In en, this message translates to:
  /// **'Multi-select'**
  String get bookMultiSelect;

  /// No description provided for @bookSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String bookSelectedCount(int count);

  /// No description provided for @bookSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get bookSelectAll;

  /// No description provided for @bookDeselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get bookDeselectAll;

  /// No description provided for @bookRemoveSelected.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get bookRemoveSelected;

  /// No description provided for @bookDeleteSelected.
  ///
  /// In en, this message translates to:
  /// **'Delete selected'**
  String get bookDeleteSelected;

  /// No description provided for @bookReparseSelected.
  ///
  /// In en, this message translates to:
  /// **'Reparse ({count})'**
  String bookReparseSelected(int count);

  /// No description provided for @bookNoReparse.
  ///
  /// In en, this message translates to:
  /// **'Only available local EPUB and TXT books can be reparsed.'**
  String get bookNoReparse;

  /// No description provided for @bookReparseAction.
  ///
  /// In en, this message translates to:
  /// **'Reparse ({count})'**
  String bookReparseAction(int count);

  /// No description provided for @bookReparseAvailable.
  ///
  /// In en, this message translates to:
  /// **'{count} selected books can be reparsed.'**
  String bookReparseAvailable(int count);

  /// No description provided for @bookNoSelection.
  ///
  /// In en, this message translates to:
  /// **'Select books first.'**
  String get bookNoSelection;

  /// No description provided for @bookReparseSelectedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Reparse {count} selected local books. Keep the previous content if parsing fails.{excluded, plural, =0{} other{\n{excluded} other selected books will be skipped.}}'**
  String bookReparseSelectedConfirm(int count, int excluded);

  /// No description provided for @bookBatchRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove selected books'**
  String get bookBatchRemoveTitle;

  /// No description provided for @bookBatchLocalTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete local books'**
  String get bookBatchLocalTitle;

  /// No description provided for @bookBatchOnlineTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove from bookshelf'**
  String get bookBatchOnlineTitle;

  /// No description provided for @bookBatchRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove {count, plural, =1{1 book} other{{count} books}}?'**
  String bookBatchRemoveConfirm(int count);

  /// No description provided for @bookBatchOnline.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 online book} other{{count} online books}}'**
  String bookBatchOnline(int count);

  /// No description provided for @bookBatchLocal.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 local book} other{{count} local books}}'**
  String bookBatchLocal(int count);

  /// No description provided for @bookBatchOnlineNotice.
  ///
  /// In en, this message translates to:
  /// **'Remove from your bookshelf and clear cached content, reading progress and bookmarks.'**
  String get bookBatchOnlineNotice;

  /// No description provided for @bookBatchLocalNotice.
  ///
  /// In en, this message translates to:
  /// **'Delete imported copies, reading progress and bookmarks. Keep the original files.'**
  String get bookBatchLocalNotice;

  /// No description provided for @bookBatchDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {count, plural, =1{1 local book} other{{count} local books}}?'**
  String bookBatchDeleteConfirm(int count);

  /// No description provided for @bookBatchUnshelveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove {count, plural, =1{1 book} other{{count} books}} from your bookshelf?'**
  String bookBatchUnshelveConfirm(int count);

  /// No description provided for @bookBatchProgress.
  ///
  /// In en, this message translates to:
  /// **'{index} / {total} · {title}'**
  String bookBatchProgress(int index, int total, String title);

  /// No description provided for @bookBatchSummary.
  ///
  /// In en, this message translates to:
  /// **'{success} books completed{failed, plural, =0{} other{\nFailed: {failed}}}{unprocessed, plural, =0{} other{\nNot processed: {unprocessed}}}{missing, plural, =0{} other{\nNo longer present: {missing}}}{excluded, plural, =0{} other{\nExcluded: {excluded}}}'**
  String bookBatchSummary(
    int success,
    int failed,
    int unprocessed,
    int missing,
    int excluded,
  );

  /// No description provided for @bookBatchResults.
  ///
  /// In en, this message translates to:
  /// **'Batch results'**
  String get bookBatchResults;

  /// No description provided for @bookBatchSuccessDetails.
  ///
  /// In en, this message translates to:
  /// **'View completed books ({count})'**
  String bookBatchSuccessDetails(int count);

  /// No description provided for @bookBatchRemaining.
  ///
  /// In en, this message translates to:
  /// **'Failed, unprocessed and excluded books remain selected for your next action.'**
  String get bookBatchRemaining;

  /// No description provided for @bookBatchSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get bookBatchSucceeded;

  /// No description provided for @bookBatchMissing.
  ///
  /// In en, this message translates to:
  /// **'Skipped: book no longer exists'**
  String get bookBatchMissing;

  /// No description provided for @bookBatchUnprocessed.
  ///
  /// In en, this message translates to:
  /// **'Not processed after stopping'**
  String get bookBatchUnprocessed;

  /// No description provided for @bookBatchInapplicable.
  ///
  /// In en, this message translates to:
  /// **'Excluded from reparse'**
  String get bookBatchInapplicable;

  /// No description provided for @bookToggleSelection.
  ///
  /// In en, this message translates to:
  /// **'Select or deselect {title}'**
  String bookToggleSelection(String title);

  /// No description provided for @bookReparseCleanupPending.
  ///
  /// In en, this message translates to:
  /// **'Updated book saved. Remaining old files will be cleaned up at the next launch.'**
  String get bookReparseCleanupPending;

  /// No description provided for @localShowIssues.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get localShowIssues;

  /// No description provided for @localShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get localShowAll;

  /// No description provided for @localAutoReparseUnfinished.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book needs attention} other{{count} books need attention}}'**
  String localAutoReparseUnfinished(int count);

  /// No description provided for @localAutoReparseApproximate.
  ///
  /// In en, this message translates to:
  /// **'Updating may shift your reading position'**
  String get localAutoReparseApproximate;

  /// No description provided for @localAutoReparseEncoding.
  ///
  /// In en, this message translates to:
  /// **'Check the text encoding'**
  String get localAutoReparseEncoding;

  /// No description provided for @localAutoReparseOriginal.
  ///
  /// In en, this message translates to:
  /// **'The imported file is damaged'**
  String get localAutoReparseOriginal;

  /// No description provided for @localAutoReparseStorage.
  ///
  /// In en, this message translates to:
  /// **'Update paused: not enough storage'**
  String get localAutoReparseStorage;

  /// No description provided for @localAutoReparseWrite.
  ///
  /// In en, this message translates to:
  /// **'File access failed. Waiting to retry'**
  String get localAutoReparseWrite;

  /// No description provided for @localAutoReparseInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Update interrupted. Waiting to retry'**
  String get localAutoReparseInterrupted;

  /// No description provided for @localAutoReparseTimeout.
  ///
  /// In en, this message translates to:
  /// **'Parsing timed out. Waiting to retry'**
  String get localAutoReparseTimeout;

  /// No description provided for @localAutoReparseOther.
  ///
  /// In en, this message translates to:
  /// **'Update failed. Try reparsing'**
  String get localAutoReparseOther;

  /// No description provided for @readerSearchBook.
  ///
  /// In en, this message translates to:
  /// **'Search this book'**
  String get readerSearchBook;

  /// No description provided for @readerSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a word or phrase'**
  String get readerSearchHint;

  /// No description provided for @readerSearchSubmit.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get readerSearchSubmit;

  /// No description provided for @readerSearchLoading.
  ///
  /// In en, this message translates to:
  /// **'Searching…'**
  String get readerSearchLoading;

  /// No description provided for @readerSearchPaused.
  ///
  /// In en, this message translates to:
  /// **'Search paused. You can still view the matches found.'**
  String get readerSearchPaused;

  /// No description provided for @readerSearchTooLong.
  ///
  /// In en, this message translates to:
  /// **'Search text is too long. Please shorten it and try again.'**
  String get readerSearchTooLong;

  /// No description provided for @readerSearchInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use another word or phrase.'**
  String get readerSearchInvalid;

  /// No description provided for @readerSearchExpired.
  ///
  /// In en, this message translates to:
  /// **'The book changed or was removed. Search again.'**
  String get readerSearchExpired;

  /// No description provided for @readerSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search did not finish. Search again.'**
  String get readerSearchFailed;

  /// No description provided for @readerSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching text found.'**
  String get readerSearchEmpty;

  /// No description provided for @readerSearchFound.
  ///
  /// In en, this message translates to:
  /// **'Found {count} matches so far'**
  String readerSearchFound(int count);

  /// No description provided for @readerSearchTotal.
  ///
  /// In en, this message translates to:
  /// **'{count} matches'**
  String readerSearchTotal(int count);

  /// No description provided for @readerSearchDraft.
  ///
  /// In en, this message translates to:
  /// **'Showing results for “{query}”'**
  String readerSearchDraft(String query);

  /// No description provided for @readerSearchResume.
  ///
  /// In en, this message translates to:
  /// **'Continue search'**
  String get readerSearchResume;

  /// No description provided for @readerSearchRetry.
  ///
  /// In en, this message translates to:
  /// **'Search again'**
  String get readerSearchRetry;

  /// No description provided for @readerSearchEnd.
  ///
  /// In en, this message translates to:
  /// **'All results shown'**
  String get readerSearchEnd;

  /// No description provided for @readerSearchRebuilding.
  ///
  /// In en, this message translates to:
  /// **'Restore these results'**
  String get readerSearchRebuilding;

  /// No description provided for @readerSearchFootnote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get readerSearchFootnote;

  /// No description provided for @readerSearchReturn.
  ///
  /// In en, this message translates to:
  /// **'Back to search start'**
  String get readerSearchReturn;

  /// No description provided for @readerSearchDocument.
  ///
  /// In en, this message translates to:
  /// **'Opened the document containing the match. This page does not support exact positioning or highlighting.'**
  String get readerSearchDocument;

  /// No description provided for @readerSearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get readerSearchClear;

  /// No description provided for @readerBookmarkAdd.
  ///
  /// In en, this message translates to:
  /// **'Add bookmark'**
  String get readerBookmarkAdd;

  /// No description provided for @readerBookmarkRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove bookmark'**
  String get readerBookmarkRemove;

  /// No description provided for @readerBookmarks.
  ///
  /// In en, this message translates to:
  /// **'My bookmarks'**
  String get readerBookmarks;

  /// No description provided for @bookmarkAdded.
  ///
  /// In en, this message translates to:
  /// **'Bookmark added'**
  String get bookmarkAdded;

  /// No description provided for @bookmarkDeleted.
  ///
  /// In en, this message translates to:
  /// **'Bookmark deleted'**
  String get bookmarkDeleted;

  /// No description provided for @bookmarkRemoved.
  ///
  /// In en, this message translates to:
  /// **'Bookmark removed'**
  String get bookmarkRemoved;

  /// No description provided for @bookmarkEmpty.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet. Use the bookmark button in the top bar to add one.'**
  String get bookmarkEmpty;

  /// No description provided for @bookmarkDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete bookmark'**
  String get bookmarkDelete;

  /// No description provided for @bookmarkPositionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Cannot locate the saved position after the content changed. Your bookmark is kept.'**
  String get bookmarkPositionUnavailable;

  /// No description provided for @bookmarkUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks are not supported on this page.'**
  String get bookmarkUnsupported;

  /// No description provided for @bookmarkLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load bookmarks. Close and try again.'**
  String get bookmarkLoadFailed;

  /// No description provided for @bookmarkSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the bookmark. Please try again.'**
  String get bookmarkSaveFailed;

  /// No description provided for @bookmarkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open this bookmark. Please try again later.'**
  String get bookmarkOpenFailed;

  /// No description provided for @bookmarkChanged.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks have changed. Please try again.'**
  String get bookmarkChanged;

  /// No description provided for @readerBookmarkReturn.
  ///
  /// In en, this message translates to:
  /// **'Back to previous reading position'**
  String get readerBookmarkReturn;

  /// No description provided for @statisticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reading statistics'**
  String get statisticsTitle;

  /// No description provided for @statisticsTab.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statisticsTab;

  /// No description provided for @statisticsSettings.
  ///
  /// In en, this message translates to:
  /// **'Reading statistics settings'**
  String get statisticsSettings;

  /// No description provided for @statisticsManage.
  ///
  /// In en, this message translates to:
  /// **'Manage records'**
  String get statisticsManage;

  /// No description provided for @statisticsNoticeTitle.
  ///
  /// In en, this message translates to:
  /// **'Reading statistics are on'**
  String get statisticsNoticeTitle;

  /// No description provided for @statisticsNoticeBody.
  ///
  /// In en, this message translates to:
  /// **'Reading time stays on this device. You can pause or clear it at any time.'**
  String get statisticsNoticeBody;

  /// No description provided for @statisticsToday.
  ///
  /// In en, this message translates to:
  /// **'Today’s reading'**
  String get statisticsToday;

  /// No description provided for @statisticsLifetime.
  ///
  /// In en, this message translates to:
  /// **'Total reading'**
  String get statisticsLifetime;

  /// No description provided for @statisticsDuration.
  ///
  /// In en, this message translates to:
  /// **'Reading time'**
  String get statisticsDuration;

  /// No description provided for @statisticsSeven.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get statisticsSeven;

  /// No description provided for @statisticsThirty.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get statisticsThirty;

  /// No description provided for @statisticsYear.
  ///
  /// In en, this message translates to:
  /// **'12 months'**
  String get statisticsYear;

  /// No description provided for @statisticsPeriodRead.
  ///
  /// In en, this message translates to:
  /// **'Total over {range}'**
  String statisticsPeriodRead(String range);

  /// No description provided for @statisticsDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily reading'**
  String get statisticsDaily;

  /// No description provided for @statisticsMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly reading'**
  String get statisticsMonthly;

  /// No description provided for @statisticsUnread.
  ///
  /// In en, this message translates to:
  /// **'No reading'**
  String get statisticsUnread;

  /// No description provided for @statisticsBookCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}}'**
  String statisticsBookCount(int count);

  /// No description provided for @statisticsBooks.
  ///
  /// In en, this message translates to:
  /// **'Read in this period'**
  String get statisticsBooks;

  /// No description provided for @statisticsShowAllBooks.
  ///
  /// In en, this message translates to:
  /// **'Show all {count} books'**
  String statisticsShowAllBooks(int count);

  /// No description provided for @statisticsAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Removed books'**
  String get statisticsAnonymous;

  /// No description provided for @statisticsAnonymousHint.
  ///
  /// In en, this message translates to:
  /// **'Only total reading time is retained'**
  String get statisticsAnonymousHint;

  /// No description provided for @statisticsMissingBook.
  ///
  /// In en, this message translates to:
  /// **'Book details unavailable'**
  String get statisticsMissingBook;

  /// No description provided for @statisticsLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Reading records stay on this device.'**
  String get statisticsLocalOnly;

  /// No description provided for @statisticsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Start reading to see today’s reading time here.'**
  String get statisticsEmpty;

  /// No description provided for @statisticsPeriodEmpty.
  ///
  /// In en, this message translates to:
  /// **'No reading recorded in this period.'**
  String get statisticsPeriodEmpty;

  /// No description provided for @statisticsPaused.
  ///
  /// In en, this message translates to:
  /// **'Recording is paused.'**
  String get statisticsPaused;

  /// No description provided for @statisticsEnable.
  ///
  /// In en, this message translates to:
  /// **'Resume recording'**
  String get statisticsEnable;

  /// No description provided for @statisticsRecording.
  ///
  /// In en, this message translates to:
  /// **'Record reading time'**
  String get statisticsRecording;

  /// No description provided for @statisticsPauseHint.
  ///
  /// In en, this message translates to:
  /// **'Recording is paused. Your existing statistics are saved.'**
  String get statisticsPauseHint;

  /// No description provided for @statisticsRetention.
  ///
  /// In en, this message translates to:
  /// **'When you remove a book, only its contribution to your totals is kept.'**
  String get statisticsRetention;

  /// No description provided for @statisticsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear statistics'**
  String get statisticsClear;

  /// No description provided for @statisticsClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear statistics?'**
  String get statisticsClearConfirm;

  /// No description provided for @statisticsClearAction.
  ///
  /// In en, this message translates to:
  /// **'Clear statistics'**
  String get statisticsClearAction;

  /// No description provided for @statisticsClearBody.
  ///
  /// In en, this message translates to:
  /// **'This clears all reading time and per-book statistics. Your bookshelf, progress and bookmarks won’t be affected.'**
  String get statisticsClearBody;

  /// No description provided for @statisticsClearEnabled.
  ///
  /// In en, this message translates to:
  /// **'New reading time will continue to be recorded.'**
  String get statisticsClearEnabled;

  /// No description provided for @statisticsError.
  ///
  /// In en, this message translates to:
  /// **'Reading statistics are temporarily unavailable. Please retry.'**
  String get statisticsError;

  /// No description provided for @statisticsUnderMinute.
  ///
  /// In en, this message translates to:
  /// **'Less than 1 minute'**
  String get statisticsUnderMinute;

  /// No description provided for @statisticsMinutesUnit.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get statisticsMinutesUnit;

  /// No description provided for @statisticsHoursUnit.
  ///
  /// In en, this message translates to:
  /// **'h'**
  String get statisticsHoursUnit;

  /// No description provided for @statisticsChart.
  ///
  /// In en, this message translates to:
  /// **'Reading time chart. Adjust left or right to read each date and duration'**
  String get statisticsChart;

  /// No description provided for @statisticsUntilToday.
  ///
  /// In en, this message translates to:
  /// **'Through today'**
  String get statisticsUntilToday;

  /// No description provided for @statisticsTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get statisticsTotal;

  /// No description provided for @statisticsMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String statisticsMinutes(String count);

  /// No description provided for @statisticsHours.
  ///
  /// In en, this message translates to:
  /// **'{count} h'**
  String statisticsHours(String count);

  /// No description provided for @statisticsHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String statisticsHoursMinutes(String hours, String minutes);

  /// No description provided for @readerTxtBlankLines.
  ///
  /// In en, this message translates to:
  /// **'TXT blank lines'**
  String get readerTxtBlankLines;

  /// No description provided for @readerTxtBlankLinesMerge.
  ///
  /// In en, this message translates to:
  /// **'Use spacing'**
  String get readerTxtBlankLinesMerge;

  /// No description provided for @readerTxtBlankLinesPreserve.
  ///
  /// In en, this message translates to:
  /// **'Keep blank lines'**
  String get readerTxtBlankLinesPreserve;

  /// No description provided for @statisticsStarted.
  ///
  /// In en, this message translates to:
  /// **'Recording since'**
  String get statisticsStarted;

  /// No description provided for @readerLoadingNextChapter.
  ///
  /// In en, this message translates to:
  /// **'Loading next chapter…'**
  String get readerLoadingNextChapter;

  /// No description provided for @readerLoadingPreviousChapter.
  ///
  /// In en, this message translates to:
  /// **'Loading previous chapter…'**
  String get readerLoadingPreviousChapter;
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
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
