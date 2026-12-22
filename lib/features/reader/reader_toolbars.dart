import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/capabilities.dart';
import '../../shared/widgets/desktop_content_frame.dart';
import '../../shared/widgets/shiori_menu.dart';
import 'reader_chrome.dart';
import 'reader_commands.dart';

double readerLabelWidth(BuildContext context, String label, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// Title row with back / return and the overflow menu. Placement agnostic:
/// it fills whatever box its host gives it.
class ReaderTopBar extends StatelessWidget {
  const ReaderTopBar({
    super.key,
    required this.title,
    required this.onLeave,
    required this.menu,
    required this.onMenu,
    this.disabledCommands = const {},
    this.returnToOrigin = false,
    this.returnToOriginIcon,
    this.showSearch = false,
    this.onSearch,
    this.bookmarked = false,
    this.onToggleBookmark,
  });
  final String title;
  final Set<ReaderCommand> disabledCommands;
  final bool showSearch;
  final VoidCallback? onSearch, onToggleBookmark;
  final bool bookmarked;
  final VoidCallback onLeave;

  /// A linked (auxiliary) reader returns to its origin instead of going back.
  final bool returnToOrigin;
  final IconData? returnToOriginIcon;
  final List<(ReaderCommand, String)> menu;
  final ValueChanged<ReaderCommand> onMenu;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hasMenu = menu.any((item) => !disabledCommands.contains(item.$1));
    return Row(
      children: [
        if (returnToOriginIcon case final icon?)
          IconButton(
            tooltip: l.readerLinkReturn,
            onPressed: onLeave,
            icon: Icon(icon),
          )
        else if (returnToOrigin)
          TextButton(onPressed: onLeave, child: Text(l.readerLinkReturn))
        else
          BackButton(onPressed: onLeave),
        Expanded(
          child: Tooltip(
            message: title,
            child: Text(
              title,
              key: const ValueKey('reader-chapter-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ),
        if (onToggleBookmark != null)
          IconButton(
            key: const ValueKey('reader-bookmark-toggle'),
            tooltip: bookmarked ? l.readerBookmarkRemove : l.readerBookmarkAdd,
            onPressed: onToggleBookmark,
            isSelected: bookmarked,
            icon: const Icon(Icons.bookmark_border_rounded),
            selectedIcon: Icon(
              Icons.bookmark_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        if (showSearch)
          IconButton(
            key: const ValueKey('reader-search-open'),
            tooltip: l.readerSearchBook,
            onPressed: onSearch,
            icon: const Icon(Icons.search),
          ),
        if (hasMenu)
          PopupMenuButton<ReaderCommand>(
            tooltip: l.moreActions,
            icon: const Icon(Icons.more_horiz),
            onSelected: onMenu,
            itemBuilder: (_) => [
              for (final (index, (action, label)) in menu.indexed) ...[
                if (index > 0 &&
                    _menuGroup(menu[index - 1].$1) != _menuGroup(action))
                  const PopupMenuDivider(height: ShioriSpace.small),
                ShioriMenuItem(
                  icon: _menuIcon(action),
                  value: action,
                  label: label,
                  enabled: !disabledCommands.contains(action),
                  disabledReason: action == ReaderCommand.toggleBookmark
                      ? l.bookmarkUnsupported
                      : null,
                ),
              ],
            ],
          )
        else if (!showSearch && onToggleBookmark == null)
          const SizedBox(width: ShioriSpace.page),
      ],
    );
  }

  static ReaderCommand _menuGroup(ReaderCommand command) => switch (command) {
    ReaderCommand.toggleBookmark ||
    ReaderCommand.notes => ReaderCommand.bookmarks,
    ReaderCommand.prefetch => ReaderCommand.details,
    ReaderCommand.retrySettings => ReaderCommand.retrySave,
    _ => command,
  };

  static IconData? _menuIcon(ReaderCommand command) => switch (command) {
    ReaderCommand.previousLocation => Icons.undo_rounded,
    ReaderCommand.toggleBookmark => Icons.bookmark_border_rounded,
    ReaderCommand.bookmarks => Icons.bookmarks_outlined,
    ReaderCommand.notes => Icons.notes_rounded,
    ReaderCommand.prefetch => Icons.download_for_offline_outlined,
    ReaderCommand.details => Icons.info_outline_rounded,
    ReaderCommand.retrySave ||
    ReaderCommand.retrySettings => Icons.refresh_rounded,
    _ => null,
  };
}

/// Contents, progress and typography entry points.
///
/// Compact layouts spread controls across the bar. Wide layouts group them
/// around the progress button, with equal space for contents and settings.
class ReaderBottomBar extends StatelessWidget {
  const ReaderBottomBar({
    super.key,
    required this.contentsTooltip,
    required this.onContents,
    required this.progress,
    required this.onProgress,
    required this.onSettings,
    this.progressKey,
    this.showProgress = true,
  });
  final String contentsTooltip;
  final bool showProgress;

  /// Null while the command is unavailable.
  final VoidCallback? onContents, onProgress, onSettings;

  /// Live chapter progress label.
  final Widget progress;

  /// Keys the progress control, so a popover can find it wherever the bar
  /// lays it out.
  final GlobalKey? progressKey;

  /// Least widths of the grouped controls, so the group keeps its shape as
  /// the percentage changes. Longer labels and larger text widen them.
  static const sideWidth = 96.0;
  static const progressWidth = 120.0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final grouped = DesktopLayoutScope.useDesktopPage(context);
    String tip(String action, String shortcut) =>
        ShioriCapabilities.of(context).pointerFirst
        ? l.readerShortcutTooltip(
            action,
            readerShortcutLabel(Theme.of(context).platform, shortcut),
          )
        : action;
    final actionStyle = TextButton.styleFrom(
      foregroundColor: colors.onSurface,
      padding: const EdgeInsets.symmetric(horizontal: ShioriSpace.small),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShioriShape.control),
      ),
    );
    Widget contents({bool compact = false}) => Tooltip(
      message: tip(contentsTooltip, ReaderShortcutLabels.contents),
      child: compact
          ? TextButton(
              onPressed: onContents,
              style: actionStyle,
              child: Icon(Icons.list, size: 22, semanticLabel: l.catalogTitle),
            )
          : TextButton.icon(
              onPressed: onContents,
              style: actionStyle,
              icon: const Icon(Icons.list, size: 22),
              label: Text(l.catalogTitle, maxLines: 1),
            ),
    );
    final progress = !showProgress
        ? const SizedBox.shrink()
        : TextButton(
            key: progressKey,
            onPressed: onProgress,
            style: actionStyle.copyWith(
              textStyle: WidgetStatePropertyAll(
                theme.textTheme.labelLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            child: this.progress,
          );
    final typeStyle = theme.textTheme.titleSmall!.copyWith(
      fontSize: 16,
      letterSpacing: -0.2,
    );
    final settings = Tooltip(
      message: tip(l.readerSettings, ReaderShortcutLabels.settings),
      child: grouped
          ? TextButton.icon(
              onPressed: onSettings,
              style: actionStyle,
              icon: ExcludeSemantics(child: Text('Aa', style: typeStyle)),
              label: Text(
                l.homeSettingsTitle,
                semanticsLabel: l.readerSettings,
              ),
            )
          : TextButton(
              onPressed: onSettings,
              style: actionStyle,
              child: Text(
                'Aa',
                semanticsLabel: l.readerSettings,
                style: typeStyle,
              ),
            ),
    );
    if (!grouped) {
      return LayoutBuilder(
        builder: (context, bounds) {
          // Keep the percentage centered. Reclaim the label's space before
          // shortening the progress text or reducing the touch targets.
          final labelWidth = readerLabelWidth(
            context,
            l.catalogTitle,
            theme.textTheme.labelLarge!,
          );
          final compact =
              labelWidth + 22 + 3 * ShioriSpace.small > bounds.maxWidth / 3;
          return Row(
            children: [
              Expanded(
                child: Center(child: contents(compact: compact)),
              ),
              Expanded(
                flex: compact ? 2 : 1,
                child: Center(child: progress),
              ),
              Expanded(child: Center(child: settings)),
            ],
          );
        },
      );
    }
    final labelStyle = theme.textTheme.labelLarge!;
    final side = math.max(
      sideWidth,
      3 * ShioriSpace.small +
          math.max(
            22 + readerLabelWidth(context, l.catalogTitle, labelStyle),
            readerLabelWidth(context, 'Aa', typeStyle) +
                readerLabelWidth(context, l.homeSettingsTitle, labelStyle),
          ),
    );
    Widget least(double width, Widget child) => ConstrainedBox(
      constraints: BoxConstraints(minWidth: width),
      child: child,
    );
    // Too narrow for the group at a large text size, it scrolls rather
    // than clipping or shrinking its labels.
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: ShioriSpace.small),
        child: Row(
          key: const ValueKey('reader-bottom-group'),
          mainAxisSize: MainAxisSize.min,
          children: [
            least(side, contents()),
            const SizedBox(width: ShioriSpace.small),
            least(
              progressWidth,
              !showProgress
                  ? const SizedBox.shrink()
                  : Tooltip(
                      message: tip(
                        l.readerProgressLabel,
                        ReaderShortcutLabels.progress,
                      ),
                      child: progress,
                    ),
            ),
            const SizedBox(width: ShioriSpace.small),
            least(side, settings),
          ],
        ),
      ),
    );
  }
}

/// The ring follows the displayed percentage during a turn. Only the text
/// announces the confirmed position to screen readers.
class ReaderToolbarProgress extends StatelessWidget {
  const ReaderToolbarProgress({
    super.key,
    required this.percent,
    required this.label,
    required this.semanticsLabel,
  });

  final int percent;
  final String label, semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Text display(String visible) => Text(
      visible,
      semanticsLabel: semanticsLabel,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(
              value: percent / 100,
              padding: EdgeInsets.zero,
              strokeWidth: 2.3,
              strokeCap: StrokeCap.round,
              color: colors.primary,
              backgroundColor: colors.onSurface.withValues(alpha: .14),
            ),
          ),
        ),
        const SizedBox(width: ShioriSpace.small),
        Flexible(
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (!constraints.hasBoundedWidth ||
                  readerLabelWidth(
                        context,
                        label,
                        DefaultTextStyle.of(context).style,
                      ) <=
                      constraints.maxWidth) {
                return display(label);
              }
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: display('$percent%'),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Cross-fades passive running chrome and interactive toolbars without
/// altering page layout geometry.
class ReaderChromeSwitcher extends StatelessWidget {
  const ReaderChromeSwitcher({super.key, required this.child});
  final Widget child;

  static const toolbarsKey = ValueKey('reader-chrome-toolbars');

  @override
  Widget build(BuildContext context) {
    final duration = ShioriMotion.of(context, ShioriMotion.feedback);
    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: duration,
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeOut,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          for (final previous in previousChildren)
            IgnorePointer(child: ExcludeSemantics(child: previous)),
          ?currentChild,
        ],
      ),
      transitionBuilder: (child, animation) => _ReaderChromeMotion(
        animation: animation,
        child: child.key == toolbarsKey || child is ReaderToolbars
            ? child
            : FadeTransition(opacity: animation, child: child),
      ),
      child: child,
    );
  }
}

