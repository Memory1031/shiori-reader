import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../window_layout.dart';
import '../capabilities.dart';
import 'desktop_content_frame.dart';
import 'shiori_sheet.dart';

export 'shiori_sheet.dart' show ShioriSheetSize;

/// The logical edge of a wide reader panel. Ordinary panels omit a side.
enum ShioriPanelSide { start, end }

enum ShioriPanelPresentation { sheet, dialog, side }

/// Descendants read the active surface, not the size of the outer window.
class ShioriPanelScope extends InheritedWidget {
  const ShioriPanelScope({
    super.key,
    required this.presentation,
    required super.child,
  });
  final ShioriPanelPresentation presentation;

  static ShioriPanelPresentation of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ShioriPanelScope>()
          ?.presentation ??
      (ModalRoute.of(context) is ModalBottomSheetRoute
          ? ShioriPanelPresentation.sheet
          : ModalRoute.of(context) is DialogRoute
          ? ShioriPanelPresentation.dialog
          : resolve(context));

  static ShioriPanelPresentation resolve(
    BuildContext context, {
    ShioriPanelSide? side,
  }) => DesktopLayoutScope.widthOf(context) < ShioriLayout.page
      ? ShioriPanelPresentation.sheet
      : side == null
      ? ShioriPanelPresentation.dialog
      : ShioriPanelPresentation.side;

  static bool isSheet(BuildContext context) =>
      of(context) == ShioriPanelPresentation.sheet;

  @override
  bool updateShouldNotify(ShioriPanelScope oldWidget) =>
      presentation != oldWidget.presentation;
}

/// One policy for panel interactions: compact sheet, wide app dialog or reader
/// side panel. Reader tools can change surfaces without closing their route.
ModalRoute<T> shioriPanelRoute<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  WidgetBuilder? dialogBuilder,
  ShioriPanelSide? side,
  ShioriSheetSize size = ShioriSheetSize.fit,
  bool owned = false,
  bool fitSide = false,
  bool dismissible = true,
  Color? barrierColor,
  String? semanticLabel,
  ThemeData Function(BuildContext)? theme,
  Listenable? themeChanges,
}) {
  final presentation = ShioriPanelScope.resolve(context, side: side);
  final navigator = Navigator.of(context, rootNavigator: true);
  final captured = InheritedTheme.capture(from: context, to: navigator.context);
  Widget wrap(WidgetBuilder body) => captured.wrap(
    ShioriPanelScope(
      presentation: presentation,
      child: Builder(
        builder: (context) => theme == null
            ? body(context)
            : ListenableBuilder(
                listenable: themeChanges ?? const _Unchanging(),
                builder: (context, _) => Theme(
                  data: theme(context),
                  child: Builder(builder: body),
                ),
              ),
      ),
    ),
  );
  if (presentation == ShioriPanelPresentation.sheet &&
      (side == null ||
          (ShioriCapabilities.of(context).pointerFirst &&
              WindowRegions.of(MediaQuery.of(context)).second == null))) {
    return shioriSheetRoute<T>(
      context,
      builder: builder,
      wrapper: wrap,
      size: size,
      owned: owned,
      dismissible: dismissible,
      barrierColor: barrierColor,
    );
  }
  if (side != null) {
    return ShioriSidePanelRoute<T>(
      placement: side,
      size: size,
      owned: owned,
      fitSide: fitSide,
      builder: builder,
      wrapper: (child) => wrap((_) => child),
      semanticLabel: semanticLabel,
      dismissible: dismissible,
      barrierColor: barrierColor ?? Colors.black.withValues(alpha: .18),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      duration: ShioriMotion.of(context, ShioriSidePanelRoute.motion),
    );
  }
  return DialogRoute<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierColor: barrierColor ?? Colors.black54,
    builder: (_) => wrap(
      dialogBuilder ??
          (context) => Dialog(
            constraints: const BoxConstraints(maxWidth: ShioriLayout.panel),
            child: builder(context),
          ),
    ),
  );
}

