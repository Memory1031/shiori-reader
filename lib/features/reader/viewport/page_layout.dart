import 'dart:math' as math;
import 'paragraph_flow.dart';
import 'package:flutter/material.dart';

import '../../../domain/models/models.dart';
import 'render_chunk.dart';
import '../position/position_resolver.dart';
import 'block_style.dart';
import 'reader_box.dart';
import '../reader_inline_images.dart';
import '../reader_audio.dart' show readerAudioExtent;
import '../reader_image.dart';
import '../reader_margin.dart';

/// A cursor in transient chunks; exposed/persisted positions always use Domain.
final class PageCursor {
  const PageCursor(this.unit, this.offset);
  final int unit;
  final int offset;
}

final class PageFragment {
  const PageFragment(
    this.unit,
    this.start,
    this.end,
    this.height,
    this.text, {
    this.flow,
    this.linkLayout,
    this.boxTop = 0,
    this.boxBottom = 0,
    this.boxContentHeight,
    this.spacingBefore,
    this.spacingAfter,
  });
  final int unit;
  final int start;
  final int end;
  final double height;
  final String? text;
  final double boxTop, boxBottom;

  /// Actual placeholder row reservation, shared with the painted box geometry.
  final double? boxContentHeight;

  /// Explicit text margins when a source separator owns the transition.
  /// Null keeps the ordinary EPUB/online block rhythm.
  final double? spacingBefore, spacingAfter;
  final ParagraphFlow? flow;
  final ReaderLinkLayout? linkLayout;
}

final class ReaderPage {
  ReaderPage(
    this.start,
    this.end,
    List<PageFragment> fragments, {
    this.columnBreak,
    this.fullWidth = false,
    this.centered = false,
    PageCursor? visibleStart,
  }) : fragments = List.unmodifiable(fragments),
       _visibleStart = visibleStart;
  final PageCursor start;
  final PageCursor end;
  final List<PageFragment> fragments;
  final int? columnBreak;
  final bool fullWidth;

  /// Standalone full-page images center vertically instead of hugging the top.
  final bool centered;

  /// Visual whitespace normalization does not change the page's cursor range.
  final PageCursor? _visibleStart;
  PageCursor get visibleStart =>
      _visibleStart ??
      (fragments.isEmpty
          ? start
          : PageCursor(fragments.first.unit, fragments.first.start));
}

enum _IndentState { unchanged, geometric, unavailable }

final _indentUnsafeText = RegExp(r'^[\s　]|[\n\r\u00a0\u202f\u2060]');

/// Forward layout measures bounded chunks without a global page count. Cold
/// reverse spread layout replays the prefix to recover canonical pairing;
/// the viewport normally reuses PageBoundaries from its incremental forward seek.
final class PageLayout {
  PageLayout({
    required this.index,
    required this.width,
    required this.height,
    required this.style,
    required this.scaler,
    required this.direction,
    this.imageHeights = const {},
    this.imageExtent,
    this.locale,
    this.textHeightBehavior,
    this.paragraphSpacing = 16,
    this.txtBlankLines = TxtBlankLineMode.merge,
    this.columns = 1,
    this.columnGap = readerColumnGap,
  }) {
    if (width < 1 ||
        height < 1 ||
        (columns != 1 && columns != 2) ||
        columnGap < 0 ||
        !columnGap.isFinite) {
      throw ArgumentError('Page needs positive dimensions');
    }
  }
  final ChunkIndex index;
  final double width;
  final double height;
  final TextStyle style;
  final double paragraphSpacing;
  final TxtBlankLineMode txtBlankLines;
  final int columns;
  final double columnGap;
  final TextScaler scaler;
  final TextDirection direction;
  final Locale? locale;
  final TextHeightBehavior? textHeightBehavior;
  final Map<MediaRef, double> imageHeights;
  final double Function(ImageBlock)? imageExtent;
  int measuredChunks = 0;

  // Scale, direction and locale are fixed for this layout. A subtitle can
  // still resolve to a different style than the surrounding paragraphs.
  (TextStyle, double)? _cell;
  double _measureCell(TextStyle actual) {
    final last = _cell;
    if (last != null && last.$1 == actual) return last.$2;
    final width = readerCellWidth(actual, scaler, direction, locale);
    _cell = (actual, width);
    return width;
  }

  // A plain slice that could not fit even one line at the column bottom
  // may fit intact on the very next attempt. Never keep a painter or page.
  ({int block, int offset, bool startsBlock, String text, double height})?
  _retry;

  // Cheap decisions live with this immutable layout. Only complete, bounded
  // first-chunk flows use an LRU; eviction never triggers a chapter scan.
  final _indentStates = <int, _IndentState>{};
  final _indentFlows = <int, ParagraphFlow>{};
  final _indentChunks = <int, RenderChunk>{};
  RenderChunk _indentChunk(int block) => _indentChunks.putIfAbsent(block, () {
    var lo = 0, hi = index.chunks.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (index.chunks[mid].blockIndex < block) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return index.chunks[lo];
  });
  @visibleForTesting
  int indentAttempts = 0;
  @visibleForTesting
  int indentMeasurements = 0;
  @visibleForTesting
  int get cachedIndentFlows => _indentFlows.length;

  bool _indentEligible(int blockIndex) {
    final chunk = _indentChunk(blockIndex);
    final block = index.content.blocks[blockIndex];
    return direction == TextDirection.ltr &&
        block is ParagraphBlock &&
        block.effectiveAlignment == ParagraphAlignment.start &&
        block.box == null &&
        block.layout == null &&
        block.hangingIndentEm == null &&
        block.trailingLabelStart == null &&
        block.tableRow == null &&
        block.linkDecoration == null &&
        block.inlineStyles.isEmpty &&
        block.inlineImages.isEmpty &&
        block.inlineRuby.isEmpty &&
        block.inlineStacks.isEmpty &&
        chunk.end <= 800 &&
        !_indentUnsafeText.hasMatch(chunk.text ?? '');
  }

