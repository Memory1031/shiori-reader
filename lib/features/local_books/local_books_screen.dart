import 'dart:async';
import 'local_book_plate.dart';

import 'package:flutter/material.dart';
import 'local_cover_index.dart';
import 'desktop_local_books.dart';
import '../../shared/capabilities.dart';
import '../../shared/widgets/desktop_content_frame.dart';
import '../reader/book_progress_label.dart';
import '../../app/theme/shiori_theme.dart';
import '../../shared/source_image.dart';
import 'local_reparse_controller.dart';
import 'local_reparse_flow.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/empty_books.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../../shared/widgets/shiori_menu.dart';
import '../../shared/widgets/shiori_segmented_control.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/shiori_feedback.dart';
import '../bookshelf/desktop_shelf.dart';
import '../bookshelf/library_controller.dart';
import '../bookshelf/library_load_failure.dart';
import '../bookshelf/book_batch_actions.dart';
import '../bookshelf/book_confirmation.dart';
import '../bookshelf/book_selection_controller.dart';
import '../bookshelf/book_selection_widgets.dart';

class LocalBooksScreen extends StatefulWidget {
  const LocalBooksScreen({
    super.key,
    this.images,
    required this.store,
    required this.management,
    required this.library,
    required this.onRead,
    required this.onImport,
    this.pendingImports = 0,
    this.failedImports = 0,
    this.covers,
    this.progressOf,
    this.onDetails,
    this.libraryController,
    this.selectionResetSignal,
  });
  final ImageRepository? images;

  /// Cover references kept across visits; without one the page owns an
  /// index for its own lifetime.
  final LocalCoverIndex? covers;

  /// Reading progress of a book, e.g. from the shelf controller.
  final ReadingProgress? Function(NovelKey key)? progressOf;
  final LocalBookStore store;
  final LocalBookManagement management;
  final LibraryRepository library;
  final LibraryController? libraryController;
  final Listenable? selectionResetSignal;
  final ValueChanged<NovelKey> onRead;
  final ValueChanged<NovelKey>? onDetails;
  final VoidCallback onImport;
  final int pendingImports, failedImports;
  @override
  State<LocalBooksScreen> createState() => _LocalBooksScreenState();
}

class _LocalBooksScreenState extends State<LocalBooksScreen> {
  late final LocalCoverIndex? _ownedCovers = widget.covers == null
      ? LocalCoverIndex(widget.store)
      : null;
  LocalCoverIndex get _covers => widget.covers ?? _ownedCovers!;
  final _request = CancellationSource();
  final _scroll = ScrollController();
  final _viewport = GlobalKey();
  LocalBookFormat? _filter;
  bool _issuesOnly = false;

  late final LibraryController? _ownedLibrary = widget.libraryController == null
      ? (LibraryController(widget.library, localBooks: widget.management)
          ..onStart())
      : null;
  LibraryController get _library => widget.libraryController ?? _ownedLibrary!;
  late final _batch = BookBatchActions(
    _library,
    reparse: widget.store is LocalBookReparse
        ? widget.store as LocalBookReparse
        : null,
  );
  late StreamSubscription<Result<List<LocalBookInfo>>> _booksSubscription;
  AsyncSnapshot<Result<List<LocalBookInfo>>> _snapshot =
      const AsyncSnapshot.waiting();
  List<LocalBookInfo> _lastBooks = const [];
  bool get _selecting => _batch.selection.active;
  bool get _hasMultipleFormats =>
      _lastBooks.any((book) => book.format != _lastBooks.first.format);

  List<LocalBookInfo> get _shown {
    if (_issuesOnly) {
      return _lastBooks.where((b) => b.autoReparseIssue != null).toList();
    }
    return _filter == null
        ? _lastBooks
        : _lastBooks.where((b) => b.format == _filter).toList();
  }

  void _changeFilter({LocalBookFormat? format, bool issuesOnly = false}) {
    setState(() {
      _filter = format;
      _issuesOnly = issuesOnly;
    });
    _visibleChanged();
  }

  void _visibleChanged() => _batch.selection.updateVisible(
    _snapshot.data is Success
        ? _shown.map((b) => BookSelectionItem(b.key, b.title, format: b.format))
        : null,
  );

