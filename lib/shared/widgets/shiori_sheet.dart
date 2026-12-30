import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';

const _tallSheetFraction = .85;

/// Shared sheet heights. [fit] sizes to content; [fitUpToTall] does so within
/// the same limit as [tall]. [half] leaves the page visible for live previews.
enum ShioriSheetSize {
  fit(null),
  fitUpToTall(_tallSheetFraction),
  half(.6),
  tall(_tallSheetFraction);

  const ShioriSheetSize(this.heightFactor);
  final double? heightFactor;
}

/// Modal sheets share one shape, handle, safe-area and motion policy.
/// `useSafeArea` covers the top and sides; the bottom inset is applied here
/// once so content clears the gesture bar. Hosts that draw their own
/// surface (e.g. a live-themed reader panel) pass [owned] to drop the
/// default handle and background. A lighter [barrierColor] keeps the page
/// behind readable, e.g. while previewing reading colours.
///
/// Sheets open on the root navigator, like dialogs, so on desktop they cover
/// the whole window instead of the shell's workspace. Close one with its own
/// builder context, and open follow-up pages with the caller's context.
Future<T?> showShioriSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  ShioriSheetSize size = ShioriSheetSize.fit,
  bool owned = false,
  Color? barrierColor,
}) => Navigator.of(context, rootNavigator: true).push(
  shioriSheetRoute<T>(
    context,
    builder: builder,
    size: size,
    owned: owned,
    barrierColor: barrierColor,
  ),
);

/// The route [showShioriSheet] pushes, for owners that retire the sheet
/// themselves. A sheet that is not [dismissible] has no handle, drag or
/// barrier dismissal; its content takes the handle's room as top padding.
/// [wrapper] owns theme capture and wraps the whole sheet, including its surface.
ModalBottomSheetRoute<T> shioriSheetRoute<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  ShioriSheetSize size = ShioriSheetSize.fit,
  bool owned = false,
  bool dismissible = true,
  Color? barrierColor,
  Widget Function(WidgetBuilder)? wrapper,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final localizations = MaterialLocalizations.of(context);
  return _ShioriSheetRoute<T>(
    wrapper: wrapper,
    capturedThemes: wrapper == null
        ? InheritedTheme.capture(from: context, to: navigator.context)
        : null,
    barrierLabel: localizations.scrimLabel,
    barrierOnTapHint: localizations.scrimOnTapHint(
      localizations.bottomSheetLabel,
    ),
    modalBarrierColor:
        barrierColor ?? Theme.of(context).bottomSheetTheme.modalBarrierColor,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    showDragHandle: !owned && dismissible,
    backgroundColor: owned ? Colors.transparent : null,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (context) => shioriSheetBody(
      builder(context),
      size,
      owned: owned,
      dismissible: dismissible,
    ),
  );
}

/// Shared sizing and gesture-inset treatment, including adaptive reader sheets.
Widget shioriSheetBody(
  Widget content,
  ShioriSheetSize size, {
  required bool owned,
  required bool dismissible,
}) {
  Widget child = owned ? content : SafeArea(top: false, child: content);
  if (!owned && !dismissible) {
    child = Padding(
      padding: const EdgeInsets.only(top: ShioriSpace.page),
      child: child,
    );
  }
  final factor = size.heightFactor;
  if (factor == null) return child;
  if (size == ShioriSheetSize.fitUpToTall) {
    return LayoutBuilder(
      builder: (_, bounds) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: bounds.maxHeight * factor),
        child: child,
      ),
    );
  }
  return FractionallySizedBox(heightFactor: factor, child: child);
}

class _ShioriSheetRoute<T> extends ModalBottomSheetRoute<T> {
  _ShioriSheetRoute({
    required super.builder,
    required super.isScrollControlled,
    super.capturedThemes,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.modalBarrierColor,
    super.useSafeArea,
    super.isDismissible,
    super.enableDrag,
    super.showDragHandle,
    super.backgroundColor,
    super.sheetAnimationStyle,
    this.wrapper,
  });

  // Wrap the entire sheet so live themes reach its paper and drag handle.
  final Widget Function(WidgetBuilder)? wrapper;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => wrapper == null
      ? super.buildPage(context, animation, secondaryAnimation)
      : wrapper!(
          (context) => super.buildPage(context, animation, secondaryAnimation),
        );
}
