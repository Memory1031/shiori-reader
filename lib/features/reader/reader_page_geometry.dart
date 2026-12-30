import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../shared/window_layout.dart';
import 'native_reader_settings_adapter.dart';
import 'reader_margin.dart';

/// A single decision shared by pagination, inline images and the page turn
/// transform. [body] is in page coordinates; [padding] is inside SafeArea.
@immutable
final class ReaderPageGeometry {
  const ReaderPageGeometry._(
    this.body,
    this.padding,
    this.columns,
    this.gap,
    this.frame,
    this.splitGap,
    this.paneInsets,
  );

  static const _compactColumn = 340.0;
  static const _compactGap = 48.0;
  static const _hingeInset = 12.0;

  final Rect body;
  final EdgeInsets padding;
  final int columns;
  final double gap;

  /// Inset the chrome to the actual pages, retaining their outer margins.
  /// Both halves of a spread have the same width even on an off-centre fold.
  final EdgeInsets frame;
  final double splitGap;

  /// Single-pane background bounds, independent of the text width cap.
  final EdgeInsets paneInsets;

  static ReaderPageGeometry resolve({
    required Size size,
    required EdgeInsets safeInsets,
    required WindowRegions regions,
    required NativeReaderLayoutSettings layout,
    required double header,
    required double footer,
    required bool prose,
    bool inlinePresentation = false,
  }) {
    final safe = safeInsets.deflateRect(Offset.zero & size);
    final margin = layout.horizontalMargin;
    final second = regions.second;
    final vertical = regions.sideBySide;
    final center = vertical
        ? (regions.first.right + second!.left) / 2
        : safe.center.dx;
    // The two page columns must be equal. On asymmetric displays, take
    // spare space from the outer edge rather than shifting the fold.
    final available =
        2 * (math.min(center - safe.left, safe.right - center) - margin);
    final height = safe.height - header - footer;
    // Restore the wider gutter before growing beyond two regular columns.
    final gap = math.max(
      (available - 2 * readerMinColumnWidth).clamp(
        _compactGap,
        readerColumnGap,
      ),
      vertical ? second!.left - regions.first.right + 2 * _hingeInset : 0.0,
    );
    final column = math.min(readerMaxPageWidth, (available - gap) / 2);
    // Allow book-sized columns in a landscape spread, but avoid tall
    // slivers of text on a portrait tablet. Never shrink the user's type.
    final minimum = vertical || safe.width > safe.height
        ? _compactColumn
        : readerMinColumnWidth;
    final spread =
        prose &&
        (second == null || vertical) &&
        column >= math.max(minimum, 17 * layout.cellWidth) &&
        height >= math.max(400, 12 * layout.lineHeight);

    final pane = spread || second == null
        ? safe
        : safe.intersect(regions.primary);
    final Rect body;
    if (spread) {
      body = Rect.fromLTWH(
        center - column - gap / 2,
        safe.top + header,
        2 * column + gap,
        height,
      );
    } else {
      // A cover, WebView or single text page must not bridge a hinge.
      final inner = math.max(0.0, pane.width - 2 * margin);
      final width = inlinePresentation
          ? inner
          : math.min(readerMaxPageWidth, inner);
      body = Rect.fromLTWH(
        pane.center.dx - width / 2,
        pane.top + header,
        width,
        math.max(0.0, pane.height - header - footer),
      );
    }
    return ReaderPageGeometry._(
      body,
      EdgeInsets.fromLTRB(
        body.left - safe.left,
        body.top - safe.top,
        safe.right - body.right,
        math.max(0, safe.bottom - body.bottom),
      ),
      spread ? 2 : 1,
      spread ? gap : readerColumnGap,
      EdgeInsets.fromLTRB(
        math.max(0, body.left - margin - safe.left),
        math.max(0, body.top - header - safe.top),
        math.max(0, safe.right - body.right - margin),
        math.max(0, safe.bottom - body.bottom - footer),
      ),
      spread && vertical ? gap : 0,
      EdgeInsets.fromLTRB(
        pane.left - safe.left,
        pane.top - safe.top,
        safe.right - pane.right,
        safe.bottom - pane.bottom,
      ),
    );
  }
}
