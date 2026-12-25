part of 'epub_parser.dart';

/// DOM and style spans are UTF-16 offsets in the source buffer. Link and
/// table ranges in a block count code points after HTML whitespace trimming.
final class _ParagraphText {
  _ParagraphText(ProseTextBuffer buffer)
    : raw = buffer.rawText,
      value = buffer.take();

  final String raw;
  final String value;
  late final int trimStart = raw.indexOf(value);

  int utf16Offset(int rawOffset) =>
      (rawOffset - trimStart).clamp(0, value.length);
  int codePointOffset(int rawOffset) =>
      value.substring(0, utf16Offset(rawOffset)).runes.length;
}

/// One builder per document. The walker owns DOM scopes and the chapter
/// owns block indices, cross-document resolution and resource limits.
final class _ParagraphBuilder {
  _ParagraphBuilder({
    required this.native,
    required this.background,
    required this.onAnchor,
    required this.onLink,
  }) : paragraph = _ParagraphBuffer(native.record);

  final NativeProseLayout native;
  final BlockBackgroundImage? Function(dom.Element?) background;
  final void Function(String id, int offset) onAnchor;
  final void Function(int linkIndex, int offset, int length) onLink;
  final _ParagraphBuffer paragraph;

  Map<dom.Element, Map<String, String>> get styles => native.styles;
  Map<dom.Element, EpubRichStyle> get richStyles => native.richStyles;

  /// Consume ranges even when the only output is a blank line or no block.
  ({TextBlock block, TableRowLayout? table})? take(
    dom.Element? owner, {
    required bool visible,
    required int? heading,
    required EpubTableRow? row,
    required bool inDecorationCell,
  }) {
    final text = _ParagraphText(paragraph.text);
    final ruby = paragraph.rubyRanges.take(text.raw, text.value);
    final stacks = _stacks(text, ruby);
    final flow = native.paragraphFlow(
      owner,
      text.value,
      heading,
      paragraph.floatSpans.keys,
    );
    final labelRange = paragraph.floatSpans[flow.label];
    final labelStart = labelRange == null
        ? null
        : epubTrailingLabelStart(
            text.value,
            text.utf16Offset(labelRange.$1),
            text.utf16Offset(labelRange.$2),
          );
    final table = _tableLayout(text, row);
    _resolveRanges(text);
    final images = _images(text);
    final spans = paragraph.linkSpans;
    final wholeLink =
        spans.length == 1 &&
        spans.single.start <= text.trimStart &&
        spans.single.end >= text.trimStart + text.value.length;
    var decoration =
        heading == null &&
            wholeLink &&
            text.value.runes.length <= 256 &&
            images.isEmpty &&
            ruby.isEmpty &&
            stacks.isEmpty &&
            table == null &&
            flow.hanging == null &&
            flow.label == null
        ? epubLinkDecoration(owner, styles, richStyles)
        : null;
    // A paragraph decoration cannot take ownership of an ancestor's box.
    if (decoration?.onBlock == true && owner != native.boxOwner) {
      decoration = null;
    }
    final textStyles = native.takeRanges(
      text.value,
      text.trimStart,
      preserveNeutral:
          native.box?.backgroundColor != null ||
          native.box?.backgroundImage != null ||
          background(owner) != null ||
          decoration != null,
    );
    final gap = paragraph.explicitGapEm;
    paragraph.clearRanges();
    if (text.value.trim().isEmpty) {
      if (gap <= 0) return null;
      return (
        block: ParagraphBlock(
          text: '',
          box: native.box,
          layout: _blankBorder(owner, visible),
          authoredGapEm: gap.clamp(0, 16),
        ),
        table: null,
      );
    }

    final localLayout = _textLayout(
      owner,
      heading: heading != null,
      decorated: decoration != null,
      inDecorationCell: inDecorationCell,
    );
    final authoredSize = richStyles[owner]?.hasFontSize ?? false;
    final alignment = native.alignment(owner);
    final block = heading == null
        ? ParagraphBlock(
            linkDecoration: decoration,
            hasAuthoredFontSize: authoredSize,
            hangingIndentEm: flow.hanging,
            trailingLabelStart: labelStart,
            inlineImages: images,
            inlineRuby: ruby,
            inlineStacks: stacks,
            inlineStyles: textStyles,
            box: native.box,
            layout: localLayout,
            text: text.value,
            alignment: alignment ?? ParagraphAlignment.start,
            leadingIndent: native.indent(owner) ?? 0,
          )
        : HeadingBlock(
            hasAuthoredFontSize: authoredSize,
            inlineImages: images,
            inlineRuby: ruby,
            inlineStacks: stacks,
            inlineStyles: textStyles,
            box: native.box,
            layout: localLayout,
            text: text.value,
            level: heading,
            authoredAlignment: alignment == ParagraphAlignment.start
                ? alignment
                : null,
            alignment: alignment ?? ParagraphAlignment.start,
          );

    return (block: block, table: table);
  }

