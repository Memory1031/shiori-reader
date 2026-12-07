import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../domain/models/models.dart';
import '../reader_inline_images.dart';
import 'block_style.dart';

/// A bounded optional layout may keep the ordinary paragraph unchanged.
final class ParagraphFlowUnavailable implements Exception {}

final _lineStartPunctuation = RegExp(
  r'^[\p{Pe}\p{Pf}、。，．！？：；,.!?;:]',
  unicode: true,
);
final _lineEndPunctuation = RegExp(r'^[\p{Ps}\p{Pi}]', unicode: true);

bool readerUsesParagraphFlow(ContentBlock block, TextDirection direction) =>
    direction == TextDirection.ltr &&
    block is ParagraphBlock &&
    (block.hangingIndentEm != null ||
        block.trailingLabelStart != null ||
        block.tableRow != null);

/// Transient source positions (code points) and shared measurement/paint boxes.
final class ParagraphFlowPiece {
  const ParagraphFlowPiece(
    this.start,
    this.end,
    this.rect,
    this.width, {
    this.label = false,
  });
  final int start, end;
  final Rect rect;
  final double width;
  final bool label;
}

final class ParagraphFlowLine {
  ParagraphFlowLine(
    this.start,
    this.end,
    this.top,
    this.height,
    List<ParagraphFlowPiece> pieces,
  ) : pieces = List.unmodifiable(pieces);
  final int start, end;
  final double top, height;
  final List<ParagraphFlowPiece> pieces;
}

final class ParagraphFlow {
  ParagraphFlow(
    List<ParagraphFlowLine> lines, {
    this.minimumHeight = 0,
    this.dividerX,
    this.dividerWidth = 0,
    this.dividerColor = 0xff000000,
  }) : lines = List.unmodifiable(lines);
  final List<ParagraphFlowLine> lines;

  /// A top-aligned cell must fit even when only a prefix of its neighbor fits.
  final double minimumHeight;
  final double? dividerX;
  final double dividerWidth;
  final int dividerColor;
  double heightThrough(ParagraphFlowLine line) =>
      math.max(minimumHeight, line.top + line.height);
  double get height => lines.isEmpty ? 0 : heightThrough(lines.last);
  int get end => lines.isEmpty ? 0 : lines.last.end;
  ParagraphFlow take(int count) => ParagraphFlow(
    lines.take(count).toList(),
    minimumHeight: minimumHeight,
    dividerX: dividerX,
    dividerWidth: dividerWidth,
    dividerColor: dividerColor,
  );

  /// Rebase both source offsets and paint geometry when selecting a suffix.
  ParagraphFlow sliceLines(int start, int count) {
    final origin = lines[start];
    return ParagraphFlow([
      for (final line in lines.skip(start).take(count))
        ParagraphFlowLine(
          line.start - origin.start,
          line.end - origin.start,
          line.top - origin.top,
          line.height,
          [
            for (final piece in line.pieces)
              ParagraphFlowPiece(
                piece.start - origin.start,
                piece.end - origin.start,
                piece.rect.translate(0, -origin.top),
                piece.width,
                label: piece.label,
              ),
          ],
        ),
    ]);
  }
}

