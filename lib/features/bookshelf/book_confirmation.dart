import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/source_image.dart';
import '../local_books/local_book_plate.dart';
import 'book_batch_views.dart';

/// Only gathers consent. The caller still owns the operation and its lifetime.
Future<bool?> confirmBookAction(
  BuildContext context, {
  required String title,
  required Widget preview,
  required String message,
  required String confirm,
  required bool destructive,
}) {
  final route = bookBatchRoute<bool>(
    context,
    (dialog) => bookConfirmationPanel(
      dialog,
      title: title,
      preview: preview,
      message: message,
      confirm: confirm,
      destructive: destructive,
    ),
  );
  return Navigator.of(context, rootNavigator: true).push(route);
}

Widget bookConfirmationPanel(
  BuildContext dialog, {
  required String title,
  required Widget preview,
  required String message,
  required String confirm,
  required bool destructive,
}) => BookBatchPanel(
  title: title,
  content: SizedBox(
    width: bookPanelContentWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        preview,
        const SizedBox(height: ShioriSpace.item),
        Text(message, style: Theme.of(dialog).textTheme.bodyMedium),
      ],
    ),
  ),
  actions: [
    BookBatchAction(
      AppLocalizations.of(dialog).importCancel,
      () => Navigator.pop(dialog, false),
    ),
    BookBatchAction(
      confirm,
      () => Navigator.pop(dialog, true),
      primary: true,
      destructive: destructive,
    ),
  ],
);

Future<bool?> confirmBookRemoval(
  BuildContext context, {
  required bool local,
  required BookActionPreview book,
}) {
  final l = AppLocalizations.of(context);
  return confirmBookAction(
    context,
    title: local ? l.localDeleteTitle : l.onlineRemoveTitle,
    preview: book,
    message: local ? l.localDeleteMessage : l.onlineRemoveMessage,
    confirm: local ? l.localDeleteConfirm : l.onlineRemoveConfirm,
    destructive: true,
  );
}

/// A confirmation must not fetch new details or artwork over the network.
class BookActionPreview extends StatelessWidget {
  const BookActionPreview({
    super.key,
    required this.title,
    this.subtitle,
    this.cover,
    this.images,
    this.compact = false,
  });

  final String title;
  final String? subtitle;
  final MediaRef? cover;
  final ImageRepository? images;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fallback = FileBookplate(title: title);
    final width = compact ? 32.0 : 44.0;
    return Row(
      children: [
        SizedBox(
          width: width,
          height: width / ShioriShape.coverRatio,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(ShioriShape.cover),
            child: cover == null || images == null
                ? fallback
                : SourceImage(
                    media: cover!,
                    repository: images!,
                    readMode: ReadMode.cacheOnly,
                    placeholder: fallback,
                    semanticLabel: AppLocalizations.of(context).detailCover,
                  ),
          ),
        ),
        const SizedBox(width: ShioriSpace.medium),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: compact
                    ? theme.textTheme.bodyMedium
                    : theme.textTheme.titleSmall,
                maxLines: compact ? 2 : null,
                overflow: compact ? TextOverflow.ellipsis : null,
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: ShioriSpace.tight),
                Text(subtitle!, style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