  ParagraphFlow? _buildIndent(int blockIndex, double textWidth) {
    // Record failure before measuring, including exhausted candidate/line
    // budgets. Subsequent visits retain the ordinary layout without retrying.
    _indentStates[blockIndex] = _IndentState.unavailable;
    indentAttempts++;
    final chunk = _indentChunk(blockIndex);
    final block = index.content.blocks[blockIndex] as ParagraphBlock;
    try {
      final flow = readerParagraphFlow(
        block: block,
        text: chunk.text!,
        offset: 0,
        width: textWidth,
        chapter: index.content.key,
        style: readerBlockStyle(block, style, chapter: index.content.key),
        readerFontSize: style.fontSize,
        scaler: scaler,
        locale: locale,
        textHeightBehavior: textHeightBehavior,
        emergencyBreaks: true,
        maxLines: 64,
        onMeasure: () => indentMeasurements++,
      );
      _indentStates[blockIndex] = _IndentState.geometric;
      _indentFlows.remove(blockIndex);
      _indentFlows[blockIndex] = flow;
      if (_indentFlows.length > 32) {
        _indentFlows.remove(_indentFlows.keys.first);
      }
      return flow;
    } on ParagraphFlowUnavailable {
      return null;
    }
  }

  ParagraphFlow? _knownIndent(
    int blockIndex,
    int offset,
    int length,
    double textWidth,
  ) {
    if (_indentStates[blockIndex] != _IndentState.geometric) return null;
    if (offset + length > _indentChunk(blockIndex).end) return null;
    var flow = _indentFlows.remove(blockIndex);
    if (flow == null) {
      flow = _buildIndent(blockIndex, textWidth);
    } else {
      _indentFlows[blockIndex] = flow;
    }
    if (flow == null) return null;
    final start = flow.lines.indexWhere((line) => line.start == offset);
    final end = flow.lines.indexWhere((line) => line.end == offset + length);
    return start < 0 || end < start
        ? null
        : flow.sliceLines(start, end - start + 1);
  }

  // ChunkIndex already counted each immutable source block; deep seeks must
  // not traverse a multi-million-character paragraph again for every page.
  late final _blockLengths = <int, int>{
    for (final chunk in index.chunks) chunk.blockIndex: chunk.total,
  };
  late final Map<int, double> _tableWidths = () {
    final widths = <int, double>{};
    for (final block in index.content.blocks) {
      if (block is! ParagraphBlock || block.tableRow == null) continue;
      final group = block.tableRow!.group;
      final measured = readerTableLabelWidth(
        block,
        readerBlockStyle(block, style, chapter: index.content.key),
        scaler,
        locale: locale,
      );
      if (measured > (widths[group] ?? 0)) widths[group] = measured;
    }
    return widths;
  }();
  int _length(int unit) =>
      (index.chunks[unit].text?.runes.length ?? 1).clamp(1, 1000000000);
  // Stable for the whole layout, never dependent on remaining page space.
  late final Map<ContentBlock, List<InlineStack>> _stacks = {};
  List<InlineStack> inlineStacks(ContentBlock block) =>
      _stacks.putIfAbsent(block, () {
        if (direction != TextDirection.ltr || block.inlineStacks.isEmpty) {
          return const [];
        }
        final text = switch (block) {
          ParagraphBlock(:final text) || HeadingBlock(:final text) => text,
          _ => '',
        };
        final bs = readerBlockStyle(block, style, chapter: index.content.key);
        var w = readerBlockWidth(
          block,
          width,
          style,
          scaler,
          direction,
          chapter: index.content.key,
          locale: locale,
          measureCell: _measureCell,
        );
        if (block is ParagraphBlock && block.hangingIndentEm != null) {
          w -= math.min(
            block.hangingIndentEm! * scaler.scale(style.fontSize ?? 20),
            math.max(0, w - 4 * scaler.scale(style.fontSize ?? 20)),
          );
        }
        final accepted = block.inlineStacks.where((stack) {
          final l = readerStackLayout(
            text: String.fromCharCodes(
              text.runes.skip(stack.start).take(stack.length),
            ),
            stack: stack,
            styles: block.inlineStyles,
            style: bs,
            readerFontSize: style.fontSize,
            scaler: scaler,
            direction: direction,
            locale: locale,
          );
          return l.geometry.size.width <= w + .01;
        }).toList();
        return _mixedStacks(block, accepted, bs, w);
      });

  List<InlineStack> _mixedStacks(
    ContentBlock block,
    List<InlineStack> accepted,
    TextStyle blockStyle,
    double textWidth,
  ) {
    final blockIndex = index.content.blocks.indexOf(block);
    final chunks = index.chunks.where((c) => c.blockIndex == blockIndex);
    final spacing = readerBlockSpacing(
      block,
      paragraphSpacing,
      pageHeight: height,
      chapter: index.content.key,
    );
    // Resolve before publishing any page/cursor. An unwrapped authored row is
    // a conservative baseline envelope for every soft-wrapped subset, including
    // page fragments starting at a different source offset. Hard source breaks
    // remain intact. Only bounded chunks containing active units are measured.
    while (accepted.isNotEmpty) {
      final rejected = <InlineStack>{};
      for (final chunk in chunks) {
        final text = chunk.text;
        if (text == null ||
            !accepted.any(
              (s) => s.start >= chunk.start && s.end <= chunk.end,
            )) {
          continue;
        }
        final collapsed = <(int, int)>[];
        final dimensions = <PlaceholderDimensions>[];
        final p =
            TextPainter(
                text: TextSpan(
                  style: blockStyle,
                  children: [
                    const TextSpan(text: '口'),
                    ...readerInlineSpans(
                      dimensions: dimensions,
                      text: text,
                      onCollapsed: (start, length) =>
                          collapsed.add((start, length)),
                      offset: chunk.start,
                      images: block.inlineImages,
                      ruby: block.inlineRuby,
                      stacks: accepted,
                      styles: block.inlineStyles,
                      style: blockStyle,
                      readerFontSize: style.fontSize,
                      scaler: scaler,
                      direction: direction,
                      locale: locale,
                      maxWidth: textWidth,
                    ),
                  ],
                ),
                textDirection: direction,
                textScaler: scaler,
                locale: locale,
                textHeightBehavior: textHeightBehavior,
              )
              ..setPlaceholderDimensions(dimensions)
              ..layout();
        try {
          final lines = p.computeLineMetrics();
          final leading = math.max(
            0.0,
            p.height - lines.fold<double>(0, (h, line) => h + line.height),
          );
          for (final line in lines) {
            final rowHeight = line.height + leading;
            final edges = readerBoxEdges(
              index.content,
              blockIndex,
              width: width,
              style: style,
              scaler: scaler,
              pageHeight: height,
              minimumContentHeight: rowHeight,
            );
            if (rowHeight + edges.top + edges.bottom + spacing <=
                height + .01) {
              continue;
            }
            final boundary = p.getLineBoundary(
              p.getPositionForOffset(
                Offset(0, line.baseline - line.ascent * .5),
              ),
            );
            int source(int display) =>
                chunk.start +
                text
                    .substring(
                      0,
                      readerInlineSourceBoundary(
                        text,
                        chunk.start,
                        block.inlineRuby,
                        (display - 1).clamp(0, text.length),
                        stacks: accepted,
                        collapsed: collapsed,
                      ),
                    )
                    .runes
                    .length;
            final start = source(boundary.start), end = source(boundary.end);
            rejected.addAll(
              accepted.where((s) => s.start < end && start < s.end),
            );
          }
        } finally {
          p.dispose();
        }
      }
      if (rejected.isEmpty) break;
      // Strictly shrinking (at most 64 units), never retrying an unchanged cursor.
      accepted.removeWhere(rejected.contains);
    }
    return List.unmodifiable(accepted);
  }

