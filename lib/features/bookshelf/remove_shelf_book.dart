import 'package:flutter/material.dart';

import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/shiori_feedback.dart';
import 'book_confirmation.dart';
import 'library_controller.dart';

Future<bool> removeShelfBook(
  BuildContext context,
  LibraryController controller,
  NovelSummary book, {
  ImageRepository? images,
}) async {
  if (controller.writing || controller.isClosed) return false;
  final local = book.key.sourceId == LocalBookIdentity.sourceId;
  final strings = AppLocalizations.of(context);
  final confirmed = await confirmBookRemoval(
    context,
    local: local,
    book: BookActionPreview(
      title: book.title,
      subtitle: local
          ? controller.localFormats[book.key]?.name.toUpperCase()
          : book.authors.join(', '),
      cover: book.cover,
      images: images,
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  var cacheCleared = false;
  final removed = await controller.remove(
    book.key,
    onCacheCleared: () => cacheCleared = true,
  );
  if (!context.mounted) return removed;
  if (!removed && cacheCleared && controller.writeFailure != null) {
    ShioriFeedback.show(
      context,
      message: strings.onlineRemovePartial,
      kind: ShioriFeedbackKind.error,
    );
  }
  if (removed) {
    final pending = local && controller.localCleanupPending;
    ShioriFeedback.show(
      context,
      message: pending
          ? strings.localCleanupPending
          : local
          ? strings.localDeleted
          : strings.onlineBookRemoved,
      kind: pending ? ShioriFeedbackKind.info : ShioriFeedbackKind.success,
    );
  }
  return removed;
}
