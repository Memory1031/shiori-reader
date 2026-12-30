import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../shared/widgets/shiori_feedback.dart';
import 'reader_chrome.dart';
import '../../shared/window_layout.dart';

/// A window's foreground reader can present external notices on its own
/// paper, without a popup route or a dependency on the import controller.
class ReaderFeedbackScope extends InheritedWidget {
  const ReaderFeedbackScope({
    super.key,
    required this.readers,
    required super.child,
  });
  final Set<ReaderFeedbackState> readers;
  @override
  bool updateShouldNotify(ReaderFeedbackScope oldWidget) =>
      readers != oldWidget.readers;
}

/// A route-local messenger keeps notices on this book's paper, below any
/// open panel and clear of the controls. Only the inset follows the chrome.
class ReaderFeedback extends StatefulWidget {
  const ReaderFeedback({super.key, required this.chrome, required this.child});

  final ValueNotifier<bool> chrome;
  final Widget child;

  @override
  State<ReaderFeedback> createState() => ReaderFeedbackState();
}

class ReaderFeedbackState extends State<ReaderFeedback> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  Set<ReaderFeedbackState>? _readers;
  ModalRoute<dynamic>? _route;
  Future<SnackBarClosedReason>? _tail;
  bool get foreground => mounted && _route?.isCurrent == true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    final readers = context
        .dependOnInheritedWidgetOfExactType<ReaderFeedbackScope>()
        ?.readers;
    if (readers != _readers) {
      _readers?.remove(this);
      _readers = readers;
      readers?.add(this);
    }
  }

  @override
  void dispose() {
    _readers?.remove(this);
    super.dispose();
  }

  void show({
    required String message,
    ShioriFeedbackKind kind = ShioriFeedbackKind.info,
    String? actionLabel,
    VoidCallback? onAction,
    FeedbackTicket? ticket,
  }) {
    // An external arrival must not evict the reader's own feedback. Only
    // enqueue the latest delivery when the preceding message has gone.
    final previous = _tail;
    if (ticket != null && previous != null) {
      previous.then((_) {
        if (!mounted || !ticket.active) return;
        show(
          message: message,
          kind: kind,
          actionLabel: actionLabel,
          onAction: onAction,
          ticket: ticket,
        );
      });
      return;
    }
    final bar = SnackBar(
      key: ticket?.key,
      behavior: SnackBarBehavior.floating,
      hitTestBehavior: HitTestBehavior.deferToChild,
      padding: EdgeInsets.zero,
      backgroundColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(),
      clipBehavior: Clip.none,
      persist:
          ticket?.untilDismissed == true ||
          (onAction != null && MediaQuery.accessibleNavigationOf(context)),
      duration: Duration(
        seconds: onAction != null
            ? 10
            : kind != ShioriFeedbackKind.error
            ? 3
            : 6,
      ),
      content: _ReaderNotice(
        message: message,
        kind: kind,
        actionLabel: actionLabel,
        onAction: onAction,
      ),
    );
    final duration = ShioriMotion.of(context, ShioriMotion.feedback);
    final shown = _messenger.currentState!.showSnackBar(
      bar,
      snackBarAnimationStyle: AnimationStyle(
        duration: duration,
        reverseDuration: duration,
      ),
    );
    _tail = shown.closed;
    shown.closed.then((_) {
      if (identical(_tail, shown.closed)) _tail = null;
      ticket?.active = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metrics = ReaderChromeMetrics.of(context);
    final media = MediaQuery.of(context);
    final regions = WindowRegions.of(media);
    final pane = regions.primaryInsets;
    final width =
        regions.primary.width -
        media.removeDisplayFeatures(regions.primary).padding.horizontal;
    final gutter = math.max(
      ShioriSpace.item,
      (width - ShioriLayout.feedback) / 2,
    );
    return ScaffoldMessenger(
      key: _messenger,
      child: ValueListenableBuilder<bool>(
        valueListenable: widget.chrome,
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          body: Theme(data: theme, child: widget.child),
        ),
        builder: (_, visible, child) => Theme(
          data: theme.copyWith(
            snackBarTheme: theme.snackBarTheme.copyWith(
              insetPadding: EdgeInsets.fromLTRB(
                gutter + pane.left,
                0,
                gutter + pane.right,
                pane.bottom +
                    (visible ? metrics.bottomBar : metrics.footer) +
                    ShioriSpace.small,
              ),
            ),
          ),
          child: child!,
        ),
      ),
    );
  }
}

class _ReaderNotice extends StatelessWidget {
  const _ReaderNotice({
    required this.message,
    required this.kind,
    this.actionLabel,
    this.onAction,
  });
  final String message;
  final ShioriFeedbackKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final onAction = this.onAction;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compact = onAction == null && kind != ShioriFeedbackKind.error;
    // Don't leave a previous acknowledgement behind a newly opened panel.
    if (compact && ModalRoute.isCurrentOf(context) == false) {
      return const SizedBox.shrink();
    }
    final body = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          switch (kind) {
            ShioriFeedbackKind.success => Icons.check_circle_outline_rounded,
            ShioriFeedbackKind.error => Icons.error_outline_rounded,
            ShioriFeedbackKind.info => Icons.info_outline_rounded,
          },
          color: kind == ShioriFeedbackKind.error
              ? colors.error
              : colors.primary,
          size: 20,
        ),
        const SizedBox(width: ShioriSpace.small),
        Flexible(child: Text(message, style: theme.textTheme.bodyMedium)),
      ],
    );
    final action = onAction == null
        ? null
        : SnackBarAction(
            label: actionLabel!,
            textColor: colors.primary,
            onPressed: () {
              if (ModalRoute.isCurrentOf(context) == true) {
                onAction();
              }
            },
          );
    return Center(
      child: Material(
        color: Color.lerp(theme.scaffoldBackgroundColor, colors.surface, .6),
        elevation: 3,
        shadowColor: Colors.black38,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: colors.outlineVariant.withValues(alpha: .6),
            width: .75,
          ),
          borderRadius: BorderRadius.circular(
            compact ? ShioriShape.sheet : ShioriShape.control,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ShioriSpace.item),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final metrics = ReaderChromeMetrics.of(context);
              final room =
                  WindowRegions.of(MediaQuery.of(context)).primary.height -
                  MediaQuery.viewPaddingOf(context).vertical -
                  metrics.topBar -
                  metrics.bottomBar -
                  ShioriSpace.item;
              final tight = room < MediaQuery.textScalerOf(context).scale(180);
              final padding = EdgeInsets.symmetric(
                vertical: tight ? ShioriSpace.tight : ShioriSpace.medium,
              );
              // Only short windows need a scrolling message. Keep the action
              // pinned and leave ordinary notices swipe-dismissable.
              final text = tight
                  ? ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: math.max(
                          kMinInteractiveDimension,
                          room -
                              (action == null ? 0 : kMinInteractiveDimension),
                        ),
                      ),
                      child: SingleChildScrollView(
                        primary: false,
                        padding: padding,
                        child: Text(message, style: theme.textTheme.bodyMedium),
                      ),
                    )
                  : Padding(padding: padding, child: body);
              if (action == null) return text;
              if (bounds.maxWidth <
                  MediaQuery.textScalerOf(context).scale(310)) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    text,
                    Align(alignment: Alignment.centerRight, child: action),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: text),
                  const SizedBox(width: ShioriSpace.small),
                  action,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