/// Bounded to the current render chunk. A first line is special only at source
/// offset zero, independent of page/column/chunk boundaries. No text is added.
ParagraphFlow readerParagraphFlow({
  required ParagraphBlock block,
  List<InlineStack> stacks = const [],
  required String text,
  required int offset,
  required double width,
  required TextStyle style,
  required TextScaler scaler,
  ChapterKey? chapter,
  double? tableLeftWidth,
  double? readerFontSize,
  double pageHeight = double.infinity,
  double maxHeight = double.infinity,
  bool emergencyBreaks = false,
  int? maxLines,
  VoidCallback? onMeasure,
  Locale? locale,
  TextHeightBehavior? textHeightBehavior,
}) {
  final runes = text.runes.toList();
  String slice(int start, int end) =>
      String.fromCharCodes(runes.sublist(start, end));
  final em = scaler.scale(style.fontSize ?? 20);
  // Preserve the author value when at least four em remain; shrink only the
  // inset in constrained columns. Never shrink the user's body font.
  final inset = math.min(
    (block.hangingIndentEm ?? 0) * em,
    math.max(0.0, width - em * 4),
  );
  // Keep the existing indentation policy (including authored whitespace and
  // narrow-width limits), but express its measured width as source-free geometry.
  final prefix = readerIndentPrefix(
    block,
    offset == 0,
    width,
    style,
    scaler,
    chapter: chapter,
  );
  var firstInset = 0.0;
  if (prefix.isNotEmpty) {
    onMeasure?.call();
    final indent = TextPainter(
      text: TextSpan(text: prefix, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      locale: locale,
    )..layout(maxWidth: width);
    firstInset = indent.width.clamp(0.0, math.max(0.0, width - 1));
    indent.dispose();
  }
  final label = block.trailingLabelStart;
  final bodyEnd = label == null
      ? runes.length
      : (label - offset).clamp(0, runes.length);
  TextPainter painter(
    int start,
    int end,
    double available, {
    List<(int, int)>? collapsed,
  }) {
    onMeasure?.call();
    var source = slice(start, end);
    // Newline belongs to the source range but does not add an empty painted row.
    if (source.endsWith('\n')) source = source.substring(0, source.length - 1);
    return TextPainter(
        text: TextSpan(
          style: style,
          children: readerInlineSpans(
            text: source,
            onCollapsed: (start, length) => collapsed?.add((start, length)),
            offset: offset + start,
            images: block.inlineImages,
            ruby: block.inlineRuby,
            stacks: stacks,
            styles: block.inlineStyles,
            readerFontSize: readerFontSize,
            style: style,
            scaler: scaler,
            maxWidth: available,
            locale: locale,
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        locale: locale,
        textHeightBehavior: textHeightBehavior,
      )
      ..setPlaceholderDimensions(
        readerInlineDimensions(
          offset: offset + start,
          length: source.runes.length,
          images: block.inlineImages,
          ruby: block.inlineRuby,
          stacks: stacks,
          text: source,
          styles: block.inlineStyles,
          readerFontSize: readerFontSize,
          style: style,
          scaler: scaler,
          maxWidth: available,
          locale: locale,
        ),
      )
      ..layout(maxWidth: available);
  }

  ({int end, double height, double width, double baseline}) measure(
    int start,
    int end,
    double available,
  ) {
    final collapsed = <(int, int)>[];
    final p = painter(start, end, available, collapsed: collapsed);
    int stop = end;
    try {
      final metrics = p.computeLineMetrics();
      if (metrics.length > 1) {
        final second = metrics[1];
        final point = p.getPositionForOffset(
          Offset(0, second.baseline - second.ascent / 2),
        );
        final boundary = readerInlineSourceBoundary(
          slice(start, end),
          offset + start,
          block.inlineRuby,
          p.getLineBoundary(point).start,
          stacks: stacks,
          collapsed: collapsed,
        );
        var safe = 0;
        for (final cluster in slice(start, end).characters) {
          if (safe + cluster.length > boundary) break;
          safe += cluster.length;
        }
        stop = start + slice(start, end).substring(0, safe).runes.length;
      }
    } finally {
      p.dispose();
    }
    if (stop <= start) {
      final stack = stacks.where((s) => s.start == offset + start).firstOrNull;
      final ruby = block.inlineRuby
          .where((r) => r.start == offset + start)
          .firstOrNull;
      stop =
          start +
          (stack?.length ??
              ruby?.length ??
              slice(start, end).characters.first.runes.length);
    }
    if (emergencyBreaks && stop < end) {
      var candidate = stop;
      var found = false;
      // Reader fallback only: a small paired/common-punctuation guard, not a
      // CSS word-break implementation or a complete Unicode line-break table.
      for (var attempt = 0; attempt < 8 && candidate > start; attempt++) {
        final left = slice(start, candidate);
        final right = slice(candidate, end);
        final last = left.characters.lastOrNull;
        if (last != null &&
            left.trim().isNotEmpty &&
            !_lineStartPunctuation.hasMatch(right.characters.first) &&
            !_lineEndPunctuation.hasMatch(last)) {
          final check = painter(start, candidate, available);
          try {
            final metrics = check.computeLineMetrics();
            if (metrics.length == 1 && metrics.first.width <= available + .01) {
              stop = candidate;
              found = true;
              break;
            }
          } finally {
            check.dispose();
          }
        }
        if (last == null) break;
        candidate -= last.runes.length;
      }
      if (!found) throw ParagraphFlowUnavailable();
    }
    final line = painter(start, stop, available);
    try {
      final metrics = line.computeLineMetrics();
      if (emergencyBreaks &&
          (metrics.length != 1 || metrics.first.width > available + .01)) {
        throw ParagraphFlowUnavailable();
      }
      return (
        end: stop,
        height: line.height,
        width: metrics.isEmpty ? 0 : metrics.first.width,
        baseline: metrics.isEmpty ? line.height : metrics.first.baseline,
      );
    } finally {
      line.dispose();
    }
  }

  if (block.tableRow case final row?) {
    final naturalLeft =
        tableLeftWidth ??
        readerTableLabelWidth(block, style, scaler, locale: locale);
    final stacked = row.stackWhenNarrow && width - naturalLeft < 7 * em;
    final divider = row.dividerWidth;
    final lp = row.leftPaddingEm * em, rp = row.rightPaddingEm * em;
    // Preserve a readable right column at very narrow widths. The label can
    // wrap within its capped cell; source offsets still appear exactly once.
    final left = math.max(
      1.0,
      math.min(
        math.max(row.leftWidthEm * em, naturalLeft),
        width - lp - rp - divider - em,
      ),
    );
    final dividerX = math.min(width - 1, left + lp);
    final rightX = math.min(width - 1, dividerX + divider + rp);
    final available = math.max(1.0, width - rightX);
    final lines = <ParagraphFlowLine>[];
    var cursor = (row.rightStart - offset).clamp(0, runes.length);
    var top = 0.0;
    TextPainter? labelPainter;
    if (offset < row.leftEnd) {
      labelPainter = painter(
        0,
        (row.leftEnd - offset).clamp(0, runes.length),
        stacked ? width : left,
      );
    }
    final labelHeight = labelPainter?.height ?? 0.0;
    try {
      // Keep the stacked label with at least the first title line. Only an
      // unusually short viewport that cannot fit the pair may split them.
      if (stacked &&
          labelPainter != null &&
          cursor < runes.length &&
          labelHeight + measure(cursor, runes.length, width).height >
              pageHeight + .01) {
        lines.add(
          ParagraphFlowLine(0, cursor, 0, labelHeight, [
            ParagraphFlowPiece(
              0,
              (row.leftEnd - offset).clamp(0, runes.length),
              Rect.fromLTWH(0, 0, labelPainter.width, labelHeight),
              width,
            ),
          ]),
        );
        top = labelHeight;
      }
      while (cursor < runes.length) {
        if (top > maxHeight) break;
        final m = measure(cursor, runes.length, stacked ? width : available);
        final first = lines.isEmpty;
        final start = first ? 0 : cursor;
        final lead = first && stacked ? labelHeight : 0.0;
        final rowHeight = lead + m.height;
        final endsRow = offset + m.end == block.text.runes.length;
        // The right cell advances by its own line height. Only the fragment's
        // extent (and final gap) must also contain the independently laid-out label.
        final lastExtent = math.max(rowHeight, labelHeight - top);
        final h = endsRow
            ? lastExtent +
                  math.min(
                    row.gapAfterEm * em,
                    math.max(0.0, pageHeight - lastExtent),
                  )
            : rowHeight;
        lines.add(
          ParagraphFlowLine(start, m.end, top, h, [
            if (first && labelPainter != null)
              ParagraphFlowPiece(
                0,
                (row.leftEnd - offset).clamp(0, runes.length),
                Rect.fromLTWH(0, top, labelPainter.width, labelPainter.height),
                stacked ? width : left,
              ),
            ParagraphFlowPiece(
              cursor,
              m.end,
              Rect.fromLTWH(
                stacked ? 0 : rightX,
                top + lead,
                m.width,
                m.height,
              ),
              stacked ? width : available,
            ),
          ]),
        );
        top += rowHeight;
        cursor = m.end;
      }
    } finally {
      labelPainter?.dispose();
    }
    return ParagraphFlow(
      lines,
      minimumHeight: labelHeight,
      dividerX: dividerX,
      dividerWidth: divider,
      dividerColor: row.dividerColor,
    );
  }

  final lines = <ParagraphFlowLine>[];
  var cursor = 0;
  var top = 0.0;
  var lastBaseline = 0.0;
  while (cursor < bodyEnd) {
    if (maxLines != null && lines.length >= maxLines) {
      throw ParagraphFlowUnavailable();
    }
    if (top > maxHeight) return ParagraphFlow(lines);
    final x = offset + cursor == 0 ? firstInset : inset;
    final available = math.max(1.0, width - x);
    final m = measure(cursor, bodyEnd, available);
    lines.add(
      ParagraphFlowLine(cursor, m.end, top, m.height, [
        ParagraphFlowPiece(
          cursor,
          m.end,
          Rect.fromLTWH(x, top, m.width, m.height),
          available,
        ),
      ]),
    );
    cursor = m.end;
    top += m.height;
    lastBaseline = m.baseline;
  }
  while (cursor < runes.length) {
    if (top > maxHeight) return ParagraphFlow(lines);
    final m = measure(cursor, runes.length, width);
    final previous = lines.lastOrNull;
    final sameLine =
        cursor == bodyEnd &&
        previous != null &&
        m.end == runes.length &&
        !slice(previous.start, previous.end).endsWith('\n') &&
        previous.pieces.last.rect.right + em * .25 <= width - m.width;
    if (sameLine) {
      lines.removeLast();
      final baseline = math.max(lastBaseline, m.baseline);
      final h = math.max(
        previous.height + baseline - lastBaseline,
        m.height + baseline - m.baseline,
      );
      lines.add(
        ParagraphFlowLine(previous.start, m.end, previous.top, h, [
          for (final piece in previous.pieces)
            ParagraphFlowPiece(
              piece.start,
              piece.end,
              piece.rect.translate(0, baseline - lastBaseline),
              piece.width,
            ),
          ParagraphFlowPiece(
            cursor,
            m.end,
            Rect.fromLTWH(
              width - m.width,
              previous.top + baseline - m.baseline,
              m.width,
              m.height,
            ),
            m.width + .001,
            label: true,
          ),
        ]),
      );
      top = previous.top + h;
    } else {
      lines.add(
        ParagraphFlowLine(cursor, m.end, top, m.height, [
          ParagraphFlowPiece(
            cursor,
            m.end,
            Rect.fromLTWH(width - m.width, top, m.width, m.height),
            m.width + .001,
            label: true,
          ),
        ]),
      );
      top += m.height;
    }
    cursor = m.end;
  }
  return ParagraphFlow(lines);
}

/// Measures only the short source label, never the right-hand prose.
double readerTableLabelWidth(
  ParagraphBlock block,
  TextStyle style,
  TextScaler scaler, {
  Locale? locale,
}) {
  final row = block.tableRow!;
  final label = String.fromCharCodes(block.text.runes.take(row.leftEnd));
  final painter =
      TextPainter(
          text: TextSpan(
            style: style,
            children: readerInlineSpans(
              text: label,
              offset: 0,
              images: const [],
              ruby: const [],
              styles: block.inlineStyles,
              style: style,
              scaler: scaler,
              maxWidth: double.infinity,
              locale: locale,
            ),
          ),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          locale: locale,
        )
        ..setPlaceholderDimensions(
          readerInlineDimensions(
            offset: 0,
            length: label.runes.length,
            text: label,
            images: const [],
            styles: block.inlineStyles,
            style: style,
            scaler: scaler,
            maxWidth: double.infinity,
            locale: locale,
          ),
        )
        ..layout();
  try {
    return painter.width + .01;
  } finally {
    painter.dispose();
  }
}
