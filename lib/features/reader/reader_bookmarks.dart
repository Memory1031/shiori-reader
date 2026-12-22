import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';

String newReaderBookmarkId() {
  final random = math.Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

enum BookmarkOpenResult { opened, unavailable, failed }

class ReaderBookmarksPanel extends StatefulWidget {
  const ReaderBookmarksPanel({
    super.key,
    required this.book,
    required this.repository,
    required this.onOpen,
    this.closeButton = false,
  });
  final NovelKey book;
  final bool closeButton;
  final UserBookmarkRepository repository;
  final Future<BookmarkOpenResult> Function(UserBookmark, bool Function())
  onOpen;
  @override
  State<ReaderBookmarksPanel> createState() => _ReaderBookmarksPanelState();
}

class _ReaderBookmarksPanelState extends State<ReaderBookmarksPanel> {
  StreamSubscription<Result<BookmarkSnapshot>>? _subscription;
  final _cancel = CancellationSource();
  BookmarkSnapshot? _snapshot;
  bool _working = false;
  UserBookmark? _deleted;
  Timer? _undoTimer;
  int _request = 0;
  String? _error;
  @override
  void initState() {
    super.initState();
    _subscription = widget.repository.watchBookmarks(widget.book).listen((
      value,
    ) {
      if (!mounted) return;
      setState(() {
        switch (value) {
          case Success(:final value):
            _snapshot = value;
            _error = null;
          case Failure():
            _error = AppLocalizations.of(context).bookmarkLoadFailed;
        }
      });
    });
  }

  @override
  void dispose() {
    _request++;
    _undoTimer?.cancel();
    _cancel.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _open(UserBookmark b) async {
    if (_working) return;
    final request = ++_request, route = ModalRoute.of(context);
    bool accepts() =>
        mounted &&
        request == _request &&
        route?.isCurrent != false &&
        _snapshot?.bookmarks.any(
              (v) => v.id == b.id && v.version == b.version,
            ) ==
            true;
    setState(() {
      _working = true;
      _error = null;
    });
    final result = await widget.onOpen(b, accepts);
    if (!mounted || request != _request) return;
    if (result == BookmarkOpenResult.opened && route?.isCurrent != false) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _working = false;
      final marked =
          _snapshot?.bookmarks.any((v) => v.id == b.id && !v.located) == true;
      _error = result == BookmarkOpenResult.unavailable
          ? (marked
                ? null
                : AppLocalizations.of(context).bookmarkPositionUnavailable)
          : AppLocalizations.of(context).bookmarkOpenFailed;
    });
  }

  Future<void> _delete(UserBookmark b) async {
    if (_working) return;
    setState(() => _working = true);
    final result = await widget.repository.deleteBookmark(
      b,
      cancellation: _cancel.token,
    );
    if (!mounted) return;
    setState(() {
      _working = false;
      if (result is Success<bool> && result.value) {
        _deleted = b;
        _undoTimer?.cancel();
        _undoTimer = Timer(const Duration(seconds: 6), () {
          setState(() => _deleted = null);
        });
      }
      _error = result is Failure<bool>
          ? AppLocalizations.of(context).bookmarkSaveFailed
          : result is Success<bool> && !result.value
          ? AppLocalizations.of(context).bookmarkChanged
          : null;
    });
  }

  Future<void> _undo(UserBookmark b) async {
    if (_working || _deleted != b) return;
    _undoTimer?.cancel();
    setState(() {
      _working = true;
      _error = null;
    });
    // A migrated bookmark may have a higher version. Undo is an insertion
    // with a fresh identity, not an update to a deleted row.
    final snapshot = await widget.repository.readBookmarks(
      widget.book,
      cancellation: _cancel.token,
    );
    if (!mounted) return;
    final result = switch (snapshot) {
      Success(:final value) => await widget.repository.saveBookmark(
        UserBookmark(
          id: newReaderBookmarkId(),
          chapter: b.chapter,
          anchor: b.anchor,
          chapterTitle: b.chapterTitle,
          createdAt: b.createdAt,
          location: b.location,
        ),
        revision: value.revision,
        cancellation: _cancel.token,
      ),
      Failure(:final failure) => Failure<bool>(failure),
    };
    if (!mounted) return;
    setState(() {
      _working = false;
      if (result is Success<bool> && result.value) {
        _deleted = null;
      } else {
        _error = result is Failure<bool>
            ? AppLocalizations.of(context).bookmarkSaveFailed
            : AppLocalizations.of(context).bookmarkChanged;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context),
        theme = Theme.of(context),
        rows = _snapshot?.bookmarks;
    final localizations = MaterialLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            ShioriSpace.page,
            widget.closeButton ? ShioriSpace.small : 0,
            widget.closeButton ? ShioriSpace.small : ShioriSpace.page,
            ShioriSpace.tight,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l.readerBookmarks,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              if (widget.closeButton)
                IconButton(
                  tooltip: localizations.closeButtonTooltip,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
        ),
        if (_working) const LinearProgressIndicator(),
        if (_deleted case final deleted?)
          Container(
            margin: const EdgeInsets.symmetric(
              horizontal: ShioriSpace.item,
              vertical: ShioriSpace.small,
            ),
            padding: const EdgeInsetsDirectional.only(
              start: ShioriSpace.medium,
              end: ShioriSpace.tight,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(ShioriShape.control),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      l.bookmarkDeleted,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.primary,
                  ),
                  onPressed: _working ? null : () => _undo(deleted),
                  child: Text(l.readerUndo),
                ),
              ],
            ),
          ),
        if (_error case final error?)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ShioriSpace.page,
              vertical: ShioriSpace.small,
            ),
            child: Text(
              error,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        if (rows == null && _error == null)
          const Flexible(
            child: Padding(
              padding: EdgeInsets.all(ShioriSpace.section),
              child: Center(
                heightFactor: 1,
                child: CircularProgressIndicator(),
              ),
            ),
          ),
        if (rows != null && rows.isEmpty)
          Flexible(
            child: Center(
              heightFactor: widget.closeButton ? null : 1,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: ShioriSpace.page,
                  vertical: ShioriSpace.section,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.bookmark_border_rounded,
                      color: theme.colorScheme.primary,
                      size: 32,
                    ),
                    const SizedBox(height: ShioriSpace.medium),
                    Text(
                      l.bookmarkEmpty,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (rows != null && rows.isNotEmpty)
          Flexible(
            child: ListView.separated(
              shrinkWrap: !widget.closeButton,
              padding: const EdgeInsets.only(bottom: ShioriSpace.medium),
              itemCount: rows.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                indent: ShioriSpace.page,
                endIndent: ShioriSpace.page,
                color: theme.colorScheme.outlineVariant.withValues(alpha: .45),
              ),
              itemBuilder: (context, index) =>
                  _bookmarkTile(context, rows[index]),
            ),
          ),
      ],
    );
  }

  Widget _bookmarkTile(BuildContext context, UserBookmark b) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final localizations = MaterialLocalizations.of(context);
    final date = b.createdAt.toLocal();
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final quote = b.anchor.quote.trim();
    return ListTile(
      key: ValueKey('bookmark-${b.id}'),
      enabled: !_working,
      contentPadding: const EdgeInsetsDirectional.only(
        start: ShioriSpace.page,
        end: ShioriSpace.small,
      ),
      minVerticalPadding: ShioriSpace.item,
      horizontalTitleGap: ShioriSpace.small,
      minLeadingWidth: 0,
      titleAlignment: ListTileTitleAlignment.top,
      leading: Icon(
        Icons.bookmark_rounded,
        size: 20,
        color: _working ? theme.disabledColor : theme.colorScheme.primary,
      ),
      titleTextStyle: theme.textTheme.titleSmall,
      title: Text(b.chapterTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitleTextStyle: theme.textTheme.bodyMedium,
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (quote.isNotEmpty) ...[
            const SizedBox(height: ShioriSpace.tight),
            Text(quote, maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
          const SizedBox(height: ShioriSpace.small),
          Text(
            '${localizations.formatMediumDate(date)} · $time',
            style: theme.textTheme.bodySmall,
          ),
          if (!b.located) ...[
            const SizedBox(height: ShioriSpace.tight),
            Text(
              l.bookmarkPositionUnavailable,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
        ],
      ),
      onTap: () => _open(b),
      trailing: IconButton(
        iconSize: 20,
        tooltip: l.bookmarkDelete,
        onPressed: _working ? null : () => _delete(b),
        icon: const Icon(Icons.delete_outline),
      ),
    );
  }
}
