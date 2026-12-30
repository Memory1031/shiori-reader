import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/capabilities.dart';
import '../../shared/window_layout.dart';
import '../../shared/widgets/book_cover.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../../shared/widgets/desktop_content_frame.dart';
import '../../shared/widgets/desktop_menu.dart';
import '../../shared/widgets/shiori_menu.dart';
import '../../shared/widgets/shiori_panel.dart';
import '../../shared/widgets/state_views.dart';
import 'desktop_shelf.dart';
import 'shelf_progress.dart';
import '../local_books/local_book_plate.dart';
import '../local_books/local_reparse_flow.dart';
import '../local_books/local_reparse_controller.dart';
import 'library_controller.dart';
import 'library_load_failure.dart';
import '../reader/book_progress_label.dart';
import 'remove_shelf_book.dart';
import 'book_batch_actions.dart';
import 'book_selection_widgets.dart';

class BookshelfView extends StatefulWidget {
  const BookshelfView({
    super.key,
    required this.controller,
    required this.onOpen,
    required this.onSearch,
    this.onDetails,
    this.localReparse,
    this.onImport,
    this.hasPendingImports = false,
    this.images,
    this.header,
    this.layout,
    this.showTitle = true,
    this.desktop = false,
    this.batchActions,
  });
  final LibraryController controller;
  final LocalBookReparse? localReparse;
  final BookBatchActions? batchActions;

  /// The wide shelf: a fixed toolbar over centered content,
  /// a density-driven grid, a one- or two-column list, and
  /// book menus on long press, right click, the Menu key and Shift+F10. [showTitle] does not
  /// apply; the toolbar always titles the shelf.
  final bool desktop;

  /// Grid (true) or list, owned by a host that outlives this view so the
  /// choice survives leaving the page; the view keeps its own otherwise.
  final ValueNotifier<bool>? layout;

  /// Hosts that title the page themselves, with a [ShelfLayoutButton] in
  /// their toolbar, hide the shelf's own title row.
  final bool showTitle;

  /// Scrolls above the shelf title, e.g. the continue-reading card.
  final Widget? header;
  final ValueChanged<NovelKey> onOpen;
  final ValueChanged<NovelKey>? onDetails;
  final VoidCallback onSearch;
  final VoidCallback? onImport;
  final bool hasPendingImports;
  final ImageRepository? images;
  @override
  State<BookshelfView> createState() => _BookshelfViewState();
}

class _BookshelfViewState extends State<BookshelfView> {
  late final _ownedActions = widget.batchActions == null
      ? BookBatchActions(
          widget.controller,
          reparse: widget.localReparse,
          bindShelf: true,
        )
      : null;
  BookBatchActions get _batch => widget.batchActions ?? _ownedActions!;
  bool get _selecting => _batch.selection.active;
  void _selectionChanged() {
    if (mounted) {
      setState(() {
        if (_selecting) _revealed = null;
      });
    }
  }

  void _openBook(NovelKey key) {
    if (_batch.busy || widget.controller.writing) return;
    if (_selecting) {
      _batch.selection.toggle(key);
    } else {
      widget.onOpen(key);
    }
  }

  ValueNotifier<bool>? _ownLayout;
  ValueNotifier<bool> get _layout =>
      widget.layout ?? (_ownLayout ??= ValueNotifier(true));
  bool get _grid => _layout.value;
  late final LocalReparseFlow? _reparse = widget.localReparse == null
      ? null
      : LocalReparseFlow(widget.localReparse!);
  NovelKey? _revealed;

  @override
  void initState() {
    super.initState();
    _layout.addListener(_layoutChanged);
    _batch.addListener(_selectionChanged);
  }

  @override
  void didUpdateWidget(BookshelfView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.layout ?? _ownLayout;
    if (old != _layout) {
      old?.removeListener(_layoutChanged);
      _layout.addListener(_layoutChanged);
    }
  }

  @override
  void dispose() {
    _batch.removeListener(_selectionChanged);
    _ownedActions?.dispose();
    _layout.removeListener(_layoutChanged);
    _ownLayout?.dispose();

    _reparse?.dispose();

    super.dispose();
  }

  BookCover _cover(NovelSummary book) => BookCover(
    book: book,
    images: widget.images,
    placeholder: FileBookplate(title: book.title),
  );

  void _layoutChanged() => setState(() {
    _revealed = null;
    _lastGrid = null;
  });