  PageCursor normalize(PageCursor cursor) {
    var unit = cursor.unit;
    var offset = cursor.offset;
    while (unit < index.chunks.length && offset >= _length(unit)) {
      offset -= _length(unit);
      unit++;
    }
    return PageCursor(unit, offset);
  }

  PageCursor cursor(ReaderPosition? position) {
    final resolved = index.resolve(position);
    final chunk = index.chunks[resolved.chunk];
    if (chunk.text == null) return PageCursor(resolved.chunk, 0);
    final desired =
        (readerCharacterOffset(resolved.fraction, chunk.total) - chunk.start)
            .clamp(0, (chunk.end - chunk.start - 1).clamp(0, chunk.total));
    var offset = 0;
    for (final grapheme in chunk.text!.characters) {
      final next = offset + grapheme.runes.length;
      if (next > desired) break;
      offset = next;
    }
    final block = index.content.blocks[chunk.blockIndex];
    for (final stack in inlineStacks(block)) {
      if (stack.start < chunk.start + offset &&
          chunk.start + offset < stack.end) {
        offset = stack.start - chunk.start;
      }
    }
    for (final range in block.inlineStyles.where(
      (s) => s.superscript && s.length <= 16,
    )) {
      if (range.start < chunk.start + offset &&
          chunk.start + offset < range.start + range.length) {
        offset = (range.start - chunk.start).clamp(0, chunk.text!.runes.length);
        break;
      }
    }
    for (final ruby in block.inlineRuby) {
      if (ruby.start < chunk.start + offset &&
          chunk.start + offset < ruby.end) {
        offset = ruby.start - chunk.start;
        break;
      }
    }
    return normalize(PageCursor(resolved.chunk, offset));
  }

  ReaderPosition position(PageCursor cursor) {
    if (cursor.unit >= index.chunks.length) {
      return index.position(index.chunks.length - 1, 1);
    }
    final chunk = index.chunks[cursor.unit];
    return index.position(
      cursor.unit,
      chunk.total == 0 ? 0 : (chunk.start + cursor.offset) / chunk.total,
    );
  }

  String _slice(String text, int start, int end) =>
      String.fromCharCodes(text.runes.skip(start).take(end - start));
  ({
    String text,
    int count,
    double height,
    double boxTop,
    double boxBottom,
    double? boxContentHeight,
    ParagraphFlow? flow,
    ReaderLinkLayout? linkLayout,
  })?
  _fitIndent(
    ParagraphFlow flow,
    String text,
    double available,
    bool backwards,
    ContentBlock block,
  ) {
    final spacing = readerBlockSpacing(
      block,
      paragraphSpacing,
      chapter: index.content.key,
      pageHeight: height,
    );
    var used = spacing;
    var count = 0;
    for (final line in backwards ? flow.lines.reversed : flow.lines) {
      if (used + line.height > available + .01) break;
      used += line.height;
      count++;
    }
    if (count == 0) return null;
    final start = backwards ? flow.lines.length - count : 0;
    final first = flow.lines[start].start;
    final last = flow.lines[start + count - 1].end;
    return (
      text: _slice(text, first, last),
      count: last - first,
      height: used,
      boxTop: 0,
      boxBottom: 0,
      boxContentHeight: null,
      flow: flow.sliceLines(start, count),
      linkLayout: null,
    );
  }

  ({
    String text,
    int count,
    double height,
    double boxTop,
    double boxBottom,
    double? boxContentHeight,
    ParagraphFlow? flow,
    ReaderLinkLayout? linkLayout,
  })?
  _fit(
    String text,
    double available, {
    required bool backwards,
    required ContentBlock block,
    required bool startsBlock,
    required int blockOffset,
    required int blockIndex,
  }) {
    final separator =
        index.content.lineSeparated &&
        text.endsWith('\n') &&
        blockOffset + text.runes.length == _blockLengths[blockIndex];
    final visible = separator ? text.substring(0, text.length - 1) : text;
    final fitted = _fitText(
      visible,
      available,
      backwards: backwards,
      block: block,
      startsBlock: startsBlock,
      blockOffset: blockOffset,
      blockIndex: blockIndex,
    );
    if (fitted == null) return null;
    // Consume the unpainted separator with the last visible line, including
    // reverse slices. It must never create its own page or shift source anchors.
    final consume =
        separator && (backwards || fitted.count == visible.runes.length);
    return (
      text: fitted.text,
      count: fitted.count + (consume ? 1 : 0),
      height: fitted.height,
      boxTop: fitted.boxTop,
      boxBottom: fitted.boxBottom,
      boxContentHeight: fitted.boxContentHeight,
      flow: fitted.flow,
      linkLayout: fitted.linkLayout,
    );
  }