  @override
  void initState() {
    super.initState();
    _batch.addListener(_operationChanged);
    widget.selectionResetSignal?.addListener(_batch.leave);
    _library.addListener(_operationChanged);
    _watchBooks();
  }

  void _reloadBooks() {
    if (_snapshot.data is! Failure) return;
    unawaited(_booksSubscription.cancel());
    setState(() => _snapshot = const AsyncSnapshot.waiting());
    _watchBooks();
  }

  void _watchBooks() {
    _booksSubscription = widget.management.watchBooks().listen(
      (result) {
        if (!mounted) return;
        _snapshot = AsyncSnapshot.withData(ConnectionState.active, result);
        if (result case Success(:final value)) {
          _lastBooks = List.unmodifiable(value);
          if (_issuesOnly && !value.any((b) => b.autoReparseIssue != null)) {
            _issuesOnly = false;
          }
          if (_filter != null && !_hasMultipleFormats) _filter = null;
        }
        _visibleChanged();
        setState(() {});
      },
      onError: (Object error) {
        if (!mounted) return;
        _snapshot = AsyncSnapshot.withData(
          ConnectionState.active,
          Failure(
            AppFailure(
              kind: FailureKind.database,
              operation: Operation.libraryRead,
            ),
          ),
        );
        _visibleChanged();
        setState(() {});
      },
    );
  }

