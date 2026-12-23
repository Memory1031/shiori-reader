import 'package:flutter/material.dart';
import '../shared/widgets/shiori_panel.dart';
import '../shared/widgets/shiori_segmented_control.dart';
import '../domain/models/models.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_controller.dart';
import 'theme/shiori_theme.dart';

class AppAppearanceScope extends InheritedWidget {
  const AppAppearanceScope({
    super.key,
    required this.settings,
    this.onThemeModeChanged,
    required super.child,
  });
  final AppSettings settings;
  final ValueChanged<AppThemeMode>? onThemeModeChanged;
  static AppAppearanceScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppAppearanceScope>();

  static String? summaryOf(BuildContext context) {
    final settings = maybeOf(context)?.settings;
    if (settings == null) return null;
    final l = AppLocalizations.of(context);
    return '${_modeLabel(l, settings.themeMode)} · ${_accentLabel(l, settings.accent)}';
  }

  @override
  bool updateShouldNotify(AppAppearanceScope oldWidget) =>
      oldWidget.settings.themeMode != settings.themeMode ||
      oldWidget.settings.accent != settings.accent ||
      oldWidget.onThemeModeChanged != onThemeModeChanged;
}

String _modeLabel(AppLocalizations l, AppThemeMode mode) => switch (mode) {
  AppThemeMode.system => l.readerThemeSystem,
  AppThemeMode.light => l.readerThemeLight,
  AppThemeMode.dark => l.readerThemeDark,
};
String _accentLabel(AppLocalizations l, AppAccent accent) => switch (accent) {
  AppAccent.teal => l.appAccentTeal,
  AppAccent.blueGrey => l.appAccentBlueGrey,
  AppAccent.warmBrown => l.appAccentWarmBrown,
  AppAccent.softPink => l.appAccentSoftPink,
};

/// Live samples of the shelf: system mode pairs the light and dark papers.
class AppThemePreviews extends StatelessWidget {
  const AppThemePreviews({super.key, required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final appearance = AppAppearanceScope.maybeOf(context);
    final select = appearance?.onThemeModeChanged;
    if (appearance == null || select == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, bounds) {
        final stacked =
            bounds.maxWidth < MediaQuery.textScalerOf(context).scale(14) * 17;
        Widget option(AppThemeMode mode) {
          final selected = mode == appearance.settings.themeMode;
          final label = Text(
            _modeLabel(l, mode),
            textAlign: stacked ? TextAlign.start : TextAlign.center,
          );
          final sample = ClipRRect(
            borderRadius: BorderRadius.circular(ShioriShape.cover),
            child: SizedBox(
              height: stacked ? 40 : 58,
              width: stacked ? 64 : double.infinity,
              child: CustomPaint(
                painter: _ShelfSample(mode, appearance.settings.accent),
              ),
            ),
          );
          const check = Icon(Icons.check_rounded, size: 16);
          return Semantics(
            selected: selected,
            child: TextButton(
              onPressed: enabled ? () => select(mode) : null,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.standard,
                padding: const EdgeInsets.all(ShioriSpace.small),
                foregroundColor: theme.colorScheme.onSurface,
                backgroundColor: selected
                    ? summarySurfaceColor(theme.colorScheme)
                    : null,
                side: BorderSide(
                  color: selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ShioriShape.control),
                ),
              ),
              child: stacked
                  ? Row(
                      children: [
                        sample,
                        const SizedBox(width: ShioriSpace.medium),
                        Expanded(child: label),
                        if (selected) check,
                      ],
                    )
                  : Column(
                      children: [
                        sample,
                        const SizedBox(height: ShioriSpace.small),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: ShioriSpace.tight,
                          children: [if (selected) check, label],
                        ),
                      ],
                    ),
            ),
          );
        }

        if (stacked) {
          return Column(
            spacing: ShioriSpace.small,
            children: [for (final mode in AppThemeMode.values) option(mode)],
          );
        }
        return Row(
          spacing: ShioriSpace.small,
          children: [
            for (final mode in AppThemeMode.values)
              Expanded(child: option(mode)),
          ],
        );
      },
    );
  }
}

class _ShelfSample extends CustomPainter {
  const _ShelfSample(this.mode, this.accent);
  final AppThemeMode mode;
  final AppAccent accent;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // Use the same shelf proportions in both the thumbnail and large-type row.
    canvas.scale(size.height / 58);
    final width = size.width * 58 / size.height;
    void shelf(Brightness brightness) {
      final palette = brightness == Brightness.light
          ? ShioriPalette.light
          : ShioriPalette.dark;
      final mark = accentMarkColor(accent, brightness);
      final paint = Paint();
      canvas.drawRect(
        Offset.zero & Size(width, 58),
        paint..color = palette.surfaceSubtle,
      );
      void bar(double x, double y, double w, double h, Color color) =>
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, w, h),
              const Radius.circular(2),
            ),
            paint..color = color,
          );
      final gutter = width * .12, gap = width * .055;
      final coverWidth = ((width - gutter * 2 - gap * 2) / 3).clamp(8.0, 20.0);
      bar(gutter, 9, width * .31, 3, palette.secondary);
      for (var i = 0; i < 3; i++) {
        final x = gutter + i * (coverWidth + gap);
        final height = coverWidth * 1.5;
        bar(
          x,
          49 - height,
          coverWidth,
          height,
          Color.lerp(palette.surfaceSubtle, mark, [.88, .38, .62][i])!,
        );
        bar(
          x + coverWidth * .28,
          49 - height * .72,
          coverWidth * .47,
          1.6,
          palette.surface.withValues(alpha: .75),
        );
        bar(
          x + 2,
          49 - height + 3,
          1.2,
          height - 6,
          palette.surface.withValues(alpha: .35),
        );
      }
    }

    shelf(mode == AppThemeMode.dark ? Brightness.dark : Brightness.light);
    if (mode == AppThemeMode.system) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(width / 2, 0, width / 2, 58));
      shelf(Brightness.dark);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShelfSample old) =>
      old.mode != mode || old.accent != accent;
}

