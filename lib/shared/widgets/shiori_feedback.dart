import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app/theme/shiori_theme.dart';
import 'desktop_content_frame.dart';

enum ShioriFeedbackKind { info, success, error }

/// One replaceable notice. Superseding it never dismisses another feature's
/// message. The host also skips invalidated entries waiting behind a modal.
class FeedbackTicket {
  FeedbackTicket({this.untilDismissed = false});
  final bool untilDismissed;
  final key = GlobalKey();
  bool active = true;
  void dismiss() {
    if (!active) return;
    active = false;
    final context = key.currentContext;
    if (context != null) {
      ScaffoldMessenger.maybeOf(context)?.removeCurrentSnackBar();
    }
  }
}

abstract final class ShioriFeedback {
  /// Actions expire with their source route; plain acknowledgements survive it.
  static void show(
    BuildContext context, {
    required String message,
    ShioriFeedbackKind kind = ShioriFeedbackKind.info,
    String? actionLabel,
    VoidCallback? onAction,
    FeedbackTicket? ticket,
  }) {
    assert((actionLabel == null) == (onAction == null));
    if (!context.mounted) return;
    final host = context.findAncestorStateOfType<_ShioriFeedbackHostState>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final route = ModalRoute.of(context);
    final action = onAction == null
        ? null
        : () {
            if (context.mounted && route?.isActive != false) onAction();
          };
    if (host != null) {
      host.show(context, message, kind, actionLabel, action, route, ticket);
    } else {
      final shown = _present(
        context,
        messenger,
        _bar(context, message, kind, actionLabel, action, ticket),
      );
      shown.closed.then((_) => ticket?.active = false);
    }
  }

  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason> _present(
    BuildContext context,
    ScaffoldMessengerState messenger,
    SnackBar bar,
  ) => messenger.showSnackBar(
    bar,
    snackBarAnimationStyle: AnimationStyle(
      duration: ShioriMotion.of(context, ShioriMotion.feedback),
      reverseDuration: ShioriMotion.of(context, ShioriMotion.feedback),
    ),
  );

  static SnackBar _bar(
    BuildContext context,
    String message,
    ShioriFeedbackKind kind,
    String? actionLabel,
    VoidCallback? onAction,
    FeedbackTicket? ticket,
  ) {
    return SnackBar(
      key: ticket?.key,
      behavior: SnackBarBehavior.floating,
      padding: EdgeInsets.zero,
      // The action lives in the responsive body. Keep Material's normal
      // persistence for actions and the shorter lifetime of delivery tickets.
      persist: ticket == null
          ? onAction != null
          : ticket.untilDismissed ||
                (onAction != null &&
                    MediaQuery.accessibleNavigationOf(context)),
      hitTestBehavior: HitTestBehavior.deferToChild,
      content: _FeedbackBody(
        message: message,
        kind: kind,
        action: onAction == null
            ? null
            : SnackBarAction(label: actionLabel!, onPressed: onAction),
      ),
      duration: Duration(
        seconds: onAction != null
            ? 10
            : kind == ShioriFeedbackKind.error
            ? 6
            : 4,
      ),
    );
  }
}

class _FeedbackBody extends StatelessWidget {
  const _FeedbackBody({
    required this.message,
    required this.kind,
    required this.action,
  });
  final SnackBarAction? action;
  final String message;
  final ShioriFeedbackKind kind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final media = MediaQuery.of(context);
    final inset = theme.snackBarTheme.insetPadding?.bottom ?? ShioriSpace.item;
    final height = media.size.height - media.viewPadding.vertical - inset;
    final style = DefaultTextStyle.of(context).style;
    final lineHeight =
        media.textScaler.scale(style.fontSize ?? 14) * (style.height ?? 1.5);
    final room =
        height -
        ShioriSpace.section -
        (action == null ? 0 : kMinInteractiveDimension + ShioriSpace.item);
    final lines = (room / lineHeight).floor().clamp(
      1,
      kind == ShioriFeedbackKind.error ? 8 : 4,
    );
    final body = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Icon(
            switch (kind) {
              ShioriFeedbackKind.info => Icons.info_outline,
              ShioriFeedbackKind.success => Icons.check_circle_outline,
              ShioriFeedbackKind.error => Icons.error_outline,
            },
            size: 20,
            color: kind == ShioriFeedbackKind.error
                ? colors.error
                : colors.primary,
          ),
        ),
        const SizedBox(width: ShioriSpace.medium),
        Flexible(
          child: Text(
            message,
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
    if (action == null) {
      return Padding(
        padding: const EdgeInsets.all(ShioriSpace.item),
        child: body,
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShioriSpace.item,
        ShioriSpace.small,
        ShioriSpace.small,
        ShioriSpace.tight,
      ),
      child: OverflowBar(
        spacing: ShioriSpace.small,
        alignment: MainAxisAlignment.spaceBetween,
        overflowAlignment: OverflowBarAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: ShioriSpace.small),
            child: body,
          ),
          action!,
        ],
      ),
    );
  }
}

/// The root messenger is outside the workspace. Reserve the actual navigation
/// bar only while it is visible, not on pushed pages or during selection.
class FeedbackBottomBar extends StatefulWidget {
  const FeedbackBottomBar({super.key, required this.child});
  final Widget child;

  @override
  State<FeedbackBottomBar> createState() => _FeedbackBottomBarState();
}

class _FeedbackBottomBarState extends State<FeedbackBottomBar> {
  _ShioriFeedbackHostState? _host;

