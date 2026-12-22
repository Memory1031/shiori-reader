import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';

/// Row content shared by book lists: cover, up to two title lines, an
/// optional subtitle, bottom metadata and a trailing action aligned with the
/// title. Hosts own the interactive shell (tap, swipe, dividers).
class BookListTile extends StatelessWidget {
  const BookListTile({
    super.key,
    required this.cover,
    required this.title,
    this.subtitle,
    this.subtitleMaxLines = 1,
    this.artworkWidth = coverWidth,
    this.centerDetails = false,
    this.metadata,
    this.footer,
    this.trailing,
  });

  final double artworkWidth;
  final bool centerDetails;

  /// Rendered in a 2:3 slot, 64 logical pixels wide by default.
  final Widget cover;
  final String title;
  final String? subtitle, metadata;
  final int? subtitleMaxLines;
  final Widget? footer;
  final Widget? trailing;

  static const coverWidth = 64.0;
  static const coverHeight = coverWidth / ShioriShape.coverRatio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final height = artworkWidth / ShioriShape.coverRatio;
    return Row(
      crossAxisAlignment: centerDetails
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        SizedBox(width: artworkWidth, height: height, child: cover),
        const SizedBox(width: ShioriSpace.item),
        Expanded(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Column(
              mainAxisAlignment: centerDetails
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: ShioriMotion.of(context, ShioriMotion.feedback),
                      style: (theme.textTheme.titleSmall ?? const TextStyle())
                          .copyWith(
                            height: 1.4,
                            color: _TitleTint.of(context)
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurface,
                          ),
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (subtitle case final subtitle?) ...[
                      const SizedBox(height: ShioriSpace.tight),
                      Text(
                        subtitle,
                        maxLines: subtitleMaxLines,
                        overflow: subtitleMaxLines == null
                            ? null
                            : TextOverflow.ellipsis,
                        style: secondary,
                      ),
                    ],
                  ],
                ),
                if (footer case final footer?)
                  Padding(
                    padding: const EdgeInsets.only(top: ShioriSpace.small),
                    child: footer,
                  )
                else if (metadata case final metadata? when metadata.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: ShioriSpace.small),
                    child: Text(metadata, style: secondary),
                  ),
              ],
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Tappable list row shell shared by book lists.
///
/// Interaction states are drawn as a rounded, inset accent tint rather than
/// Material's edge-to-edge grey overlay: hover and focus tint lightly and
/// lift the title colour, press tints a little more, keyboard focus adds a
/// thin accent outline. [inset] is the horizontal room between the tint's
/// edge and the content, so hosts keep their gutter by subtracting it.
class BookListItem extends StatefulWidget {
  const BookListItem({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onSecondaryTapUp,
    this.focusNode,
    this.minHeight = 120,
    this.selected,
    this.selectionLabel,
    this.backgroundColor,
    this.showDivider = true,
  });
  final Widget child;
  final VoidCallback? onTap, onLongPress;

  /// A right click, e.g. for a context menu at the pointer.
  final GestureTapUpCallback? onSecondaryTapUp;
  final FocusNode? focusNode;
  final double minHeight;
  final bool? selected;
  final String? selectionLabel;
  final Color? backgroundColor;
  final bool showDivider;

  static const inset = ShioriSpace.medium;

  /// Vertical room between the tint's edge and the row's edge.
  static const gap = ShioriSpace.tight / 2;

  /// Whether the row around [context] is hovered, focused or pressed, for
  /// content that tints itself like [BookListTile]'s title.
  static bool activeOf(BuildContext context) => _TitleTint.of(context);

  @override
  State<BookListItem> createState() => _BookListItemState();
}

class _BookListItemState extends State<BookListItem> {
  bool _hovered = false, _pressed = false, _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active = _hovered || _focused || _pressed;
    final selected = widget.selected == true;
    final radius = BorderRadius.circular(ShioriShape.control);
    final duration = ShioriMotion.of(context, ShioriMotion.feedback);
    // A selected row keeps a quiet wash; the trailing marker carries the
    // state, so the title stays ink and focus keeps its own ring.
    final tint = colors.primary.withValues(
      alpha: _pressed
          ? .12
          : selected
          ? (_hovered ? .11 : .08)
          : (active ? .06 : 0),
    );
    // Opaque paper keeps swipe actions hidden behind the row at rest unless
    // hosted on another surface such as a bottom sheet or reader panel.
    return Semantics(
      checked: widget.selected,
      selected: widget.selected,
      label: widget.selectionLabel,
      child: Material(
        type: widget.backgroundColor == Colors.transparent
            ? MaterialType.transparency
            : MaterialType.canvas,
        color: widget.backgroundColor == Colors.transparent
            ? null
            : widget.backgroundColor ?? theme.scaffoldBackgroundColor,
        child: InkWell(
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onSecondaryTapUp: widget.onSecondaryTapUp,
          focusNode: widget.focusNode,
          onHover: (value) => setState(() => _hovered = value),
          onHighlightChanged: (value) => setState(() => _pressed = value),
          onFocusChange: (value) => setState(() => _focused = value),
          borderRadius: radius,
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          splashFactory: NoSplash.splashFactory,
          // Each row insets its tint vertically so adjacent selected or
          // hovered rows read as separate surfaces; the inner padding gives
          // the room back, keeping the row height unchanged.
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: BookListItem.gap),
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(
                horizontal: BookListItem.inset,
              ),
              decoration: BoxDecoration(color: tint, borderRadius: radius),
              // The focus ring paints over the row so it never shifts layout.
              foregroundDecoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: _focused
                      ? colors.primary.withValues(alpha: selected ? .9 : .6)
                      : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Container(
                constraints: BoxConstraints(
                  minHeight: max(0, widget.minHeight - 2 * BookListItem.gap),
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: ShioriSpace.medium - BookListItem.gap,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    // The hairline yields to the tint so a highlighted row reads
                    // as one surface.
                    bottom: BorderSide(
                      color: !widget.showDivider || active || selected
                          ? Colors.transparent
                          : colors.outlineVariant.withValues(alpha: .45),
                    ),
                  ),
                ),
                child: _TitleTint(active: active, child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets [BookListTile] colour its title for an active row.
class _TitleTint extends InheritedWidget {
  const _TitleTint({required this.active, required super.child});
  final bool active;
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TitleTint>()?.active ?? false;
  @override
  bool updateShouldNotify(_TitleTint old) => old.active != active;
}