  /// The book's actions, shared by the pointer menu and the touch sheet so
  /// both offer the same choices. A null entry separates groups.
  List<_BookEntry?> _entries(NovelSummary book) {
    final strings = AppLocalizations.of(context);
    final controller = widget.controller;
    final reparse = _reparse;
    final started = controller.progressFor(book.key) != null;
    return [
      _BookEntry(
        _BookAction.open,
        started ? Icons.play_arrow_rounded : Icons.menu_book_outlined,
        started ? strings.detailContinue : strings.detailStart,
      ),
      _BookEntry(
        _BookAction.details,
        Icons.info_outline,
        strings.novelDetailsTitle,
        enabled: widget.onDetails != null,
      ),
      null,
      _BookEntry(
        _BookAction.select,
        Icons.checklist,
        strings.bookMultiSelect,
        enabled: _batch.canEnter,
      ),
      if (book.key.sourceId == LocalBookIdentity.sourceId &&
          reparse != null &&
          controller.localFormats.containsKey(book.key))
        _BookEntry(
          _BookAction.reparse,
          Icons.autorenew,
          strings.localReparse,
          enabled: !reparse.busy,
        ),
      null,
      _BookEntry(
        _BookAction.remove,
        book.key.sourceId == LocalBookIdentity.sourceId
            ? Icons.delete_outline
            : Icons.bookmark_remove_outlined,
        book.key.sourceId == LocalBookIdentity.sourceId
            ? strings.localDeleteBook
            : strings.detailRemoveShelf,
        enabled: !controller.writing,
      ),
    ];
  }

  void _perform(NovelSummary book, _BookAction action) {
    if (_batch.busy || widget.controller.writing || _selecting) return;
    final controller = widget.controller;
    switch (action) {
      case _BookAction.open:
        widget.onOpen(book.key);
      case _BookAction.details:
        widget.onDetails?.call(book.key);
      case _BookAction.reparse:
        final format = controller.localFormats[book.key];
        // The shelf has no inline progress row, so the operation always
        // runs in a modal panel.
        if (format != null) {
          _reparse?.start(
            context,
            [LocalReparseTarget(book.key, book.title, format)],
            desktop: true,
            cover: book.cover,
            images: widget.images,
          );
        }
      case _BookAction.remove:
        removeShelfBook(context, controller, book, images: widget.images);
      case _BookAction.select:
        _batch.enter(book.key);
    }
  }

  Future<void> _actions(NovelSummary book) async {
    if (_selecting || _batch.busy || widget.controller.writing) return;
    final strings = AppLocalizations.of(context);
    final controller = widget.controller;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final progress = controller.progressFor(book.key)?.bookProgress;
    String metadata({bool descriptive = false}) => [
      ?_sourceBadgeLabel(book.key, controller.localFormats[book.key]),
      ?bookProgressLabel(strings, progress, descriptive: descriptive),
    ].join(' · ');
    final label = metadata();
    final entries = _entries(book);
    final action = await showShioriPanel<_BookAction>(
      context,
      size: ShioriSheetSize.fitUpToTall,
      builder: (sheet) => SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(
          ShioriSpace.small,
          0,
          ShioriSpace.small,
          ShioriSpace.small,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The book the actions apply to, as the shelf row shows it.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ShioriSpace.medium,
                0,
                ShioriSpace.medium,
                ShioriSpace.item,
              ),
              child: Row(
                children: [
                  SizedBox(width: 44, child: _cover(book)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        if (book.authors.isNotEmpty)
                          Text(
                            book.authors.join(', '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: muted,
                          ),
                        if (label.isNotEmpty)
                          Text(
                            label,
                            semanticsLabel: metadata(descriptive: true),
                            style: muted,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            const SizedBox(height: ShioriSpace.small),
            for (final entry in entries)
              if (entry == null)
                const Divider(
                  height: ShioriSpace.item + 1,
                  indent: ShioriSpace.page,
                  endIndent: ShioriSpace.page,
                )
              else
                ListTile(
                  iconColor: entry.destructive ? theme.colorScheme.error : null,
                  textColor: entry.destructive ? theme.colorScheme.error : null,
                  leading: Icon(entry.icon),
                  title: Text(entry.label),
                  enabled: entry.enabled,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ShioriShape.control),
                  ),
                  onTap: () {
                    Navigator.pop(sheet, entry.action);
                  },
                ),
          ],
        ),
      ),
    );
    if (mounted && action != null) _perform(book, action);
  }

  /// A book menu anchored at [anchor] in global coordinates. Resolves true
  /// when it closed without a choice, so the caller can take focus back.
  Future<bool> _menu(NovelSummary book, Rect anchor) async {
    if (_selecting || _batch.busy || widget.controller.writing) return false;
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()!
            as RenderBox;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final at = overlay.globalToLocal(
      rtl ? anchor.bottomRight : anchor.bottomLeft,
    );
    // On the root navigator the shell sees its route covered, so Escape
    // closes the menu without leaving the workspace page.
    final action = await showMenu<_BookAction>(
      context: context,
      useRootNavigator: true,
      position: RelativeRect.fromRect(
        at & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        for (final entry in _entries(book))
          if (entry == null)
            const PopupMenuDivider()
          else
            ShioriMenuItem(
              value: entry.action,
              destructive: entry.destructive,
              icon: entry.icon,
              label: entry.label,
              enabled: entry.enabled,
            ),
      ],
    );
    if (!mounted) return false;
    if (action == null) return true;
    _perform(book, action);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return BookSelectionScope(
      actions: _batch,
      child: Column(
        children: [
          if (_selecting && !widget.desktop && _ownedActions != null)
            BookSelectionToolbar(actions: _batch),
          Expanded(child: _content(context)),
          if (_selecting && !widget.desktop)
            BookSelectionBottomBar(actions: _batch),
        ],
      ),
    );
  }

