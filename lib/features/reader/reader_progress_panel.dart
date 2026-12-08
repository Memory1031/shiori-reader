import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'reader_panel.dart';
import 'reading_progress_format.dart';

/// Chapter scrubber with book progress and chapter stepping. Placement
/// agnostic: [onDone] closes whichever host shows it (sheet or side panel) and
/// hands it the chapter step to apply.
class ReaderProgressPanel extends StatefulWidget {
  const ReaderProgressPanel({
    super.key,
    required this.chapterTitle,
    required this.chapterFraction,
    required this.anchorFraction,
    required this.onSeek,
    required this.onDone,
    this.bookFractionAt,
    this.onPreviousChapter,
    this.onNextChapter,
    this.showChapterStepper = true,
    this.enabled = true,
    this.scopeLabel,
  });
  final String chapterTitle;

  /// Visible extent of the page shown on the scrubber.
  final double chapterFraction;

  /// Resume anchor (page start) used for the book figure until scrubbing.
  final double anchorFraction;

  /// Book fraction for a chapter fraction; null when unknown.
  final double? Function(double chapterFraction)? bookFractionAt;
  final ValueChanged<double> onSeek;
  final ReaderPanelDone onDone;
  final VoidCallback? onPreviousChapter, onNextChapter;
  final bool showChapterStepper;
  final bool enabled;
  final String? scopeLabel;

  @override
  State<ReaderProgressPanel> createState() => _ReaderProgressPanelState();
}

class _ReaderProgressPanelState extends State<ReaderProgressPanel> {
  static const _thumbRadius = 7.5;
  static const _thumbHalo = 2.0;

  late double _fraction = widget.chapterFraction.clamp(0.0, 1.0);
  late double _bookBasis = widget.anchorFraction.clamp(0.0, 1.0);
  bool _scrubbing = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final isSheet = ShioriPanelScope.isSheet(context);
    final panelBase = dark && !isSheet
        ? scheme.surface
        : theme.scaffoldBackgroundColor;
    final book = widget.bookFractionAt?.call(_bookBasis);

    void step(VoidCallback? action) {
      if (action != null) widget.onDone(action);
    }

    final header = Padding(
      padding: EdgeInsets.fromLTRB(
        ShioriSpace.page,
        isSheet ? 0 : ShioriSpace.small,
        isSheet ? ShioriSpace.page : ShioriSpace.small,
        isSheet ? 0 : ShioriSpace.small,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l.readerReadingProgress,
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (!isSheet)
            IconButton(
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => widget.onDone(),
              icon: const Icon(Icons.close),
            ),
        ],
      ),
    );

    const tabular = [FontFeature.tabularFigures()];
    final chapterPercentColor = _scrubbing
        ? scheme.primary
        : scheme.onSurfaceVariant;
    final disabledThumb = Color.lerp(panelBase, scheme.onSurfaceVariant, .45)!;

    final body = Padding(
      padding: const EdgeInsets.fromLTRB(
        ShioriSpace.page,
        ShioriSpace.item,
        ShioriSpace.page,
        ShioriSpace.page,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (book != null) ...[
            _BookProgressCard(
              label: l.readerBookProgress,
              fraction: book.clamp(0.0, 1.0),
              panelBase: panelBase,
            ),
            const SizedBox(height: ShioriSpace.page),
          ],
          if (widget.enabled && widget.scopeLabel != null) ...[
            Text(widget.scopeLabel!, style: theme.textTheme.bodySmall),
            const SizedBox(height: ShioriSpace.tight),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Tooltip(
                  message: widget.chapterTitle,
                  child: Text(
                    widget.chapterTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ),
              if (widget.enabled) ...[
                const SizedBox(width: ShioriSpace.medium),
                Text(
                  '${formatReadingPercent(_fraction)}%',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: chapterPercentColor,
                    fontFeatures: tabular,
                  ),
                ),
              ],
            ],
          ),
          if (!widget.enabled && widget.scopeLabel != null) ...[
            const SizedBox(height: ShioriSpace.tight),
            Text(widget.scopeLabel!, style: theme.textTheme.bodySmall),
          ],
          SizedBox(
            height: 48,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                trackShape: const _FlushSliderTrackShape(
                  horizontalInset: _thumbRadius + _thumbHalo,
                ),
                activeTrackColor: scheme.primary,
                inactiveTrackColor: scheme.onSurface.withValues(alpha: .1),
                disabledActiveTrackColor: scheme.onSurface.withValues(
                  alpha: .16,
                ),
                disabledInactiveTrackColor: scheme.onSurface.withValues(
                  alpha: .07,
                ),
                thumbColor: scheme.primary,
                disabledThumbColor: disabledThumb,
                overlayColor: scheme.primary.withValues(alpha: .12),
                thumbShape: _PaperSliderThumbShape(
                  radius: _thumbRadius,
                  haloWidth: _thumbHalo,
                  haloColor: panelBase,
                ),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                tickMarkShape: SliderTickMarkShape.noTickMark,
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: Slider(
                value: _fraction,
                padding: EdgeInsets.zero,
                onChangeStart: !widget.enabled
                    ? null
                    : (_) => setState(() => _scrubbing = true),
                onChanged: !widget.enabled
                    ? null
                    : (v) => setState(() {
                        _fraction = v;
                        _bookBasis = v;
                      }),
                onChangeEnd: !widget.enabled
                    ? null
                    : (v) {
                        if (_scrubbing) setState(() => _scrubbing = false);
                        widget.onSeek(v);
                      },
              ),
            ),
          ),
          if (widget.showChapterStepper) ...[
            const SizedBox(height: ShioriSpace.tight),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _ChapterStepButton(
                      label: l.previousChapter,
                      leadingIcon: Icons.chevron_left,
                      onPressed: widget.onPreviousChapter == null
                          ? null
                          : () => step(widget.onPreviousChapter),
                    ),
                  ),
                  const SizedBox(width: ShioriSpace.small),
                  Expanded(
                    child: _ChapterStepButton(
                      label: l.nextChapter,
                      trailingIcon: Icons.chevron_right,
                      onPressed: widget.onNextChapter == null
                          ? null
                          : () => step(widget.onNextChapter),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (!isSheet)
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: .45),
            ),
          body,
        ],
      ),
    );
  }
}

