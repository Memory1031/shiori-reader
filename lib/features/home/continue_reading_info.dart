import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../bookshelf/shelf_progress.dart';
import '../reader/book_progress_label.dart';

class ContinueReadingInfo extends StatelessWidget {
  const ContinueReadingInfo({
    super.key,
    required this.progress,
    this.sideWidth,
    this.compact = false,
  });

  final ReadingProgress progress;
  final double? sideWidth;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppLocalizations.of(context);
    final book = progress.bookProgress;
    final status = book == null
        ? null
        : ShelfProgress(
            label: bookProgressLabel(strings, book, descriptive: true),
            value: book.terminal == BookTerminalState.reading
                ? book.fraction
                : null,
          );
    final width = sideWidth;
    return LayoutBuilder(
      builder: (context, bounds) {
        final beside =
            status != null &&
            width != null &&
            bounds.maxWidth >= width + 320 &&
            MediaQuery.textScalerOf(context).scale(14) <= 18;
        final text = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              progress.snapshot.title,
              maxLines: compact ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: ShioriSpace.tight),
            Text(
              readingLocationLabel(context, progress),
              maxLines: !compact && progress.chapterTitleSnapshot == null
                  ? 2
                  : 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (!beside && status != null) ...[
              const SizedBox(height: ShioriSpace.medium),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: width ?? double.infinity),
                child: status,
              ),
            ],
          ],
        );
        if (!beside) return text;
        return Row(
          children: [
            Expanded(child: text),
            const SizedBox(width: ShioriSpace.section),
            SizedBox(width: width, child: status),
          ],
        );
      },
    );
  }
}
