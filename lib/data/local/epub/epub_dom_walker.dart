part of 'epub_parser.dart';

/// Presentation eligibility and native traversal must agree on hidden
/// content. Unlike display:none, visibility can be restored by a descendant.
extension _EpubVisibility on NativeProseLayout {
  bool excluded(dom.Element node) =>
      epubFootnote(node) ||
      {
        'script',
        'style',
        'noscript',
        'iframe',
        'object',
        'embed',
        'head',
        'video',
        'canvas',
      }.contains(node.localName) ||
      node.attributes.containsKey('hidden') ||
      styles[node]?['display'] == 'none';

  bool visibility(dom.Element node, bool inherited) =>
      switch (styles[node]?['visibility']) {
        'visible' || 'initial' => true,
        'hidden' || 'collapse' => false,
        _ => inherited,
      };

  // Match native traversal, including restored visibility and consumed audio
  // subtrees. WebView deliberately has no independent playback lifecycle.
  bool hasNativeAudio(dom.Element? node, [bool visible = true]) {
    if (node == null || excluded(node)) return false;
    visible = visibility(node, visible);
    if (node.localName == 'audio') {
      return visible && node.attributes.containsKey('controls');
    }
    if (!visible &&
        {'img', 'image', 'hr', 'br', 'rp'}.contains(node.localName)) {
      return false;
    }
    return node.children.any((child) => hasNativeAudio(child, visible));
  }
}

typedef _ProseScope = ({
  dom.Element? owner,
  bool visible,
  ProseWhiteSpace whitespace,
});

/// Inherited values are passed down, never reset by element handlers.
/// All children, including ruby bases, enter and leave through _walk.
final class _EpubDomWalker {
  _EpubDomWalker({
    required this.path,
    required this.builder,
    required this.tables,
    required this.media,
    required this.blocks,
    required this.anchors,
    required this.consumeLink,
    required this.diagnostics,
    required this.trace,
  });

  final String path;
  final _ParagraphBuilder builder;
  final _DocumentTables tables;
  final _DocumentMedia media;
  final List<ContentBlock> blocks;
  final Map<String, (int, int)> anchors;
  final bool Function(dom.Element) consumeLink;
  final EpubDiagnosticCollector diagnostics;
  final EpubTraceCollector? trace;
  final emittedBlankBorders = <dom.Element>{};

  NativeProseLayout get native => builder.native;
  _ParagraphBuffer get paragraph => builder.paragraph;
  ProseTextBuffer get buffer => paragraph.text;
  int _count() => blocks.length;

  void run(dom.Element body) {
    const root = (
      owner: null,
      visible: true,
      whitespace: ProseWhiteSpace.normal,
    );
    _walk(body, root);
    _flush(root);
    tables.publish(blocks);
  }

  void _walk(dom.Node node, _ProseScope parent) {
    if (node is dom.Text) {
      paragraph.activeStyle =
          native.richStyles[node.parent] ?? const EpubRichStyle();
      if (parent.visible) buffer.text(node.text, parent.whitespace);
      return;
    }
    if (node is! dom.Element) return;

    final excluded = native.excluded(node);
    final visible = native.visibility(node, parent.visible);
    final breakBlock = tables.isBreakBlock(node);
    final boxBlock =
        NativeProseLayout.containers.contains(node.localName) ||
        NativeProseLayout.paragraphs.contains(node.localName);
    final decoration = tables.decorations[node];
    void flushParent() => _flush(parent);
    final box = native.enter(
      node,
      flush: flushParent,
      count: _count,
      eligible: !excluded && visible,
      breakBlock: breakBlock,
      boxBlock: boxBlock || decoration != null,
      allowEdges: () => media.singleImageContainer(node, parent.visible),
      cssOverride: decoration?.css,
      columns: decoration?.columns,
      background: () => builder.background(node),
      onBox: (box) => trace?.record(
        'box.output',
        path,
        location: epubTraceLocation(node),
        reason: 'emitted',
        data: {'radius': box.radius != null},
      ),
    );
    final previousFloat = paragraph.activeFloat;
    final previousCell = paragraph.activeCell;
    final previousLink = paragraph.activeLink;
    if (!{null, 'none', 'initial'}.contains(native.styles[node]?['float'])) {
      paragraph.activeFloat = node;
    }
    tables.enterCell(node, paragraph);
    paragraph.activeStyle = native.richStyles[node] ?? const EpubRichStyle();
    if (!excluded) {
      _visit(node, parent, visible: visible, breakBlock: breakBlock);
    }
    // A consumed subtree returns here too. Finish forced breaks inside the
    // current box, after leaving the link but before leaving the table cell.
    paragraph.activeLink = previousLink;
    native.finishBreak(box, flushParent, _count);
    if (trace != null &&
        boxBlock &&
        native.box != null &&
        node != native.boxOwner) {
      _traceNestedBox(node);
    }
    paragraph.activeCell = previousCell;
    paragraph.activeFloat = previousFloat;
    native.restore(box);
  }