  ({
    String text,
    int count,
    double height,
    double boxTop,
    double boxBottom,
    double? boxContentHeight,
    ParagraphFlow? flow,
    ReaderLinkLayout? linkLayout,
  })?
  _fitText(
    String text,
    double available, {
    required bool backwards,
    required ContentBlock block,
    required bool startsBlock,
    required int blockOffset,
    required int blockIndex,
  }) {
    final retry = _retry;
    _retry = null;
    final reuse =
        retry != null &&
        !backwards &&
        retry.block == blockIndex &&
        retry.offset == blockOffset &&
        retry.startsBlock == startsBlock &&
        retry.text == text &&
        retry.height <= available + .01;
    if (reuse || text.isEmpty) {
      return (
        text: text,
        count: text.runes.length,
        height: reuse ? retry.height : 16.0,
        boxTop: 0,
        boxBottom: 0,
        boxContentHeight: null,
        flow: null,
        linkLayout: null,
      );
    }
    measuredChunks++;
    final textWidth = readerBlockWidth(
      block,
      width,
      style,
      scaler,
      direction,
      chapter: index.content.key,
      locale: locale,
      measureCell: _measureCell,
    );
    if (block is ParagraphBlock &&
        block.linkDecoration != null &&
        blockOffset == 0 &&
        text.runes.length == _blockLengths[blockIndex]) {
      final box = block.linkDecoration!.onBlock
          ? readerBlockBoxes(
              block,
              width,
              style,
              scaler,
              pageHeight: height,
            ).outer
          : null;
      final link = readerLinkLayout(
        block,
        textWidth,
        style,
        scaler,
        direction,
        locale: locale,
        heightBehavior: textHeightBehavior,
        chapter: index.content.key,
        box: box,
      )!;
      final edges = readerBoxEdges(
        index.content,
        blockIndex,
        width: width,
        style: style,
        scaler: scaler,
        pageHeight: height,
      );
      final spacing = readerBlockSpacing(
        block,
        paragraphSpacing,
        chapter: index.content.key,
        pageHeight: height,
      );
      final top = edges.top - (box?.paddingTop ?? 0);
      final bottom = edges.bottom - (box?.paddingBottom ?? 0);
      final total = link.height + top + bottom + spacing;
      // Move an intact label to the next page; too-tall labels lose decoration
      // and use the ordinary source-preserving text pagination below.
      if (total <= height + .01) {
        if (total > available + .01) return null;
        return (
          text: text,
          count: text.runes.length,
          height: total,
          boxTop: top,
          boxBottom: bottom,
          boxContentHeight: null,
          flow: null,
          linkLayout: link,
        );
      }
    }
    final table = block is ParagraphBlock ? block.tableRow : null;
    final em = scaler.scale(style.fontSize ?? 20);
    final tableFits =
        table == null ||
        table.stackWhenNarrow ||
        ((_tableWidths[table.group] ?? 0) > table.leftWidthEm * em
                    ? _tableWidths[table.group]!
                    : table.leftWidthEm * em) +
                (table.leftPaddingEm + table.rightPaddingEm) * em +
                table.dividerWidth <=
            textWidth - em;
    final knownIndent = available > 0
        ? _knownIndent(blockIndex, blockOffset, text.runes.length, textWidth)
        : null;
    if (knownIndent != null) {
      return _fitIndent(knownIndent, text, available, backwards, block);
    }
    if (readerUsesParagraphFlow(block, direction) && tableFits) {
      final paragraph = block as ParagraphBlock;
      var edges = readerBoxEdges(
        index.content,
        blockIndex,
        width: width,
        style: style,
        scaler: scaler,
        pageHeight: height,
      );
      var top = startsBlock ? edges.top : 0.0;
      final spacing = readerBlockSpacing(
        block,
        paragraphSpacing,
        pageHeight: height,
        chapter: index.content.key,
      );
      ParagraphFlow measureFlow(double contentHeight) => readerParagraphFlow(
        block: paragraph,
        stacks: inlineStacks(paragraph),
        tableLeftWidth: paragraph.tableRow == null
            ? null
            : _tableWidths[paragraph.tableRow!.group],
        chapter: index.content.key,
        text: text,
        offset: blockOffset,
        maxHeight: available,
        pageHeight: contentHeight,
        width: textWidth,
        style: readerBlockStyle(block, style, chapter: index.content.key),
        readerFontSize: style.fontSize,
        scaler: scaler,
        locale: locale,
        textHeightBehavior: textHeightBehavior,
      );
      var flow = measureFlow(
        (height - top - edges.bottom - spacing).clamp(0.0, height),
      );
      double? boxContentHeight;
      if ((block.box != null || block.layout != null) &&
          (block.inlineStyles.any((s) => s.superscript) ||
              block.inlineImages.isNotEmpty ||
              block.inlineRuby.isNotEmpty ||
              inlineStacks(block).isNotEmpty)) {
        boxContentHeight = flow.lines.fold<double>(
          flow.minimumHeight,
          (h, line) => math.max(h, line.height),
        );
        edges = readerBoxEdges(
          index.content,
          blockIndex,
          width: width,
          style: style,
          scaler: scaler,
          pageHeight: height,
          minimumContentHeight: boxContentHeight,
        );
        top = startsBlock ? edges.top : 0.0;
        flow = measureFlow(
          (height - top - edges.bottom - spacing).clamp(0.0, height),
        );
      }
      var count = 0;
      for (final line in flow.lines) {
        final bottom = blockOffset + line.end == _blockLengths[blockIndex]
            ? edges.bottom
            : 0.0;
        if (flow.heightThrough(line) + spacing + top + bottom >
            available + .01) {
          break;
        }
        count++;
      }
      if (count == 0) return null;
      final selected = flow.take(count);
      final bottom = blockOffset + selected.end == _blockLengths[blockIndex]
          ? edges.bottom
          : 0.0;
      return (
        text: _slice(text, 0, selected.end),
        count: selected.end,
        height: selected.height + spacing + top + bottom,
        boxTop: top,
        boxBottom: bottom,
        boxContentHeight: boxContentHeight,
        flow: selected,
        linkLayout: null,
      );
    }
    final prefix = readerIndentPrefix(
      block,
      startsBlock,
      textWidth,
      style,
      scaler,
      chapter: index.content.key,
    );
    final blockStyle = readerBlockStyle(
      block,
      style,
      chapter: index.content.key,
    );
    final collapsed = <(int, int)>[];
    final dimensions = <PlaceholderDimensions>[];
    final painter =
        TextPainter(
            text: TextSpan(
              children: [
                TextSpan(text: prefix),
                ...readerInlineSpans(
                  dimensions: dimensions,
                  text: text,
                  onCollapsed: (start, length) =>
                      collapsed.add((start, length)),
                  offset: blockOffset,
                  images: block.inlineImages,
                  ruby: block.inlineRuby,
                  stacks: inlineStacks(block),
                  scaler: scaler,
                  direction: direction,
                  locale: locale,
                  maxWidth: textWidth,
                  styles: block.inlineStyles,
                  style: blockStyle,
                  readerFontSize: style.fontSize,
                ),
              ],
              style: blockStyle,
            ),
            textDirection: direction,
            locale: locale,
            textHeightBehavior: textHeightBehavior,
            textScaler: scaler,
            textAlign: readerBlockAlign(block, chapter: index.content.key),
          )
          ..setPlaceholderDimensions(dimensions)
          ..layout(maxWidth: textWidth);
    try {
      final lines = painter.computeLineMetrics();
      if (available > 0 &&
          startsBlock &&
          blockOffset == 0 &&
          prefix.isNotEmpty &&
          !_indentStates.containsKey(blockIndex)) {
        if (!_indentEligible(blockIndex)) {
          _indentStates[blockIndex] = _IndentState.unavailable;
        } else if (lines.length > 1 &&
            painter.getLineBoundary(const TextPosition(offset: 0)).end <=
                prefix.length) {
          if (_buildIndent(blockIndex, textWidth) != null) {
            final selected = _knownIndent(
              blockIndex,
              0,
              text.runes.length,
              textWidth,
            );
            if (selected != null) {
              return _fitIndent(selected, text, available, backwards, block);
            }
          }
        } else if (text.runes.length == _indentChunk(blockIndex).end) {
          _indentStates[blockIndex] = _IndentState.unchanged;
        }
      }
      double? boxContentHeight;
      if ((block.box != null || block.layout != null) &&
          (block.inlineStyles.any((s) => s.superscript) ||
              block.inlineImages.isNotEmpty ||
              block.inlineRuby.isNotEmpty ||
              inlineStacks(block).isNotEmpty)) {
        // Placeholder-only rows can have paragraph leading beyond line metrics.
        // Reserve the measured tallest row and that leading, not just font size.
        final rowHeight = lines.fold<double>(
          0,
          (h, line) => math.max(h, line.height),
        );
        final lineHeight = lines.fold<double>(0, (h, line) => h + line.height);
        boxContentHeight =
            rowHeight + math.max(0.0, painter.height - lineHeight);
      }
      final edges = readerBoxEdges(
        index.content,
        blockIndex,
        width: width,
        style: style,
        scaler: scaler,
        pageHeight: height,
        minimumContentHeight: boxContentHeight,
      );
      final blockLength = _blockLengths[blockIndex];
      final top = startsBlock ? edges.top : 0.0;
      final bottom = blockOffset + text.runes.length == blockLength
          ? edges.bottom
          : 0.0;
      final spacing = index.content.lineSeparated
          ? 0.0
          : readerBlockSpacing(
              block,
              paragraphSpacing,
              pageHeight: height,
              chapter: index.content.key,
            );
      // Placeholder-only lines can report shorter line metrics than their
      // paragraph: Flutter still reserves leading around the inline image.
      final fullHeight = painter.height + spacing + top + bottom;
      if (fullHeight <= available + .01) {
        return (
          text: text,
          count: text.runes.length,
          height: fullHeight,
          boxTop: top,
          boxBottom: bottom,
          boxContentHeight: boxContentHeight,
          flow: null,
          linkLayout: null,
        );
      }
      // A split box keeps only its outermost top/bottom edges, like CSS slice.
      final keptTop = backwards ? 0.0 : top;
      final keptBottom = backwards ? bottom : 0.0;
      var used = spacing + keptTop + keptBottom;
      var count = 0;
      for (final line in backwards ? lines.reversed : lines) {
        if (used + line.height > available + .01) break;
        used += line.height;
        count++;
      }
      if (count == 0) {
        if (!backwards &&
            fullHeight <= height + .01 &&
            prefix.isEmpty &&
            block is ParagraphBlock &&
            block.box == null &&
            block.layout == null &&
            block.tableRow == null &&
            block.linkDecoration == null &&
            block.hangingIndentEm == null &&
            block.trailingLabelStart == null &&
            block.inlineStyles.isEmpty &&
            block.inlineImages.isEmpty &&
            block.inlineRuby.isEmpty &&
            block.inlineStacks.isEmpty &&
            _indentStates[blockIndex] != _IndentState.geometric) {
          _retry = (
            block: blockIndex,
            offset: blockOffset,
            startsBlock: startsBlock,
            text: text,
            height: fullHeight,
          );
        }
        return null;
      }
      if (count == lines.length) {
        // Text fits but the terminating box padding does not; move one line.
        count--;
        if (count == 0) return null;
        used -= (backwards ? lines.first : lines.last).height;
      }
      final boundaryLine = backwards
          ? lines[lines.length - count]
          : lines[count];
      final point = painter.getPositionForOffset(
        Offset(
          direction == TextDirection.ltr ? 0 : textWidth,
          boundaryLine.baseline - boundaryLine.ascent * .5,
        ),
      );
      var boundary = readerInlineSourceBoundary(
        text,
        blockOffset,
        block.inlineRuby,
        (painter.getLineBoundary(point).start - prefix.length).clamp(
          0,
          text.length,
        ),
        stacks: inlineStacks(block),
        collapsed: collapsed,
      );
      // A Flutter line break is normally grapheme-safe; snap defensively.
      var safe = 0;
      for (final grapheme in text.characters) {
        if (safe + grapheme.length > boundary) break;
        safe += grapheme.length;
      }
      boundary = safe;
      final selected = backwards
          ? text.substring(boundary)
          : text.substring(0, boundary);
      if (selected.isEmpty) return null;
      if (block.inlineStyles.any((s) => s.superscript) ||
          block.inlineImages.isNotEmpty ||
          block.inlineRuby.isNotEmpty ||
          inlineStacks(block).isNotEmpty) {
        // A new fragment has its own leading and placeholder baselines.
        // Measure the strictly shorter slice instead of summing line heights.
        if (selected.length >= text.length) return null;
        return _fit(
          selected,
          available,
          backwards: backwards,
          block: block,
          startsBlock: !backwards && startsBlock,
          blockOffset: backwards
              ? blockOffset + text.runes.length - selected.runes.length
              : blockOffset,
          blockIndex: blockIndex,
        );
      }
      return (
        text: selected,
        count: selected.runes.length,
        height: used,
        boxTop: keptTop,
        boxBottom: keptBottom,
        boxContentHeight: boxContentHeight,
        flow: null,
        linkLayout: null,
      );
    } finally {
      painter.dispose();
    }
  }

