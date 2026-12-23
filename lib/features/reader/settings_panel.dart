import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/capabilities.dart';
import 'reader_panel.dart';
import 'reader_margin.dart';
import 'reader_preferences.dart';
import 'reader_theme.dart';

/// Opens the typography panel as a sheet over a lightly dimmed page, so paper
/// and type changes stay readable, and flushes the edits when it closes.
Future<void> showReaderSettings(
  BuildContext context,
  ReaderPreferences preferences, {
  bool txt = false,
}) async {
  await showReaderPanel<void>(
    context,
    barrierColor: ReaderSettingsPanel.barrierColor,
    // The panel owns the handle so it follows live reading-theme changes.
    owned: true,
    builder: (sheet) => ReaderSettingsPanel(
      preferences: preferences,
      txt: txt,
      onDone: () => Navigator.of(sheet).pop(),
      sheet: ShioriPanelScope.isSheet(sheet),
    ),
  );
  await preferences.flush();
}

/// Reading colours and typography. Placement agnostic: [sheet] adds the drag
/// handle, rounded top and lift a modal host needs; a docked host omits them.
class ReaderSettingsPanel extends StatefulWidget {
  static final barrierColor = Colors.black.withValues(alpha: .18);

  const ReaderSettingsPanel({
    super.key,
    required this.preferences,
    this.onDone,
    this.sheet = false,
    this.txt = false,
  });
  final ReaderPreferences preferences;

  /// Close control for a docked host; a sheet closes by drag or outside tap.
  final VoidCallback? onDone;
  final bool sheet;
  final bool txt;

  @override
  State<ReaderSettingsPanel> createState() => _ReaderSettingsPanelState();
}

class _ReaderSettingsPanelState extends State<ReaderSettingsPanel> {
  /// Settings before the last reset, offered back while nothing else changed.
  ReaderSettings? _beforeReset, _afterReset;

  ReaderPreferences get _preferences => widget.preferences;

  ReaderSettings _defaults(ReaderSettings s) =>
      ReaderSettings(controlsHintSeen: s.controlsHintSeen);

  void _reset(ReaderSettings s) {
    _preferences.update(_defaults(s));
    setState(() {
      _beforeReset = s;
      _afterReset = _preferences.value;
    });
  }

  void _undoReset() {
    final before = _beforeReset;
    setState(() => _beforeReset = _afterReset = null);
    if (before != null) _preferences.update(before);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _preferences,
    builder: (context, _) => Theme(
      data: readerTheme(
        _preferences.value,
        MediaQuery.platformBrightnessOf(context),
        accent: appAccentOf(context),
      ),
      child: Builder(builder: _panel),
    ),
  );