  final _gridViewport = GlobalKey(debugLabel: 'shelf-grid-viewport');
  final _listViewport = GlobalKey(debugLabel: 'shelf-list-viewport');
  final _scrollingHeader = GlobalKey(debugLabel: 'shelf-scrolling-header');

  // Each layout restores its own offset; the resume cover moves to the new
  // viewport in the same frame instead of fading out and mounting again.
  Widget _viewport({required List<Widget> slivers}) => KeyedSubtree(
    key: _grid ? _gridViewport : _listViewport,
    child: CustomScrollView(
      key: PageStorageKey(_grid ? 'shelf-grid' : 'shelf-list'),
      slivers: slivers,
    ),
  );

  Widget _headerSliver(Widget header) => SliverToBoxAdapter(
    key: _scrollingHeader,
    child: IgnorePointer(
      ignoring: _selecting || _batch.busy,
      child: ExcludeFocus(excluding: _selecting || _batch.busy, child: header),
    ),
  );

  Widget _content(BuildContext context) {
    if (widget.desktop) return _desktop(context);
    final controller = widget.controller;
    final strings = AppLocalizations.of(context);
    final books = controller.sorted;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final bottomInset = _selecting ? 0.0 : MediaQuery.paddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
        final swipeExtent = 148.0 * scale.clamp(1, 1.5);
        final titleHeight = _grid ? _ShelfGridCard.titleHeight(context) : 0.0;
        final columns = (bounds.maxWidth / (110 * scale.clamp(1, 1.5)))
            .floor()
            .clamp(2, 6);
        Widget item(int index) {
          final book = books[index].snapshot;
          final format = controller.localFormats[book.key];
          final cover = _cover(book);
          final sourceLabel = _sourceBadgeLabel(book.key, format);
          if (!_grid) {
            final progress = controller.progressFor(book.key)?.bookProgress;
            final progressLabel = bookProgressLabel(
              strings,
              progress,
              descriptive: true,
            );
            final open = !_selecting && _revealed == book.key;
            final isLast = index == books.length - 1;
            final nextSelected =
                _selecting &&
                !isLast &&
                _batch.selection.selected.contains(
                  books[index + 1].snapshot.key,
                );
            final showDivider = !isLast && !nextSelected;
            final hasFooter = sourceLabel != null || progressLabel != null;
            final detailStyle = TextButton.styleFrom(
              foregroundColor: colors.onSurface,
              backgroundColor: colors.surfaceContainerHighest,
              padding: const EdgeInsets.symmetric(
                horizontal: ShioriSpace.tight,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ShioriShape.control),
              ),
            );
            final removeStyle = TextButton.styleFrom(
              foregroundColor: colors.error,
              backgroundColor: colors.error.withValues(alpha: dark ? .20 : .10),
              padding: const EdgeInsets.symmetric(
                horizontal: ShioriSpace.tight,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ShioriShape.control),
              ),
            );
            // The row's own inset keeps content on the page gutter.
            return Padding(
              key: ValueKey(book.key),
              padding: const EdgeInsets.symmetric(
                horizontal: ShioriSpace.page - BookListItem.inset,
              ),
              child: _ShelfSwipeRow(
                revealed: open,
                enabled: !_selecting,
                extent: swipeExtent,
                onChanged: (value) =>
                    setState(() => _revealed = value ? book.key : null),
                actions: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: swipeExtent,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          ShioriSpace.small,
                          BookListItem.gap,
                          0,
                          BookListItem.gap,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: TextButton(
                                style: detailStyle,
                                onPressed: !open || widget.onDetails == null
                                    ? null
                                    : () {
                                        setState(() => _revealed = null);
                                        widget.onDetails!(book.key);
                                      },
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.info_outline, size: 20),
                                    const SizedBox(height: ShioriSpace.tight),
                                    Text(
                                      strings.shelfDetails,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: colors.onSurface),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: ShioriSpace.tight),
                            Expanded(
                              child: TextButton(
                                style: removeStyle,
                                onPressed: !open || controller.writing
                                    ? null
                                    : () {
                                        setState(() => _revealed = null);
                                        removeShelfBook(
                                          context,
                                          controller,
                                          book,
                                          images: widget.images,
                                        );
                                      },
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      book.key.sourceId ==
                                              LocalBookIdentity.sourceId
                                          ? Icons.delete_outline
                                          : Icons.bookmark_remove_outlined,
                                      size: 20,
                                    ),
                                    const SizedBox(height: ShioriSpace.tight),
                                    Text(
                                      book.key.sourceId ==
                                              LocalBookIdentity.sourceId
                                          ? strings.shelfDelete
                                          : strings.shelfRemove,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: colors.error),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                child: BookListItem(
                  selected: _selecting
                      ? _batch.selection.selected.contains(book.key)
                      : null,
                  showDivider: showDivider,
                  selectionLabel: _selecting
                      ? strings.bookToggleSelection(book.title)
                      : null,
                  onLongPress: _selecting ? null : () => _actions(book),
                  onTap: () {
                    if (open) {
                      setState(() => _revealed = null);
                    } else {
                      _openBook(book.key);
                    }
                  },
                  minHeight: open ? 120 * scale.clamp(1, 2) : 120,
                  child: BookListTile(
                    cover: cover,
                    title: book.title,
                    subtitle: book.authors.isEmpty
                        ? null
                        : book.authors.join(', '),
                    footer: hasFooter
                        ? _ShelfListFooter(
                            sourceLabel: sourceLabel,
                            progressLabel: progressLabel,
                            progress: _readingFraction(progress),
                          )
                        : null,
                    trailing: _selecting
                        ? BookSelectionCheck(
                            selected: _batch.selection.selected.contains(
                              book.key,
                            ),
                          )
                        : IconButton(
                            key: ValueKey(('shelf-more', book.key)),
                            tooltip: strings.moreActions,
                            onPressed: () => _actions(book),
                            icon: const Icon(Icons.more_horiz, size: 20),
                          ),
                  ),
                ),
              ),
            );
          }
          return _ShelfGridCard(
            key: ValueKey(book.key),
            onTap: () => _openBook(book.key),
            selected: _selecting
                ? _batch.selection.selected.contains(book.key)
                : null,
            onLongPress: _selecting ? null : () => _actions(book),
            cover: cover,
            title: book.title,
            sourceLabel: sourceLabel,
          );
        }

        return _viewport(
          slivers: [
            if (widget.header case final header?) _headerSliver(header),
            if (widget.showTitle)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ShioriSpace.page,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.shelfTitle,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      if (books.isNotEmpty) ShelfLayoutButton(layout: _layout),
                    ],
                  ),
                ),
              ),
            if (controller.shelfFailure != null)
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ShioriSpace.page,
                ),
                sliver: _shelfFailure(strings),
              ),
            if (controller.writeFailure != null &&
                controller.shelfFailure == null)
              SliverToBoxAdapter(
                child: FailureView(failure: controller.writeFailure!),
              ),
            if (!controller.shelfReady && books.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: LoadingView(),
              )
            else if (books.isEmpty && controller.shelfFailure == null)
              SliverFillRemaining(hasScrollBody: false, child: _empty(strings))
            else if (books.isNotEmpty && _grid)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  ShioriSpace.page,
                  ShioriSpace.tight,
                  ShioriSpace.page,
                  ShioriSpace.item + bottomInset,
                ),
                sliver: _gridBooks(
                  columns: columns,
                  card:
                      (bounds.maxWidth -
                          2 * ShioriSpace.page -
                          (columns - 1) * ShioriSpace.item) /
                      columns,
                  spacing: ShioriSpace.item,
                  rowSpacing: 22,
                  titleHeight: titleHeight,
                  count: books.length,
                  item: item,
                ),
              )
            else if (books.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.only(bottom: bottomInset),
                sliver: SliverList.builder(
                  itemCount: books.length,
                  itemBuilder: (_, i) => item(i),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _shelfFailure(AppLocalizations strings) {
    final controller = widget.controller;
    final failure = LibraryLoadFailure(
      failure: controller.shelfFailure!,
      title: strings.shelfLoadFailed,
      hasBooks: controller.books.isNotEmpty,
      reload: controller.reloadShelf,
    );
    return controller.books.isEmpty
        ? SliverFillRemaining(hasScrollBody: false, child: failure)
        : SliverToBoxAdapter(child: failure);
  }

  Widget _empty(AppLocalizations strings) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      EmptyView(message: strings.shelfEmpty),
      FilledButton.icon(
        onPressed: widget.onImport ?? widget.onSearch,
        icon: Icon(
          widget.onImport == null
              ? Icons.search
              : widget.hasPendingImports
              ? Icons.move_to_inbox_outlined
              : Icons.file_upload_outlined,
        ),
        label: Text(
          widget.onImport == null
              ? strings.searchTitle
              : widget.hasPendingImports
              ? strings.importResume
              : strings.importTitle,
        ),
      ),
      if (widget.onImport != null) ...[
        const SizedBox(height: ShioriSpace.small),
        TextButton.icon(
          onPressed: widget.onSearch,
          icon: const Icon(Icons.search),
          label: Text(strings.searchTitle),
        ),
      ],
      const SizedBox(height: 24),
    ],
  );

  Widget _desktop(BuildContext context) {
    final controller = widget.controller;
    final strings = AppLocalizations.of(context);
    final books = controller.sorted;
    final scaler = MediaQuery.textScalerOf(context);
    final touch = ShioriCapabilities.of(context).touchFirst;
    final short = shortTouchWindow(context);
    final divider = DesktopLayoutScope.splitOf(context);
    final gutter = desktopShelfGutter(DesktopLayoutScope.widthOf(context));
    final maxFrame = _grid ? ShioriLayout.shelfGrid : ShioriLayout.shelfList;
    final titleHeight = _grid ? _ShelfGridCard.titleHeight(context) : 0.0;

    return LayoutBuilder(
      builder: (context, bounds) {
        final geometry = desktopContentGeometry(
          availableWidth: bounds.maxWidth,
          gutter: gutter,
          maxWidth: divider == null ? maxFrame : double.infinity,
        );
        final frame = geometry.contentWidth;
        // Keep the viewport across the Workspace for edge scrollbar and wheel
        // access. Headers and row surfaces share the centered content edges.
        Widget framed(Widget sliver) => SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: geometry.inset),
          sliver: sliver,
        );
        final split = DesktopLayoutScope.contentSplitOf(context);
        final grid = desktopShelfGrid(frame, scaler, touch: touch);
        final listColumns = split != null
            ? 2
            : desktopShelfListColumns(frame, scaler, touch: touch);

        Widget item(int index) {
          final book = books[index].snapshot;
          final format = controller.localFormats[book.key];
          final cover = _cover(book);
          final sourceLabel = _sourceBadgeLabel(book.key, format);
          if (_grid) {
            return _ShelfGridCard(
              key: ValueKey(book.key),
              onTap: () => _openBook(book.key),
              selected: _selecting
                  ? _batch.selection.selected.contains(book.key)
                  : null,
              onLongPress: _selecting || !touch ? null : () => _actions(book),
              onMenu: _selecting ? null : (anchor) => _menu(book, anchor),
              cover: cover,
              title: book.title,
              sourceLabel: sourceLabel,
            );
          }
          final progress = controller.progressFor(book.key)?.bookProgress;
          final below = index + listColumns;
          final showDivider =
              below < books.length &&
              (!_selecting ||
                  !_batch.selection.selected.contains(
                    books[below].snapshot.key,
                  ));
          return DesktopBookRow(
            key: ValueKey(book.key),
            moreKey: ValueKey(('shelf-more', book.key)),
            cover: cover,
            title: book.title,
            subtitle: book.authors.isEmpty ? null : book.authors.join(', '),
            sourceLabel: sourceLabel,
            progressLabel: bookProgressLabel(
              strings,
              progress,
              descriptive: true,
            ),
            progress: _readingFraction(progress),
            onTap: () => _openBook(book.key),
            selected: _selecting
                ? _batch.selection.selected.contains(book.key)
                : null,
            showDivider: showDivider,
            onMenu: (anchor) => _menu(book, anchor),
          );
        }

        Widget listRow(BuildContext context, int row) {
          if (listColumns == 1) return item(row);
          final start = row * listColumns;
          // A pair is one lazy layout unit, but still two books for screen readers.
          return DesktopBookPair(
            split: split,
            first: IndexedSemantics(index: start, child: item(start)),
            second: start + 1 < books.length
                ? IndexedSemantics(index: start + 1, child: item(start + 1))
                : null,
          );
        }

        return Column(
          children: [
            DesktopPageChrome(
              child: _selecting
                  ? BookSelectionToolbar(
                      actions: _batch,
                      operations: true,
                      layout: ShelfLayoutToggle(layout: _layout),
                    )
                  : DesktopShelfToolbar(
                      layout: _layout,
                      count: books.isNotEmpty ? books.length : null,
                      onImport:
                          (books.isEmpty && widget.hasPendingImports) ||
                              widget.controller.writing ||
                              _batch.busy
                          ? null
                          : widget.onImport,
                      selectionEntry: BookSelectionEntry(
                        actions: _batch,
                        compact: true,
                      ),
                    ),
            ),
            Expanded(
              child: _viewport(
                slivers: [
                  if (widget.header case final header?)
                    framed(
                      SliverPadding(
                        padding: EdgeInsets.only(
                          bottom: short ? ShioriSpace.small : rowGap,
                        ),
                        sliver: _headerSliver(header),
                      ),
                    ),
                  if (controller.shelfFailure != null)
                    framed(_shelfFailure(strings)),
                  if (controller.writeFailure != null &&
                      controller.shelfFailure == null)
                    framed(
                      SliverToBoxAdapter(
                        child: FailureView(failure: controller.writeFailure!),
                      ),
                    ),
                  if (!controller.shelfReady && books.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: LoadingView(),
                    )
                  else if (books.isEmpty && controller.shelfFailure == null)
                    framed(
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _empty(strings),
                      ),
                    )
                  else if (books.isNotEmpty && _grid && split != null)
                    framed(
                      _splitGrid(
                        split,
                        frame,
                        scaler,
                        titleHeight,
                        books.length,
                        item,
                      ),
                    )
                  else if (books.isNotEmpty && _grid)
                    framed(
                      SliverPadding(
                        padding: const EdgeInsets.only(
                          top: ShioriSpace.tight,
                          bottom: ShioriSpace.section,
                        ),
                        // Capped cards leave the spare width at the end.
                        sliver: SliverConstrainedCrossAxis(
                          maxExtent: grid.extent,
                          sliver: _gridBooks(
                            columns: grid.columns,
                            card: grid.card,
                            spacing: shelfGridGap(touch),
                            rowSpacing: rowGap,
                            titleHeight: titleHeight,
                            count: books.length,
                            item: item,
                          ),
                        ),
                      ),
                    )
                  else if (books.isNotEmpty)
                    framed(
                      SliverPadding(
                        padding: const EdgeInsets.only(
                          bottom: ShioriSpace.section,
                        ),
                        sliver: SliverList.builder(
                          itemCount: (books.length / listColumns).ceil(),
                          addSemanticIndexes: listColumns == 1,
                          itemBuilder: listRow,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _gridBooks({
    required int columns,
    required double card,
    required double spacing,
    required double rowSpacing,
    required double titleHeight,
    required int count,
    required Widget Function(int) item,
  }) {
    final height =
        card / ShioriShape.coverRatio +
        _ShelfGridCard.titleGap +
        titleHeight +
        2;
    return _anchoredGrid(
      columns,
      height + rowSpacing,
      SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: spacing,
          mainAxisSpacing: rowSpacing,
          mainAxisExtent: height,
        ),
        itemCount: count,
        itemBuilder: (_, index) => item(index),
      ),
    );
  }

  // On a touch resize the same pixel offset can land dozens of books
  // away. Keep the first visible row's leading book and fractional offset.
  ({int columns, double stride, double offset})? _lastGrid;

  Widget _anchoredGrid(int columns, double stride, Widget grid) {
    if (ShioriCapabilities.of(context).pointerFirst) return grid;
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final prior = _lastGrid;
        _lastGrid = (
          columns: columns,
          stride: stride,
          offset: constraints.scrollOffset,
        );
        if (prior != null &&
            prior.offset > 0 &&
            (columns != prior.columns || stride != prior.stride)) {
          final row = prior.offset / prior.stride;
          final book = row.floor() * prior.columns;
          final target =
              constraints.precedingScrollExtent +
              ((book ~/ columns) + row % 1) * stride;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) return;
            final position = Scrollable.of(context).position;
            position.jumpTo(
              target.clamp(position.minScrollExtent, position.maxScrollExtent),
            );
          });
        }
        return grid;
      },
    );
  }

  // Both panes use one scroll position and one row-major reading order.
  // A hinge need not be centered: budget each half independently.
  Widget _splitGrid(
    Rect split,
    double width,
    TextScaler scaler,
    double titleHeight,
    int count,
    Widget Function(int) item,
  ) {
    final left = desktopShelfGrid(split.left, scaler, touch: true);
    final right = desktopShelfGrid(width - split.right, scaler, touch: true);
    final card = math.min(left.card, right.card);
    final columns = left.columns + right.columns;
    final height =
        card / ShioriShape.coverRatio +
        _ShelfGridCard.titleGap +
        titleHeight +
        2;
    Widget pane(int start, int n) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: ShioriSpace.item,
      children: [
        for (var i = start; i < start + n; i++)
          SizedBox(
            width: card,
            height: height,
            child: i < count
                ? IndexedSemantics(index: i, child: item(i))
                : null,
          ),
      ],
    );
    return _anchoredGrid(
      columns,
      height + rowGap,
      SliverFixedExtentList.builder(
        itemExtent: height + rowGap,
        itemCount: (count + columns - 1) ~/ columns,
        addSemanticIndexes: false,
        itemBuilder: (_, row) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: split.left,
              child: pane(row * columns, left.columns),
            ),
            SizedBox(width: split.width),
            Expanded(child: pane(row * columns + left.columns, right.columns)),
          ],
        ),
      ),
    );
  }
}

