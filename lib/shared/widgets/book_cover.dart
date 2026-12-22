import 'package:flutter/material.dart';
import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../source_image.dart';

/// Stable book silhouette, including when a source has no cover.
class BookCover extends StatelessWidget {
  const BookCover({
    super.key,
    required this.book,
    this.images,
    this.placeholder,
    this.readMode = ReadMode.cacheFirst,
  });
  final NovelSummary book;
  final ImageRepository? images;
  final Widget? placeholder;
  final ReadMode readMode;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ShioriShape.cover);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: Theme.of(
            context,
          ).colorScheme.outlineVariant.withValues(alpha: .45),
          width: .5,
        ),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: AspectRatio(
          aspectRatio: ShioriShape.coverRatio,
          child: book.cover != null && images != null
              ? SourceImage(
                  media: book.cover!,
                  repository: images!,
                  readMode: readMode,
                  placeholder: readMode == ReadMode.cacheOnly
                      ? placeholder
                      : null,
                  semanticLabel: AppLocalizations.of(context).detailCover,
                )
              : placeholder ?? const CoverPlaceholder(),
        ),
      ),
    );
  }
}

/// Spine-marked stand-in for a missing cover. [tinted] lifts the fill toward
/// the accent, e.g. to tell EPUB from TXT at a glance.
class CoverPlaceholder extends StatelessWidget {
  const CoverPlaceholder({
    super.key,
    this.icon = Icons.bookmark_outline,
    this.tinted = false,
  });
  final IconData icon;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tinted
              ? Color.alphaBlend(
                  colors.primary.withValues(alpha: .10),
                  colors.surface,
                )
              : colors.surfaceContainerHighest,
          border: Border(
            left: BorderSide(
              width: 5,
              color: colors.primary.withValues(alpha: .25),
            ),
          ),
        ),
        child: Center(child: Icon(icon, color: colors.primary, size: 28)),
      ),
    );
  }
}
