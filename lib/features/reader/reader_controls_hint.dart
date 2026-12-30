import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/capabilities.dart';
import 'reader_tap_zones.dart';

class ReaderControlsHint extends StatelessWidget {
  const ReaderControlsHint({
    super.key,
    required this.pageWidth,
    this.splitGap = 0,
    this.frame = EdgeInsets.zero,
    required this.wheelTurnsPages,
    required this.onDismiss,
  });

  final double pageWidth;
  final double splitGap;
  final EdgeInsets frame;
  final bool wheelTurnsPages;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    if (ShioriCapabilities.of(context).pointerFirst) {
      return Padding(
        padding: frame,
        child: LayoutBuilder(
          builder: (context, bounds) => Padding(
            padding: EdgeInsets.only(
              right: splitGap > 0 ? (bounds.maxWidth + splitGap) / 2 : 0,
            ),
            child: _shortcuts(context),
          ),
        ),
      );
    }

    Widget zone(IconData icon, String label) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: accent, size: 32),
        const SizedBox(height: ShioriSpace.medium),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
      ],
    );

    // Use the same body width and origin as the tappable page.
    final middle = pageWidth * (1 - 2 * readerSideFraction);
    Widget controls() => zone(Icons.touch_app_outlined, l.readerControlsHint);
    final edge = BorderSide(color: accent.withValues(alpha: .25));
    final swipeHint = Padding(
      padding: const EdgeInsets.all(ShioriSpace.page),
      child: Text(
        l.readerSwipeHint,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium,
      ),
    );
    final dismiss = FilledButton(
      onPressed: onDismiss,
      style: FilledButton.styleFrom(minimumSize: const Size(136, 48)),
      child: Text(l.readerGotIt),
    );
    return BlockSemantics(
      child: GestureDetector(
        onTap: onDismiss,
        excludeFromSemantics: true,
        child: ColoredBox(
          color: theme.scaffoldBackgroundColor.withValues(alpha: .92),
          child: Padding(
            padding: frame,
            child: LayoutBuilder(
              builder: (context, bounds) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: bounds.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: pageWidth,
                        child: Row(
                          children: [
                            Expanded(
                              child: zone(
                                Icons.arrow_back_rounded,
                                l.readerPreviousPage,
                              ),
                            ),
                            Container(
                              width: middle,
                              alignment: Alignment.center,
                              constraints: BoxConstraints(
                                minHeight: bounds.maxHeight * .48,
                              ),
                              decoration: BoxDecoration(
                                border: Border(left: edge, right: edge),
                              ),
                              child: splitGap == 0
                                  ? controls()
                                  : Row(
                                      children: [
                                        Expanded(child: controls()),
                                        SizedBox(width: splitGap),
                                        Expanded(
                                          child: ExcludeSemantics(
                                            child: controls(),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                            Expanded(
                              child: zone(
                                Icons.arrow_forward_rounded,
                                l.readerNextPage,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (splitGap == 0) ...[
                        swipeHint,
                        dismiss,
                      ] else
                        Row(
                          children: [
                            Expanded(child: swipeHint),
                            SizedBox(width: splitGap),
                            Expanded(child: Center(child: dismiss)),
                          ],
                        ),
                      const SizedBox(height: ShioriSpace.item),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _shortcuts(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l = AppLocalizations.of(context);
    Widget keycap(Widget child) => Container(
      constraints: const BoxConstraints(minWidth: 32, minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: ShioriSpace.tight),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(ShioriShape.tag),
      ),
      child: Center(widthFactor: 1, heightFactor: 1, child: child),
    );
    Widget shortcut(List<Widget> keys, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...keys,
        const SizedBox(width: ShioriSpace.small),
        Flexible(child: Text(label, style: theme.textTheme.bodyMedium)),
      ],
    );
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.all(ShioriSpace.section),
        child: Material(
          color: theme.scaffoldBackgroundColor,
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShioriShape.card),
            side: BorderSide(color: colors.outlineVariant),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: ShioriSpace.item,
              vertical: ShioriSpace.small,
            ),
            child: Wrap(
              spacing: ShioriSpace.page,
              runSpacing: ShioriSpace.small,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                shortcut([
                  keycap(const Icon(Icons.arrow_back_rounded, size: 17)),
                  const SizedBox(width: ShioriSpace.tight),
                  keycap(const Icon(Icons.arrow_forward_rounded, size: 17)),
                ], l.readerTurnHint),
                if (wheelTurnsPages)
                  shortcut([
                    const Icon(Icons.mouse_outlined, size: 20),
                  ], l.readerWheelHint),
                shortcut([keycap(const Text('F2'))], l.readerToggleHint),
                TextButton(onPressed: onDismiss, child: Text(l.readerGotIt)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