  double _objectHeight(int unit) {
    final at = index.chunks[unit].blockIndex, block = index.content.blocks[at];
    final objectWidth = columns == 2 && unit == _standaloneImageUnit
        ? (width * columns + (columns - 1) * columnGap).clamp(
            0.0,
            readerMaxPageWidth,
          )
        : width;
    final edges = readerBoxEdges(
      index.content,
      at,
      width: objectWidth,
      style: style,
      scaler: scaler,
      pageHeight: height,
    );
    final body = block is ImageBlock
        ? imageExtent?.call(block) ??
              imageHeights[block.media] ??
              readerImageForColumn(
                block,
                width: objectWidth,
                height: height,
                style: style,
                scaler: scaler,
                direction: direction,
                content: index.content,
                blockIndex: at,
              ).height
        : block is AudioBlock
        ? readerAudioExtent
        : block is ParagraphBlock
        ? readerBlankHeight(block, style, scaler)
        : 24.0;
    return body.clamp(1, math.max(1.0, height - edges.top - edges.bottom)) +
        edges.top +
        edges.bottom;
  }

  /// Center an illustration that naturally occupies a column on its own.
  bool isIllustrationColumn(List<PageFragment> fragments) {
    if (fragments.length != 1) return false;
    final fragment = fragments.single;
    final blockIndex = index.chunks[fragment.unit].blockIndex;
    final block = index.content.blocks[blockIndex];
    if (block is ImageBlock && block.sizing?.viewportPage == true) return true;
    return _centerableImage(block) &&
        (_requiresOwnColumn(blockIndex) || fragment.height >= height * .6);
  }