  Widget _panel(BuildContext context) {
    final s = _preferences.value;
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Any later edit retires the undo for good, even one that lands back
    // on the defaults.
    if (_afterReset != null && s != _afterReset) {
      _beforeReset = _afterReset = null;
    }
    final canUndo = _beforeReset != null;
    final isDefault = s == _defaults(s).copyWith(mode: s.mode);

    final header = Column(
      children: [
        if (widget.sheet)
          Container(
            width: ShioriSpace.section,
            height: ShioriSpace.tight,
            margin: const EdgeInsets.only(top: ShioriSpace.medium),
            decoration: BoxDecoration(
              color: theme.bottomSheetTheme.dragHandleColor,
              borderRadius: BorderRadius.circular(ShioriShape.indicator),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            ShioriSpace.page,
            widget.sheet ? ShioriSpace.tight : ShioriSpace.small,
            ShioriSpace.small,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      flex: 3,
                      child: Text(
                        l.readerSettings,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    Flexible(
                      flex: 2,
                      child: TextButton(
                        key: const ValueKey('reader-settings-reset'),
                        style: TextButton.styleFrom(
                          foregroundColor: canUndo
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                          padding: const EdgeInsets.symmetric(
                            horizontal: ShioriSpace.medium,
                          ),
                        ),
                        onPressed: canUndo
                            ? _undoReset
                            : isDefault
                            ? null
                            : () => _reset(s),
                        child: Text(
                          canUndo ? l.readerUndo : l.readerReset,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.onDone != null && !widget.sheet)
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: widget.onDone,
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
        ),
      ],
    );

    final body = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        ShioriSpace.page,
        ShioriSpace.small,
        ShioriSpace.page,
        ShioriSpace.medium,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_preferences.failure != null) ...[
            _FailureBanner(
              message: l.readerSettingsFailure,
              action: l.retryAction,
              onRetry: _preferences.retry,
            ),
            const SizedBox(height: ShioriSpace.medium),
          ],
          _Appearance(settings: s, onChanged: _preferences.update),
          Divider(
            height: ShioriSpace.medium * 2,
            color: scheme.outlineVariant.withValues(alpha: .45),
          ),
          _Typography(
            settings: s,
            onChanged: _preferences.update,
            txt: widget.txt,
          ),
        ],
      ),
    );

    final size = MediaQuery.sizeOf(context);
    return Material(
      // Night paper sits a step below the dark surface, so the panel lifts
      // off the page by tone where a shadow would not show.
      color: theme.brightness == Brightness.dark
          ? scheme.surface
          : theme.scaffoldBackgroundColor,
      elevation: widget.sheet ? 8 : 0,
      shadowColor: Colors.black.withValues(alpha: .3),
      borderRadius: widget.sheet
          ? const BorderRadius.vertical(top: Radius.circular(ShioriShape.sheet))
          : null,
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        child: ConstrainedBox(
          // A sheet sizes to its content but leaves the page mostly in view.
          constraints: BoxConstraints(
            maxHeight: widget.sheet ? size.height * .72 : double.infinity,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              Flexible(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paper swatches plus the follow-system switch.
///
/// A swatch picks the look to show now. Following the system survives the
/// pick when the system already shows that brightness, so choosing a day
/// paper while the system is light keeps night switching automatic.
class _Appearance extends StatelessWidget {
  const _Appearance({required this.settings, required this.onChanged});
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = settings;
    final systemDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final following = s.themeMode == ReaderThemeMode.system;
    final dark = switch (s.themeMode) {
      ReaderThemeMode.system => systemDark,
      ReaderThemeMode.light => false,
      ReaderThemeMode.dark => true,
    };
    ReaderSettings day(ReaderPaper paper) => s.copyWith(
      paper: paper,
      themeMode: following && !systemDark
          ? ReaderThemeMode.system
          : ReaderThemeMode.light,
    );
    final swatches = [
      _PaperSwatch(
        label: l.readerPaper,
        paper: ShioriReaderPaper.paper,
        ink: ShioriPalette.light.ink,
        selected: !dark && s.paper == ReaderPaper.paper,
        onTap: () => onChanged(day(ReaderPaper.paper)),
      ),
      _PaperSwatch(
        label: l.readerWarm,
        paper: ShioriReaderPaper.warm,
        ink: ShioriPalette.light.ink,
        selected: !dark && s.paper == ReaderPaper.warm,
        onTap: () => onChanged(day(ReaderPaper.warm)),
      ),
      _PaperSwatch(
        label: l.readerNight,
        paper: ShioriReaderPaper.night,
        ink: ShioriPalette.dark.ink,
        selected: dark,
        onTap: () => onChanged(
          s.copyWith(
            themeMode: following && systemDark
                ? ReaderThemeMode.system
                : ReaderThemeMode.dark,
          ),
        ),
      ),
    ];
    final theme = Theme.of(context);
    void follow(bool on) => onChanged(
      s.copyWith(
        themeMode: on
            ? ReaderThemeMode.system
            : dark
            ? ReaderThemeMode.dark
            : ReaderThemeMode.light,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          label: l.readerColors,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, swatch) in swatches.indexed) ...[
                  if (index > 0) const SizedBox(width: ShioriSpace.small),
                  Expanded(child: swatch),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: ShioriSpace.small),
        MergeSemantics(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => follow(!following),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kMinInteractiveDimension,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.readerFollowSystem,
                          style: theme.textTheme.bodyMedium,
                        ),
                        Text(
                          l.readerFollowSystemHint,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: ShioriSpace.medium),
                  Switch.adaptive(
                    key: const ValueKey('reader-follow-system'),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    activeTrackColor: theme.brightness == Brightness.light
                        ? theme.accentMark
                        : null,
                    value: following,
                    onChanged: follow,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A miniature page in its own paper and ink.
class _PaperSwatch extends StatelessWidget {
  const _PaperSwatch({
    required this.label,
    required this.paper,
    required this.ink,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final Color paper, ink;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(ShioriShape.control);
    final duration = ShioriMotion.of(context, ShioriMotion.feedback);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: duration,
        decoration: BoxDecoration(color: paper, borderRadius: radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: selected ? scheme.primary : Color.lerp(paper, ink, .16)!,
            width: selected ? 2 : 1,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            hoverColor: ink.withValues(alpha: .04),
            highlightColor: ink.withValues(alpha: .08),
            focusColor: ink.withValues(alpha: .08),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ShioriSpace.small,
                    vertical: ShioriSpace.medium / 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Aa',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: ink,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: ink.withValues(alpha: .72),
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                PositionedDirectional(
                  top: 6,
                  end: 6,
                  child: AnimatedOpacity(
                    duration: duration,
                    opacity: selected ? 1 : 0,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: theme.accentMark,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check,
                        size: 12,
                        color: theme.onAccentMark,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The slider and segmented choices use the whole line. Steppers share a
/// trailing column wide enough for every margin tier.
class _Typography extends StatelessWidget {
  const _Typography({
    required this.settings,
    required this.onChanged,
    this.txt = false,
  });
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;
  final bool txt;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final s = settings;

    /// The next value one [delta] away, or null at the range limit.
    VoidCallback? step(
      double value,
      double delta,
      double min,
      double max,
      ReaderSettings Function(double) change,
    ) {
      final next = double.parse(
        (value + delta).clamp(min, max).toStringAsFixed(1),
      );
      return next == value ? null : () => onChanged(change(next));
    }

    ReaderSettings font(double v) => s.copyWith(fontSize: v);
    ReaderSettings line(double v) => s.copyWith(lineHeight: v);
    ReaderSettings paragraph(double v) => s.copyWith(paragraphSpacing: v);
    final marginTier = readerMarginTier(s.horizontalPadding);
    final marginLabels = [
      l.readerMarginVeryNarrow,
      l.readerMarginNarrow,
      l.readerMarginMedium,
      l.readerMarginWide,
      l.readerMarginVeryWide,
    ];
    ReaderSettings marginAt(int tier) =>
        s.copyWith(horizontalPadding: readerMarginValues[tier]);

    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    var valueWidth = ShioriSpace.section * 2;
    for (final label in marginLabels) {
      painter
        ..text = TextSpan(text: label, style: theme.textTheme.labelLarge)
        ..layout();
      valueWidth = math.max(
        valueWidth,
        painter.width.ceilToDouble() + ShioriSpace.item,
      );
    }
    painter.dispose();
    final stepperWidth = 2 * _buttonSize(context) + valueWidth;

    Widget row(String label, Widget control) => LayoutBuilder(
      builder: (context, bounds) {
        final caption = Text(label, style: theme.textTheme.bodyMedium);
        if (bounds.maxWidth - stepperWidth < 2 * kMinInteractiveDimension) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              caption,
              const SizedBox(height: ShioriSpace.tight),
              control,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: caption),
            const SizedBox(width: ShioriSpace.medium),
            SizedBox(width: stepperWidth, child: control),
          ],
        );
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l.readerFontSize, style: theme.textTheme.bodyMedium),
            ),
            Text(
              s.fontSize.toStringAsFixed(0),
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        _FontSize(
          label: l.readerFontSize,
          value: s.fontSize,
          onChanged: (v) => onChanged(font(v)),
          onDecrease: step(s.fontSize, -1, 14, 32, font),
          onIncrease: step(s.fontSize, 1, 14, 32, font),
        ),
        row(
          l.readerLineHeight,
          _Stepper(
            label: l.readerLineHeight,
            value: s.lineHeight.toStringAsFixed(1),
            onDecrease: step(s.lineHeight, -.1, 1.2, 2.4, line),
            onIncrease: step(s.lineHeight, .1, 1.2, 2.4, line),
          ),
        ),
        row(
          l.readerParagraphSpacing,
          _Stepper(
            label: l.readerParagraphSpacing,
            value: s.paragraphSpacing.toStringAsFixed(0),
            onDecrease: step(s.paragraphSpacing, -2, 0, 32, paragraph),
            onIncrease: step(s.paragraphSpacing, 2, 0, 32, paragraph),
          ),
        ),
        row(
          l.readerHorizontalPadding,
          _Stepper(
            label: l.readerHorizontalPadding,
            value: marginLabels[marginTier],
            wrapLabel: true,
            onDecrease: marginTier > 0
                ? () => onChanged(marginAt(marginTier - 1))
                : null,
            onIncrease: marginTier < readerMarginValues.length - 1
                ? () => onChanged(marginAt(marginTier + 1))
                : null,
          ),
        ),
        if (txt) ...[
          const SizedBox(height: ShioriSpace.small),
          Text(l.readerTxtBlankLines, style: theme.textTheme.bodyMedium),
          const SizedBox(height: ShioriSpace.small),
          _Segmented<TxtBlankLineMode>(
            selected: s.txtBlankLines,
            options: [
              (TxtBlankLineMode.merge, l.readerTxtBlankLinesMerge),
              (TxtBlankLineMode.preserve, l.readerTxtBlankLinesPreserve),
            ],
            onSelect: (value) => onChanged(s.copyWith(txtBlankLines: value)),
          ),
        ],
        Divider(
          height: ShioriSpace.medium * 2,
          color: theme.colorScheme.outlineVariant.withValues(alpha: .45),
        ),
        Text(l.readerPageTurn, style: theme.textTheme.bodyMedium),
        const SizedBox(height: ShioriSpace.small),
        _Segmented<PageTurnStyle>(
          selected: s.pageTurn,
          options: [
            for (final style in PageTurnStyle.values)
              (
                style,
                switch (style) {
                  PageTurnStyle.curl => l.readerPageTurnCurl,
                  PageTurnStyle.cover => l.readerPageTurnCover,
                  PageTurnStyle.slide => l.readerPageTurnSlide,
                  PageTurnStyle.none => l.readerPageTurnNone,
                },
              ),
          ],
          onSelect: (style) => onChanged(s.copyWith(pageTurn: style)),
        ),
      ],
    );
  }
}

/// Shared recessed track behind steppers and segmented controls.
BoxDecoration _track(BuildContext context) => BoxDecoration(
  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .05),
  borderRadius: BorderRadius.circular(ShioriShape.control),
);

const _controlHeight = 40.0;

double _buttonSize(BuildContext context) =>
    ShioriCapabilities.of(context).touchFirst
    ? kMinInteractiveDimension
    : _controlHeight;

/// Font size: a slider for large jumps, small and large "A" for single steps.
class _FontSize extends StatelessWidget {
  const _FontSize({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.onDecrease,
    required this.onIncrease,
  });
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback? onDecrease, onIncrease;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final glyph = theme.textTheme.labelLarge?.copyWith(height: 1);
    return SizedBox(
      height: _buttonSize(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _RepeatButton(
            label: l.readerDecrease(label),
            onStep: onDecrease,
            child: Text('A', style: glyph?.copyWith(fontSize: 13)),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                activeTrackColor: theme.accentMark,
                inactiveTrackColor: scheme.onSurface.withValues(alpha: .1),
                thumbColor: theme.accentThumb,
                overlayColor: scheme.primary.withValues(alpha: .12),
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 8,
                  elevation: 0,
                  pressedElevation: 0,
                ),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                tickMarkShape: SliderTickMarkShape.noTickMark,
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: Slider(
                value: value.clamp(14, 32),
                min: 14,
                max: 32,
                divisions: 18,
                semanticFormatterCallback: (v) => v.toStringAsFixed(0),
                onChanged: (v) {
                  if (v.roundToDouble() != value) onChanged(v.roundToDouble());
                },
              ),
            ),
          ),
          _RepeatButton(
            label: l.readerIncrease(label),
            onStep: onIncrease,
            child: Text('A', style: glyph?.copyWith(fontSize: 19)),
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onDecrease,
    required this.onIncrease,
    this.wrapLabel = false,
  });
  final String label, value;
  final VoidCallback? onDecrease, onIncrease;
  final bool wrapLabel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Stack(
      children: [
        Positioned.fill(
          top: ShioriSpace.tight,
          bottom: ShioriSpace.tight,
          child: DecoratedBox(decoration: _track(context)),
        ),
        Row(
          children: [
            _RepeatButton(
              label: l.readerDecrease(label),
              onStep: onDecrease,
              child: const Icon(Icons.remove, size: 18),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ShioriSpace.tight,
                  vertical: ShioriSpace.tight,
                ),
                child: Text(
                  value,
                  maxLines: wrapLabel ? null : 1,
                  overflow: wrapLabel
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style:
                      (wrapLabel
                              ? theme.textTheme.bodyMedium?.copyWith(
                                  height: 1.3,
                                  fontWeight: FontWeight.w600,
                                )
                              : theme.textTheme.titleSmall)
                          ?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                ),
              ),
            ),
            _RepeatButton(
              label: l.readerIncrease(label),
              onStep: onIncrease,
              child: const Icon(Icons.add, size: 18),
            ),
          ],
        ),
      ],
    );
  }
}

/// Steps once per tap and repeats while held. Labelled through semantics
/// rather than a tooltip, whose own long press would claim the hold.
class _RepeatButton extends StatefulWidget {
  const _RepeatButton({
    required this.label,
    required this.onStep,
    required this.child,
  });
  final String label;
  final VoidCallback? onStep;
  final Widget child;

  @override
  State<_RepeatButton> createState() => _RepeatButtonState();
}

class _RepeatButtonState extends State<_RepeatButton> {
  Timer? _repeat;

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
  }

  @override
  void didUpdateWidget(_RepeatButton old) {
    super.didUpdateWidget(old);
    if (widget.onStep == null) _stop();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onStep != null;
    final size = _buttonSize(context);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onStep,
      child: GestureDetector(
        onLongPressStart: enabled
            ? (_) {
                widget.onStep?.call();
                _repeat = Timer.periodic(
                  const Duration(milliseconds: 90),
                  (_) => widget.onStep?.call(),
                );
              }
            : null,
        onLongPressEnd: (_) => _stop(),
        onLongPressCancel: _stop,
        child: IconButton(
          onPressed: widget.onStep,
          style: IconButton.styleFrom(
            minimumSize: Size.square(size),
            fixedSize: Size.square(size),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ShioriShape.control),
            ),
          ),
          icon: widget.child,
        ),
      ),
    );
  }
}

