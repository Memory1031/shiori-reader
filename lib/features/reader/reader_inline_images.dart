import 'package:flutter/material.dart';
import 'dart:math' as math;

import '../../domain/models/models.dart';
import 'reader_ruby.dart';
import 'reader_inline_border.dart';
import 'reader_superscript.dart';
import 'reader_search_highlight.dart';
import 'reader_inline_stack.dart';

/// Shared replacement geometry for pagination and painted rich text. Offsets
/// count Unicode code points; each image occupies one U+FFFC in the source.
/// Pagination collects [dimensions] in WidgetSpan order during the same pass.
/// Display-only callers leave it null to avoid forcing lazy text metrics.
List<InlineSpan> readerInlineSpans({
  required String text,
  required int offset,
  required List<InlineImage> images,
  List<InlineTextStyle> styles = const [],
  required TextStyle style,
  double? readerFontSize,
  Widget Function(InlineImage)? imageBuilder,
  List<InlineRuby> ruby = const [],
  List<InlineStack> stacks = const [],
  TextScaler scaler = TextScaler.noScaling,
  TextDirection direction = TextDirection.ltr,
  Locale? locale,
  double maxWidth = double.infinity,
  VoidCallback? onRubyTap,
  Color Function(Color)? resolveColor,
  ReaderGlyphHighlight? highlight,
  void Function(int, int)? onCollapsed,
  List<PlaceholderDimensions>? dimensions,
  bool allowSuperscript = true,
}) {
  if (text.isEmpty) return [];
  if (images.isEmpty && styles.isEmpty && ruby.isEmpty && stacks.isEmpty) {
    return [TextSpan(text: text, style: style)];
  }
  final runes = text.runes.toList();
  final end = offset + runes.length;
  final cuts = <int>{offset, end};
  final pictures = {for (final i in images) i.offset: i};
  final stacked = {
    for (final s in stacks)
      if (s.start >= offset && s.end <= end) s.start: s,
  };
  final pairs = {
    for (final r in ruby)
      if (r.start >= offset && r.end <= end) r.start: r,
  };
  for (final range in styles) {
    if (range.start > offset && range.start < end) cuts.add(range.start);
    final last = range.start + range.length;
    if (last > offset && last < end) cuts.add(last);
  }
  for (final image in images) {
    if (image.offset >= offset && image.offset < end) {
      cuts.add(image.offset);
      cuts.add(image.offset + 1);
    }
  }
  for (final r in pairs.values) {
    cuts.removeWhere((c) => c > r.start && c < r.end);
    cuts.addAll([r.start, r.end]);
  }
  for (final s in stacked.values) {
    cuts.removeWhere((c) => c > s.start && c < s.end);
    cuts.addAll([s.start, s.end]);
  }
  final raised = allowSuperscript
      ? _readerSuperscripts(
          text: text,
          offset: offset,
          styles: styles,
          style: style,
          scaler: scaler,
          direction: direction,
          locale: locale,
          maxWidth: maxWidth,
          readerFontSize: readerFontSize,
          ruby: ruby,
          stacks: stacks,
          resolveColor: resolveColor,
        )
      : <int, ReaderSuperscriptLayout>{};
  for (final entry in raised.entries) {
    final last = entry.key + entry.value.text.runes.length;
    cuts.removeWhere((c) => c > entry.key && c < last);
    cuts.addAll([entry.key, last]);
    onCollapsed?.call(entry.key, entry.value.text.runes.length);
  }
  final ordered = cuts.toList()..sort();
  for (final s in stacked.values) {
    onCollapsed?.call(s.start, s.length);
  }
  for (final r in pairs.values) {
    onCollapsed?.call(r.start, r.length);
  }
  InlineSpan span(int start, int end) {
    String source() =>
        String.fromCharCodes(runes, start - offset, end - offset);
    TextStyle authored() => readerAuthoredStyle(
      style,
      styles,
      start,
      readerFontSize: readerFontSize,
    );
    if (stacked[start] case final stack?) {
      final layout = readerStackLayout(
        text: source(),
        stack: stack,
        styles: styles,
        style: style,
        scaler: scaler,
        direction: direction,
        locale: locale,
        readerFontSize: readerFontSize,
        resolveColor: resolveColor,
      );
      dimensions?.add(
        _baseline(layout.geometry.size, layout.geometry.baseline),
      );
      return WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        style: style,
        child: ReaderInlineStack(
          highlight: highlight,
          sourceStart: start,
          separator: stack.separator,
          layout: layout,
        ),
      );
    }
    if (pairs[start] case final pair?) {
      final base = source();
      final layout = readerRubyLayout(
        text: base,
        ruby: pair,
        styles: styles,
        style: style,
        scaler: scaler,
        direction: direction,
        locale: locale,
        maxWidth: maxWidth,
        resolveColor: resolveColor,
        readerFontSize: readerFontSize,
      );
      dimensions?.add(_baseline(layout.metrics.size, layout.metrics.baseline));
      return WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        style: authored(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onRubyTap,
          child: ReaderRuby(
            highlight: highlight,
            sourceStart: start,
            baseText: base,
            layout: layout,
          ),
        ),
      );
    }
    if (pictures[start] case final image?) {
      final imageStyle = authored();
      final size = readerInlineSize(
        image,
        imageStyle,
        scaler,
        maxWidth: maxWidth,
      );
      dimensions?.add(
        PlaceholderDimensions(
          size: size,
          alignment: PlaceholderAlignment.middle,
        ),
      );
      // Flutter scales the WidgetSpan child once using the authored font size.
      final em = imageStyle.fontSize ?? 20;
      final factor = scaler.scale(em) / em;
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        style: imageStyle,
        child: SizedBox.fromSize(
          size: size / factor,
          child: imageBuilder?.call(image),
        ),
      );
    }
    if (raised[start] case final superscript?) {
      final metrics = superscript.metrics;
      dimensions?.add(_baseline(metrics.size, metrics.baseline));
      return WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        style: superscript.style,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onRubyTap,
          child: ReaderSuperscript(
            layout: superscript,
            sourceStart: start,
            highlight: highlight,
          ),
        ),
      );
    }
    return readerAuthoredSpan(
      source(),
      style,
      styles,
      start,
      resolveColor: resolveColor,
      readerFontSize: readerFontSize,
    );
  }

  return [
    for (var i = 0; i + 1 < ordered.length; i++)
      span(ordered[i], ordered[i + 1]),
  ];
}