  static bool _centerableImage(ContentBlock block) =>
      block is ImageBlock &&
      _neutralImageBox(block.box, page: block.sizing?.role == ImageRole.page) &&
      _neutralImageBox(
        block.layout,
        page: block.sizing?.role == ImageRole.page,
      );

  // Zero edges and a 100% cap are neutral. Only confirmed page images may also
  // fill their container; real width limits and decoration keep their placement.
  static bool _neutralImageBox(BlockBox? box, {required bool page}) {
    if (box == null) return true;
    bool zeroInsets(BoxInsets? insets) => [
      insets?.top,
      insets?.right,
      insets?.bottom,
      insets?.left,
    ].every((side) => side == null || side.value == 0);
    final borders = box.borders;
    final centeredPage = page && box.centered && box.autoLeft && box.autoRight;
    return box.width == null &&
        box.maxWidth == null &&
        (box.widthFraction == null || page && box.widthFraction == 1) &&
        (box.maxWidthFraction == null || box.maxWidthFraction == 1) &&
        (box.widthLength == null ||
            page &&
                box.widthLength!.unit == LayoutUnit.fraction &&
                box.widthLength!.value == 1) &&
        (box.maxWidthLength == null ||
            box.maxWidthLength!.unit == LayoutUnit.fraction &&
                box.maxWidthLength!.value == 1) &&
        box.padding == 0 &&
        box.borderWidth == 0 &&
        box.backgroundColor == null &&
        box.backgroundImage == null &&
        (box.radius == null || box.radius!.value == 0) &&
        box.decorationColumns == null &&
        (!box.centered || centeredPage) &&
        (!box.autoLeft || centeredPage) &&
        (!box.autoRight || centeredPage) &&
        box.fontScale == 1 &&
        !box.headingRelative &&
        zeroInsets(box.margins) &&
        zeroInsets(box.paddingEdges) &&
        [borders?.top, borders?.right, borders?.bottom, borders?.left].every(
          (side) =>
              side == null ||
              side.style == BoxBorderStyle.none ||
              side.width.value == 0,
        );
  }

  late final _pageBreaks = index.content.pageBreakBefore.toSet();

  bool _breakBefore(RenderChunk chunk) =>
      chunk.start == 0 && _pageBreaks.contains(chunk.blockIndex);

  bool _requiresOwnColumn(int blockIndex) {
    final block = index.content.blocks[blockIndex];
    return block is ImageBlock &&
        (block.sizing?.role == ImageRole.page ||
            block.sizing == null && index.content.blocks.length == 1);
  }

  ReaderPage? forward(PageCursor from) {
    if (_standaloneImageUnit case final unit?) {
      if (normalize(from).unit >= index.chunks.length) return null;
      final image = _forwardColumn(PageCursor(unit, 0))!;
      // Normalize blank occupancy, not source blocks: anchors on either side
      // still belong to this page and retain their original identity/index.
      return ReaderPage(
        const PageCursor(0, 0),
        PageCursor(index.chunks.length, 0),
        image.fragments,
        fullWidth: columns == 2,
        centered: true,
      );
    }
    final first = _forwardColumn(from);
    if (first == null || columns == 1) return first;
    final second = _forwardColumn(first.end);
    if (second == null) return first;
    final fragments = [...first.fragments, ...second.fragments];
    return ReaderPage(
      first.start,
      second.end,
      fragments,
      columnBreak: first.fragments.length,
      visibleStart: index.content.lineSeparated
          ? _txtVisibleStart(fragments)
          : null,
    );
  }

  late final int? _standaloneImageUnit = () {
    final at = standaloneImageBlockIndex(index.content);
    return at == null
        ? null
        : index.chunks.indexWhere((chunk) => chunk.blockIndex == at);
  }();

  /// Shared with image measurement so a dedicated page has one geometry policy.
  static int? standaloneImageBlockIndex(ChapterContent content) {
    // Blank spacing may be normalized on a dedicated image page, but a box
    // with painted content is not whitespace even when its text is empty.
    bool unpainted(BlockBox? box) =>
        box == null ||
        box.backgroundColor == null &&
            box.backgroundImage == null &&
            box.decorationColumns == null &&
            box.borderWidth == 0 &&
            [
              box.borders?.top,
              box.borders?.right,
              box.borders?.bottom,
              box.borders?.left,
            ].every(
              (side) =>
                  side == null ||
                  side.style == BoxBorderStyle.none ||
                  side.width.value == 0,
            );
    int? imageAt;
    for (var at = 0; at < content.blocks.length; at++) {
      final block = content.blocks[at];
      if (block is ImageBlock) {
        if (imageAt != null ||
            (block.sizing?.role != ImageRole.page &&
                !(block.sizing == null && content.blocks.length == 1)) ||
            !_centerableImage(block)) {
          return null;
        }
        imageAt = at;
      } else if (block is! ParagraphBlock ||
          block.text.trim().isNotEmpty ||
          block.inlineImages.isNotEmpty ||
          block.linkDecoration != null ||
          block.tableRow != null ||
          !unpainted(block.box) ||
          !unpainted(block.layout)) {
        return null;
      }
    }
    return imageAt;
  }

  ReaderPage? backward(PageCursor until) {
    // Local single-column reverse preserves source ranges, but cannot infer
    // canonical page packing without the prefix. Cold Reader entry uses the
    // viewport's incremental forward seek and its retained PageBoundaries.
    final end = normalize(until);
    if (end.unit == 0 && end.offset == 0) return null;
    if (!index.content.lineSeparated &&
        _pageBreaks.isEmpty &&
        columns == 1 &&
        !index.content.blocks.any(
          (b) =>
              b.box != null ||
              b.layout != null ||
              b is ImageBlock && b.sizing != null ||
              b is ParagraphBlock && b.linkDecoration != null ||
              readerUsesParagraphFlow(b, direction),
        )) {
      return _backwardColumn(end);
    }
    // Packing from the end loses column parity (and text/heading boundaries).
    // A caller without known boundaries must recover the forward chain. No
    // rendered pages or persistent page numbers are retained here.
    var cursor = const PageCursor(0, 0);
    ReaderPage? previous;
    while (true) {
      final page = forward(cursor);
      if (page == null) return previous;
      if (page.end.unit > end.unit ||
          page.end.unit == end.unit && page.end.offset >= end.offset) {
        return page;
      }
      previous = page;
      cursor = page.end;
    }
  }

