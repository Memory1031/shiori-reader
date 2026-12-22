import 'package:flutter/material.dart';
import '../../app/theme/shiori_theme.dart';

import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/book_cover.dart';
import '../local_books/local_book_plate.dart';
import 'continue_reading_info.dart';

class ContinueReadingCard extends StatelessWidget {
  const ContinueReadingCard({
    super.key,
    required this.progress,
    required this.onContinue,
    this.images,
  });

  final ReadingProgress progress;
  final VoidCallback onContinue;
  final ImageRepository? images;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strings = AppLocalizations.of(context);
    final radius = BorderRadius.circular(ShioriShape.card);

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label: strings.detailContinue,
        child: InkWell(
          onTap: onContinue,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              ShioriSpace.item,
              ShioriSpace.item,
              ShioriSpace.medium,
              ShioriSpace.item,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 64,
                  child: BookCover(
                    book: progress.snapshot,
                    images: images,
                    placeholder: FileBookplate(title: progress.snapshot.title),
                  ),
                ),
                const SizedBox(width: ShioriSpace.item),
                Expanded(child: ContinueReadingInfo(progress: progress)),
                const SizedBox(width: ShioriSpace.small),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant.withValues(alpha: .7),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