class _ReaderChromeMotion extends InheritedWidget {
  const _ReaderChromeMotion({required this.animation, required super.child});
  final Animation<double> animation;

  static Animation<double>? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_ReaderChromeMotion>()
      ?.animation;

  @override
  bool updateShouldNotify(_ReaderChromeMotion oldWidget) =>
      oldWidget.animation != animation;
}

/// Overlays both bars on the page, bleeding into [insets] so each reads as
/// one surface with the system area it covers.
class ReaderToolbars extends StatelessWidget {
  const ReaderToolbars({
    super.key,
    required this.metrics,
    required this.insets,
    required this.top,
    required this.bottom,
  });
  final ReaderChromeMetrics metrics;
  final EdgeInsets insets;
  final Widget top, bottom;

  static const _slideDistance = 8.0;

  Widget _animateBar(
    Animation<double>? motion,
    double slideOffset,
    Widget bar,
  ) {
    if (motion == null) return bar;
    return AnimatedBuilder(
      animation: motion,
      child: bar,
      builder: (context, child) {
        final t = motion.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, slideOffset * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final motion = _ReaderChromeMotion.maybeOf(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: -insets.top,
          left: -insets.left,
          right: -insets.right,
          height: insets.top + metrics.topBar,
          child: _animateBar(
            motion,
            -_slideDistance,
            ReaderToolbarSurface(
              edge: VerticalDirection.down,
              padding: EdgeInsets.fromLTRB(
                insets.left,
                insets.top,
                insets.right,
                0,
              ),
              child: top,
            ),
          ),
        ),
        Positioned(
          bottom: -insets.bottom,
          left: -insets.left,
          right: -insets.right,
          height: insets.bottom + metrics.bottomBar,
          child: _animateBar(
            motion,
            _slideDistance,
            ReaderToolbarSurface(
              edge: VerticalDirection.up,
              padding: EdgeInsets.fromLTRB(
                insets.left,
                0,
                insets.right,
                insets.bottom,
              ),
              child: bottom,
            ),
          ),
        ),
      ],
    );
  }
}

