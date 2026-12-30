import 'dart:ui' show DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/widgets.dart';

import '../app/theme/shiori_theme.dart';
import 'capabilities.dart';

/// A separating fold is not a notch. Edge insets remain SafeArea's job.
/// Coordinates are logical pixels relative to the full, unpadded window.
class WindowRegions {
  const WindowRegions(this.first, [this.second]);
  final Rect first;
  final Rect? second;

  bool get sideBySide => second != null && first.right <= second!.left;

  Rect get primary {
    final other = second;
    if (other == null) return first;
    return other.width * other.height > first.width * first.height
        ? other
        : first;
  }

  /// Outside the primary pane, before applying any system safe-area inset.
  EdgeInsets get primaryInsets {
    final other = second;
    if (other == null) return EdgeInsets.zero;
    final bounds = first.expandToInclude(other);
    final pane = primary;
    return EdgeInsets.fromLTRB(
      pane.left,
      pane.top,
      bounds.right - pane.right,
      bounds.bottom - pane.bottom,
    );
  }

  static WindowRegions of(MediaQueryData media) {
    final window = Offset.zero & media.size;
    for (final feature in media.displayFeatures) {
      if (feature.type != DisplayFeatureType.hinge &&
          feature.type != DisplayFeatureType.fold) {
        continue;
      }
      final b = feature.bounds;
      if (b.shortestSide == 0 &&
          feature.state != DisplayFeatureState.postureHalfOpened) {
        continue;
      }
      if (b.top <= 0 &&
          b.bottom >= window.bottom &&
          b.left > 0 &&
          b.right < window.right) {
        return WindowRegions(
          Rect.fromLTRB(0, 0, b.left, window.bottom),
          Rect.fromLTRB(b.right, 0, window.right, window.bottom),
        );
      }
      if (b.left <= 0 &&
          b.right >= window.right &&
          b.top > 0 &&
          b.bottom < window.bottom) {
        return WindowRegions(
          Rect.fromLTRB(0, 0, window.right, b.top),
          Rect.fromLTRB(0, b.bottom, window.right, window.bottom),
        );
      }
    }
    return WindowRegions(window);
  }
}

/// Only shorten touch layouts on short windows, not when the keyboard opens.
bool shortTouchWindow(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= ShioriLayout.medium &&
      size.height - MediaQuery.viewPaddingOf(context).vertical <
          ShioriLayout.short &&
      ShioriCapabilities.of(context).touchFirst;
}