PlaceholderDimensions _baseline(Size size, double baseline) =>
    PlaceholderDimensions(
      size: size,
      baseline: TextBaseline.alphabetic,
      baselineOffset: baseline,
      alignment: PlaceholderAlignment.baseline,
    );

Map<int, ReaderSuperscriptLayout> _readerSuperscripts({
  required String text,
  required int offset,
  required List<InlineTextStyle> styles,
  required TextStyle style,
  required TextScaler scaler,
  required TextDirection direction,
  required double maxWidth,
  double? readerFontSize,
  Locale? locale,
  List<InlineRuby> ruby = const [],
  List<InlineStack> stacks = const [],
  Color Function(Color)? resolveColor,
}) {
  final result = <int, ReaderSuperscriptLayout>{};
  if (!styles.any((s) => s.superscript)) return result;
  final runes = text.runes.toList();
  final boundaries = <int>{offset};
  var next = offset;
  for (final cluster in text.characters) {
    next += cluster.runes.length;
    boundaries.add(next);
  }
  for (final range in styles) {
    final end = range.start + range.length;
    if (!range.superscript ||
        range.length > 16 ||
        range.start < offset ||
        end > offset + runes.length ||
        !boundaries.contains(range.start) ||
        !boundaries.contains(end) ||
        ruby.any((r) => r.start < end && range.start < r.end) ||
        stacks.any((r) => r.start < end && range.start < r.end)) {
      continue;
    }
    final value = String.fromCharCodes(
      runes.sublist(range.start - offset, end - offset),
    );
    if (value.contains(RegExp(r'[\s\uFFFC]'))) continue;
    final layout = ReaderSuperscriptLayout(
      span: readerAuthoredSpan(
        value,
        style,
        styles,
        range.start,
        readerFontSize: readerFontSize,
        resolveColor: resolveColor,
      ),
      scaler: scaler,
      direction: direction,
      locale: locale,
    );
    // Oversized or complex runs retain ordinary text; never squeeze glyphs.
    if (layout.metrics.size.width <= maxWidth) result[range.start] = layout;
  }
  return result;
}