/// Running header and footer shown while the toolbars are hidden. With the
/// system bars hidden ([statusRow]) the footer carries clock and battery.
class ReaderRunningChrome extends StatelessWidget {
  const ReaderRunningChrome({
    super.key,
    required this.metrics,
    required this.margin,
    required this.title,
    required this.progress,
    required this.statusRow,
    this.returnWidth = 0,
  });
  final ReaderChromeMetrics metrics;

  /// Horizontal page margin, so both lines align with the text column.
  final double margin;
  final String title;
  final Widget progress;
  final bool statusRow;
  final double returnWidth;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant.withValues(
      alpha: ReaderChromeMetrics.mutedAlpha,
    );
    // Reserve the same space on both sides so the book title stays centered
    // when the return label collapses.
    final titleMargin = margin.clamp(
      returnWidth + ShioriSpace.small,
      double.infinity,
    );
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: titleMargin,
            right: titleMargin,
            height: metrics.header,
            child: Padding(
              padding: const EdgeInsets.only(
                top: ReaderChromeMetrics.edge,
                bottom: ReaderChromeMetrics.inner,
              ),
              child: Center(
                child: Text(
                  title,
                  key: const ValueKey('reader-running-title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: muted,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: margin,
            right: margin,
            height: metrics.footer,
            child: Padding(
              padding: const EdgeInsets.only(
                top: ReaderChromeMetrics.inner,
                bottom: ReaderChromeMetrics.edge,
              ),
              child: Center(
                child: statusRow
                    ? ReaderStatusRow(progress: progress)
                    : progress,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A passive replacement for the running progress, within the same gutter.
class ReaderProgressWarning extends StatelessWidget {
  const ReaderProgressWarning({super.key, required this.paused});
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = paused
        ? l.readerProgressSavingPaused
        : l.readerProgressNotSaved;
    final style = (Theme.of(context).textTheme.labelSmall ?? const TextStyle())
        .copyWith(color: Theme.of(context).colorScheme.error);
    return Semantics(
      container: true,
      label: text,
      excludeSemantics: true,
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        heightFactor: 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.warning_amber_rounded,
              size: MediaQuery.textScalerOf(context).scale(
                (style.fontSize ?? ShioriSpace.medium) + ShioriSpace.tight / 2,
              ),
              color: style.color,
            ),
            const SizedBox(width: ShioriSpace.tight),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: style,
                strutStyle: StrutStyle.fromTextStyle(
                  style,
                  height: 1,
                  forceStrutHeight: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum ReaderQuickReturn { hidden, labeled, icon }

/// Independent of the non-interactive running title and of page geometry.
class ReaderLocationReturn extends StatelessWidget {
  const ReaderLocationReturn({
    super.key,
    required this.visible,
    required this.width,
    required this.onPressed,
    required this.metrics,
    required this.label,
  });
  final String label;
  final ReaderChromeMetrics metrics;
  final bool visible;
  final double width;
  final VoidCallback onPressed;

  static double widthFor(BuildContext context, String label) {
    final desired =
        kMinInteractiveDimension +
        ShioriSpace.tight +
        readerLabelWidth(
          context,
          label,
          Theme.of(context).textTheme.labelMedium!,
        );
    // Keep at least two tap targets' worth of space for the running title.
    final available =
        MediaQuery.sizeOf(context).width / 2 -
        kMinInteractiveDimension -
        ShioriSpace.small;
    return desired <= available ? desired : kMinInteractiveDimension;
  }

  @override
  Widget build(BuildContext context) {
    final height = metrics.header.clamp(
      kMinInteractiveDimension,
      double.infinity,
    );
    final labeled = width > kMinInteractiveDimension;
    final colors = Theme.of(context).colorScheme;
    return IgnorePointer(
      ignoring: !visible,
      child: ExcludeFocus(
        excluding: !visible,
        child: ExcludeSemantics(
          excluding: !visible,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: ShioriMotion.of(context, ShioriMotion.feedback),
            curve: Curves.easeOut,
            child: SizedBox(
              width: width,
              height: height,
              child: Tooltip(
                message: label,
                excludeFromSemantics: true,
                child: TextButton(
                  key: const ValueKey('reader-location-return'),
                  onPressed: onPressed,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.standard,
                    padding: EdgeInsets.only(
                      top:
                          metrics.header +
                          ReaderChromeMetrics.edge -
                          ReaderChromeMetrics.inner -
                          height,
                    ),
                    foregroundColor: labeled
                        ? colors.primary
                        : colors.onSurfaceVariant,
                    textStyle: Theme.of(context).textTheme.labelMedium,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.undo_rounded,
                        size: 22,
                        semanticLabel: labeled ? null : label,
                      ),
                      if (labeled) ...[
                        const SizedBox(width: ShioriSpace.tight),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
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
}

/// First-use explanation of the tap zones.
class ReaderControlsHint extends StatelessWidget {
  const ReaderControlsHint({super.key, required this.onDismiss});
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final paper = theme.scaffoldBackgroundColor;
    final fill = dark
        ? Color.alphaBlend(colors.onSurface.withValues(alpha: .14), paper)
        : Color.lerp(paper, colors.surface, .7)!;
    final border = colors.outlineVariant.withValues(alpha: dark ? .75 : .6);
    final radius = BorderRadius.circular(ShioriShape.card);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: ShioriLayout.panel,
        maxHeight: MediaQuery.sizeOf(context).height * .4,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: radius,
          border: Border.all(color: border, width: .75),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .32 : .09),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                ShioriSpace.item,
                ShioriSpace.item,
                ShioriSpace.item,
                ShioriSpace.small,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l.readerControlsHint,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: ShioriSpace.small),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: colors.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: ShioriSpace.medium,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            ShioriShape.control,
                          ),
                        ),
                      ),
                      onPressed: onDismiss,
                      child: Text(l.readerGotIt),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating pill shown while switching chapters or waiting for reading order,
/// keeping the current page visible and letting the reader cancel.
class ReaderChapterWaitBar extends StatelessWidget {
  const ReaderChapterWaitBar({
    super.key,
    required this.label,
    required this.onCancel,
  });

  final String label;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final paper = theme.scaffoldBackgroundColor;
    final fill = dark
        ? Color.alphaBlend(colors.onSurface.withValues(alpha: .14), paper)
        : Color.lerp(paper, colors.surface, .7)!;
    final border = colors.outlineVariant.withValues(alpha: dark ? .7 : .55);
    final radius = BorderRadius.circular(ShioriShape.sheet);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: ShioriLayout.panel),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: radius,
          border: Border.all(color: border, width: .75),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .32 : .08),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: ShioriSpace.item),
              ExcludeSemantics(
                child: SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(
                    value: reducedMotion ? .75 : null,
                    strokeWidth: 2,
                    strokeCap: StrokeCap.round,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: ShioriSpace.medium),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: ShioriSpace.medium,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: ShioriSpace.medium),
              SizedBox(
                height: 16,
                child: VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: colors.outlineVariant.withValues(alpha: .55),
                ),
              ),
              TextButton(
                key: const ValueKey('cancel-chapter-turn'),
                style: TextButton.styleFrom(
                  foregroundColor: colors.onSurfaceVariant,
                  minimumSize: const Size(48, 48),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: ShioriSpace.item,
                    vertical: ShioriSpace.medium,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.horizontal(
                      right: Radius.circular(ShioriShape.sheet),
                    ),
                  ),
                ),
                onPressed: onCancel,
                child: Text(
                  MaterialLocalizations.of(context).cancelButtonLabel,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