Future<T?> showShioriPanel<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  WidgetBuilder? dialogBuilder,
  ShioriPanelSide? side,
  ShioriSheetSize size = ShioriSheetSize.fit,
  bool owned = false,
  bool fitSide = false,
  bool dismissible = true,
  Color? barrierColor,
  String? semanticLabel,
  ThemeData Function(BuildContext)? theme,
  Listenable? themeChanges,
}) => Navigator.of(context, rootNavigator: true).push(
  shioriPanelRoute<T>(
    context,
    builder: builder,
    dialogBuilder: dialogBuilder,
    side: side,
    fitSide: fitSide,
    size: size,
    owned: owned,
    dismissible: dismissible,
    barrierColor: barrierColor,
    semanticLabel: semanticLabel,
    theme: theme,
    themeChanges: themeChanges,
  ),
);

bool shioriPanelIsOpen(ModalRoute<dynamic> route) =>
    route.isActive &&
    switch (route.animation?.status) {
      AnimationStatus.forward || AnimationStatus.completed => true,
      _ => false,
    };

/// A modal side surface; the page underneath keeps its layout and focus history.
class ShioriSidePanelRoute<T> extends PopupRoute<T> {
  ShioriSidePanelRoute({
    required this.placement,
    this.size = ShioriSheetSize.fit,
    this.owned = false,
    this.fitSide = false,
    required this.builder,
    required this.barrierLabel,
    required Duration duration,
    this.semanticLabel,
    this.wrapper,
    this.dismissible = true,
    this.barrierColor = Colors.black26,
    super.settings,
  }) : _duration = duration,
       super(
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
         directionalTraversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
       );

  /// Side panels slide this far in from their edge as they fade in.
  static const slide = 16.0;
  static const motion = Duration(milliseconds: 150);

  /// Room between a panel and the window's edges.
  static const margin = ShioriSpace.medium;

  /// Page left in view beside a side panel on narrow windows.
  static const reveal = 56.0;

  final ShioriPanelSide placement;
  final ShioriSheetSize size;
  final bool owned, fitSide;
  // Reparent the live controls, including their text input and scroll state.
  final _contentKey = GlobalKey();
  final WidgetBuilder builder;
  final String? semanticLabel;
  final Widget Function(Widget)? wrapper;
  final bool dismissible;

  final Duration _duration;

  @override
  final String barrierLabel;

  @override
  bool get barrierDismissible => dismissible;

  @override
  final Color? barrierColor;

  @override
  Duration get transitionDuration => _duration;

  @override
  Duration get reverseTransitionDuration => _duration;

  /// A side panel's width in a window [width] wide.
  static double sideWidth(ShioriPanelSide placement, double width) {
    if (width < 480) return math.max(0, width - 2 * margin);
    final preferred = placement == ShioriPanelSide.start
        ? (width * .28).clamp(320.0, 360.0)
        : (width * .30).clamp(360.0, 400.0);
    return math.max(0, math.min(preferred, width - 2 * margin - reveal));
  }

  Widget _surface(BuildContext context, Widget child) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: semanticLabel,
      child: Material(
        // As the settings panel: night paper sits a step below the dark
        // surface, so the panel lifts off the page by tone as well.
        color: theme.brightness == Brightness.dark
            ? scheme.surface
            : theme.scaffoldBackgroundColor,
        elevation: 8,
        shadowColor: Colors.black.withValues(alpha: .3),
        borderRadius: BorderRadius.circular(ShioriShape.card),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final content = Builder(builder: _layout);
    return wrapper?.call(content) ?? content;
  }

