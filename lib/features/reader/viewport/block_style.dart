import 'package:flutter/material.dart';
import 'reader_box.dart';

import '../../../domain/models/models.dart';
import '../../../domain/contracts/local_books.dart';
import '../article_heading.dart';

bool _isChapterHeading(ContentBlock block, ChapterKey? chapter) =>
    block is HeadingBlock && block.level <= 2 ||
    chapter?.novelKey.sourceId != LocalBookIdentity.sourceId &&
        block is ParagraphBlock &&
        isArticleHeading(block.text);

/// Shared by text measurement and rendering in both reading modes.
TextStyle readerBlockStyle(
  ContentBlock block,
  TextStyle base, {
  ChapterKey? chapter,
}) {
  final title = _isChapterHeading(block, chapter);
  final subtitle =
      block is HeadingBlock ||
      chapter?.novelKey.sourceId != LocalBookIdentity.sourceId &&
          block is ParagraphBlock &&
          RegExp(
            r'^(?:[^\n。！？!?]{1,48}\s*)?[（(]Day\s*[0-9０-９]+[）)]$',
            caseSensitive: false,
          ).hasMatch(block.text.trim());
  if (title || subtitle) {
    return base.copyWith(
      fontSize:
          (base.fontSize ?? 18) *
          (block.hasAuthoredFontSize
              ? 1
              : title
              ? 1.4
              : block is HeadingBlock
              ? 1.15
              : .94),
      fontWeight: title ? FontWeight.w700 : FontWeight.w600,
      height: title ? 1.3 : 1.5,
      color: subtitle && !title
          ? base.color?.withValues(alpha: .7)
          : base.color,
    );
  }
  return base;
}

TextAlign readerBlockAlign(ContentBlock block, {ChapterKey? chapter}) {
  final authored = switch (block) {
    ParagraphBlock(:final authoredAlignment) ||
    HeadingBlock(:final authoredAlignment) => authoredAlignment,
    _ => null,
  };
  if (authored == ParagraphAlignment.start) return TextAlign.start;
  final alignment =
      authored ??
      switch (block) {
        ParagraphBlock(:final alignment) => alignment,
        HeadingBlock(:final alignment) => alignment,
        _ => ParagraphAlignment.start,
      };
  return switch (alignment) {
    ParagraphAlignment.center => TextAlign.center,
    ParagraphAlignment.end => TextAlign.end,
    ParagraphAlignment.start =>
      _isChapterHeading(block, chapter) ? TextAlign.center : TextAlign.start,
  };
}

/// Presentation-only em spaces. They never enter content or persisted offsets.
String readerIndentPrefix(
  ContentBlock block,
  bool startsBlock,
  double width,
  TextStyle style,
  TextScaler scaler, {
  ChapterKey? chapter,
}) {
  if (block is! ParagraphBlock ||
      !startsBlock ||
      block.hangingIndentEm != null ||
      block.tableRow != null ||
      block.text.trim().isEmpty ||
      block.effectiveAlignment != ParagraphAlignment.start ||
      _isChapterHeading(block, chapter) ||
      RegExp(r'^[\s　]').hasMatch(block.text)) {
    return '';
  }
  final capacity = (width / scaler.scale(style.fontSize ?? 20)).floor() - 1;
  final onlineBody =
      chapter != null &&
      chapter.novelKey.sourceId != LocalBookIdentity.sourceId &&
      RegExp(r'[㐀-鿿]').hasMatch(block.text) &&
      !RegExp(
        r'^[（(]Day\s*[0-9０-９]+[）)]$',
        caseSensitive: false,
      ).hasMatch(block.text.trim());
  final indent =
      block.authoredIndent ??
      (block.leadingIndent > 0
          ? block.leadingIndent
          : onlineBody
          ? 2
          : 0);
  return '\u2003' * indent.clamp(0, capacity.clamp(0, 2));
}

bool _hasAuthoredDecoration(BlockBox? box) {
  if (box == null) return false;
  if (box.decorationColumns != null ||
      box.backgroundImage != null ||
      (box.backgroundColor ?? 0) >>> 24 != 0) {
    return true;
  }
  final borders = box.borders;
  if (borders == null) return box.borderWidth > 0;
  return [borders.top, borders.right, borders.bottom, borders.left].any(
    (side) =>
        side != null &&
        side.style != BoxBorderStyle.none &&
        side.width.value > 0,
  );
}

bool readerUsesUserParagraphSpacing(ContentBlock block) =>
    block is ParagraphBlock &&
    block.text.isNotEmpty &&
    block.tableRow == null &&
    block.linkDecoration == null &&
    !_hasAuthoredDecoration(block.box) &&
    !_hasAuthoredDecoration(block.layout);

/// Shared vertical rhythm; measurement must reserve the same space as painting.
double readerBlockSpacing(
  ContentBlock block,
  double paragraphSpacing, {
  ChapterKey? chapter,
  double pageHeight = double.infinity,
}) {
  if (block is ParagraphBlock && block.tableRow != null ||
      (block.box != null || block.layout != null) &&
          !readerUsesUserParagraphSpacing(block)) {
    return 0;
  }
  if (_isChapterHeading(block, chapter)) {
    return (paragraphSpacing + 64).clamp(0, pageHeight * .2);
  }
  if (block is HeadingBlock) {
    return (paragraphSpacing + 28).clamp(0, pageHeight * .2);
  }
  return paragraphSpacing.clamp(0, pageHeight * .2);
}

double readerCellWidth(
  TextStyle style,
  TextScaler scaler,
  TextDirection direction,
  Locale? locale,
) {
  final painter = TextPainter(
    text: TextSpan(text: '正文排版', style: style),
    textScaler: scaler,
    locale: locale,
    textDirection: direction,
  )..layout();
  final cell = painter.width / 4;
  painter.dispose();
  return cell;
}

/// Keep natural glyph spacing while sharing the unused CJK cell across margins.
/// Measurement and painting must use the same width. Other alignments and
/// headings retain their original layout.
double readerBlockWidth(
  ContentBlock block,
  double available,
  TextStyle style,
  TextScaler scaler,
  TextDirection direction, {
  ChapterKey? chapter,
  Locale? locale,
  double Function(TextStyle)? measureCell,
}) {
  available = readerBoxInnerWidth(
    block,
    available,
    style: style,
    scaler: scaler,
  );
  if (block.inlineStyles.isNotEmpty ||
      block is ParagraphBlock &&
          (block.hangingIndentEm != null ||
              block.trailingLabelStart != null ||
              block.tableRow != null)) {
    return available;
  }
  if (block is! ParagraphBlock ||
      block.effectiveAlignment != ParagraphAlignment.start ||
      _isChapterHeading(block, chapter) ||
      !RegExp(r'[㐀-鿿]').hasMatch(block.text) ||
      !available.isFinite) {
    return available;
  }
  final actual = readerBlockStyle(block, style, chapter: chapter);
  final cell =
      measureCell?.call(actual) ??
      readerCellWidth(actual, scaler, direction, locale);
  if (cell <= 0 || available < cell * 2) return available;
  final cells = (available / cell).floor();
  // A tiny tolerance avoids floating-point rounding moving the last glyph.
  return (cells * cell + .01).clamp(0.0, available);
}

/// Explicit blank lines inside authored boxes use their own relative font size.
double readerBlankHeight(
  ContentBlock block,
  TextStyle style,
  TextScaler scaler,
) {
  final em = block is ParagraphBlock ? block.authoredGapEm : null;
  return em == null
      ? 16
      : scaler.scale((style.fontSize ?? 20) * em) * (style.height ?? 1);
}