/// Equal-width choices on a recessed track; the chosen one is raised.
class _Segmented<T> extends StatelessWidget {
  const _Segmented({
    required this.options,
    required this.selected,
    required this.onSelect,
  });
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final duration = ShioriMotion.of(context, ShioriMotion.feedback);
    const inset = 3.0;
    final raised = theme.brightness == Brightness.dark
        ? Color.lerp(scheme.surface, scheme.onSurface, .14)!
        : scheme.primaryContainer;
    final radius = BorderRadius.circular(ShioriShape.control - inset);
    return Container(
      padding: const EdgeInsets.all(inset),
      decoration: _track(context),
      child: Row(
        children: [
          for (final (value, label) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == selected,
                inMutuallyExclusiveGroup: true,
                child: AnimatedContainer(
                  duration: duration,
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    color: value == selected
                        ? raised
                        : raised.withValues(alpha: 0),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: value == selected ? .08 : 0,
                        ),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    borderRadius: radius,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: value == selected ? null : () => onSelect(value),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: ShioriCapabilities.of(context).touchFirst
                              ? kMinInteractiveDimension
                              : _controlHeight - 2 * inset,
                        ),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: ShioriSpace.tight,
                              vertical: ShioriSpace.tight,
                            ),
                            child: AnimatedDefaultTextStyle(
                              duration: duration,
                              style: theme.textTheme.bodyMedium!.copyWith(
                                height: 1.3,
                                color: value == selected
                                    ? scheme.onSurface
                                    : scheme.onSurfaceVariant,
                                fontWeight: value == selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                              child: Text(label, textAlign: TextAlign.center),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FailureBanner extends StatelessWidget {
  const _FailureBanner({
    required this.message,
    required this.action,
    required this.onRetry,
  });
  final String message, action;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        ShioriSpace.medium,
        ShioriSpace.tight,
        ShioriSpace.tight,
        ShioriSpace.tight,
      ),
      decoration: BoxDecoration(
        color: scheme.error.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(ShioriShape.control),
      ),
      child: Row(
        children: [
          Icon(Icons.sync_problem, size: 18, color: scheme.error),
          const SizedBox(width: ShioriSpace.small),
          Expanded(child: Text(message, style: theme.textTheme.bodySmall)),
          TextButton(onPressed: onRetry, child: Text(action)),
        ],
      ),
    );
  }
}
