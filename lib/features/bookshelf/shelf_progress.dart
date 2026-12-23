import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../reader/reading_progress_format.dart';

/// Only in-progress books have a bar. The spoken label keeps its context
/// even when the visual label is just a percentage.
class ShelfProgress extends StatelessWidget {
  const ShelfProgress({super.key, required this.label, this.value});

  final String? label;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mark = theme.accentMark;
    final style = theme.textTheme.bodySmall?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final fraction = value;
    if (fraction == null) {
      return label == null
          ? const SizedBox.shrink()
          : Text(label!, style: style);
    }
    return Row(
      children: [
        Expanded(
          child: ExcludeSemantics(
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 3,
              borderRadius: BorderRadius.circular(ShioriShape.indicator),
              color: theme.brightness == Brightness.light
                  ? mark
                  : mark.withValues(alpha: .75),
              backgroundColor: theme.colorScheme.primary.withValues(alpha: .10),
              stopIndicatorRadius: 0,
            ),
          ),
        ),
        const SizedBox(width: ShioriSpace.small),
        Text(
          '${formatReadingPercent(fraction)}%',
          style: style,
          semanticsLabel: label,
        ),
      ],
    );
  }
}