  void _resolveRanges(_ParagraphText text) {
    for (final anchor in paragraph.pendingAnchors.entries) {
      onAnchor(anchor.key, text.codePointOffset(anchor.value));
    }
    for (final span in paragraph.linkSpans) {
      final start = text.utf16Offset(span.start),
          end = text.utf16Offset(span.end);
      if (end <= start) continue;
      final label = text.value.substring(start, end);
      if (label.trim().isEmpty) continue;
      onLink(
        span.linkIndex,
        text.codePointOffset(span.start),
        label.runes.length,
      );
    }
  }

  List<InlineImage> _images(_ParagraphText text) {
    if (paragraph.inlineImages.isEmpty) return const [];
    // Inline image offsets already count code points before trimming.
    final removed = text.raw
        .substring(0, text.trimStart.clamp(0, text.raw.length))
        .runes
        .length;
    return paragraph.inlineImages
        .map(
          (image) => InlineImage(
            offset: image.offset - removed,
            media: image.media,
            widthEm: image.widthEm,
            heightEm: image.heightEm,
            maxWidth: image.maxWidth,
            maxHeight: image.maxHeight,
            stretch: image.stretch,
            alt: image.alt,
          ),
        )
        .toList();
  }

  List<InlineStack> _stacks(_ParagraphText text, List<InlineRuby> ruby) {
    final value = text.value;
    final stacks = <InlineStack>[];
    for (final span in paragraph.stackSpans) {
      final start = text.utf16Offset(span.start),
          end = text.utf16Offset(span.end);
      final source = value.substring(start, end);
      final cpStart = text.codePointOffset(span.start);
      final separator = source.indexOf('\n');
      if (stacks.length >= 64 ||
          source.runes.length > 512 ||
          separator <= 0 ||
          separator >= source.length - 1 ||
          source.substring(0, separator).runes.length > 256 ||
          source.substring(separator + 1).runes.length > 256 ||
          source.substring(0, separator).trim().isEmpty ||
          source.substring(separator + 1).trim().isEmpty) {
        continue;
      }
      try {
        final item = InlineStack(
          start: cpStart,
          length: source.runes.length,
          separator: cpStart + source.substring(0, separator).runes.length,
          upperLineHeightEm: span.style.upper,
          lowerLineHeightEm: span.style.lower,
          upperLineHeightBasisEm: span.style.upperBasis,
          lowerLineHeightBasisEm: span.style.lowerBasis,
          upperLineHeightFromReader: span.style.upperFromReader,
          lowerLineHeightFromReader: span.style.lowerFromReader,
        );
        validateInlineStacks(value, [
          ...stacks,
          item,
        ], ruby.map((r) => (r.start, r.end)));
        stacks.add(item);
      } on ArgumentError {
        /* Keep the ordinary source-text fallback. */
      }
    }
    return stacks;
  }

  TableRowLayout? _tableLayout(_ParagraphText text, EpubTableRow? row) {
    if (row == null || text.value.isEmpty) return null;
    final left = paragraph.cellSpans[row.left],
        right = paragraph.cellSpans[row.right];
    if (left == null || right == null) return null;
    final leftEnd = text.codePointOffset(left.$2);
    final rightStart = text.codePointOffset(right.$1);
    if (leftEnd <= 0 ||
        leftEnd > 64 ||
        rightStart < leftEnd ||
        rightStart > 128 ||
        rightStart >= text.value.runes.length) {
      return null;
    }
    final base = row.layout;
    return TableRowLayout(
      group: base.group,
      leftEnd: leftEnd,
      rightStart: rightStart,
      leftWidthEm: base.leftWidthEm,
      leftPaddingEm: base.leftPaddingEm,
      rightPaddingEm: base.rightPaddingEm,
      dividerWidth: base.dividerWidth,
      dividerColor: base.dividerColor,
      gapAfterEm: base.gapAfterEm,
      stackWhenNarrow: base.stackWhenNarrow,
    );
  }

