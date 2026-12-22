import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import 'shiori_panel.dart';

class ShioriPanelAction {
  const ShioriPanelAction(
    this.label,
    this.onPressed, {
    this.primary = false,
    this.destructive = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool primary, destructive;
}

/// Action layout for a compact sheet or a standalone, centered dialog.
/// Pass this panel directly as both builders of [showShioriPanel].
class ShioriActionPanel extends StatelessWidget {
  const ShioriActionPanel({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
    this.onBack,
  });
  final VoidCallback? onBack;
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
    if (!ShioriPanelScope.isSheet(context)) {
      return AlertDialog(
        constraints: const BoxConstraints(maxWidth: ShioriLayout.panel),
        title: Text(title),
        scrollable: true,
        content: content,
        actions: [
          for (final action in actions)
            action.primary
                ? FilledButton(
                    style: action.destructive ? destructive : null,
                    onPressed: action.onPressed,
                    child: Text(action.label),
                  )
                : TextButton(
                    onPressed: action.onPressed,
                    child: Text(action.label),
                  ),
        ],
      );
    }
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
          Semantics(
            header: true,
            child: onBack == null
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
          const SizedBox(height: ShioriSpace.item),
          Flexible(child: SingleChildScrollView(child: content)),
          const SizedBox(height: ShioriSpace.page),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, action) in actions.indexed) ...[
                  if (i > 0) const SizedBox(width: ShioriSpace.small),
                  Expanded(
                    child: action.primary
                        ? FilledButton(
                            style: action.destructive ? destructive : null,
                            onPressed: action.onPressed,
                            child: Text(
                              action.label,
                              textAlign: TextAlign.center,
                            ),
                          )
                        : OutlinedButton(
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