  void _visit(
    dom.Element node,
    _ProseScope parent, {
    required bool visible,
    required bool breakBlock,
  }) {
    final tag = node.localName ?? '';
    final heading = proseHeadingLevel(tag);
    final ownsParagraph = breakBlock || heading != null;
    final boundary = tag == 'hr' || ownsParagraph;
    if (boundary) _flush(parent);
    if (!visible && {'img', 'image', 'hr', 'br', 'rp', 'audio'}.contains(tag)) {
      return;
    }
    final scope = (
      owner: ownsParagraph ? node : parent.owner,
      visible: visible,
      whitespace: proseWhiteSpace(
        native.styles[node]?['white-space'],
        tag == 'pre' ? ProseWhiteSpace.pre : parent.whitespace,
      ),
    );

    // Audio consumes even its fallback children, with or without controls.
    if (tag == 'audio') {
      if (node.attributes.containsKey('controls')) _audio(node, scope);
      return;
    }
    final id = node.id.isNotEmpty ? node.id : node.attributes['name'];
    if (id != null && id.isNotEmpty && visible && !anchors.containsKey(id)) {
      paragraph.pendingAnchors.putIfAbsent(id, () => buffer.length);
    }
    switch (tag) {
      case 'a':
        if (visible && consumeLink(node)) return;
      case 'img':
      case 'image':
        _image(node, id, parent);
        return;
      case 'hr':
        _flush(parent);
        blocks.add(
          DividerBlock(box: native.box, layout: native.dividerLayout(node)),
        );
        return;
      case 'br':
        paragraph.explicitGapEm += paragraph.activeStyle.scale;
        buffer.write('\n');
        return;
      case 'ruby':
        if (_ruby(node, scope)) return;
      case 'rp':
        return;
      case 'rt':
        final annotation = native.rubyAnnotation(node, parent.visible);
        if (annotation != null && annotation.isNotEmpty) {
          buffer.write('（$annotation）');
        }
        return;
    }

    final stackStyle =
        !boundary &&
            paragraph.activeLink == null &&
            paragraph.stackSpans.length < 64
        ? epubInlineStack(
            node,
            native.styles,
            native.richStyles,
            parent.visible,
          )
        : null;
    final start = buffer.length;
    for (final child in node.nodes) {
      _walk(child, scope);
    }
    if (stackStyle != null) {
      paragraph.stackSpans.add((
        start: start,
        end: buffer.length,
        style: stackStyle,
      ));
    }
    if (boundary) _flush(scope, heading: heading);
  }

  /// A recognized ruby visits only its bases. Otherwise the ordinary child
  /// walk emits the parenthesized annotation fallback.
  bool _ruby(dom.Element node, _ProseScope scope) {
    if (scope.whitespace != ProseWhiteSpace.normal) return false;
    final pairs = proseRuby(
      node,
      annotationText: (rt) => native.rubyAnnotation(rt, scope.visible),
    );
    if (pairs == null) return false;
    for (final pair in pairs) {
      final start = buffer.length;
      for (final child in pair.base) {
        _walk(child, scope);
      }
      paragraph.rubyRanges.add(start, buffer.length, pair.annotation);
    }
    return true;
  }