TextSpan readerAuthoredSpan(
  String text,
  TextStyle base,
  List<InlineTextStyle> styles,
  int offset, {
  Color Function(Color)? resolveColor,
  double? readerFontSize,
}) {
  final style = readerAuthoredStyle(
    base,
    styles,
    offset,
    resolveColor: resolveColor,
    readerFontSize: readerFontSize,
  );
  final range = styles
      .where((s) => s.start <= offset && offset < s.start + s.length)
      .firstOrNull;
  final border = range?.borderBottom;
  if (border == null) return TextSpan(text: text, style: style);
  final raw = border.color == null ? null : Color(border.color!);
  return ReaderBorderSpan(
    text: text,
    style: style,
    borderStyle: border.style,
    color: raw == null
        ? style.color ?? Colors.black
        : resolveColor?.call(raw) ?? raw,
    width: border.width.unit == LayoutUnit.em
        ? border.width.value * (readerFontSize ?? base.fontSize ?? 20)
        : border.width.value,
  );
}

TextStyle readerAuthoredStyle(
  TextStyle base,
  List<InlineTextStyle> styles,
  int offset, {
  Color Function(Color)? resolveColor,
  double? readerFontSize,
}) {
  final range = styles
      .where((s) => s.start <= offset && offset < s.start + s.length)
      .firstOrNull;
  if (range == null) return base;
  return base.copyWith(
    fontFamily: range.fonts.isEmpty
        ? base.fontFamily
        : range.fonts.first.familyName,
    fontFamilyFallback: range.fonts.isEmpty
        ? base.fontFamilyFallback
        : [
            ...range.fonts.skip(1).map((f) => f.familyName),
            if (base.fontFamily != null) base.fontFamily!,
            ...?base.fontFamilyFallback,
          ],
    color: range.color == null
        ? base.color
        : (resolveColor?.call(Color(range.color!)) ?? Color(range.color!)),
    fontSize:
        (range.fontSizeFromReader
            ? readerFontSize ?? base.fontSize ?? 20
            : base.fontSize ?? 20) *
        range.fontScale,
    fontWeight: switch (range.bold) {
      true => FontWeight.bold,
      false => FontWeight.normal,
      null => base.fontWeight,
    },
    fontStyle: switch (range.italic) {
      true => FontStyle.italic,
      false => FontStyle.normal,
      null => base.fontStyle,
    },
  );
}

ReaderRubyLayout readerRubyLayout({
  required String text,
  required InlineRuby ruby,
  required List<InlineTextStyle> styles,
  required TextStyle style,
  double? readerFontSize,
  required TextScaler scaler,
  required TextDirection direction,
  required double maxWidth,
  Locale? locale,
  Color Function(Color)? resolveColor,
}) => ReaderRubyLayout(
  base: TextSpan(
    style: style,
    children: readerInlineSpans(
      text: text,
      offset: ruby.start,
      allowSuperscript: false,
      images: const [],
      styles: styles,
      style: style,
      resolveColor: resolveColor,
      readerFontSize: readerFontSize,
    ),
  ),
  annotation: ruby.annotation,
  style: readerAuthoredStyle(
    style,
    styles,
    ruby.start,
    resolveColor: resolveColor,
    readerFontSize: readerFontSize,
  ),
  scaler: scaler,
  direction: direction,
  locale: locale,
  maxWidth: maxWidth,
);

List<PlaceholderDimensions> readerInlineDimensions({
  required int offset,
  required int length,
  required List<InlineImage> images,
  List<InlineTextStyle> styles = const [],
  List<InlineRuby> ruby = const [],
  List<InlineStack> stacks = const [],
  String text = '',
  TextDirection direction = TextDirection.ltr,
  Locale? locale,
  required TextStyle style,
  double? readerFontSize,
  required TextScaler scaler,
  required double maxWidth,
}) {
  // Image-only measurements also support a range without the source string.
  if (text.isEmpty) {
    final visible =
        images
            .where((i) => i.offset >= offset && i.offset < offset + length)
            .toList()
          ..sort((a, b) => a.offset.compareTo(b.offset));
    return [
      for (final image in visible)
        PlaceholderDimensions(
          size: readerInlineSize(
            image,
            readerAuthoredStyle(
              style,
              styles,
              image.offset,
              readerFontSize: readerFontSize,
            ),
            scaler,
            maxWidth: maxWidth,
          ),
          alignment: PlaceholderAlignment.middle,
        ),
    ];
  }
  final dimensions = <PlaceholderDimensions>[];
  readerInlineSpans(
    text: length < text.runes.length
        ? String.fromCharCodes(text.runes.take(length))
        : text,
    offset: offset,
    images: images,
    ruby: ruby,
    stacks: stacks,
    styles: styles,
    style: style,
    readerFontSize: readerFontSize,
    scaler: scaler,
    direction: direction,
    locale: locale,
    maxWidth: maxWidth,
    dimensions: dimensions,
  );
  return dimensions;
}