class _BookProgressCard extends StatelessWidget {
  const _BookProgressCard({
    required this.label,
    required this.fraction,
    required this.panelBase,
  });

  final String label;
  final double fraction;
  final Color panelBase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    // Blend the accent wash over the surface tone so paper, warm, and night
    // themes each keep a gentle step of elevation without looking stark.
    final base = dark ? scheme.surface : panelBase;
    final background = Color.alphaBlend(
      scheme.primary.withValues(alpha: dark ? .08 : .06),
      base,
    );

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ShioriSpace.item,
        vertical: ShioriSpace.medium,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(ShioriShape.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
              const SizedBox(width: ShioriSpace.small),
              Text(
                '${formatReadingPercent(fraction)}%',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: ShioriSpace.small),
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(ShioriShape.indicator),
              child: SizedBox(
                height: 3,
                child: LinearProgressIndicator(
                  value: fraction,
                  backgroundColor: scheme.onSurface.withValues(alpha: .08),
                  valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChapterStepButton extends StatelessWidget {
  const _ChapterStepButton({
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? leadingIcon;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = onPressed != null;

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(
          horizontal: ShioriSpace.small,
          vertical: ShioriSpace.small,
        ),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: enabled ? .85 : .35),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (leadingIcon != null) ...[
            Icon(leadingIcon, size: 18),
            const SizedBox(width: ShioriSpace.tight / 2),
          ],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                color: enabled
                    ? scheme.onSurface
                    : scheme.onSurface.withValues(alpha: .38),
              ),
            ),
          ),
          if (trailingIcon != null) ...[
            const SizedBox(width: ShioriSpace.tight / 2),
            Icon(trailingIcon, size: 18),
          ],
        ],
      ),
    );
  }
}

/// Aligns the slider track so the thumb rests flush against the content edges.
class _FlushSliderTrackShape extends RoundedRectSliderTrackShape {
  const _FlushSliderTrackShape({required this.horizontalInset});

  final double horizontalInset;

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final trackHeight = sliderTheme.trackHeight ?? 4;
    final trackLeft = offset.dx + horizontalInset;
    final trackTop = offset.dy + (parentBox.size.height - trackHeight) / 2;
    final trackWidth = (parentBox.size.width - horizontalInset * 2).clamp(
      0.0,
      double.infinity,
    );
    return Rect.fromLTWH(trackLeft, trackTop, trackWidth, trackHeight);
  }
}

/// Crisp, shadow-free thumb framed by a paper-colored halo so it separates
/// cleanly from the track on paper, warm, and night themes without a dark ring.
class _PaperSliderThumbShape extends SliderComponentShape {
  const _PaperSliderThumbShape({
    required this.radius,
    required this.haloWidth,
    required this.haloColor,
  });

  final double radius;
  final double haloWidth;
  final Color haloColor;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      Size.fromRadius(radius + haloWidth);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    final color = ColorTween(
      begin: sliderTheme.disabledThumbColor,
      end: sliderTheme.thumbColor,
    ).evaluate(enableAnimation)!;

    canvas.drawCircle(center, radius + haloWidth, Paint()..color = haloColor);
    canvas.drawCircle(center, radius, Paint()..color = color);
  }
}