  // Source blank runs are indexed once. Both policies can jump over a large run
  // without measuring each whitespace block or revisiting a chapter prefix.
  late final List<int> _txtBlankEnds = () {
    final result = List<int>.filled(index.chunks.length, 0);
    var end = result.length;
    for (var i = result.length - 1; i >= 0; i--) {
      final chunk = index.chunks[i];
      final blank =
          index.content.blocks[chunk.blockIndex] is ParagraphBlock &&
          chunk.text!.trim().isEmpty;
      if (!blank) end = i;
      result[i] = end;
    }
    return result;
  }();

  late final List<int> _txtPrevious = () {
    final result = List<int>.filled(index.chunks.length, -1);
    var previous = -1;
    for (var i = 0; i < result.length; i++) {
      result[i] = previous;
      if (_txtBlankEnds[i] == i) previous = i;
    }
    return result;
  }();

  late final double _txtBlankHeight = () {
    final painter = TextPainter(
      text: TextSpan(text: ' ', style: style),
      textScaler: scaler,
      textDirection: direction,
      locale: locale,
      textHeightBehavior: textHeightBehavior,
    )..layout();
    try {
      return painter.height.clamp(1.0, height);
    } finally {
      painter.dispose();
    }
  }();

  double _txtGap(int unit) {
    final previous = _txtPrevious[unit];
    if (previous < 0) return 0;
    final at = index.chunks[unit].blockIndex;
    final before = index.chunks[previous].blockIndex;
    if (at == before) return 0;
    double spacing(int block) => readerBlockSpacing(
      index.content.blocks[block],
      paragraphSpacing,
      chapter: index.content.key,
      pageHeight: index.content.blocks[block] is HeadingBlock
          ? height
          : double.infinity,
    );
    return (spacing(at) + spacing(before)) / 2;
  }

  PageCursor? _txtVisibleStart(List<PageFragment> fragments) {
    final first = fragments
        .where((f) => f.text?.isNotEmpty == true)
        .firstOrNull;
    return first == null ? null : PageCursor(first.unit, first.start);
  }

  ReaderPage? _forwardTextLines(PageCursor from) {
    final start = normalize(from);
    var cursor = start;
    var remaining = height;
    final fragments = <PageFragment>[];
    while (cursor.unit < index.chunks.length) {
      final unit = cursor.unit;
      final blankEnd = _txtBlankEnds[unit];
      if (blankEnd > unit) {
        if (txtBlankLines == TxtBlankLineMode.merge) {
          cursor = PageCursor(blankEnd, 0);
          continue;
        }
        final runStart = _txtPrevious[unit] + 1;
        final runHeight = (blankEnd - runStart) * _txtBlankHeight;
        // A preserved run already supplies the transition. Only add the deficit
        // when the configured gap is larger, once at the start of the run.
        final extra =
            fragments.isNotEmpty &&
                unit == runStart &&
                blankEnd < index.chunks.length
            ? math.max(0.0, _txtGap(blankEnd) - runHeight)
            : 0.0;
        final count = math.min(
          blankEnd - unit,
          ((remaining - extra) / _txtBlankHeight).floor(),
        );
        if (count <= 0) break;
        final extent = count * _txtBlankHeight + extra;
        fragments.add(
          PageFragment(
            unit,
            0,
            _length(unit),
            extent,
            '',
            spacingBefore: 0,
            spacingAfter: 0,
          ),
        );
        remaining -= extent;
        cursor = PageCursor(unit + count, 0);
        continue;
      }
      final chunk = index.chunks[unit];
      final block = index.content.blocks[chunk.blockIndex];
      final rest = _slice(chunk.text!, cursor.offset, chunk.text!.runes.length);
      if (rest == '\n' && chunk.start + cursor.offset + 1 == chunk.total) {
        // A restored cursor may point at the unpainted source separator itself.
        // Consume it without falling through the ordinary empty-text geometry.
        cursor = normalize(PageCursor(unit, cursor.offset + 1));
        continue;
      }
      final startsBlock = chunk.start == 0 && cursor.offset == 0;
      final afterPreservedBlank =
          txtBlankLines == TxtBlankLineMode.preserve &&
          unit > 0 &&
          _txtBlankEnds[unit - 1] > unit - 1;
      var gap = fragments.isNotEmpty && startsBlock && !afterPreservedBlank
          ? _txtGap(unit)
          : 0.0;
      if (fragments.isEmpty &&
          start.unit == 0 &&
          startsBlock &&
          block is HeadingBlock) {
        gap =
            readerBlockSpacing(
              block,
              paragraphSpacing,
              chapter: index.content.key,
              pageHeight: height,
            ) /
            2;
      }
      if (block is HeadingBlock && startsBlock && fragments.isNotEmpty) {
        final heading = _fit(
          rest,
          height,
          backwards: false,
          block: block,
          startsBlock: true,
          blockOffset: chunk.start,
          blockIndex: chunk.blockIndex,
        );
        var next = unit + 1;
        if (next < index.chunks.length) next = _txtBlankEnds[next];
        if (heading != null &&
            heading.count == rest.runes.length &&
            next < index.chunks.length) {
          final bodyChunk = index.chunks[next];
          final bodyBlock = index.content.blocks[bodyChunk.blockIndex];
          if (bodyBlock is ParagraphBlock) {
            final body = _fit(
              bodyChunk.text!,
              height,
              backwards: false,
              block: bodyBlock,
              startsBlock: bodyChunk.start == 0,
              blockOffset: bodyChunk.start,
              blockIndex: bodyChunk.blockIndex,
            );
            if (body != null) {
              final separation = txtBlankLines == TxtBlankLineMode.preserve
                  ? math.max(_txtGap(next), (next - unit - 1) * _txtBlankHeight)
                  : _txtGap(next);
              final required =
                  gap +
                  heading.height +
                  separation +
                  math.min(body.height, 2 * _txtBlankHeight);
              // Keep the complete title with the first body lines when that
              // combination can fit in a fresh column. Source blanks remain
              // consumed on the preceding page, never repeated after the move.
              if (required <= height && required > remaining) break;
            }
          }
        }
      }
      final fitted = _fit(
        rest,
        remaining - gap,
        backwards: false,
        block: block,
        startsBlock: startsBlock,
        blockOffset: chunk.start + cursor.offset,
        blockIndex: chunk.blockIndex,
      );
      if (fitted == null) break;
      fragments.add(
        PageFragment(
          unit,
          cursor.offset,
          cursor.offset + fitted.count,
          fitted.height + gap,
          fitted.text,
          spacingBefore: gap,
          spacingAfter: 0,
        ),
      );
      remaining -= fitted.height + gap;
      cursor = normalize(PageCursor(unit, cursor.offset + fitted.count));
    }
    return fragments.isEmpty
        ? null
        : ReaderPage(
            start,
            cursor,
            fragments,
            visibleStart: _txtVisibleStart(fragments),
          );
  }

