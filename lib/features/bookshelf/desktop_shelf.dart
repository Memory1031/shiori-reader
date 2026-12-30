import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/capabilities.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../../shared/widgets/desktop_content_frame.dart';
import '../../shared/widgets/desktop_menu.dart';
import 'book_selection_widgets.dart';
import 'shelf_progress.dart';

/// Columns and card width for the desktop shelf grid in [width].
///
/// Columns are added as the frame widens instead of stretching covers: a
/// card never drops below the input-specific minimum (unless only one fits)
/// or grows past [maxCard], and the grid stays left-aligned when capped.
/// Text size scales covers only up to [maxDensityScale]; titles keep the
/// full text scale.
({int columns, double card, double extent}) desktopShelfGrid(
  double width,
  TextScaler scaler, {
  bool touch = false,
}) {
  final gap = shelfGridGap(touch);
  final scale = (scaler.scale(15) / 15).clamp(1.0, maxDensityScale);
  // Six touch covers still fit after the 72px rail appears at 840.
  final min = (touch ? 106.0 : minCard) * scale;
  final columns = math.max(1, ((width + gap) / (min + gap)).floor());
  final card = math.max(
    0.0,
    math.min((width - (columns - 1) * gap) / columns, maxCard * scale),
  );
  return (
    columns: columns,
    card: card,
    extent: columns * card + (columns - 1) * gap,
  );
}

const minCard = 132.0, maxCard = 168.0, gap = 20.0, rowGap = 24.0;
const maxDensityScale = 1.3;
double shelfGridGap(bool touch) => touch ? ShioriSpace.item : gap;

/// Use the inset list frame, not the window (which includes the rail/sidebar).
/// Let larger titles claim more width before allowing the second column.
int desktopShelfListColumns(
  double width,
  TextScaler scaler, {
  bool touch = false,
}) =>
    width >=
        (touch ? ShioriLayout.touchColumns : 960) *
            math.max(1.0, scaler.scale(15) / 15)
    ? 2
    : 1;

/// Only the two visible neighbours share a height. This lets a wrapped title
/// grow the pair without fixing the height of every other row in the shelf.
class DesktopBookPair extends StatelessWidget {
  const DesktopBookPair({
    super.key,
    required this.first,
    this.second,
    this.stacked = false,
    this.split,
  });

  final bool stacked;
  final Rect? split;
  final Widget first;
  final Widget? second;

  @override
  Widget build(BuildContext context) => Table(
    columnWidths: stacked
        ? const {}
        : {
            if (split != null) 0: FixedColumnWidth(split!.left),
            1: FixedColumnWidth(split?.width ?? ShioriSpace.section),
          },
    defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
    children: stacked
        ? [
            TableRow(children: [first]),
            if (second != null) TableRow(children: [second!]),
          ]
        : [
            TableRow(
              children: [
                first,
                const SizedBox.shrink(),
                second ?? const SizedBox.shrink(),
              ],
            ),
          ],
  );
}

/// The shelf frame's inset from the workspace edge for a window [width].
double desktopShelfGutter(double width) => ShioriLayout.gutter(width);

/// Grid or list as two segments sharing the host layout choice.
class ShelfLayoutToggle extends StatelessWidget {
  const ShelfLayoutToggle({super.key, required this.layout});
  final ValueNotifier<bool> layout;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return ValueListenableBuilder(
      valueListenable: layout,
      builder: (context, grid, _) => SegmentedButton<bool>(
        segments: [
          ButtonSegment(
            value: true,
            icon: const Icon(Icons.grid_view_rounded),
            tooltip: strings.shelfGrid,
          ),
          ButtonSegment(
            value: false,
            icon: const Icon(Icons.view_list_rounded),
            tooltip: strings.shelfList,
          ),
        ],
        selected: {grid},
        showSelectedIcon: false,
        onSelectionChanged: (value) => layout.value = value.first,
        style: ButtonStyle(
          visualDensity: ShioriCapabilities.of(context).touchFirst
              ? VisualDensity.standard
              : VisualDensity.compact,
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: ShioriSpace.medium),
          ),
        ),
      ),
    );
  }
}

/// The fixed shelf title bar, laid out in Workspace-wide page chrome.
class DesktopShelfToolbar extends StatelessWidget {
  const DesktopShelfToolbar({
    super.key,
    required this.layout,
    this.count,
    this.onImport,
    this.selectionEntry,
  });
  final ValueNotifier<bool> layout;

  /// Omitted until the shelf has books to count.
  final int? count;
  final VoidCallback? onImport;
  final Widget? selectionEntry;

  /// Below this frame width the import action drops its label.
  static const labelledImport = 520.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppLocalizations.of(context);
    final importWidth = ShioriCapabilities.of(context).touchFirst
        ? labelledImport *
              math.max(1.0, MediaQuery.textScalerOf(context).scale(15) / 15)
        : labelledImport;
    return LayoutBuilder(
      builder: (context, bounds) => DesktopPageToolbar(
        title: strings.homeShelf,
        secondary: count == null
            ? null
            : Text(
                strings.shelfBookCount(count!),
                maxLines: 1,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
        actions: [
          if (count != null) ...[
            ?selectionEntry,
            ShelfLayoutToggle(layout: layout),
          ],
          if (onImport case final onImport?) ...[
            if (bounds.maxWidth < importWidth)
              IconButton(
                onPressed: onImport,
                tooltip: strings.importTitle,
                icon: const Icon(Icons.file_upload_outlined),
              )
            else
              OutlinedButton.icon(
                key: const ValueKey('shelf-import'),
                onPressed: onImport,
                icon: const Icon(Icons.file_upload_outlined, size: 20),
                label: Text(strings.importTitle),
              ),
          ],
        ],
      ),
    );
  }
}

