import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/state_views.dart';

/// Reopens the local list subscription; never retries a write.
class LibraryLoadFailure extends StatelessWidget {
  const LibraryLoadFailure({
    super.key,
    required this.failure,
    required this.title,
    required this.hasBooks,
    required this.reload,
  });

  final AppFailure failure;
  final String title;
  final bool hasBooks;
  final VoidCallback reload;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final icon = Icon(
      Icons.error_outline_rounded,
      color: theme.colorScheme.onSurfaceVariant,
      size: hasBooks ? 20 : 32,
    );
    if (!hasBooks) {
      return FailureView(
        heading: icon,
        message: title,
        failure: failure,
        secondaryAction: FilledButton(
          onPressed: reload,
          child: Text(l.libraryReload),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ShioriSpace.small),
      child: Row(
        children: [
          icon,
          const SizedBox(width: ShioriSpace.small),
          Expanded(
            child: Text(
              l.libraryRefreshFailed,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: ShioriSpace.small),
          TextButton(onPressed: reload, child: Text(l.libraryReload)),
        ],
      ),
    );
  }
}