  ReaderPage? _forwardColumn(PageCursor from) {
    if (index.content.lineSeparated) return _forwardTextLines(from);
    final start = normalize(from);
    var cursor = start;
    var remaining = height;
    final fragments = <PageFragment>[];
    while (cursor.unit < index.chunks.length) {
      final chunk = index.chunks[cursor.unit];
      if (cursor.offset == 0 && fragments.isNotEmpty && _breakBefore(chunk)) {
        break;
      }
      final text = chunk.text;
      if (text == null || text.isEmpty) {
        final extent = _objectHeight(cursor.unit);
        final exclusive = _requiresOwnColumn(chunk.blockIndex);
        if (extent > remaining + .01 || exclusive && fragments.isNotEmpty) {
          break;
        }
        final edges = readerBoxEdges(
          index.content,
          chunk.blockIndex,
          width: width,
          style: style,
          scaler: scaler,
          pageHeight: height,
        );
        fragments.add(
          PageFragment(
            cursor.unit,
            0,
            1,
            extent,
            text,
            boxTop: edges.top,
            boxBottom: edges.bottom,
          ),
        );
        remaining -= extent;
        cursor = PageCursor(cursor.unit + 1, 0);
        if (exclusive) break;
      } else {
        final rest = _slice(text, cursor.offset, text.runes.length);
        final block = index.content.blocks[chunk.blockIndex];
        // Bounded lookahead: keep a complete heading with the first two body
        // lines when that combination can fit on a fresh page.
        if (block is HeadingBlock &&
            cursor.offset == 0 &&
            fragments.isNotEmpty &&
            cursor.unit + 1 < index.chunks.length) {
          final heading = _fit(
            rest,
            height,
            backwards: false,
            block: block,
            startsBlock: chunk.start == 0,
            blockOffset: chunk.start + cursor.offset,
            blockIndex: chunk.blockIndex,
          );
          final next = index.chunks[cursor.unit + 1];
          final nextBlock = index.content.blocks[next.blockIndex];
          if (heading != null &&
              heading.count == rest.runes.length &&
              !_breakBefore(next) &&
              next.text?.isNotEmpty == true &&
              nextBlock is ParagraphBlock) {
            final firstLines =
                scaler.scale(style.fontSize ?? 18) * (style.height ?? 1.7) * 2 +
                readerBlockSpacing(
                  nextBlock,
                  paragraphSpacing,
                  chapter: index.content.key,
                );
            final required = heading.height + firstLines;
            if (required <= height && required > remaining) break;
          }
        }
        final fitted = _fit(
          rest,
          remaining,
          backwards: false,
          block: index.content.blocks[chunk.blockIndex],
          startsBlock: chunk.start == 0 && cursor.offset == 0,
          blockOffset: chunk.start + cursor.offset,
          blockIndex: chunk.blockIndex,
        );
        if (fitted == null) break;
        fragments.add(
          PageFragment(
            cursor.unit,
            cursor.offset,
            cursor.offset + fitted.count,
            fitted.height,
            fitted.text,
            flow: fitted.flow,
            linkLayout: fitted.linkLayout,
            boxTop: fitted.boxTop,
            boxBottom: fitted.boxBottom,
            boxContentHeight: fitted.boxContentHeight,
          ),
        );
        remaining -= fitted.height;
        cursor = normalize(
          PageCursor(cursor.unit, cursor.offset + fitted.count),
        );
      }
    }
    return fragments.isEmpty
        ? null
        : ReaderPage(
            start,
            cursor,
            fragments,
            centered: isIllustrationColumn(fragments),
          );
  }

  ReaderPage? _backwardColumn(PageCursor until) {
    var cursor = normalize(until);
    final end = cursor;
    var remaining = height;
    final fragments = <PageFragment>[];
    while (cursor.unit > 0 || cursor.offset > 0) {
      if (cursor.offset == 0) {
        cursor = PageCursor(cursor.unit - 1, _length(cursor.unit - 1));
      }
      final chunk = index.chunks[cursor.unit];
      final text = chunk.text;
      if (text == null || text.isEmpty) {
        final extent = _objectHeight(cursor.unit);
        final exclusive = _requiresOwnColumn(chunk.blockIndex);
        if (extent > remaining + .01 || exclusive && fragments.isNotEmpty) {
          break;
        }
        final edges = readerBoxEdges(
          index.content,
          chunk.blockIndex,
          width: width,
          style: style,
          scaler: scaler,
          pageHeight: height,
        );
        fragments.add(
          PageFragment(
            cursor.unit,
            0,
            1,
            extent,
            text,
            boxTop: edges.top,
            boxBottom: edges.bottom,
          ),
        );
        remaining -= extent;
        cursor = PageCursor(cursor.unit, 0);
        if (exclusive) break;
      } else {
        final prefix = _slice(text, 0, cursor.offset);
        final fitted = _fit(
          prefix,
          remaining,
          backwards: true,
          block: index.content.blocks[chunk.blockIndex],
          startsBlock: chunk.start == 0,
          blockOffset: chunk.start,
          blockIndex: chunk.blockIndex,
        );
        if (fitted == null) break;
        final start = cursor.offset - fitted.count;
        fragments.add(
          PageFragment(
            cursor.unit,
            start,
            cursor.offset,
            fitted.height,
            fitted.text,
            flow: fitted.flow,
            linkLayout: fitted.linkLayout,
            boxTop: fitted.boxTop,
            boxBottom: fitted.boxBottom,
            boxContentHeight: fitted.boxContentHeight,
          ),
        );
        remaining -= fitted.height;
        cursor = PageCursor(cursor.unit, start);
      }
    }
    return fragments.isEmpty
        ? null
        : ReaderPage(
            PageCursor(fragments.last.unit, fragments.last.start),
            end,
            fragments.reversed.toList(),
            centered: isIllustrationColumn(fragments),
          );
  }
}
