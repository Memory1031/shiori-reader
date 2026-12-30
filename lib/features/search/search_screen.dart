import 'package:flutter/material.dart' hide SearchController;
import 'package:flutter/services.dart';

import '../../app/routes.dart';
import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/capabilities.dart';
import '../../shared/widgets/desktop_content_frame.dart';
import '../../shared/widgets/app_scaffold.dart';
import '../../shared/widgets/controller_scope.dart';
import '../../shared/widgets/empty_books.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/book_cover.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../bookshelf/desktop_shelf.dart';
import '../local_books/local_book_plate.dart';
import 'recent_searches.dart';
import 'recent_search_list.dart';
import 'search_controller.dart';

/// The shell can show search without constructing a source or a controller.
class SearchUnavailable extends StatelessWidget {
  const SearchUnavailable({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final body = EmptyView(message: strings.noSources);
    if (!DesktopLayoutScope.useDesktopPage(context)) {
      return AppScaffold(title: strings.searchTitle, body: body);
    }
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            DesktopPageChrome(
              child: DesktopPageToolbar(
                title: strings.searchTitle,
                leading: ModalRoute.of(context)?.impliesAppBarDismissal == true
                    ? const BackButton()
                    : null,
              ),
            ),
            Expanded(
              child: DesktopContentFrame(
                maxWidth: ShioriLayout.shelfList,
                child: body,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The route owns its controller; the composition root owns the repository.
class SearchScreen extends StatelessWidget {
  const SearchScreen({
    super.key,
    required this.repository,
    required this.sourceId,
    required this.routes,
    this.supportsPaging = true,
    this.sourceName,
    this.environmentLabel,
    this.images,
    this.recent,
    this.shelf = const {},
  });
  final RecentSearches? recent;
  final Set<NovelKey> shelf;
  final NovelRepository repository;
  final SourceId sourceId;
  final AppRoutes routes;
  final bool supportsPaging;
  final String? sourceName, environmentLabel;
  final ImageRepository? images;

  @override
  Widget build(BuildContext context) => ControllerScope<SearchController>(
    create: () => SearchController(
      repository: repository,
      sourceId: sourceId,
      supportsPaging: supportsPaging,
      recent: recent,
    ),
    builder: (context, controller) => _SearchBody(
      controller: controller,
      shelf: shelf,
      routes: routes,
      sourceName: sourceName,
      environmentLabel: environmentLabel,
      images: images,
    ),
  );
}

class _SearchBody extends StatefulWidget {
  const _SearchBody({
    required this.controller,
    required this.routes,
    required this.shelf,
    this.sourceName,
    this.environmentLabel,
    this.images,
  });
  final SearchController controller;
  final Set<NovelKey> shelf;
  final AppRoutes routes;
  final String? sourceName, environmentLabel;
  final ImageRepository? images;

  @override
  State<_SearchBody> createState() => _SearchBodyState();
}

class _SearchBodyState extends State<_SearchBody> {
  final _text = TextEditingController();
  final _inputFocus = FocusNode(debugLabel: 'search-input');
  final _scroll = ScrollController();

  @override
  void dispose() {
    _text.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final source = widget.environmentLabel ?? widget.sourceName;
    final desktop = DesktopLayoutScope.useDesktopPage(context);
    final strings = AppLocalizations.of(context);
    final state = controller.state;
    final pointerFirst = ShioriCapabilities.of(context).pointerFirst;
    final compactInput =
        DesktopLayoutScope.widthOf(context) <
        MediaQuery.textScalerOf(context).scale(280);
    final gutter = desktop
        ? ShioriLayout.gutter(DesktopLayoutScope.widthOf(context))
        : 0.0;
    void toStart() {
      final scroll = pointerFirst
          ? _scroll
          : PrimaryScrollController.maybeOf(context);
      if (scroll != null && scroll.hasClients) scroll.jumpTo(0);
    }

    void submit() {
      if (!controller.state.loadingMore) toStart();
      if (!desktop) FocusScope.of(context).unfocus();
      controller.submit();
    }

    void clear() {
      toStart();
      _text.clear();
      controller.clear();
      _inputFocus.requestFocus();
    }

    void searchAgain(String query) {
      _text.value = TextEditingValue(
        text: query,
        selection: TextSelection.collapsed(offset: query.length),
      );
      controller.edit(query);
      submit();
    }

    final recent = controller.recent;
    final showHistory =
        state.status == SearchStatus.idle &&
        (recent.queries.isNotEmpty || recent.failure != null);
    final sourceLabel = source == null
        ? null
        : Tooltip(
            message: source,
            child: Text(
              source,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          );

    Widget result(int index, int columns) {
      final book = state.items[index];
      return IndexedSemantics(
        index: index,
        child: _ResultRow(
          key: ValueKey(book.key),
          book: book,
          onShelf: widget.shelf.contains(book.key),
          showDivider: index + columns < state.items.length,
          images: widget.images,
          desktop: desktop,
          onTap: () {
            if (!desktop) FocusScope.of(context).unfocus();
            widget.routes.open(context, NovelDestination(book.key));
          },
        ),
      );
    }

    final header = ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          desktop ? 0 : ShioriSpace.page,
          desktop ? ShioriSpace.tight : ShioriSpace.small,
          desktop ? 0 : ShioriSpace.page,
          ShioriSpace.small,
        ),
        child: _SearchInput(
          compact: compactInput,
          text: _text,
          focusNode: _inputFocus,
          keepFocus: desktop,
          onChanged: controller.edit,
          onClear: clear,
          onSubmit: submit,
          enabled:
              state.draftKeyword.trim().isNotEmpty &&
              state.status != SearchStatus.loading &&
              !state.loadingMore,
        ),
      ),
    );
    final motion = ShioriMotion.of(context, ShioriMotion.feedback);
    final slivers = <Widget>[
      // Keep the header type stable across window resizes so the editable
      // field and its IME session survive a change in workspace layout.
      if (pointerFirst)
        PinnedHeaderSliver(child: header)
      else
        SliverFloatingHeader(
          animationStyle: AnimationStyle(
            duration: motion,
            reverseDuration: motion,
          ),
          child: header,
        ),
      SliverPadding(
        padding: EdgeInsets.symmetric(
          horizontal: desktop ? 0 : ShioriSpace.page,
        ),
        sliver: SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showHistory) ...[
                const SizedBox(height: ShioriSpace.small),
                RecentSearchList(controller: controller, onSearch: searchAgain),
              ],
              if (state.items.isNotEmpty) ...[
                const SizedBox(height: ShioriSpace.medium),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ShioriSpace.small,
                  children: [
                    Text(
                      state.needsSubmission
                          ? strings.searchResultsFor(state.submittedQuery!)
                          : strings.searchResults,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      controller.resultsComplete
                          ? strings.shelfBookCount(state.items.length)
                          : strings.searchLoaded(state.items.length),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                if (state.needsSubmission) ...[
                  const SizedBox(height: ShioriSpace.tight),
                  Text(
                    strings.searchDraftNotice,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      if (state.status == SearchStatus.ready) ...[
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final columns = desktopShelfListColumns(
              constraints.crossAxisExtent,
              MediaQuery.textScalerOf(context),
              touch: !pointerFirst && desktop,
            );
            final count = state.items.length;
            return SliverList.builder(
              // Keep lazy units stable when the same two results reflow.
              itemCount: (count + 1) ~/ 2,
              addSemanticIndexes: false,
              itemBuilder: (context, row) {
                final start = row * 2;
                return DesktopBookPair(
                  stacked: columns == 1,
                  first: result(start, columns),
                  second: start + 1 < count ? result(start + 1, columns) : null,
                );
              },
            );
          },
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(ShioriSpace.page),
            child: state.loadingMore
                ? const LoadingView()
                : state.paginationFailure != null
                ? FailureView(
                    failure: state.paginationFailure!,
                    onRetry: controller.canLoadMore
                        ? controller.loadMore
                        : null,
                  )
                : state.needsSubmission
                ? const SizedBox.shrink()
                : controller.canLoadMore
                ? Center(
                    child: OutlinedButton(
                      key: const ValueKey('search-more'),
                      onPressed: controller.loadMore,
                      child: Text(strings.loadMoreAction),
                    ),
                  )
                : !controller.resultsComplete
                ? const SizedBox.shrink()
                : Text(
                    strings.searchNoMore,
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
          ),
        ),
      ] else if (!showHistory)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: ShioriSpace.section),
            child: Center(
              child: switch (state.status) {
                SearchStatus.loading => const LoadingView(),
                SearchStatus.error => FailureView(
                  failure: state.failure!,
                  onRetry: submit,
                ),
                SearchStatus.empty => EmptyView(
                  message: strings.searchNoResults,
                ),
                _ => EmptyView(
                  message: strings.searchInitial,
                  illustration: const EmptyBooks(search: true),
                ),
              },
            ),
          ),
        ),
    ];
    final content = CustomScrollView(
      // Touch layouts inherit the route primary (including iOS status-bar
      // scroll-to-top). Pointer layouts keep one owner at every window width.
      controller: pointerFirst ? _scroll : null,
      // Each child already builds a pair. Anchor reflow at the visible
      // pair rather than a previously cached row above the viewport.
      cacheExtent: 0,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      // Keep one viewport across the Workspace for edge scrollbar and
      // wheel access. Persistent sliver wrappers center only the content, also
      // preserving input and list elements when crossing the desktop breakpoint.
      slivers: [
        for (final sliver in slivers)
          SliverLayoutBuilder(
            builder: (context, constraints) {
              final geometry = desktopContentGeometry(
                availableWidth: constraints.crossAxisExtent,
                gutter: gutter,
                maxWidth: desktop ? ShioriLayout.shelfList : ShioriLayout.page,
              );
              return SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: geometry.inset),
                sliver: sliver,
              );
            },
          ),
      ],
    );
    final page = Scaffold(
      appBar: desktop
          ? null
          : AppBar(
              title: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      strings.searchTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (sourceLabel != null)
                    Flexible(
                      flex: 2,
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: sourceLabel,
                      ),
                    ),
                ],
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            if (desktop)
              DesktopPageChrome(
                child: DesktopPageToolbar(
                  title: strings.searchTitle,
                  actions: [?sourceLabel],
                  leading:
                      ModalRoute.of(context)?.impliesAppBarDismissal == true
                      ? const BackButton()
                      : null,
                ),
              )
            else
              const SizedBox.shrink(),
            Expanded(child: content),
          ],
        ),
      ),
    );
    if (!pointerFirst) return page;
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    return CallbackShortcuts(
      bindings: {
        SingleActivator(
          LogicalKeyboardKey.keyF,
          control: !mac,
          meta: mac,
          includeRepeats: false,
        ): () {
          if (!_text.value.composing.isCollapsed) return;
          _inputFocus.requestFocus();
          _text.selection = TextSelection(
            baseOffset: 0,
            extentOffset: _text.text.length,
          );
        },
      },
      child: FocusScope(autofocus: true, child: page),
    );
  }
}

