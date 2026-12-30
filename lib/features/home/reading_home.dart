import '../../shared/widgets/reading_statistics_scope.dart';
import '../statistics/reading_statistics_controller.dart';
import '../statistics/statistics_view.dart';
import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoPage;
import 'package:flutter/material.dart';
import '../../app/theme/shiori_theme.dart';
import '../../app/routes.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/capabilities.dart';
import '../../shared/window_layout.dart';
import 'continue_reading_card.dart';
import 'continue_reading_row.dart';
import 'desktop_shell.dart';
import 'home_navigation.dart';
import 'home_settings_view.dart';
import '../../shared/widgets/shiori_logo.dart';
import '../../shared/widgets/desktop_content_frame.dart';
import '../../shared/widgets/shiori_menu.dart';
import '../../shared/widgets/shiori_feedback.dart';
import '../bookshelf/library_controller.dart';
import '../bookshelf/bookshelf_view.dart';
import '../bookshelf/library_observer.dart';
import '../bookshelf/remove_shelf_book.dart';
import '../reader/continue_reading.dart';
import '../reader/reader_preferences.dart';
import '../novel_detail/detail_screen.dart';
import '../reader/book_reader_screen.dart';
import '../cache/cache_screen.dart';
import '../search/search_screen.dart';
import '../search/recent_searches.dart';
import '../local_books/local_books_screen.dart';
import '../local_books/local_cover_index.dart';
import '../bookshelf/book_batch_actions.dart';
import '../bookshelf/book_selection_widgets.dart';
import '../import/import_controller.dart';

class ReadingHome extends StatefulWidget {
  const ReadingHome({
    super.key,
    required this.repository,
    required this.library,
    required this.sources,
    this.images,
    this.cache,
    this.settings,
    this.searchHistoryStore,
    this.readerPreferences,
    this.onAppearance,
    this.onUpdates,
    this.canOpenUpdates,
    this.availableUpdateTag,
    this.onImport,
    this.localBooks,
    this.localManagement,
    this.environmentLabel,
    this.navigation,
    this.updates,
    this.importController,
    this.initialShelfGrid = true,
    this.onShelfGridChanged,
  });
  final NovelRepository repository;
  final LibraryRepository library;
  final List<SourceDescriptor> sources;
  final ImageRepository? images;
  final CacheManagement? cache;
  final SettingsStore? settings;
  final SearchHistoryStore? searchHistoryStore;
  final ReaderPreferences? readerPreferences;
  final VoidCallback? onAppearance;
  final VoidCallback? onUpdates;
  final bool Function()? canOpenUpdates;
  final String? availableUpdateTag;
  final VoidCallback? onImport;
  final LocalBookStore? localBooks;
  final LocalBookManagement? localManagement;
  final String? environmentLabel;

  /// The desktop shell's selected section. An injected instance stays owned
  /// by its caller; without one the home creates and disposes its own.
  final HomeNavigation? navigation;

  /// Shared page for the desktop section and the compact settings stack.
  /// Without a page builder, the entry runs [onUpdates] instead.
  final WidgetBuilder? updates;
  final ImportController? importController;
  final bool initialShelfGrid;
  final ValueChanged<bool>? onShelfGridChanged;
  @override
  State<ReadingHome> createState() => _ReadingHomeState();
}

class _ReadingHomeState extends State<ReadingHome> {
  late final _readerPreferences =
      widget.readerPreferences ?? ReaderPreferences(widget.settings);
  late final LibraryController _library;
  late final _recentSearches = RecentSearches(widget.searchHistoryStore);
  late final BookBatchActions _shelfActions;

  bool get _mobileSettings => _navigation.section == HomeSection.settings;
  bool get _mobileStatistics => _navigation.section == HomeSection.statistics;
  final _shelfViewKey = GlobalKey(debugLabel: 'responsive-shelf');
  ReadingStatisticsController? get _statistics =>
      ReadingStatisticsScope.maybeOf(context);
  HomeNavigation? _ownNavigation;
  HomeNavigation get _navigation =>
      widget.navigation ?? (_ownNavigation ??= HomeNavigation());

