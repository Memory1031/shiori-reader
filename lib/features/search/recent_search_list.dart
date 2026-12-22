import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../l10n/generated/app_localizations.dart';
import 'search_controller.dart' as search;

class RecentSearchList extends StatelessWidget {
  const RecentSearchList({
    super.key,
    required this.controller,
    required this.onSearch,
  });

  final search.SearchController controller;
  final ValueChanged<String> onSearch;

  Future<void> _clear(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(l.searchClearHistoryTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l.importCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialog).colorScheme.error,
              foregroundColor: Theme.of(dialog).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l.searchClearHistory),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) controller.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final recent = controller.recent;
    final readFailed = recent.failure?.operation == Operation.settingsRead;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l.searchRecent, style: theme.textTheme.titleSmall),
            ),
            if (recent.queries.isNotEmpty)
              TextButton(
                onPressed: () => _clear(context),
                style: TextButton.styleFrom(
                  foregroundColor: colors.onSurfaceVariant,
                ),
                child: Text(l.searchClearHistory),
              ),
          ],
        ),
        if (recent.failure != null)
          Row(
            children: [
              Expanded(
                child: Text(
                  readFailed
                      ? l.searchHistoryReadError
                      : l.searchHistoryWriteError,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.error,
                  ),
                ),
              ),
              if (readFailed)
                TextButton(
                  onPressed: controller.loadHistory,
                  child: Text(l.retryAction),
                ),
            ],
          ),
        Wrap(
          spacing: ShioriSpace.small,
          runSpacing: ShioriSpace.tight,
          children: [
            for (final query in recent.queries)
              InputChip(
                key: ValueKey(('recent', query)),
                label: Text(
                  query,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                labelStyle: theme.textTheme.bodyMedium,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                backgroundColor: colors.surfaceContainerHighest,
                onPressed: () => onSearch(query),
                onDeleted: () => controller.removeRecent(query),
                deleteButtonTooltipMessage: l.searchRemoveQuery(query),
                deleteIcon: const Icon(Icons.close_rounded, size: 16),
                deleteIconColor: colors.onSurfaceVariant,
              ),
          ],
        ),
      ],
    );
  }
}