  late final LocalReparseFlow? _reparseFlow = widget.store is LocalBookReparse
      ? (LocalReparseFlow(widget.store as LocalBookReparse)
          ..addListener(_operationChanged))
      : null;
  bool _deleting = false;
  bool _showDeleteResult = false;
  AppFailure? _deleteFailure;
  bool get _busy =>
      _deleting ||
      (_reparseFlow?.busy ?? false) ||
      _batch.busy ||
      _library.writing;
  LocalReparseController? get _operation => _reparseFlow?.controller;
  NovelKey? get _activeKey => _operation?.active?.key;
  AppFailure? get _failure =>
      _showDeleteResult ? _deleteFailure : _operation?.failure;
  int? get _batchIndex =>
      _operation?.busy == true && _operation!.batch ? _operation!.index : null;
  int get _batchTotal => _operation?.total ?? 0;
  String get _batchTitle => _operation?.active?.title ?? '';
  String? get _batchSummary =>
      _operation?.phase == LocalReparsePhase.finished && _operation!.batch
      ? AppLocalizations.of(context).localReparseAllSummary(
          _operation!.succeeded,
          _operation!.failed,
          _operation!.unprocessed,
        )
      : null;
  void _operationChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.selectionResetSignal?.removeListener(_batch.leave);
    unawaited(_booksSubscription.cancel());
    _batch.removeListener(_operationChanged);
    _batch.dispose();
    if (!_library.isClosed) _library.removeListener(_operationChanged);
    if (_ownedLibrary != null) {
      _ownedLibrary.onDelete();
      _ownedLibrary.dispose();
    }
    _request.cancel();
    _scroll.dispose();
    _reparseFlow?.dispose();
    unawaited(_ownedCovers?.close());
    super.dispose();
  }

  Future<void> _delete(LocalBookInfo info) async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    final confirmed = await confirmBookRemoval(
      context,
      local: true,
      book: BookActionPreview(
        title: info.title,
        subtitle: info.format.name.toUpperCase(),
        cover: _covers[info.key],
        images: widget.images,
      ),
    );
    if (confirmed != true || !mounted || _busy) return;
    setState(() {
      _deleting = true;
      _showDeleteResult = true;
      _deleteFailure = null;
    });
    final result = await widget.management.deleteBook(
      info.key,
      cancellation: _request.token,
    );
    if (!mounted) return;
    if (result case Failure(:final failure)) {
      _deleteFailure = failure;
    }
    if (result case Success(:final value)) {
      ShioriFeedback.show(
        context,
        message: value.cleanupPending ? l.localCleanupPending : l.localDeleted,
        kind: value.cleanupPending
            ? ShioriFeedbackKind.info
            : ShioriFeedbackKind.success,
      );
    }
    setState(() => _deleting = false);
  }

  Future<void> _reparse(LocalBookInfo info, {bool reviewText = false}) =>
      _startReparse([
        LocalReparseTarget.fromInfo(info),
      ], reviewText: reviewText);

  Future<void> _startReparse(
    Iterable<LocalReparseTarget> books, {
    bool batch = false,
    bool reviewText = false,
  }) async {
    final flow = _reparseFlow;
    if (_busy || flow == null) return;
    final request = CancellationSource();
    final lease = _library.acquireBatch(request);
    if (lease == null) return;
    var settled = false;
    unawaited(
      request.token.whenCancelled.then((_) {
        if (!settled) flow.cancelSession();
      }),
    );
    try {
      setState(() {
        _deleteFailure = null;
        _showDeleteResult = false;
      });
      await flow.start(
        context,
        books,
        batch: batch,
        reviewText: reviewText,
        images: widget.images,
        cover: batch ? null : _covers[books.single.key],
        desktop: DesktopLayoutScope.useDesktopPage(context),
      );
    } finally {
      settled = true;
      request.cancel();
      lease.release();
    }
  }

  @override
  Widget build(BuildContext context) =>
      BookSelectionScope(actions: _batch, child: _build(context, _snapshot));

  bool get _canReparse => widget.store is LocalBookReparse;

  Widget _build(
    BuildContext context,
    AsyncSnapshot<Result<List<LocalBookInfo>>> snapshot,
  ) {
    final l = AppLocalizations.of(context);
    final books = _lastBooks;
    final emptyPending =
        books.isEmpty && snapshot.data is Success && widget.pendingImports > 0;
    Widget loadFailure(AppFailure failure) => LibraryLoadFailure(
      failure: failure,
      title: l.localBooksLoadFailed,
      hasBooks: books.isNotEmpty,
      reload: _reloadBooks,
    );
    final showFormatFilter = _hasMultipleFormats;
    final status = books.isEmpty ? null : _libraryStatus(context, books);
    final shown = _shown;
    final desktop = DesktopLayoutScope.useDesktopPage(context);
    final pointer = ShioriCapabilities.of(context).pointerFirst;
    final content = CustomScrollView(
      key: _viewport,
      controller: pointer ? _scroll : null,
      slivers: [
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final inset = desktop
                ? desktopContentGeometry(
                    availableWidth: constraints.crossAxisExtent,
                    gutter: ShioriLayout.gutter(
                      DesktopLayoutScope.widthOf(context),
                    ),
                    maxWidth: ShioriLayout.shelfList,
                  ).inset
                : ShioriSpace.page;
            final usable = constraints.crossAxisExtent - 2 * inset;
            final columns = desktop
                ? desktopShelfListColumns(
                    usable,
                    MediaQuery.textScalerOf(context),
                  )
                : 1;
            final listInset = desktop ? inset : inset - BookListItem.inset;
            final selected = _batch.selection.selected;
            Widget item(int index) {
              final below = index + columns;
              return _bookTile(
                context,
                shown[index],
                desktop: desktop,
                selected: _selecting
                    ? selected.contains(shown[index].key)
                    : null,
                showDivider:
                    below < shown.length &&
                    !selected.contains(shown[below].key),
              );
            }

            Widget row(BuildContext context, int index) {
              if (columns == 1) return item(index);
              final first = index * columns;
              return DesktopBookPair(
                first: IndexedSemantics(index: first, child: item(first)),
                second: first + 1 < shown.length
                    ? IndexedSemantics(index: first + 1, child: item(first + 1))
                    : null,
              );
            }

            Widget fill(Widget child) => SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: desktop ? inset : 0),
              sliver: SliverFillRemaining(hasScrollBody: false, child: child),
            );
            return SliverMainAxisGroup(
              slivers: [
                if (!_selecting && widget.pendingImports > 0 && !emptyPending)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      inset,
                      ShioriSpace.small,
                      inset,
                      ShioriSpace.small,
                    ),
                    sliver: SliverToBoxAdapter(child: _pendingImports(context)),
                  ),
                if (!snapshot.hasData && books.isEmpty)
                  fill(const LoadingView())
                else if (snapshot.data case Failure(
                  :final failure,
                ) when books.isEmpty)
                  fill(loadFailure(failure))
                else if (books.isEmpty)
                  fill(_emptyLibrary(context))
                else ...[
                  if (snapshot.data case Failure(:final failure))
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: inset),
                      sliver: SliverToBoxAdapter(child: loadFailure(failure)),
                    ),
                  if (status != null)
                    SliverPadding(
                      key: const ValueKey('local-library-summary-slot'),
                      padding: EdgeInsets.fromLTRB(
                        inset,
                        ShioriSpace.small,
                        inset,
                        ShioriSpace.item,
                      ),
                      sliver: SliverToBoxAdapter(child: status),
                    ),
                  if (!_issuesOnly)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        inset,
                        status == null ? ShioriSpace.small : 0,
                        inset,
                        ShioriSpace.small,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: showFormatFilter
                            ? _formatFilter(context, books)
                            : Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: desktop ? BookListItem.inset : 0,
                                ),
                                child: Text(
                                  '${books.first.format.name.toUpperCase()} · ${l.localBooksCount(books.length)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                      ),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      listInset,
                      0,
                      listInset,
                      ShioriSpace.section,
                    ),
                    sliver: SliverList.builder(
                      itemCount: (shown.length / columns).ceil(),
                      addSemanticIndexes: columns == 1,
                      itemBuilder: row,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
    return Scaffold(
      appBar: !desktop && _selecting
          ? BookSelectionAppBar(actions: _batch)
          : desktop
          ? null
          : AppBar(
              title: Text(l.localBooksTitle),
              actions: [
                if (books.isNotEmpty)
                  BookSelectionEntry(actions: _batch, compact: true),
                if (!emptyPending)
                  IconButton(
                    key: const ValueKey('local-books-import'),
                    tooltip: l.importTitle,
                    onPressed: _busy ? null : widget.onImport,
                    icon: const Icon(Icons.add),
                  ),
              ],
            ),
      body: SafeArea(
        top: desktop,
        child: Column(
          children: [
            if (desktop)
              DesktopPageChrome(
                child: _selecting
                    ? BookSelectionToolbar(
                        actions: _batch,
                        operations: true,
                        localOnly: true,
                      )
                    : DesktopPageToolbar(
                        title: l.localBooksTitle,
                        leading:
                            ModalRoute.of(context)?.impliesAppBarDismissal ==
                                true
                            ? const BackButton()
                            : null,
                        actions: [
                          if (books.isNotEmpty)
                            BookSelectionEntry(actions: _batch),
                          if (!emptyPending)
                            FilledButton.icon(
                              key: const ValueKey('local-books-import'),
                              onPressed: _busy ? null : widget.onImport,
                              icon: const Icon(
                                Icons.file_upload_outlined,
                                size: 20,
                              ),
                              label: Text(l.importTitle),
                            ),
                        ],
                      ),
              ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: desktop ? double.infinity : ShioriLayout.list,
                  ),
                  child: content,
                ),
              ),
            ),
            if (_selecting && !desktop)
              BookSelectionBottomBar(actions: _batch, localOnly: true),
          ],
        ),
      ),
    );
  }

  String _pendingLabel(AppLocalizations l) {
    final count = widget.pendingImports, failed = widget.failedImports;
    return failed == 0
        ? l.importPendingCount(count)
        : failed == count
        ? l.importFailedCount(count)
        : l.importPendingMixed(count, failed);
  }

  Widget _pendingImports(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final label = _pendingLabel(l);
    final failed = widget.failedImports;
    final radius = BorderRadius.circular(ShioriShape.control);
    return Material(
      color: summarySurfaceColor(colors),
      borderRadius: radius,
      child: InkWell(
        key: const ValueKey('local-pending-imports'),
        borderRadius: radius,
        onTap: _busy ? null : widget.onImport,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimension,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ShioriSpace.medium,
              vertical: ShioriSpace.small,
            ),
            child: Row(
              children: [
                Icon(
                  failed > 0
                      ? Icons.error_outline
                      : Icons.move_to_inbox_outlined,
                  color: colors.primary,
                  size: 20,
                ),
                const SizedBox(width: ShioriSpace.medium),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(width: ShioriSpace.small),
                if (MediaQuery.sizeOf(context).width >=
                    MediaQuery.textScalerOf(context).scale(250))
                  Text(
                    failed > 0 ? l.importViewDetails : l.importReview,
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(color: colors.primary),
                  ),
                Icon(Icons.chevron_right, size: 18, color: colors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Inline operations keep their feedback here across resizing.
  Widget? _libraryStatus(BuildContext context, List<LocalBookInfo> books) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final failed = _failure != null;
    final unfinished = books.where((b) => b.autoReparseIssue != null).length;
    final processing =
        (_operation?.busy == true && _reparseFlow?.modal == false) || _deleting;
    final showResult = !_busy && (_batchSummary != null || failed);
    if (unfinished == 0 && !processing && !showResult) {
      return null;
    }
    return DecoratedBox(
      key: const ValueKey('local-library-summary'),
      decoration: BoxDecoration(
        color: summarySurfaceColor(colors),
        borderRadius: BorderRadius.circular(ShioriShape.card),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: ShioriSpace.item,
          vertical: unfinished > 0 && !processing && !showResult
              ? ShioriSpace.tight
              : ShioriSpace.item,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ShioriSpace.small,
          children: [
            if (unfinished > 0)
              Row(
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: ShioriSpace.small),
                  Expanded(
                    child: Text(
                      l.localAutoReparseUnfinished(unfinished),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _changeFilter(issuesOnly: !_issuesOnly),
                    child: Text(
                      _issuesOnly ? l.localShowAll : l.localShowIssues,
                    ),
                  ),
                ],
              ),
            if (processing) _reparseProgress(context),
            if (showResult)
              Text(
                failed ? failureMessage(l, _failure!) : _batchSummary!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: failed ? colors.error : colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _reparseProgress(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_batchIndex != null) ...[
          Text(
            l.localReparseAllProgress(_batchIndex!, _batchTotal, _batchTitle),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: ShioriSpace.small),
        ],
        ClipRRect(
          borderRadius: BorderRadius.circular(ShioriShape.tag),
          child: LinearProgressIndicator(
            value: _batchIndex == null
                ? null
                : (_batchIndex! - 1) / _batchTotal,
            minHeight: 4,
          ),
        ),
        if (_operation?.busy == true)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: _operation!.cancellationRequested
                  ? null
                  : _operation!.cancel,
              child: Text(
                _batchIndex == null ? l.importCancel : l.localReparseStop,
              ),
            ),
          ),
      ],
    );
  }

  Widget _formatFilter(BuildContext context, List<LocalBookInfo> books) {
    final l = AppLocalizations.of(context);
    int count(LocalBookFormat? format) => format == null
        ? books.length
        : books.where((b) => b.format == format).length;
    String label(LocalBookFormat? format) => switch (format) {
      null => l.localFilterAll,
      LocalBookFormat.epub => 'EPUB',
      LocalBookFormat.txt => 'TXT',
    };
    const formats = <LocalBookFormat?>[null, ...LocalBookFormat.values];
    final control = ShioriSegmentedControl(
      labels: formats.map(label).toList(),
      counts: formats.map(count).toList(),
      selectedIndex: formats.indexOf(_filter),
      onChanged: _busy
          ? null
          : (index) => _changeFilter(format: formats[index]),
    );
    if (!DesktopLayoutScope.useDesktopPage(context)) return control;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: SizedBox(width: 288, child: control),
    );
  }

  ReadingProgress? _progressOf(NovelKey key) =>
      (widget.progressOf ?? _library.progressFor)(key);

  Widget _bookTile(
    BuildContext context,
    LocalBookInfo book, {
    required bool desktop,
    required bool? selected,
    required bool showDivider,
  }) {
    final l = AppLocalizations.of(context);
    final progress = _progressOf(book.key)?.bookProgress;
    final date = book.importedAt.toLocal();
    final material = MaterialLocalizations.of(context);
    final imported = l.localBooksImportedOn(
      date.year == DateTime.now().year
          ? material.formatShortMonthDay(date)
          : material.formatShortDate(date),
    );
    final active = _activeKey == book.key;
    Widget plate(Widget action) => LocalBookPlate(
      title: book.title,
      format: book.format.name.toUpperCase(),
      caption: imported,
      desktop: desktop,
      progress: bookProgressLabel(l, progress, descriptive: true),
      fraction: progress?.terminal == BookTerminalState.reading
          ? progress?.fraction
          : null,
      action: action,
      issue: book.autoReparseIssue == null
          ? null
          : _autoReparseReason(l, book.autoReparseIssue!),
      cover: _LocalCover(
        book: book,
        covers: _covers,
        images: widget.images,
        placeholder: FileBookplate(title: book.title),
      ),
    );
    void open() {
      if (_selecting) {
        _batch.selection.toggle(book.key);
      } else {
        widget.onRead(book.key);
      }
    }

    final selectionLabel = _selecting
        ? l.bookToggleSelection(book.title)
        : null;
    if (desktop) {
      return DesktopLocalBookRow(
        key: ValueKey(book.key),
        showDivider: showDivider,
        onRead: _busy ? null : open,
        selected: selected,
        selectionLabel: selectionLabel,
        onMenu: (anchor) => _desktopMenu(context, book, anchor),
        content: plate,
      );
    }
    final mobileAction = selected != null
        ? BookSelectionCheck(selected: selected)
        : active
        ? SizedBox.square(
            key: ValueKey(('local-book-reparsing', book.key)),
            dimension: kMinInteractiveDimension,
            child: Center(
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: l.localReparseAllProgress(1, 1, book.title),
                ),
              ),
            ),
          )
        : _bookMenu(context, book);
    return BookListItem(
      key: ValueKey(book.key),
      showDivider: showDivider,
      onTap: _busy ? null : open,
      selected: selected,
      selectionLabel: selectionLabel,
      child: plate(mobileAction),
    );
  }

  Future<bool> _desktopMenu(
    BuildContext context,
    LocalBookInfo book,
    Rect anchor,
  ) async {
    if (_busy || _selecting) return false;
    final l = AppLocalizations.of(context);
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()!
            as RenderBox;
    final at = overlay.globalToLocal(
      Directionality.of(context) == TextDirection.rtl
          ? anchor.bottomRight
          : anchor.bottomLeft,
    );
    final action = await showMenu<String>(
      context: context,
      useRootNavigator: true,
      position: RelativeRect.fromRect(
        at & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: _menuItems(l, book),
    );
    if (!mounted) return false;
    if (action == null) return true;
    _perform(action, book);
    return false;
  }

  List<PopupMenuEntry<String>> _menuItems(
    AppLocalizations l,
    LocalBookInfo book,
  ) => [
    ShioriMenuItem(
      value: 'read',
      label: _progressOf(book.key) == null ? l.detailStart : l.detailContinue,
      icon: _progressOf(book.key) == null
          ? Icons.menu_book_outlined
          : Icons.play_arrow_rounded,
    ),
    ShioriMenuItem(
      value: 'details',
      label: l.novelDetailsTitle,
      icon: Icons.info_outline,
      enabled: widget.onDetails != null,
    ),
    const PopupMenuDivider(),
    ShioriMenuItem(
      value: 'select',
      label: l.bookMultiSelect,
      icon: Icons.checklist,
      enabled: _batch.canEnter,
    ),
    if (_canReparse)
      ShioriMenuItem(
        value: 'reparse',
        label: l.localReparse,
        icon: Icons.autorenew,
      ),
    if (_canReparse && book.format == LocalBookFormat.txt)
      ShioriMenuItem(
        value: 'review-text',
        label: l.localTextDisplay,
        icon: Icons.text_fields,
      ),
    const PopupMenuDivider(),
    ShioriMenuItem(
      value: 'delete',
      destructive: true,
      label: l.localDeleteBook,
      icon: Icons.delete_outline,
    ),
  ];

  void _perform(String action, LocalBookInfo book) {
    if (_busy || _selecting) return;
    switch (action) {
      case 'read':
        widget.onRead(book.key);
      case 'details':
        widget.onDetails?.call(book.key);
      case 'reparse':
        _reparse(book);
      case 'review-text':
        _reparse(book, reviewText: true);
      case 'delete':
        _delete(book);
      case 'select':
        _batch.enter(book.key);
    }
  }

  Widget _bookMenu(BuildContext context, LocalBookInfo book) {
    final l = AppLocalizations.of(context);
    return PopupMenuButton<String>(
      key: ValueKey(('local-book-actions', book.key)),
      padding: EdgeInsets.zero,
      icon: const Icon(Icons.more_horiz, size: 20),
      enabled: !_busy && !_selecting,
      tooltip: l.moreActions,
      onSelected: (action) => _perform(action, book),
      itemBuilder: (_) => _menuItems(l, book),
    );
  }

  Widget _emptyLibrary(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final pending = widget.pendingImports > 0;
    final failed = widget.failedImports > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 56),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const EmptyBooks(),
          const SizedBox(height: ShioriSpace.page),
          Text(
            pending ? _pendingLabel(l) : l.localBooksEmpty,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: ShioriSpace.page),
          if (!pending) ...[
            Text(
              l.importHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: ShioriSpace.item),
          ],
          FilledButton.icon(
            key: pending ? const ValueKey('local-pending-imports') : null,
            onPressed: _busy ? null : widget.onImport,
            icon: Icon(
              !pending
                  ? Icons.add
                  : failed
                  ? Icons.error_outline
                  : Icons.move_to_inbox_outlined,
            ),
            label: Text(
              !pending
                  ? l.importTitle
                  : failed
                  ? l.importViewDetails
                  : l.importResume,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows a row's cover once the shared index resolves it.
class _LocalCover extends StatefulWidget {
  const _LocalCover({
    required this.book,
    required this.covers,
    required this.images,
    required this.placeholder,
  });
  final LocalBookInfo book;
  final LocalCoverIndex covers;
  final ImageRepository? images;
  final Widget placeholder;

  @override
  State<_LocalCover> createState() => _LocalCoverState();
}

class _LocalCoverState extends State<_LocalCover> {
  StreamSubscription<NovelKey>? _changes;
  MediaRef? _cover;

  @override
  void initState() {
    super.initState();
    // Resolved covers paint in the first frame instead of flashing the
    // placeholder on every visit.
    _cover = widget.covers[widget.book.key];
    _listen();
    _load();
  }

  void _listen() {
    _changes = widget.covers.invalidations.listen((key) {
      if (key == widget.book.key) _load();
    });
  }

  @override
  void didUpdateWidget(_LocalCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.covers != widget.covers ||
        oldWidget.book.key != widget.book.key ||
        oldWidget.images != widget.images) {
      _changes?.cancel();
      _listen();
      _cover = null;
      _load();
    }
  }

  Future<void> _load() async {
    final key = widget.book.key;
    if (widget.images == null || widget.book.format == LocalBookFormat.txt) {
      return;
    }
    final cover = widget.covers.contains(key)
        ? widget.covers[key]
        : await widget.covers.resolve(key);
    if (!mounted || widget.book.key != key || cover == _cover) return;
    setState(() => _cover = cover);
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(ShioriShape.cover),
      child: _cover == null || widget.images == null
          ? widget.placeholder
          : SourceImage(
              media: _cover!,
              repository: widget.images!,
              semanticLabel: AppLocalizations.of(context).detailCover,
              placeholder: widget.placeholder,
            ),
    ),
  );
}

String _autoReparseReason(AppLocalizations l, LocalAutoReparseIssue issue) =>
    switch (issue) {
      LocalAutoReparseIssue.approximatePosition =>
        l.localAutoReparseApproximate,
      LocalAutoReparseIssue.ambiguousEncoding => l.localAutoReparseEncoding,
      LocalAutoReparseIssue.originalCorrupt => l.localAutoReparseOriginal,
      LocalAutoReparseIssue.lowStorage => l.localAutoReparseStorage,
      LocalAutoReparseIssue.storageWrite => l.localAutoReparseWrite,
      LocalAutoReparseIssue.interrupted => l.localAutoReparseInterrupted,
      LocalAutoReparseIssue.timeout => l.localAutoReparseTimeout,
      LocalAutoReparseIssue.other => l.localAutoReparseOther,
    };