  void _audio(dom.Element node, _ProseScope scope) {
    _flush(scope);
    final block = media.audioBlock(node);
    if (node.id.isNotEmpty) {
      anchors.putIfAbsent(node.id, () => (blocks.length, 0));
    }
    blocks.add(block);
    trace?.record(
      'audio.output',
      path,
      location: epubTraceLocation(node),
      reason: block.unavailable?.name ?? 'native',
      data: {
        if (block.media case final ref?) 'hash': ref.mediaId.split('/').last,
      },
    );
  }

  void _image(dom.Element node, String? id, _ProseScope parent) {
    final image = media.resolveImage(node);
    final inline =
        image != null &&
        parent.owner != null &&
        media.writeInlineImage(node, image, paragraph);
    if (!inline) {
      _flush(parent);
      native.imageBoundary(node, 'break-before', blocks.length);
      if (id != null && id.isNotEmpty) anchors[id] = (blocks.length, 0);
      if (image != null) {
        blocks.add(media.imageBlock(node, image));
      } else {
        // A missing illustration leaves a visible gap without losing prose.
        diagnostics.add(EpubDiagnosticCode.noUsableImage);
        final alt = node.attributes['alt']?.trim();
        blocks.add(
          ParagraphBlock(text: alt?.isNotEmpty == true ? '[$alt]' : '[▧]'),
        );
      }
      native.imageBoundary(node, 'break-after', blocks.length);
    }
    trace?.record(
      'image.output',
      path,
      location: epubTraceLocation(node),
      reason: image == null
          ? 'no_usable_candidate'
          : inline
          ? 'inline'
          : 'block',
      data: {if (image != null) 'hash': image.media.mediaId.split('/').last},
    );
  }

  void _traceNestedBox(dom.Element node) {
    if (epubBlockBox(
          native.styles[node] ?? const {},
          0,
          native.richStyles[node] ?? const EpubRichStyle(),
        ) !=
        null) {
      trace?.record(
        'box.output',
        path,
        location: epubTraceLocation(node),
        reason: emittedBlankBorders.contains(node)
            ? 'emitted'
            : 'nested_not_emitted',
        data: {'radius': false},
      );
    }
  }

  void _flush(_ProseScope scope, {int? heading}) {
    final paragraphOwner = scope.owner;
    final result = builder.take(
      paragraphOwner,
      visible: scope.visible,
      heading: heading,
      row: tables.rows[paragraphOwner],
      inDecorationCell:
          tables.decorations[native.boxOwner]?.content == paragraphOwner,
    );
    if (result == null) return;
    final block = result.block;
    if (result.table case final table?) {
      tables.pending[blocks.length] = table;
    }
    blocks.add(block);
    if (block.text.isEmpty) {
      if (block.layout != null) emittedBlankBorders.add(paragraphOwner!);
      if (blocks.length > 100000) invalidZip();
      return;
    }
    trace?.record(
      'block.output',
      path,
      location: epubTraceLocation(paragraphOwner),
      reason: 'emitted',
      data: {
        'blockKey': block.blockKey,
        'fontSize': block.hasAuthoredFontSize,
        'styles': block.inlineStyles.length,
        'styleScales': block.inlineStyles
            .map((s) => s.fontScale)
            .take(8)
            .toList(),
        'box': block.box != null,
        'layout': block.layout != null,
        'linkDecoration':
            block is ParagraphBlock && block.linkDecoration != null,
        'table': result.table != null,
        'hanging': block is ParagraphBlock && block.hangingIndentEm != null,
        'label': block is ParagraphBlock && block.trailingLabelStart != null,
        'ruby': block.inlineRuby.length,
        'inlineImages': block.inlineImages.length,
      },
    );
    if (blocks.length > 100000) zipLimit();
  }
}