  /// The workspace keeps one stack of pages above the section's root.
  final _workspace = GlobalKey<NavigatorState>(debugLabel: 'workspace');
  late final _history = _WorkspaceHistory(
    () => WidgetsBinding.instance.addPostFrameCallback((_) => _changed()),
  );
  late final _observers = <NavigatorObserver>[_history];

  // Owned here rather than by the shelf page, which is rebuilt whenever its
  // section is selected again: the grid choice and each layout's scroll
  // position survive visiting other sections.
  late final _shelfGrid = ValueNotifier(widget.initialShelfGrid);
  final _shelfStorage = PageStorageBucket();

  // Home lives for the app run, so local cover references survive leaving
  // and reopening the local files page.
  late final LocalCoverIndex? _localCovers = widget.localBooks == null
      ? null
      : LocalCoverIndex(widget.localBooks!);
  @override
  void initState() {
    super.initState();
    unawaited(_readerPreferences.ready);
    _shelfGrid.addListener(_shelfLayoutChanged);
    _library =
        LibraryController(
            widget.library,
            cache: widget.cache,
            localBooks: widget.localManagement,
            canStartBatch: () =>
                widget.importController?.busy != true &&
                widget.importController?.interactionOpen != true,
            onBatchLockChanged: (blocked) =>
                widget.importController?.setMaintenanceBlocked(blocked),
          )
          ..onStart()
          ..addListener(_changed);
    _shelfActions = BookBatchActions(
      _library,
      bindShelf: true,
      reparse: widget.localBooks is LocalBookReparse
          ? widget.localBooks as LocalBookReparse
          : null,
    )..addListener(_changed);
    widget.importController?.addListener(_importChanged);
    _navigation.addListener(_navigate);
  }

