import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'book_list_tile.dart';

/// In the reader the selection denotes a location, not a saved bookmark.
BookListItem readingCatalogRow({
  required Key key,
  required String title,
  required bool selected,
  required VoidCallback onTap,
  required bool showDivider,
  int? ordinal,
  int depth = 0,
  bool parent = false,
  bool unavailable = false,
}) => BookListItem(
  key: key,
  minHeight: kMinInteractiveDimension,
  selected: selected,
  showDivider: showDivider,
  backgroundColor: Colors.transparent,
  onTap: unavailable ? null : onTap,
  child: Builder(
    builder: (context) {
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final active = selected || BookListItem.activeOf(context);
      final style = parent
          ? theme.textTheme.titleSmall
          : theme.textTheme.bodyMedium;
      final current = Icon(
        Icons.menu_book_rounded,
        size: 18,
        color: colors.primary,
      );
      final leading = ordinal == null
          ? SizedBox.square(
              dimension: 20,
              child: selected
                  ? current
                  : Center(
                      child: Container(
                        width: parent ? 3 : 6,
                        height: parent ? 18 : 6,
                        decoration: BoxDecoration(
                          color: parent
                              ? colors.primary.withValues(alpha: .55)
                              : colors.onSurfaceVariant.withValues(alpha: .42),
                          borderRadius: BorderRadius.circular(ShioriShape.tag),
                        ),
                      ),
                    ),
            )
          : readingCatalogNumber(
              context,
              ordinal: ordinal,
              selected: selected,
              active: active,
            );
      return Stack(
        alignment: AlignmentDirectional.centerStart,
        clipBehavior: Clip.none,
        children: [
          if (parent && depth == 0 && !selected)
            Positioned.fill(
              left: -BookListItem.inset,
              right: -BookListItem.inset,
              top: -ShioriSpace.small,
              bottom: -ShioriSpace.small,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.onSurface.withValues(alpha: .05),
                  borderRadius: BorderRadius.circular(ShioriShape.control),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: depth.clamp(0, 4) * ShioriSpace.item,
            ),
            child: Row(
              children: [
                ExcludeSemantics(child: leading),
                SizedBox(
                  width: ordinal == null
                      ? ShioriSpace.small
                      : ShioriSpace.medium,
                ),
                Expanded(
                  child: Tooltip(
                    message: title,
                    excludeFromSemantics: true,
                    child: Text(
                      title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: style?.copyWith(
                        color: unavailable
                            ? colors.onSurfaceVariant
                            : active
                            ? colors.primary
                            : null,
                        fontWeight: selected ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: ShioriSpace.small),
                if (unavailable)
                  Text(
                    AppLocalizations.of(context).readerNotCached,
                    style: theme.textTheme.bodySmall,
                  )
                else
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: active
                          ? colors.primary
                          : colors.onSurfaceVariant.withValues(alpha: .72),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  ),
);

/// The current article replaces its number without changing the title inset.
Widget readingCatalogNumber(
  BuildContext context, {
  required int ordinal,
  bool selected = false,
  bool active = false,
}) {
  final theme = Theme.of(context), colors = theme.colorScheme;
  return Container(
    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
    decoration: BoxDecoration(
      color: selected
          ? colors.primary.withValues(alpha: .14)
          : colors.onSurface.withValues(alpha: .055),
      borderRadius: BorderRadius.circular(ShioriShape.cover),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        // Keep the number's width when the current chapter changes.
        Opacity(
          opacity: selected ? 0 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: ShioriSpace.tight,
            ),
            child: Text(
              '$ordinal'.padLeft(2, '0'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: active ? colors.primary : colors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        if (selected)
          Icon(Icons.menu_book_rounded, size: 18, color: colors.primary),
      ],
    ),
  );
}