/// A dialog in wide windows, a sheet in compact ones. Either way
/// it opens above the current page and leaves it as it was.
Future<void> showAppAppearance(
  BuildContext context,
  AppController controller,
) => showShioriPanel<void>(
  context,
  builder: (context) => Padding(
    padding: EdgeInsets.only(
      top: ShioriPanelScope.isSheet(context) ? 0 : ShioriSpace.page,
    ),
    child: _AppearancePanel(
      controller: controller,
      onClose: ShioriPanelScope.isSheet(context)
          ? null
          : () => Navigator.pop(context),
    ),
  ),
);

class _AppearancePanel extends StatefulWidget {
  const _AppearancePanel({required this.controller, this.onClose});
  final AppController controller;

  /// Set in a dialog, which has no drag handle to close it by.
  final VoidCallback? onClose;
  @override
  State<_AppearancePanel> createState() => _AppearancePanelState();
}

class _AppearancePanelState extends State<_AppearancePanel> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(changed);
  }

  void changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context), controller = widget.controller;
    final theme = Theme.of(context);
    // The panel host already applies safe-area insets.
    return SingleChildScrollView(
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
          Text(l.appAppearance, style: theme.textTheme.titleLarge),
          const SizedBox(height: ShioriSpace.item),
          ShioriSegmentedControl(
            labels: [
              for (final mode in AppThemeMode.values) _modeLabel(l, mode),
            ],
            selectedIndex: controller.settings.themeMode.index,
            onChanged: (index) =>
                controller.setAppearance(AppThemeMode.values[index]),
            textStyle: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: ShioriSpace.page),
          Text(l.appAccentTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: ShioriSpace.medium),
          _AccentChoices(
            selected: controller.settings.accent,
            onSelect: controller.setAccent,
          ),
          const SizedBox(height: ShioriSpace.item),
          Text(l.appAppearanceDescription, style: theme.textTheme.bodySmall),
          if (controller.settingsFailure != null)
            TextButton(
              onPressed: controller.retrySettings,
              child: Text(l.retryAction),
            ),
          if (widget.onClose case final close?) ...[
            const SizedBox(height: ShioriSpace.item),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: close,
                child: Text(MaterialLocalizations.of(context).closeButtonLabel),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AccentChoices extends StatelessWidget {
  const _AccentChoices({required this.selected, required this.onSelect});

  final AppAccent selected;
  final ValueChanged<AppAccent> onSelect;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context), colors = theme.colorScheme;
    Widget option(AppAccent accent) {
      final active = accent == selected;
      final color = accentMarkColor(accent, theme.brightness);
      return TextButton(
        key: ValueKey(accent),
        onPressed: () => onSelect(accent),
        style: TextButton.styleFrom(
          foregroundColor: colors.onSurface,
          visualDensity: VisualDensity.standard,
          minimumSize: const Size(0, kMinInteractiveDimension),
          padding: const EdgeInsets.symmetric(vertical: ShioriSpace.tight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShioriShape.control),
          ),
        ),
        child: Semantics(
          selected: active,
          inMutuallyExclusiveGroup: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 46,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: active ? colors.primary : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                  child: active
                      ? Icon(
                          Icons.check_rounded,
                          size: 21,
                          color: theme.onAccentMark,
                        )
                      : null,
                ),
              ),
              const SizedBox(height: ShioriSpace.tight),
              Text(
                _accentLabel(l, accent),
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  color: active ? colors.onSurface : colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    const gap = ShioriSpace.small;
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    var longest = 0.0;
    for (final accent in AppAccent.values) {
      painter.text = TextSpan(
        text: _accentLabel(l, accent),
        style: theme.textTheme.labelLarge,
      );
      painter.layout();
      if (painter.width > longest) longest = painter.width;
    }
    painter.dispose();
    final minWidth = (longest.ceilToDouble() + ShioriSpace.tight).clamp(
      kMinInteractiveDimension,
      double.infinity,
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final columns = bounds.maxWidth >= 4 * minWidth + 3 * gap
            ? 4
            : bounds.maxWidth >= 2 * minWidth + gap
            ? 2
            : 1;
        return Column(
          spacing: gap,
          children: [
            for (var i = 0; i < AppAccent.values.length; i += columns)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: gap,
                  children: [
                    for (final accent in AppAccent.values.skip(i).take(columns))
                      Expanded(child: option(accent)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
