import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import 'shiori_panel.dart';

class ShioriPanelAction {
  const ShioriPanelAction(
    this.label,
    this.onPressed, {
    this.primary = false,
    this.destructive = false,
    this.autofocus = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool primary, destructive, autofocus;
}

/// The footer stays accessible even when the title must scroll with the body.
enum ShioriPanelScroll { body, withTitle, selfScrolling }

/// Action layout for a compact sheet or a standalone, centered dialog.
/// Pass this panel directly as both builders of [showShioriPanel].
class ShioriActionPanel extends StatelessWidget {
  const ShioriActionPanel({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
    this.onBack,
    this.trailing,
    this.actionNotice,
    this.scroll = ShioriPanelScroll.body,
  });
  final VoidCallback? onBack;
  final Widget? trailing;

  /// Short-lived feedback (such as Undo) stays with the pinned actions.
  final Widget? actionNotice;

  final ShioriPanelScroll scroll;
  final String title;
  final Widget content;
  final List<ShioriPanelAction> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final destructive = FilledButton.styleFrom(
      foregroundColor: theme.colorScheme.onError,
      backgroundColor: theme.colorScheme.error,
    );
    Widget heading(Widget label) => trailing == null
        ? label
        : Row(
            children: [
              Expanded(child: label),
              trailing!,
            ],
          );
    if (!ShioriPanelScope.isSheet(context)) {
      final buttons = <Widget>[
        for (final action in actions)
          action.primary
              ? FilledButton(
                  autofocus: action.autofocus,
                  style: action.destructive ? destructive : null,
                  onPressed: action.onPressed,
                  child: Text(action.label),
                )
              : TextButton(
                  autofocus: action.autofocus,
                  onPressed: action.onPressed,
                  child: Text(action.label),
                ),
      ];
      return AlertDialog(
        constraints: const BoxConstraints(maxWidth: ShioriLayout.panel),
        title: heading(Text(title)),
        scrollable: scroll != ShioriPanelScroll.selfScrolling,
        content: content,
        actions: actionNotice == null
            ? buttons
            : [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    actionNotice!,
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      spacing: ShioriSpace.small,
                      children: buttons,
                    ),
                  ],
                ),
              ],
      );
    }
    final header = Semantics(
      header: true,
      child: heading(
        onBack == null
            ? Text(title, style: theme.textTheme.titleLarge)
            : Row(
                children: [
                  BackButton(onPressed: onBack),
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleLarge),
                  ),
                ],
              ),
      ),
    );
    const gap = SizedBox(height: ShioriSpace.item);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShioriSpace.page,
        0,
        ShioriSpace.page,
        ShioriSpace.page,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (scroll != ShioriPanelScroll.withTitle) ...[header, gap],
          Flexible(
            child: switch (scroll) {
              ShioriPanelScroll.selfScrolling => content,
              ShioriPanelScroll.body => SingleChildScrollView(child: content),
              ShioriPanelScroll.withTitle => SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [header, gap, content],
                ),
              ),
            },
          ),
          ?actionNotice,
          SizedBox(
            height: actionNotice == null ? ShioriSpace.page : ShioriSpace.small,
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, action) in actions.indexed) ...[
                  if (i > 0) const SizedBox(width: ShioriSpace.small),
                  Expanded(
                    child: action.primary
                        ? FilledButton(
                            autofocus: action.autofocus,
                            style: action.destructive ? destructive : null,
                            onPressed: action.onPressed,
                            child: Text(
                              action.label,
                              textAlign: TextAlign.center,
                            ),
                          )
                        : OutlinedButton(
                            autofocus: action.autofocus,
                            onPressed: action.onPressed,
                            child: Text(
                              action.label,
                              textAlign: TextAlign.center,
                            ),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