class _SearchInput extends StatelessWidget {
  const _SearchInput({
    required this.onChanged,
    required this.onClear,
    required this.onSubmit,
    required this.enabled,
    required this.text,
    required this.focusNode,
    required this.keepFocus,
    required this.compact,
  });
  final TextEditingController text;
  final FocusNode focusNode;
  final bool keepFocus;
  final bool compact;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onSubmit;
  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    onKeyEvent: (_, event) {
      final enter =
          event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.numpadEnter;
      // Let the IME consume Enter while composing CJK candidates.
      if (!enter || !text.value.composing.isCollapsed) {
        return KeyEventResult.ignored;
      }
      if (event is KeyDownEvent) onSubmit();
      return KeyEventResult.handled;
    },
    child: TextField(
      key: const ValueKey('search-input'),
      // Keep the keyword prompt available to assistive technology after entry.
      controller: text,
      focusNode: focusNode,
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      onEditingComplete: keepFocus ? () {} : null,
      onSubmitted: (_) {
        if (text.value.composing.isCollapsed) onSubmit();
      },
      decoration: InputDecoration(
        hintText: AppLocalizations.of(context).searchKeyword,
        floatingLabelBehavior: FloatingLabelBehavior.never,
        labelText: AppLocalizations.of(context).searchKeyword,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShioriShape.control),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShioriShape.control),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShioriShape.control),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.primary,
            width: 1,
          ),
        ),
        prefixIcon: compact ? null : const Icon(Icons.search, size: 22),
        suffixIcon: Padding(
          padding: const EdgeInsets.all(ShioriSpace.tight),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: text,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        key: const ValueKey('search-clear'),
                        tooltip: AppLocalizations.of(context).readerSearchClear,
                        onPressed: onClear,
                        icon: const Icon(Icons.clear, size: 20),
                      ),
              ),
              TextButton(
                key: const ValueKey('search-submit'),
                onPressed: enabled ? onSubmit : null,
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.primary,
                  minimumSize: const Size(44, 44),
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? ShioriSpace.small : ShioriSpace.item,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ShioriShape.control),
                  ),
                ),
                child: compact
                    ? Icon(
                        Icons.search,
                        size: 22,
                        semanticLabel: AppLocalizations.of(context).searchTitle,
                      )
                    : Text(AppLocalizations.of(context).searchTitle),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    super.key,
    required this.book,
    required this.onTap,
    required this.onShelf,
    required this.showDivider,
    this.images,
    this.desktop = false,
  });
  final bool desktop;
  final bool onShelf, showDivider;
  final ImageRepository? images;
  final NovelSummary book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    onTap: onTap,
    label: [
      book.title,
      ...book.authors,
      if (onShelf) AppLocalizations.of(context).detailOnShelf,
    ].join(', '),
    excludeSemantics: true,
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: desktop ? 0 : ShioriSpace.page - BookListItem.inset,
      ),
      child: BookListItem(
        minHeight: desktop ? DesktopBookRow.minHeight : 0,
        showDivider: showDivider,
        onTap: onTap,
        child: BookListTile(
          cover: BookCover(
            book: book,
            images: images,
            placeholder: FileBookplate(title: book.title),
          ),
          centerDetails: true,
          artworkWidth:
              desktop &&
                  MediaQuery.textScalerOf(context).scale(15) <=
                      15 * maxDensityScale
              ? DesktopBookRow.coverWidth
              : BookListTile.coverWidth,
          footer: onShelf
              ? Text(
                  AppLocalizations.of(context).detailOnShelf,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                )
              : null,
          title: book.title,
          subtitle: book.authors.isEmpty ? null : book.authors.join(', '),
          subtitleMaxLines: null,
        ),
      ),
    ),
  );
}