  Widget _layout(BuildContext context) {
    final media = MediaQuery.of(context);
    final regions = WindowRegions.of(media);
    final window = Offset.zero & media.size;
    final safe = media.viewPadding.deflateRect(window);
    final other = regions.second;
    final start =
        (placement == ShioriPanelSide.start) ==
        (Directionality.of(context) == TextDirection.ltr);
    Rect pane = safe;
    if (other != null) {
      final preferred = regions.sideBySide
          ? (start ? regions.first : other)
          : (regions.primary == regions.first ? other : regions.first);
      pane = preferred.intersect(safe);
      // A thin strip beyond an asymmetric fold cannot host a usable form.
      if (pane.width < 320 || pane.height < 240) {
        pane = regions.primary.intersect(safe);
      }
    }
    // Desktop keeps its opening presentation. Touch windows can unfold or
    // rotate while a panel is active; reserve a page beside a 360-wide panel.
    final room =
        safe.width >= 2 * (360 + 2 * margin) && safe.width > safe.height;
    final side =
        ShioriCapabilities.of(context).pointerFirst ||
        other != null ||
        safe.width >= ShioriLayout.page ||
        room ||
        shortTouchWindow(context);
    final controls = ShioriPanelScope(
      key: _contentKey,
      presentation: side
          ? ShioriPanelPresentation.side
          : ShioriPanelPresentation.sheet,
      child: Builder(builder: builder),
    );
    if (!side) {
      return SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedBuilder(
            animation: _curved,
            builder: (context, child) => FractionalTranslation(
              translation: Offset(0, 1 - _curved.value),
              child: child,
            ),
            child: BottomSheet(
              animationController: controller,
              enableDrag: dismissible,
              showDragHandle: !owned && dismissible,
              backgroundColor: owned ? Colors.transparent : null,
              onClosing: () {
                if (isCurrent) navigator!.pop();
              },
              builder: (_) => shioriSheetBody(
                controls,
                size,
                owned: owned,
                dismissible: dismissible,
              ),
            ),
          ),
        ),
      );
    }
    final preferredWidth = sideWidth(placement, safe.width);
    final largeType = media.textScaler.scale(16) > 20;
    final width = math.max(
      0.0,
      math.min(
        fitSide && largeType && ShioriCapabilities.of(context).touchFirst
            ? math.max(preferredWidth, math.min(400.0, safe.width / 2 - margin))
            : preferredWidth,
        pane.width - 2 * margin,
      ),
    );
    final height = math.max(0.0, pane.height - 2 * margin);
    // Only the part of the keyboard inside this pane obscures a search field.
    final ime =
        (pane.bottom - margin - (window.bottom - media.viewInsets.bottom))
            .clamp(0.0, height);
    final local = media.copyWith(
      padding: EdgeInsets.zero,
      viewPadding: EdgeInsets.zero,
      viewInsets: media.viewInsets.copyWith(bottom: ime),
    );
    return _sideTransition(
      start,
      Padding(
        padding: EdgeInsets.fromLTRB(
          pane.left + margin,
          pane.top + margin,
          window.right - pane.right + margin,
          window.bottom - pane.bottom + margin,
        ),
        child: Align(
          alignment: start ? Alignment.centerLeft : Alignment.centerRight,
          child: SizedBox(
            key: const ValueKey('reader-panel'),
            width: width,
            height: fitSide ? null : height,
            child: _surface(context, MediaQuery(data: local, child: controls)),
          ),
        ),
      ),
    );
  }

  // Made once: a curve listens to its parent until it is disposed.
  CurvedAnimation? _curve;
  CurvedAnimation get _curved => _curve ??= CurvedAnimation(
    parent: animation!,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  /// Whether the panel is showing or opening, rather than closing.
  bool get isOpen => switch (animation?.status) {
    AnimationStatus.forward || AnimationStatus.completed => true,
    _ => false,
  };

  @override
  void dispose() {
    _curve?.dispose();
    super.dispose();
  }

  Widget _sideTransition(bool towardStart, Widget child) {
    final curved = _curved;
    final fade = FadeTransition(opacity: curved, child: child);
    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) => Transform.translate(
        offset: Offset((1 - curved.value) * (towardStart ? -slide : slide), 0),
        child: child,
      ),
      child: fade,
    );
  }
}

class _Unchanging implements Listenable {
  const _Unchanging();
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}
