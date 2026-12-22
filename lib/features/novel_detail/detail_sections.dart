import 'package:flutter/material.dart';
import '../bookshelf/shelf_progress.dart';
import '../local_books/local_book_plate.dart';
import '../reader/book_progress_label.dart';
import '../../app/theme/shiori_theme.dart';

import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/book_cover.dart';
import '../../shared/widgets/desktop_content_frame.dart';

/// The same compact header is used on phones and in narrow desktop windows.
class DetailBookHeader extends StatelessWidget {
  const DetailBookHeader({super.key, required this.detail, this.images});
  static const singleCover = 120.0;
  final NovelDetail detail;
  final ImageRepository? images;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => layout(
      context,
      width: bounds.maxWidth,
      cover: DetailCover(book: detail.summary, images: images),
      info: DetailBookInfo(detail: detail),
      tags: detail.tags.isEmpty ? null : DetailTags(tags: detail.tags),
    ),
  );

  static Widget layout(
    BuildContext context, {
    required double width,
    required Widget cover,
    required Widget info,
    required Widget? tags,
    Key? tagsKey,
  }) {
    final stacked =
        width < 340 ||
        width < 560 && MediaQuery.textScalerOf(context).scale(20) > 28;
    final coverWidth = width < 600 ? 104.0 : singleCover;
    final gap = width < 600 ? ShioriSpace.item : ShioriSpace.medium * 2;
    final art = SizedBox(width: coverWidth, child: cover);
    final inline =
        !stacked &&
        tags is DetailTags &&
        tags.fits(context, width - coverWidth - gap);
    final labels = tags == null
        ? null
        : KeyedSubtree(key: tagsKey, child: tags);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stacked) ...[
          Center(child: art),
          const SizedBox(height: ShioriSpace.page),
          info,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              art,
              SizedBox(width: gap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    info,
                    if (inline) ...[
                      const SizedBox(height: ShioriSpace.small),
                      labels!,
                    ],
                  ],
                ),
              ),
            ],
          ),
        if (!inline && labels != null) ...[
          const SizedBox(height: ShioriSpace.medium),
          labels,
        ],
      ],
    );
  }
}

class DetailReadingPosition extends StatelessWidget {
  const DetailReadingPosition({super.key, required this.progress});
  final ReadingProgress progress;

  @override
  Widget build(BuildContext context) {
    final book = progress.bookProgress;
    final strings = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          readingLocationLabel(context, progress, descriptive: true),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (book != null) ...[
          const SizedBox(height: ShioriSpace.tight),
          ShelfProgress(
            label: bookProgressLabel(strings, book, descriptive: true),
            value: book.terminal == BookTerminalState.reading
                ? book.fraction
                : null,
          ),
        ],
      ],
    );
  }
}

/// The book cover, raised off the page; its width comes from the parent.
class DetailCover extends StatelessWidget {
  const DetailCover({super.key, required this.book, this.images});
  final NovelSummary book;
  final ImageRepository? images;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(ShioriShape.cover),
      boxShadow: [
        BoxShadow(
          color: Theme.of(context).colorScheme.shadow.withValues(alpha: .12),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: BookCover(
      book: book,
      images: images,
      placeholder: FileBookplate(title: book.title),
    ),
  );
}

/// Title, authors and status. The title always wraps in full; authors are
/// cut to [authorLines] when given, with the full list on hover.
class DetailBookInfo extends StatelessWidget {
  const DetailBookInfo({super.key, required this.detail, this.authorLines});
  final NovelDetail detail;
  final int? authorLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final book = detail.summary;
    final strings = AppLocalizations.of(context);
    final authorStyle = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final authors = book.authors.join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            book.title,
            style: DesktopLayoutScope.useDesktopPage(context)
                ? ShioriType.of(context).displayTitle
                : theme.textTheme.titleLarge,
          ),
        ),
        if (book.authors.isNotEmpty) ...[
          const SizedBox(height: ShioriSpace.small),
          if (authorLines case final lines?)
            LayoutBuilder(
              builder: (context, bounds) {
                final text = Text(
                  authors,
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                  style: authorStyle,
                );
                // The text keeps the full list for assistive technology.
                return _exceeds(context, authors, authorStyle, lines, bounds)
                    ? Tooltip(
                        message: authors,
                        excludeFromSemantics: true,
                        child: text,
                      )
                    : text;
              },
            )
          else
            Text(authors, style: authorStyle),
        ],
        if (detail.status != NovelStatus.unknown) ...[
          const SizedBox(height: ShioriSpace.medium),
          Text(
            switch (detail.status) {
              NovelStatus.ongoing => strings.detailStatusOngoing,
              NovelStatus.completed => strings.detailStatusCompleted,
              NovelStatus.hiatus => strings.detailStatusHiatus,
              NovelStatus.unknown => strings.detailStatusUnknown,
            },
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ],
    );
  }
}

/// Tags on two lines, expandable.
class DetailTags extends StatelessWidget {
  const DetailTags({super.key, required this.tags});
  final List<String> tags;

  bool fits(BuildContext context, double width) => !_exceeds(
    context,
    tags.join(' · '),
    Theme.of(context).textTheme.bodySmall,
    2,
    BoxConstraints(maxWidth: width),
  );

  @override
  Widget build(BuildContext context) => _ExpandableText(
    text: tags.join(' · '),
    lines: 2,
    style: Theme.of(context).textTheme.bodySmall!,
    toggleKey: const ValueKey('detail-tags-toggle'),
  );
}

class DetailSynopsis extends StatelessWidget {
  const DetailSynopsis({super.key, required this.text, this.lines = 5});
  final String text;

  /// Lines shown before the synopsis is expanded.
  final int lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (text.trim().isEmpty) {
      return Text(
        AppLocalizations.of(context).detailNoSynopsis,
        style: theme.textTheme.bodySmall,
      );
    }
    return _ExpandableText(
      text: text,
      lines: lines,
      style: theme.textTheme.bodyLarge!,
      toggleKey: const ValueKey('detail-synopsis-toggle'),
    );
  }
}

/// Whether [text] needs more than [lines] lines in [bounds].
bool _exceeds(
  BuildContext context,
  String text,
  TextStyle? style,
  int lines,
  BoxConstraints bounds,
) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    maxLines: lines,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.localeOf(context),
  )..layout(maxWidth: bounds.maxWidth);
  final exceeds = painter.didExceedMaxLines;
  painter.dispose();
  return exceeds;
}

class _ExpandableText extends StatefulWidget {
  const _ExpandableText({
    required this.text,
    required this.lines,
    required this.style,
    required this.toggleKey,
  });
  final String text;
  final int lines;
  final TextStyle style;
  final Key toggleKey;
  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _expanded = false;
  @override
  void didUpdateWidget(_ExpandableText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _expanded = false;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final overflows = _exceeds(
        context,
        widget.text,
        widget.style,
        widget.lines,
        bounds,
      );
      final strings = AppLocalizations.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.text,
            style: widget.style,
            maxLines: _expanded ? null : widget.lines,
            overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
          if (overflows)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: widget.toggleKey,
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded ? strings.detailShowLess : strings.detailShowMore,
                ),
              ),
            ),
        ],
      );
    },
  );
}