  @override
  Widget build(BuildContext context) {
    _host = context.findAncestorStateOfType<_ShioriFeedbackHostState>();
    final visible = ModalRoute.isCurrentOf(context) != false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _host?._reserveBar(visible ? context.size!.height : 0);
    });
    return widget.child;
  }

  @override
  void dispose() {
    final host = _host;
    WidgetsBinding.instance.addPostFrameCallback((_) => host?._reserveBar(0));
    super.dispose();
  }
}

/// Modal routes own interaction while the root Scaffold sits above Navigator.
class ShioriFeedbackObserver extends NavigatorObserver with ChangeNotifier {
  final _modals = <Route<dynamic>>{};
  bool get blocked => _modals.isNotEmpty;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) _modals.add(route);
    notifyListeners();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _remove(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _remove(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute is PopupRoute) _modals.add(newRoute);
    if (oldRoute != null) _remove(oldRoute);
    notifyListeners();
  }

  void _remove(Route<dynamic> route) {
    // Keep confirmations unobstructed until their exit animation finishes.
    if (route is TransitionRoute && _modals.contains(route)) {
      route.completed.then((_) {
        _modals.remove(route);
        notifyListeners();
      });
    } else {
      _modals.remove(route);
      notifyListeners();
    }
  }
}

/// One root Scaffold owns feedback; its body keeps the original window metrics.
class ShioriFeedbackHost extends StatefulWidget {
  const ShioriFeedbackHost({
    super.key,
    required this.observer,
    required this.child,
  });
  final Widget child;
  static ShioriFeedbackObserver? observerOf(BuildContext context) =>
      context.findAncestorWidgetOfExactType<ShioriFeedbackHost>()?.observer;

  final ShioriFeedbackObserver observer;

  @override
  State<ShioriFeedbackHost> createState() => _ShioriFeedbackHostState();
}

class _ShioriFeedbackHostState extends State<ShioriFeedbackHost> {
  double _barHeight = 0;

  void _reserveBar(double height) {
    if (mounted && height != _barHeight) setState(() => _barHeight = height);
  }

  final _notices = <(BuildContext, String)>{};
  // Retain delivery across modals; Material still owns timers and animations.
  final _pending =
      Queue<
        ({
          SnackBar bar,
          bool Function() valid,
          (BuildContext, String)? notice,
          FeedbackTicket? ticket,
        })
      >();
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _ticket;
  bool _suspended = false, _consumed = false, _scheduled = false;

  @override
  void initState() {
    super.initState();
    widget.observer.addListener(_changed);
  }

  void _changed() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      _sync();
      return;
    }
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      _sync();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _sync() {
    if (_ticket != null &&
        (!_pending.first.valid() || widget.observer.blocked && !_consumed)) {
      _suspended = _pending.first.valid() && !_consumed;
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
    }
    _drain();
  }

  void _drain() {
    if (_ticket != null || widget.observer.blocked) return;
    while (_pending.isNotEmpty && !_pending.first.valid()) {
      _notices.remove(_pending.removeFirst().notice);
    }
    if (_pending.isEmpty) return;
    _consumed = false;
    final current = _pending.first;
    _ticket = ShioriFeedback._present(
      context,
      ScaffoldMessenger.of(context),
      current.bar,
    );
    _ticket!.closed.then((reason) {
      if (!mounted) return;
      _ticket = null;
      if (!_suspended || reason != SnackBarClosedReason.remove) {
        _pending.first.ticket?.active = false;
        _notices.remove(_pending.removeFirst().notice);
      }
      _suspended = false;
      _drain();
    });
  }

  void show(
    BuildContext source,
    String message,
    ShioriFeedbackKind kind,
    String? actionLabel,
    VoidCallback? onAction,
    ModalRoute<dynamic>? route,
    FeedbackTicket? ticket,
  ) {
    final transient =
        ticket == null && kind != ShioriFeedbackKind.error && onAction == null;
    final key = (source, message);
    if (transient && !_notices.add(key)) return;
    _pending.add((
      bar: ShioriFeedback._bar(
        context,
        message,
        kind,
        actionLabel,
        onAction == null
            ? null
            : () {
                _consumed = true;
                onAction();
              },
        ticket,
      ),
      ticket: ticket,
      valid: () =>
          ticket?.active != false &&
          (onAction == null || (source.mounted && route?.isActive != false)),
      notice: transient ? key : null,
    ));
    if (onAction != null) route?.popped.then((_) => _changed());
    _drain();
  }

  @override
  void dispose() {
    widget.observer.removeListener(_changed);
    _pending.clear();
    _notices.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), media = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = math.max(
          1.0,
          constraints.maxWidth -
              media.padding.horizontal -
              ShioriSpace.item * 2,
        );
        final width = DesktopLayoutScope.useDesktopPage(context)
            ? math.min(ShioriLayout.feedback, available)
            : available;
        final gutter =
            (constraints.maxWidth - media.padding.horizontal - width) / 2;
        return Theme(
          data: theme.copyWith(
            snackBarTheme: theme.snackBarTheme.copyWith(
              insetPadding: EdgeInsets.fromLTRB(
                gutter,
                0,
                gutter,
                ShioriSpace.item +
                    math.max(
                      0.0,
                      math.max(media.viewInsets.bottom, _barHeight) -
                          media.viewPadding.bottom,
                    ),
              ),
            ),
          ),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Theme(
              data: theme,
              child: MediaQuery(data: media, child: widget.child),
            ),
          ),
        );
      },
    );
  }
}