  @override
  void didUpdateWidget(ReadingHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialShelfGrid != widget.initialShelfGrid) {
      _shelfGrid.removeListener(_shelfLayoutChanged);
      _shelfGrid.value = widget.initialShelfGrid;
      _shelfGrid.addListener(_shelfLayoutChanged);
    }
    final old = oldWidget.navigation ?? _ownNavigation;
    if (old != _navigation) {
      old?.removeListener(_navigate);
      _navigation.addListener(_navigate);
    }
    if (oldWidget.importController != widget.importController) {
      oldWidget.importController?.removeListener(_importChanged);
      widget.importController?.addListener(_importChanged);
    }
  }

  void _importChanged() {
    if (!_library.isClosed) _library.update();
  }

  void _shelfLayoutChanged() =>
      widget.onShelfGridChanged?.call(_shelfGrid.value);

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Every request, including one for the selected section, shows that
  /// section's root: pages opened above it close at once, without an exit
  /// transition, and a new root replaces the old one the same way.
  void _navigate() {
    _shelfActions.leave();
    _history.clear();
    if (mounted) setState(() {});
  }

  /// Closes the reader and anything else above the home, then shows the
  /// shelf's root.
  void _returnToShelf() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    _navigation.returnToShelf();
  }

  @override
  void dispose() {
    if (widget.readerPreferences == null) _readerPreferences.dispose();
    widget.importController?.removeListener(_importChanged);
    _navigation.removeListener(_navigate);
    _ownNavigation?.dispose();
    _shelfGrid.removeListener(_shelfLayoutChanged);
    _shelfGrid.dispose();
    _shelfActions.removeListener(_changed);
    _shelfActions.dispose();
    _library.removeListener(_changed);
    _library.onDelete();
    _library.dispose();
    unawaited(_localCovers?.close());
    super.dispose();
  }

  late final AppRoutes _routes = AppRoutes(
    search: (_, sourceId) => LibraryObserver(
      controller: _library,
      builder: (_, library) => SearchScreen(
        recent: _recentSearches,
        shelf: {for (final book in library.books) book.snapshot.key},
        repository: widget.repository,
        sourceId: sourceId,
        sourceName: widget.sources
            .firstWhere((s) => s.sourceId == sourceId)
            .displayName,
        environmentLabel: widget.environmentLabel,
        images: widget.images,
        supportsPaging: widget.sources
            .firstWhere((s) => s.sourceId == sourceId)
            .supportsSearchPaging,
        routes: _routes,
      ),
    ),
    novel: (context, key) => _detail(context, key),
    continueReader: (_, key) => ContinueReadingScreen(
      novel: key,
      repository: widget.repository,
      library: widget.library,
      images: widget.images,
      settings: widget.settings,
      preferences: _readerPreferences,
      onDetails: _readerDetails,
      cache: widget.cache,
      onReturnToShelf: _returnToShelf,
    ),
    offlineReader: (_, key) => BookReaderScreen.offline(
      chapter: key,
      repository: widget.repository,
      images: widget.images,
      library: widget.library,
      settings: widget.settings,
      preferences: _readerPreferences,
      cache: widget.cache,
      onReturnToShelf: _returnToShelf,
    ),
    cache: widget.cache == null
        ? null
        : (context) => LibraryObserver(
            controller: _library,
            builder: (context, library) => CacheScreen(
              cache: widget.cache!,
              images: widget.images,
              currentChapterOf: (key) => library.progressFor(key)?.chapterKey,
              summaryOf: library.summaryFor,
              onRead: (key) =>
                  _routes.open(context, OfflineReaderDestination(key)),
            ),
          ),
    localBooks: widget.localBooks == null || widget.localManagement == null
        ? null
        : (context) => LibraryObserver(
            controller: _library,
            builder: (context, library) => LocalBooksScreen(
              images: widget.images,
              store: widget.localBooks!,
              management: widget.localManagement!,
              library: widget.library,
              libraryController: _library,
              selectionResetSignal: _navigation,
              onRead: _continue,
              onImport: widget.onImport!,
              pendingImports: widget.importController?.pendingCount ?? 0,
              failedImports: widget.importController?.failedCount ?? 0,
              covers: _localCovers,
              progressOf: library.progressFor,
              onDetails: (key) => _routes.open(context, NovelDestination(key)),
            ),
          ),
    readerTarget: (_, key, block) => BookReaderScreen(
      initialBlockKey: block,
      startAtBeginning: key.novelKey.sourceId == LocalBookIdentity.sourceId,
      chapter: key,
      repository: widget.repository,
      images: widget.images,
      library: widget.library,
      settings: widget.settings,
      preferences: _readerPreferences,
      onDetails: _readerDetails,
      cache: widget.cache,
      onReturnToShelf: _returnToShelf,
    ),
  );

  /// Opens details over the reader, so back returns to the page.
  Future<void> _readerDetails(BuildContext readerContext, NovelKey key) {
    final reader = ModalRoute.of(readerContext);
    return Navigator.of(readerContext).push<void>(
      platformPageRoute<void>(
        readerContext,
        settings: RouteSettings(name: NovelDestination(key).routeName),
        builder: (context) => _detail(
          context,
          key,
          reader: reader is Route<void> ? reader : null,
        ),
      ),
    );
  }

  /// Opens a reader; from details over [replacing], swaps both for it.
  void _read(
    BuildContext context,
    ReaderDestination destination, {
    Route<void>? replacing,
  }) {
    final navigator = Navigator.of(context);
    if (replacing == null || !replacing.isActive) {
      unawaited(_routes.open(context, destination));
      return;
    }
    navigator.removeRoute(replacing);
    unawaited(
      navigator.pushReplacement<void, void>(
        _routes.route(context, destination),
      ),
    );
  }

  /// Details for [key]. Opened over a [reader] route, reading actions go
  /// back to that reader instead of stacking another one on top.
  Widget _detail(BuildContext context, NovelKey key, {Route<void>? reader}) =>
      LibraryObserver(
        controller: _library,
        builder: (context, library) => DetailScreen(
          novel: key,
          repository: widget.repository,
          images: widget.images,
          onTarget: (target) => _read(
            context,
            ReaderDestination(target.chapterKey, blockKey: target.blockKey),
            replacing: reader,
          ),
          onChapter: (chapter) =>
              _read(context, ReaderDestination(chapter), replacing: reader),
          onRead: reader == null
              ? _continue
              // The reader beneath already shows this book's progress.
              : (_) => Navigator.of(context).pop(),
          progress: library.progressFor(key),
          isOnShelf: library.contains(key),
          actionFailure: library.writeFailure ?? library.shelfFailure,
          showPendingActions: false,
          onShelfSnapshot:
              !library.shelfReady ||
                  library.shelfFailure != null ||
                  library.writing
              ? null
              : (summary) async {
                  if (!library.contains(key)) {
                    await library.add(summary);
                    return;
                  }
                  final removed = await removeShelfBook(
                    context,
                    library,
                    summary,
                    images: widget.images,
                  );
                  if (removed &&
                      (key.sourceId == LocalBookIdentity.sourceId ||
                          reader != null) &&
                      context.mounted) {
                    if (reader != null &&
                        key.sourceId != LocalBookIdentity.sourceId) {
                      await WidgetsBinding.instance.endOfFrame;
                      if (!context.mounted) return;
                    }
                    // The book is gone: close its reader, if open, and every
                    // page opened for it, back to the current section's root.
                    Navigator.of(
                      context,
                      rootNavigator: true,
                    ).popUntil((route) => route.isFirst);
                    _navigation.select(_navigation.section);
                  }
                },
        ),
      );

  void _continue(NovelKey key) =>
      _routes.open(context, ContinueDestination(key));

  ShioriMenuItem<String> _menuItem(String value, IconData icon, String label) =>
      ShioriMenuItem(value: value, icon: icon, label: label);

  void _search(BuildContext context) {
    if (DesktopLayoutScope.useDesktopPage(context)) {
      _navigation.select(HomeSection.search);
      return;
    }
    if (widget.sources.isEmpty) {
      ShioriFeedback.show(
        context,
        message: AppLocalizations.of(context).noSources,
      );
      return;
    }
    _routes.open(context, SearchDestination(widget.sources.first.sourceId));
  }

  // The continue card scrolls with the shelf so short or landscape windows
  // keep room for books.
  Widget? _continueHeader(BuildContext context) {
    final progress = _library.continueReadingProgress;
    if (progress == null) return null;
    final medium =
        DesktopLayoutScope.widthOf(context) >= ShioriLayout.medium &&
        ShioriCapabilities.of(context).touchFirst;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShioriSpace.page,
        ShioriSpace.item,
        ShioriSpace.page,
        ShioriSpace.small,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!medium)
            Text(
              AppLocalizations.of(context).detailContinue,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          if (!medium) const SizedBox(height: ShioriSpace.small),
          if (medium)
            ContinueReadingRow(
              progress: progress,
              images: widget.images,
              onContinue: () => _continue(progress.novelKey),
            )
          else
            ContinueReadingCard(
              progress: progress,
              images: widget.images,
              onContinue: () => _continue(progress.novelKey),
            ),
        ],
      ),
    );
  }

  Widget? _environment(BuildContext context) => widget.environmentLabel == null
      ? null
      : Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Text(
            widget.environmentLabel!,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        );

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final regions = WindowRegions.of(media);
    final split =
        regions.sideBySide &&
        _navigation.section == HomeSection.shelf &&
        !_history.hasPages &&
        _library.sorted.isNotEmpty &&
        regions.first.width - media.padding.left >= ShioriLayout.rail + 260 &&
        regions.second!.width - media.padding.right >= 320;
    // Only the shelf spans two panes. Other destinations keep their whole
    // navigator in an unobstructed pane, including a horizontal tabletop fold.
    final pane = split ? Offset.zero & media.size : regions.primary;
    final padding = EdgeInsets.fromLTRB(
      pane.left,
      pane.top,
      media.size.width - pane.right,
      media.size.height - pane.bottom,
    );
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        padding: padding,
        child: MediaQuery(
          data: media.removeDisplayFeatures(pane).copyWith(size: pane.size),
          child: SafeArea(
            top: false,
            bottom: false,
            child: LayoutBuilder(
              builder: (context, bounds) => DesktopLayoutScope(
                width: bounds.maxWidth,
                shelfSplit: split
                    ? Rect.fromLTRB(
                        regions.first.right -
                            media.padding.left -
                            ShioriLayout.rail,
                        0,
                        regions.second!.left -
                            media.padding.left -
                            ShioriLayout.rail,
                        pane.height,
                      )
                    : null,
                child: Builder(builder: _desktop),
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool _mainSection(HomeSection section) =>
      section == HomeSection.shelf ||
      section == HomeSection.statistics ||
      section == HomeSection.settings;

  HomeSection _compactParent(HomeSection section) =>
      section == HomeSection.search ? HomeSection.shelf : HomeSection.settings;

  /// Sections beside one workspace navigator. Pages opened from a section
  /// stack in the workspace; readers cover the window from the root.
  Widget _desktop(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final page = _sectionPage(context, _navigation.section);
    return DesktopShell(
      navigation: _navigation,
      workspaceNavigator: _workspace,
      semanticLabel: strings.homeNavigation,
      compactNavigation: (context) =>
          _shelfActions.selection.active ||
              _history.hasPages ||
              !_mainSection(_navigation.section)
          ? null
          : FeedbackBottomBar(child: _mobileNavigation(context)),
      groups: [
        [
          ShellItem(
            section: HomeSection.shelf,
            icon: Icons.auto_stories_outlined,
            selectedIcon: Icons.auto_stories,
            label: strings.shelfTitle,
          ),
          if (_statistics != null)
            ShellItem(
              section: HomeSection.statistics,
              icon: Icons.bar_chart_outlined,
              selectedIcon: Icons.bar_chart_rounded,
              label: strings.statisticsTab,
            ),
          ShellItem(
            section: HomeSection.search,
            icon: Icons.search,
            label: strings.searchTitle,
          ),
        ],
        if (_routes.localBooks != null || _routes.cache != null)
          [
            if (_routes.localBooks != null)
              ShellItem(
                section: HomeSection.localBooks,
                icon: Icons.folder_outlined,
                selectedIcon: Icons.folder,
                label: strings.localBooksTitle,
              ),
            if (_routes.cache != null)
              ShellItem(
                section: HomeSection.offline,
                icon: Icons.offline_pin_outlined,
                selectedIcon: Icons.offline_pin,
                label: strings.cacheTitle,
              ),
          ],
      ],
      footer: [
        if (widget.onAppearance case final appearance?)
          ShellItem(
            onPressed: appearance,
            icon: Icons.palette_outlined,
            label: strings.appAppearance,
          ),
        if (widget.updates != null)
          ShellItem(
            section: HomeSection.updates,
            icon: Icons.info_outline,
            selectedIcon: Icons.info,
            label: strings.updateTitle,
          )
        else if (widget.onUpdates case final updates?)
          ShellItem(
            onPressed: updates,
            icon: Icons.info_outline,
            label: strings.updateTitle,
          ),
      ],
      workspace: NavigatorPopHandler<Object?>(
        onPopWithResult: (_) => _workspace.currentState?.maybePop(),
        child: Navigator(
          key: _workspace,
          requestFocus: ModalRoute.isCurrentOf(context) != false,
          pages: [
            if (!DesktopLayoutScope.useDesktopPage(context) &&
                page.key != const ValueKey('home-tabs'))
              _sectionPage(context, _compactParent(_navigation.section)),
            page,
          ],
          transitionDelegate: const _InstantTransitionDelegate<Object?>(),
          observers: _observers,
          onDidRemovePage: (page) {
            final section = _navigation.section;
            if (!_mainSection(section) && page.key == ValueKey(section)) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _navigation.section == section) {
                  _navigation.select(_compactParent(section));
                }
              });
            }
          },
        ),
      ),
    );
  }

  Page<Object?> _sectionPage(BuildContext context, HomeSection section) {
    // A workspace route stays current when a root Reader covers the window.
    final visible = ModalRoute.isCurrentOf(context) != false;
    final WidgetBuilder? root = switch (section) {
      HomeSection.statistics when _statistics == null => null,
      HomeSection.shelf || HomeSection.statistics || HomeSection.settings =>
        (context) => _homeTabs(context, section: section, active: visible),
      HomeSection.search when widget.sources.isEmpty =>
        (_) => const SearchUnavailable(),
      HomeSection.search => (context) => _routes.search!(
        context,
        widget.sources.first.sourceId,
      ),
      HomeSection.localBooks => _routes.localBooks,
      HomeSection.offline => _routes.cache,
      HomeSection.updates => widget.updates,
    };
    // A section without a page, e.g. updates in a build without them, falls
    // back to the shelf.
    final shown = root == null ? HomeSection.shelf : section;
    final child = Builder(
      builder:
          root ?? (context) => _homeTabs(context, section: HomeSection.shelf),
    );
    final name = '/${shown.name}';
    final key = _mainSection(shown)
        ? const ValueKey('home-tabs')
        : ValueKey(shown);
    return ShioriCapabilities.of(context).cupertinoNavigation
        ? CupertinoPage(key: key, name: name, child: child)
        : MaterialPage(key: key, name: name, child: child);
  }

  /// The shelf titles itself with a fixed toolbar on its left-aligned
  /// frame, so the page has no app bar.
  Widget _desktopShelf(BuildContext context) {
    final recent = _library.continueReadingProgress;
    final split = DesktopLayoutScope.splitOf(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (_statistics case final recorder?)
              Padding(
                padding: EdgeInsets.only(left: split?.right ?? 0),
                child: StatisticsNotice(controller: recorder),
              ),
            ?_environment(context),
            Expanded(
              child: PageStorage(
                bucket: _shelfStorage,
                child: BookshelfView(
                  key: _shelfViewKey,
                  batchActions: _shelfActions,
                  desktop: true,
                  localReparse: widget.localBooks is LocalBookReparse
                      ? widget.localBooks as LocalBookReparse
                      : null,
                  controller: _library,
                  images: widget.images,
                  layout: _shelfGrid,
                  onOpen: _continue,
                  onDetails: (key) =>
                      _routes.open(context, NovelDestination(key)),
                  onSearch: () => _search(context),
                  onImport: widget.onImport,
                  hasPendingImports:
                      (widget.importController?.pendingCount ?? 0) > 0,
                  // The row scrolls with the shelf so short windows keep
                  // room for books.
                  header: recent == null
                      ? null
                      : ContinueReadingRow(
                          progress: recent,
                          images: widget.images,
                          onContinue: () => _continue(recent.novelKey),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _homeTabs(
    BuildContext context, {
    required HomeSection section,
    bool active = true,
  }) {
    final current = ModalRoute.isCurrentOf(context) != false;
    final showSettings = section == HomeSection.settings;
    final showStatistics = section == HomeSection.statistics;
    final desktop = DesktopLayoutScope.useDesktopPage(context);
    final strings = AppLocalizations.of(context);
    return PopScope(
      canPop: !showSettings && !showStatistics,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && (showSettings || showStatistics)) {
          _selectMobilePage(0);
        }
      },
      child: Scaffold(
        appBar: desktop
            ? null
            : showStatistics
            ? AppBar(
                title: Text(strings.statisticsTitle),
                actions: [
                  IconButton(
                    onPressed: () =>
                        showStatisticsSettings(context, _statistics!),
                    tooltip: strings.statisticsManage,
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ],
              )
            : showSettings
            ? AppBar(title: Text(strings.homeSettingsTitle))
            : _shelfActions.selection.active
            ? BookSelectionAppBar(actions: _shelfActions)
            : AppBar(
                title: const ShioriLogo(),
                actions: [
                  IconButton(
                    onPressed: _library.writing ? null : () => _search(context),
                    tooltip: strings.searchTitle,
                    icon: const Icon(Icons.search),
                  ),
                  if (_library.books.isNotEmpty)
                    PopupMenuButton<String>(
                      // Cover the shell without turning its menu into a workspace page.
                      useRootNavigator: true,
                      enabled: !_library.writing,
                      tooltip: strings.moreActions,
                      onSelected: (value) {
                        if (value == 'select') _shelfActions.enter();
                        if (value == 'import') widget.onImport?.call();
                      },
                      itemBuilder: (_) => [
                        ShioriMenuItem(
                          value: 'select',
                          icon: Icons.checklist,
                          label: strings.bookMultiSelect,
                          enabled: _shelfActions.canEnter,
                        ),
                        if (widget.onImport != null)
                          _menuItem(
                            'import',
                            Icons.file_upload_outlined,
                            strings.importTitle,
                          ),
                      ],
                    ),
                ],
              ),
        body: Column(
          children: [
            if (desktop && (showSettings || showStatistics))
              DesktopPageChrome(
                child: DesktopPageToolbar(
                  title: showSettings
                      ? strings.homeSettingsTitle
                      : strings.statisticsTitle,
                  actions: [
                    if (showStatistics)
                      IconButton(
                        onPressed: () =>
                            showStatisticsSettings(context, _statistics!),
                        tooltip: strings.statisticsManage,
                        icon: const Icon(Icons.settings_outlined),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: IndexedStack(
                index: showSettings
                    ? (_statistics != null ? 2 : 1)
                    : showStatistics
                    ? 1
                    : 0,
                children: [
                  ExcludeFocus(
                    excluding: !current || showSettings || showStatistics,
                    child: desktop
                        ? _desktopShelf(context)
                        : _mobileShelf(context),
                  ),
                  if (_statistics case final recorder?)
                    ExcludeFocus(
                      excluding: !current || !showStatistics,
                      child: StatisticsView(
                        visible: active && showStatistics,
                        controller: recorder,
                        images: widget.images,
                      ),
                    ),
                  ExcludeFocus(
                    excluding: !current || !showSettings,
                    child: SafeArea(
                      bottom: false,
                      child: HomeSettingsView(
                        enabled: !_library.writing,
                        onAppearance: widget.onAppearance,
                        onUpdates: desktop
                            ? widget.onUpdates
                            : _settingsPageAction(
                                    context,
                                    widget.updates,
                                    '/updates',
                                    allowed: widget.canOpenUpdates,
                                  ) ??
                                  widget.onUpdates,
                        availableUpdateTag: widget.availableUpdateTag,
                        onLocalBooks: _settingsPageAction(
                          context,
                          _routes.localBooks,
                          const LocalBooksDestination().routeName,
                        ),
                        onOfflineContent: _settingsPageAction(
                          context,
                          _routes.cache,
                          const CacheDestination().routeName,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  VoidCallback? _settingsPageAction(
    BuildContext context,
    WidgetBuilder? page,
    String name, {
    bool Function()? allowed,
  }) {
    if (page == null) return null;
    return () {
      if (allowed?.call() == false) return;
      Navigator.of(context).push(
        platformPageRoute<void>(
          context,
          builder: page,
          settings: RouteSettings(name: name),
          slideFromEnd:
              !DesktopLayoutScope.useDesktopPage(context) &&
              ShioriCapabilities.of(context).touchFirst,
        ),
      );
    };
  }

  void _selectMobilePage(int index) {
    if (_library.writing) return;
    final section = _statistics != null && index == 1
        ? HomeSection.statistics
        : index == (_statistics != null ? 2 : 1)
        ? HomeSection.settings
        : HomeSection.shelf;
    if (_navigation.section != section) _navigation.select(section);
  }

  Widget _mobileNavigation(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelMedium!;
    final labelSize = labelStyle.fontSize!;
    final largeLabels =
        MediaQuery.textScalerOf(context).scale(labelSize) > labelSize;
    final strings = AppLocalizations.of(context);
    final bar = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: .45),
            width: .5,
          ),
        ),
      ),
      child: NavigationBarTheme(
        data: theme.navigationBarTheme.copyWith(
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              size: ShioriSpace.item + ShioriSpace.small,
              color: states.contains(WidgetState.selected)
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => labelStyle.copyWith(
              color: states.contains(WidgetState.selected)
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w600
                  : FontWeight.normal,
            ),
          ),
        ),
        child: NavigationBar(
          height:
              ShioriSpace.section * 2 + (largeLabels ? ShioriSpace.tight : 0),
          indicatorColor: Colors.transparent,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          labelPadding: EdgeInsets.zero,
          selectedIndex:
              (_mobileSettings ||
                  !_mainSection(_navigation.section) &&
                      _navigation.section != HomeSection.search)
              ? (_statistics != null ? 2 : 1)
              : _mobileStatistics && _statistics != null
              ? 1
              : 0,
          onDestinationSelected: _selectMobilePage,
          animationDuration: ShioriMotion.of(context, ShioriMotion.feedback),
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused) ||
                states.contains(WidgetState.pressed)) {
              return theme.focusColor;
            }
            return Colors.transparent;
          }),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.auto_stories_outlined),
              selectedIcon: const Icon(Icons.auto_stories),
              label: strings.shelfTitle,
            ),
            if (_statistics != null)
              NavigationDestination(
                icon: const Icon(Icons.bar_chart_outlined),
                selectedIcon: const Icon(Icons.bar_chart_rounded),
                label: strings.statisticsTab,
              ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings_rounded),
              label: strings.homeSettingsTitle,
            ),
          ],
        ),
      ),
    );
    if (!ShioriCapabilities.of(context).cupertinoNavigation) return bar;
    // Read the Scaffold's filtered insets, without restoring its top padding.
    return Builder(
      builder: (context) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(
              bottom: media.padding.bottom
                  .clamp(0.0, ShioriSpace.item)
                  .toDouble(),
            ),
          ),
          child: bar,
        );
      },
    );
  }

  Widget _mobileShelf(BuildContext context) => SafeArea(
    bottom: false,
    child: Column(
      children: [
        if (_statistics case final recorder?)
          StatisticsNotice(controller: recorder),
        ?_environment(context),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: ShioriLayout.page),
              child: PageStorage(
                bucket: _shelfStorage,
                child: BookshelfView(
                  key: _shelfViewKey,
                  batchActions: _shelfActions,
                  layout: _shelfGrid,
                  localReparse: widget.localBooks is LocalBookReparse
                      ? widget.localBooks as LocalBookReparse
                      : null,
                  controller: _library,
                  images: widget.images,
                  onOpen: _continue,
                  onDetails: (key) =>
                      _routes.open(context, NovelDestination(key)),
                  onSearch: () => _search(context),
                  onImport: widget.onImport,
                  hasPendingImports:
                      (widget.importController?.pendingCount ?? 0) > 0,
                  header: _continueHeader(context),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Tracks the routes pushed above a section's root, so a navigation request
/// can remove them without their exit transitions.
class _WorkspaceHistory extends NavigatorObserver {
  _WorkspaceHistory(this.onChanged);
  final VoidCallback onChanged;
  bool get hasPages => _pageless.isNotEmpty;
  final _pageless = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings is! Page) {
      _pageless.add(route);
      onChanged();
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_pageless.remove(route)) onChanged();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_pageless.remove(route)) onChanged();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _pageless.indexOf(oldRoute);
    if (index >= 0) _pageless.removeAt(index);
    if (newRoute != null && newRoute.settings is! Page) {
      _pageless.insert(index >= 0 ? index : _pageless.length, newRoute);
    }
    onChanged();
  }

  /// Removes the routes above the root, topmost first.
  void clear() {
    final navigator = this.navigator;
    if (navigator != null) {
      for (final route in _pageless.reversed.toList()) {
        if (route.isActive) navigator.removeRoute(route);
      }
    }
    _pageless.clear();
  }
}

/// Swaps section roots with no transition, completing any route still
/// above the outgoing root at once. Pages pushed within a section keep the
/// platform transition: the navigator runs those without this delegate.
class _InstantTransitionDelegate<T> extends TransitionDelegate<T> {
  const _InstantTransitionDelegate();

  @override
  Iterable<RouteTransitionRecord> resolve({
    required List<RouteTransitionRecord> newPageRouteHistory,
    required Map<RouteTransitionRecord?, RouteTransitionRecord>
    locationToExitingPageRoute,
    required Map<RouteTransitionRecord?, List<RouteTransitionRecord>>
    pageRouteToPagelessRoutes,
  }) {
    final results = <RouteTransitionRecord>[];
    void exit(RouteTransitionRecord? location) {
      final exiting = locationToExitingPageRoute[location];
      if (exiting == null) return;
      if (exiting.isWaitingForExitingDecision) {
        exiting.markForComplete(exiting.route.currentResult);
        for (final pageless in pageRouteToPagelessRoutes[exiting] ?? []) {
          if (pageless.isWaitingForExitingDecision) {
            pageless.markForComplete(pageless.route.currentResult);
          }
        }
      }
      results.add(exiting);
      exit(exiting);
    }

    exit(null);
    for (final entering in newPageRouteHistory) {
      if (entering.isWaitingForEnteringDecision) entering.markForAdd();
      results.add(entering);
      exit(entering);
    }
    return results;
  }
}