class _ShelfSwipeRow extends StatefulWidget {
  const _ShelfSwipeRow({
    required this.revealed,
    required this.enabled,
    required this.extent,
    required this.onChanged,
    required this.actions,
    required this.child,
  });

  final bool revealed, enabled;
  final double extent;
  final ValueChanged<bool> onChanged;
  final Widget actions, child;

  @override
  State<_ShelfSwipeRow> createState() => _ShelfSwipeRowState();
}

class _ShelfSwipeRowState extends State<_ShelfSwipeRow>
    with SingleTickerProviderStateMixin {
  late final _offset = AnimationController(
    vsync: this,
    value: widget.revealed ? 1 : 0,
  );
  double _distance = 0;
  bool _dragging = false;
  double get _sign => Directionality.of(context) == TextDirection.rtl ? -1 : 1;

  @override
  void didUpdateWidget(_ShelfSwipeRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _dragging = false;
      _offset.value = 0;
    } else if (oldWidget.revealed != widget.revealed) {
      _dragging = false;
      _settle(widget.revealed);
    }
  }

  void _settle(bool open) => _offset.animateTo(
    open ? 1 : 0,
    duration: ShioriMotion.of(context, ShioriMotion.feedback),
    curve: Curves.easeOut,
  );

  void _cancel() {
    if (!_dragging) return;
    setState(() => _dragging = false);
    _settle(widget.revealed);
  }

  void _end(DragEndDetails details) {
    if (!_dragging) return;
    final velocity = (details.primaryVelocity ?? 0) * _sign;
    final open = widget.revealed
        ? !(_distance > 48 || velocity > 300)
        : _distance < -48 || velocity < -300;
    setState(() => _dragging = false);
    _settle(open);
    if (open != widget.revealed) widget.onChanged(open);
  }

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(ShioriShape.control),
    child: Listener(
      // An accepted drag may report PointerCancel as an end; restore first.
      onPointerCancel: (_) => _cancel(),
      child: GestureDetector(
        onHorizontalDragStart: !widget.enabled
            ? null
            : (_) {
                _offset.stop();
                _distance = 0;
                setState(() => _dragging = true);
              },
        onHorizontalDragUpdate: !widget.enabled
            ? null
            : (details) {
                if (!_dragging) return;
                final delta = details.delta.dx * _sign;
                _distance += delta;
                _offset.value = (_offset.value - delta / widget.extent).clamp(
                  0,
                  1,
                );
              },
        onHorizontalDragEnd: widget.enabled ? _end : null,
        onHorizontalDragCancel: widget.enabled ? _cancel : null,
        child: AnimatedBuilder(
          animation: _offset,
          child: widget.child,
          builder: (context, child) => Stack(
            children: [
              if (_offset.value > 0)
                Positioned.fill(
                  child: ExcludeFocus(
                    excluding: _dragging || !widget.revealed,
                    child: ExcludeSemantics(
                      excluding: _dragging || !widget.revealed,
                      child: IgnorePointer(
                        ignoring: _dragging || !widget.revealed,
                        child: widget.actions,
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(-_offset.value * widget.extent * _sign, 0),
                child: child,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

enum _BookAction { open, details, reparse, remove, select }

class _BookEntry {
  const _BookEntry(this.action, this.icon, this.label, {this.enabled = true});
  final _BookAction action;
  bool get destructive => action == _BookAction.remove;
  final IconData icon;
  final String label;
  final bool enabled;
}

/// Switches a shelf between grid and list.
class ShelfLayoutButton extends StatelessWidget {
  const ShelfLayoutButton({super.key, required this.layout});
  final ValueNotifier<bool> layout;
  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return ValueListenableBuilder(
      valueListenable: layout,
      builder: (context, grid, _) => IconButton(
        tooltip: grid ? strings.shelfList : strings.shelfGrid,
        icon: Icon(grid ? Icons.view_list_rounded : Icons.grid_view_rounded),
        onPressed: () => layout.value = !grid,
      ),
    );
  }
}

String? _sourceBadgeLabel(NovelKey key, LocalBookFormat? format) {
  if (key.sourceId != LocalBookIdentity.sourceId) return null;
  return format?.name.toUpperCase();
}

double? _readingFraction(BookProgressSnapshot? progress) =>
    progress?.terminal == BookTerminalState.reading ? progress?.fraction : null;

class _ShelfGridCard extends StatefulWidget {
  const _ShelfGridCard({
    super.key,
    required this.cover,
    required this.title,
    required this.onTap,
    this.onLongPress,
    this.onMenu,
    this.sourceLabel,
    this.selected,
  });

  final Widget cover;
  final String title;
  final bool? selected;
  final String? sourceLabel;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// A book menu at a global anchor for pointer-first shelves, opened by
  /// right click, the Menu key, Shift+F10, a long press or the more button
  /// shown on hover and focus. Resolves true when it closed without a
  /// choice; focus then returns to the card if the keyboard closed it.
  final Future<bool> Function(Rect anchor)? onMenu;

  static const titleGap = ShioriSpace.small;
  static TextStyle titleStyle(ThemeData theme) =>
      (theme.textTheme.titleSmall ?? const TextStyle()).copyWith(
        fontWeight: FontWeight.w500,
      );

  static double titleHeight(BuildContext context) {
    final defaults = DefaultTextStyle.of(context);
    final painter = TextPainter(
      text: TextSpan(
        text: '书 Ag\n书 Ag',
        style: defaults.style.merge(titleStyle(Theme.of(context))),
      ),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
      locale: Localizations.maybeLocaleOf(context),
      textHeightBehavior:
          defaults.textHeightBehavior ??
          DefaultTextHeightBehavior.maybeOf(context),
      maxLines: 2,
    )..layout();
    final height = painter.height;
    painter.dispose();
    return height;
  }

  @override
  State<_ShelfGridCard> createState() => _ShelfGridCardState();
}

class _ShelfGridCardState extends State<_ShelfGridCard> {
  final _focus = FocusNode(debugLabel: 'shelf-card');
  final _more = GlobalKey();
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;
  bool _menuOpen = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _open(Rect anchor, {bool keyboard = false}) async {
    setState(() => _menuOpen = true);
    final restore = await menuClosedFromKeyboard(
      widget.onMenu!(anchor),
      keyboard: keyboard,
    );
    if (!mounted) return;
    setState(() => _menuOpen = false);
    if (restore) _focus.requestFocus();
  }

  void _openAtMore({bool keyboard = false}) {
    final box = _more.currentContext!.findRenderObject()! as RenderBox;
    _open(box.localToGlobal(Offset.zero) & box.size, keyboard: keyboard);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active = _hovered || _pressed || _focused;
    final selected = widget.selected == true;
    final duration = ShioriMotion.of(context, ShioriMotion.feedback);
    final radius = BorderRadius.circular(ShioriShape.cover);
    final menu = widget.onMenu != null;

    Widget card = InkWell(
      focusNode: _focus,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress ?? (menu ? _openAtMore : null),
      onSecondaryTapUp: menu
          ? (details) => _open(details.globalPosition & Size.zero)
          : null,
      onHover: menu ? null : (value) => setState(() => _hovered = value),
      onHighlightChanged: (value) => setState(() => _pressed = value),
      onFocusChange: (value) => setState(() => _focused = value),
      borderRadius: radius,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      splashFactory: NoSplash.splashFactory,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: ShioriShape.coverRatio,
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: [
                  BoxShadow(
                    color: colors.shadow.withValues(alpha: active ? .18 : .12),
                    blurRadius: active && !_pressed ? 16 : 12,
                    offset: Offset(0, _pressed ? 2 : (active ? 7 : 5)),
                  ),
                ],
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: colors.primary.withValues(
                    alpha: _focused || _pressed || selected
                        ? .9
                        : (_hovered ? .55 : 0),
                  ),
                  width: _focused && widget.selected != null ? 3.5 : 2,
                ),
              ),
              child: Stack(
                children: [
                  Positioned.fill(child: widget.cover),
                  if (widget.sourceLabel case final label?)
                    PositionedDirectional(
                      start: 6,
                      bottom: 6,
                      child: _ShelfFormatBadge(label),
                    ),
                  if (widget.selected != null) ...[
                    // A light wash keeps the choice legible on busy artwork.
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          duration: duration,
                          opacity: selected ? 1 : 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: radius,
                              color: colors.primary.withValues(alpha: .14),
                            ),
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 2,
                      end: 2,
                      child: BookSelectionCheck(
                        selected: selected,
                        overArtwork: true,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: _ShelfGridCard.titleGap),
          AnimatedDefaultTextStyle(
            duration: duration,
            style: _ShelfGridCard.titleStyle(
              theme,
            ).copyWith(color: active ? colors.primary : colors.onSurface),
            child: Text(
              widget.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
    if (widget.selected != null) {
      card = Semantics(
        checked: widget.selected,
        selected: widget.selected,
        label: AppLocalizations.of(context).bookToggleSelection(widget.title),
        child: card,
      );
    }
    if (!menu) return card;

    // Shown on hover or focus without its own Tab stop; the Menu key and
    // Shift+F10 reach the same menu from the focused card.
    final showMore = _hovered || _focused || _menuOpen;
    card = Stack(
      children: [
        DesktopMenuShortcuts(
          onMenu: () => _openAtMore(keyboard: true),
          child: card,
        ),
        PositionedDirectional(
          top: 6,
          end: 6,
          child: IgnorePointer(
            ignoring: !showMore || _menuOpen,
            child: AnimatedOpacity(
              opacity: showMore ? 1 : 0,
              duration: duration,
              child: ExcludeFocus(
                child: Tooltip(
                  message: AppLocalizations.of(context).moreActions,
                  child: Material(
                    color: Colors.black.withValues(alpha: .42),
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: _more,
                      onTap: _openAtMore,
                      child: SizedBox.square(
                        dimension: 28,
                        child: Icon(
                          Icons.more_horiz,
                          size: 18,
                          // Light ink on the scrim over any cover artwork.
                          color: Colors.white.withValues(alpha: .90),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    // Hover spans the card and its more button, so reaching for the
    // button keeps it visible.
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: card,
    );
  }
}

class _ShelfListFooter extends StatelessWidget {
  const _ShelfListFooter({this.sourceLabel, this.progressLabel, this.progress});

  final String? sourceLabel, progressLabel;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final tag = sourceLabel == null
        ? null
        : ShelfFormatTag(label: sourceLabel!);
    if (progressLabel == null) return tag ?? const SizedBox.shrink();
    final status = ShelfProgress(label: progressLabel, value: progress);
    if (tag == null) return status;
    return LayoutBuilder(
      builder: (context, bounds) {
        if (progress != null &&
            bounds.maxWidth >= MediaQuery.textScalerOf(context).scale(150)) {
          return Row(
            children: [
              tag,
              const SizedBox(width: ShioriSpace.medium),
              Expanded(child: status),
            ],
          );
        }
        return Wrap(
          spacing: ShioriSpace.small,
          runSpacing: ShioriSpace.tight,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [tag, status],
        );
      },
    );
  }
}

class _ShelfFormatBadge extends StatelessWidget {
  const _ShelfFormatBadge(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: .42),
      borderRadius: BorderRadius.circular(ShioriShape.tag),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ShioriSpace.tight,
        vertical: 2,
      ),
      child: Text(
        label,
        style: ShioriType.of(
          context,
        ).badge.copyWith(color: Colors.white.withValues(alpha: .90)),
      ),
    ),
  );
}