/// TextPainter counts each placeholder as one UTF-16 unit. Positions outside
/// Flutter retain original source characters, including raised runs and ruby bases.
int readerInlineSourceBoundary(
  String text,
  int offset,
  List<InlineRuby> ruby,
  int display, {
  List<InlineStack> stacks = const [],
  List<(int, int)> collapsed = const [],
}) {
  final runes = text.runes.toList();
  final pairs = {
    for (final r in ruby)
      if (r.start >= offset && r.end <= offset + runes.length)
        r.start - offset: r,
  };
  final stacked = {
    for (final s in stacks)
      if (s.start >= offset && s.end <= offset + runes.length)
        s.start - offset: s,
  };
  final extra = {
    for (final (start, length) in collapsed) start - offset: length,
  };
  var source = 0, rendered = 0, utf16 = 0;
  while (source < runes.length && rendered < display) {
    final pair = pairs[source];
    final stack = stacked[source];
    final count = extra[source] ?? stack?.length ?? pair?.length ?? 1;
    final units = extra.containsKey(source) || pair != null || stack != null
        ? 1
        : (runes[source] > 0xffff ? 2 : 1);
    if (rendered + units > display) break;
    for (var i = source; i < source + count; i++) {
      utf16 += runes[i] > 0xffff ? 2 : 1;
    }
    source += count;
    rendered += units;
  }
  return utf16;
}

/// WidgetSpan uses unscaled child geometry and applies the same scaler itself.
Size readerInlineSize(
  InlineImage image,
  TextStyle style,
  TextScaler scaler, {
  double maxWidth = double.infinity,
  bool unscaled = false,
}) {
  final em = scaler.scale(style.fontSize ?? 20);
  final w = image.widthEm * em, h = image.heightEm * em;
  final capWidth = math.min(
    maxWidth,
    image.maxWidth?.resolve(maxWidth, em) ?? maxWidth,
  );
  final capHeight = image.maxHeight?.resolve(0, em) ?? double.infinity;
  final factor = math.min(1.0, math.min(capWidth / w, capHeight / h));
  final divisor = unscaled ? em / (style.fontSize ?? 20) : 1.0;
  return Size(w * factor / divisor, h * factor / divisor);
}

ReaderInlineStackLayout readerStackLayout({
  required String text,
  required InlineStack stack,
  required List<InlineTextStyle> styles,
  required TextStyle style,
  required TextScaler scaler,
  required TextDirection direction,
  Locale? locale,
  double? readerFontSize,
  Color Function(Color)? resolveColor,
}) {
  final runes = text.runes.toList();
  final split = stack.separator - stack.start;
  final upper = String.fromCharCodes(runes.take(split)),
      lower = String.fromCharCodes(runes.skip(split + 1));
  InlineSpan row(
    String text,
    int offset,
    double? lineHeightEm,
    double basisEm,
    bool fromReader,
  ) {
    final spans = readerInlineSpans(
      text: text,
      offset: offset,
      allowSuperscript: false,
      images: const [],
      styles: styles,
      style: style,
      readerFontSize: readerFontSize,
      resolveColor: resolveColor,
    );
    return TextSpan(
      style: style,
      children: [
        for (final span in spans)
          if (span is TextSpan)
            readerCopyTextSpan(
              span,
              style: span.style!.copyWith(
                fontSize: scaler.scale(span.style!.fontSize ?? 20),
                height: lineHeightEm == null
                    ? 1
                    : lineHeightEm /
                          basisEm *
                          scaler.scale(
                            basisEm *
                                (fromReader
                                    ? readerFontSize ?? style.fontSize ?? 20
                                    : style.fontSize ?? 20),
                          ) /
                          scaler.scale(span.style!.fontSize ?? 20),
              ),
            ),
      ],
    );
  }

  return ReaderInlineStackLayout(
    upper: row(
      upper,
      stack.start,
      stack.upperLineHeightEm,
      stack.upperLineHeightBasisEm,
      stack.upperLineHeightFromReader,
    ),
    lower: row(
      lower,
      stack.separator + 1,
      stack.lowerLineHeightEm,
      stack.lowerLineHeightBasisEm,
      stack.lowerLineHeightFromReader,
    ),
    upperText: upper,
    lowerText: lower,
    style: style,
    scaler: scaler,
    direction: direction,
    locale: locale,
  );
}