  BlockBox? _textLayout(
    dom.Element? owner, {
    required bool heading,
    required bool decorated,
    required bool inDecorationCell,
  }) {
    final ownerStyles = styles[owner] ?? const <String, String>{};
    final styledFrontParagraph =
        owner?.localName == 'p' && _authoredFrontMatter(owner);
    final hasLocalBorder =
        styledFrontParagraph &&
        ['top', 'right', 'bottom', 'left'].any(
          (side) => !{
            null,
            'none',
            'hidden',
          }.contains(ownerStyles['border-$side-style']),
        );
    final hasFrontPadding =
        styledFrontParagraph &&
        ['top', 'right', 'bottom', 'left'].any(
          (side) =>
              (epubLayoutLength(ownerStyles['padding-$side'])?.value ?? 0) > 0,
        );
    // Keep a small author's credit group aligned and sized as a group even
    // when its enclosing front-matter box already owns the outer geometry.
    final parent = owner?.parent;
    final parentStyles = styles[parent] ?? const <String, String>{};
    final innerWidth =
        styledFrontParagraph &&
        parent?.localName == 'div' &&
        parent != native.boxOwner &&
        parent!.children.every((e) => e.localName == 'p') &&
        parent.children.length <= 3 &&
        epubLayoutLength(ownerStyles['width']) == null &&
        epubLayoutLength(parentStyles['width']) != null;
    final innerHorizontal = <String, String>{
      if (innerWidth)
        for (final key in ['width', 'margin-left', 'margin-right'])
          key: ?parentStyles[key],
    };
    return native.textLayout(
      owner,
      heading: heading,
      special:
          decorated ||
          inDecorationCell ||
          hasLocalBorder ||
          hasFrontPadding ||
          innerWidth,
      includeBorders: hasLocalBorder,
      overrides: {
        if (inDecorationCell && !ownerStyles.containsKey('margin-left'))
          'margin-left': '0',
        ...innerHorizontal,
      },
      background: background(owner),
    );
  }

  static bool _authoredFrontMatter(dom.Element? owner) {
    for (var node = owner; node != null; node = node.parent) {
      if (epubStructuralTypes(node).any(
        {
          'titlepage',
          'title-page',
          'contributors',
          'credits',
          'copyright-page',
        }.contains,
      )) {
        return true;
      }
    }
    return false;
  }

  BlockBox? _blankBorder(dom.Element? owner, bool visible) {
    if (native.box == null ||
        !visible ||
        owner?.localName != 'p' ||
        owner!.parent != native.boxOwner ||
        owner.children.any((e) => e.localName != 'br')) {
      return null;
    }
    final css = styles[owner] ?? const <String, String>{};
    // Only an existing blank block directly inside the outer box gains a
    // local border. Other decorations and complex geometry keep fallback.
    if (!{null, 'block', 'initial'}.contains(css['display']) ||
        !{null, 'static', 'initial'}.contains(css['position']) ||
        !{null, 'none'}.contains(css['transform']) ||
        !{null, 'horizontal-tb'}.contains(css['writing-mode']) ||
        css.keys.any(
          (key) => {
            'height',
            'min-height',
            'max-height',
            'min-width',
            'overflow',
            'overflow-x',
            'overflow-y',
            'background-color',
            'background-image',
            'border-radius',
          }.contains(key),
        )) {
      return null;
    }
    final box = epubBlockBox(
      css,
      0,
      richStyles[owner] ?? const EpubRichStyle(),
      allowEdges: true,
    );
    return box != null &&
            [
              box.borders!.top,
              box.borders!.right,
              box.borders!.bottom,
              box.borders!.left,
            ].any(
              (side) =>
                  side != null &&
                  side.style != BoxBorderStyle.none &&
                  side.width.value > 0,
            )
        ? box
        : null;
  }
}