/// Keep the book's details together beside its cover, even on wide screens.
class DesktopBookRow extends StatefulWidget {
  const DesktopBookRow({
    super.key,
    required this.cover,
    required this.title,
    required this.onTap,
    required this.onMenu,
    this.subtitle,
    this.sourceLabel,
    this.progressLabel,
    this.progress,
    this.moreKey,
    this.selected,
    this.showDivider = true,
  });

  final Widget cover;
  final String title;
  final String? subtitle, sourceLabel, progressLabel;

  /// Fraction read, drawn as a bar beside [progressLabel] when known.
  final double? progress;
  final VoidCallback onTap;

  /// Opens the book menu at a global anchor; resolves true when the menu
  /// closed without a choice, and focus returns to the row if the keyboard
  /// closed it.
  final Future<bool> Function(Rect anchor) onMenu;
  final Key? moreKey;
  final bool? selected;
  final bool showDivider;

  static const minHeight = 100.0;
  static const coverWidth = 48.0;
  static const maxProgressBar = 160.0;

  @override
  State<DesktopBookRow> createState() => _DesktopBookRowState();
}

class _DesktopBookRowState extends State<DesktopBookRow> {
  final _focus = FocusNode(debugLabel: 'shelf-row');
  final _more = GlobalKey();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _open(Rect anchor, {bool keyboard = false}) async {
    if (widget.selected != null) return;
    final restore = await menuClosedFromKeyboard(
      widget.onMenu(anchor),
      keyboard: keyboard,
    );
    if (restore && mounted) _focus.requestFocus();
  }

  void _openAtMore({bool keyboard = false}) {
    final box = _more.currentContext!.findRenderObject()! as RenderBox;
    _open(box.localToGlobal(Offset.zero) & box.size, keyboard: keyboard);
  }

  @override
  Widget build(BuildContext context) {
    final more = widget.selected != null
        ? BookSelectionCheck(selected: widget.selected!)
        : SizedBox(
            width: ShioriCapabilities.of(context).touchFirst
                ? kMinInteractiveDimension
                : 40,
            child: IconButton(
              key: widget.moreKey,
              tooltip: AppLocalizations.of(context).moreActions,
              onPressed: _openAtMore,
              icon: Icon(Icons.more_horiz, size: 20, key: _more),
            ),
          );
    return DesktopMenuShortcuts(
      onMenu: () => _openAtMore(keyboard: true),
      child: BookListItem(
        selected: widget.selected,
        showDivider: widget.showDivider,
        selectionLabel: widget.selected == null
            ? null
            : AppLocalizations.of(context).bookToggleSelection(widget.title),
        focusNode: _focus,
        minHeight: DesktopBookRow.minHeight,
        onTap: widget.onTap,
        onLongPress: widget.selected == null ? _openAtMore : null,
        onSecondaryTapUp: widget.selected != null
            ? null
            : (details) => _open(details.globalPosition & Size.zero),
        child: Row(
          children: [
            SizedBox(
              width: DesktopBookRow.coverWidth,
              height: DesktopBookRow.coverWidth / ShioriShape.coverRatio,
              child: widget.cover,
            ),
            const SizedBox(width: ShioriSpace.item),
            Expanded(child: Builder(builder: _details)),
            const SizedBox(width: ShioriSpace.small),
            more,
          ],
        ),
      ),
    );
  }

  Widget _details(BuildContext context) {
    final theme = Theme.of(context);
    final metadata = [
      if (widget.sourceLabel case final label?) ShelfFormatTag(label: label),
      if (widget.progressLabel != null || widget.progress != null)
        ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: DesktopBookRow.maxProgressBar,
          ),
          child: ShelfProgress(
            label: widget.progressLabel,
            value: widget.progress,
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedDefaultTextStyle(
          duration: ShioriMotion.of(context, ShioriMotion.feedback),
          style: (theme.textTheme.titleSmall ?? const TextStyle()).copyWith(
            height: 1.4,
            color: BookListItem.activeOf(context)
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurface,
          ),
          child: Text(
            widget.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (widget.subtitle case final subtitle?) ...[
          const SizedBox(height: ShioriSpace.tight),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ],
        if (metadata.isNotEmpty) ...[
          const SizedBox(height: ShioriSpace.small),
          Wrap(
            spacing: ShioriSpace.medium,
            runSpacing: ShioriSpace.tight,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: metadata,
          ),
        ],
      ],
    );
  }
}

/// A book file format as a small tag on the page.
class ShelfFormatTag extends StatelessWidget {
  const ShelfFormatTag({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(ShioriShape.tag),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          label,
          style: ShioriType.of(
            context,
          ).badge.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}
