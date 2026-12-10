import 'lightnovel_media_uri.dart';
import '../../html/prose_semantics.dart';
import '../../html/prose_ruby.dart';
import '../../html/native_css.dart';
import '../../html/native_rich_styles.dart';
import '../../html/native_paragraph_layout.dart';
import '../../html/native_prose_layout.dart';
import '../../html/plain_detail_text.dart';
import 'package:html/parser.dart' as html;
import 'package:html/dom.dart';
import '../../../domain/content_identity.dart';
import '../../../domain/contracts/contracts.dart';
import '../../../domain/models/models.dart';
import 'lightnovel_api.dart';
import 'lightnovel_identity.dart';

final class LightNovelChapter {
  LightNovelChapter(this.api);
  final LightNovelApi api;
  Future<Result<ChapterContent>> load(
    ChapterKey key,
    CancellationToken token,
  ) async {
    if (token.isCancelled) {
      return Failure(AppFailure.cancelled(Operation.chapter));
    }
    try {
      if (key.novelKey.sourceId != lightNovelSourceId) return _invalid();
      lightNovelRemoteId(key.novelKey.novelId);
      lightNovelRemoteId(key.chapterId);
      final result = await api.request(LightNovelEndpoint.chapter, {
        'book_id': key.novelKey.novelId,
        'chapter_id': key.chapterId,
      }, cancellation: token);
      if (result case Failure(:final failure)) return Failure(failure);
      if (token.isCancelled) {
        return Failure(AppFailure.cancelled(Operation.chapter));
      }
      final data = (result as Success<Map<String, dynamic>>).value;
      if (lightNovelKey(data['book_id']) != key.novelKey ||
          lightNovelRemoteId(data['chapter_id']) != key.chapterId) {
        return _invalid();
      }
      if (data['locked'] == 1) {
        return Failure(
          AppFailure(
            kind: FailureKind.accessRestricted,
            operation: Operation.chapter,
          ),
        );
      }
      if (data['locked'] is! int || data['locked'] != 0) return _invalid();
      final title = data['title'], snapshot = data['body_snapshot'];
      if (title is! String || title.trim().isEmpty || snapshot is! Map) {
        return _invalid();
      }
      final body = snapshot['body_html'], text = snapshot['body_text'];
      if ((body != null && body is! String) ||
          (text != null && text is! String)) {
        return _invalid();
      }
      final blocks = <ContentBlock>[];
      Iterable<int> pageBreaks = const [];
      if (body is String && body.trim().isNotEmpty) {
        final fragment = html.parseFragment(body);
        if (fragment.querySelector('form,input[type=password]') != null) {
          return Failure(
            AppFailure(
              kind: FailureKind.accessRestricted,
              operation: Operation.chapter,
            ),
          );
        }
        final doc = Document.html('<html><body></body></html>');
        doc.body!.nodes.addAll(fragment.nodes.toList());
        final sheets = doc
            .querySelectorAll('style')
            .where(
              (e) =>
                  !e.attributes.containsKey('disabled') &&
                  screenMediaApplies(e.attributes['media'] ?? ''),
            )
            .map((e) => e.text);
        final imageHints = <Element, Map<String, String>>{};
        final styles = epubTextStyles(
          doc,
          sheets,
          allowImageDeclarations: false,
          deferredIntegerImageHints: imageHints,
        );
        final reader = _Body(
          key,
          NativeProseLayout(
            doc,
            styles,
            epubRichStyles(doc, styles),
            bodyText: () => _bodyText(doc.body!),
            deferredIntegerImageHints: imageHints,
          ),
        );
        blocks.addAll(reader.parse(doc.body!));
        pageBreaks = reader.layout.pageBoundaries(blocks.length);
      } else if (text is String && text.trim().isNotEmpty) {
        // Snapshot plain text is still full-snapshot content, never preview.
        for (final line in ContentIdentity.normalizeText(text).split('\n')) {
          blocks.add(ParagraphBlock(text: line));
        }
      } else {
        return _invalid();
      }
      return Success(
        ChapterContent(
          key: key,
          title: title,
          blocks: blocks,
          pageBreakBefore: pageBreaks,
        ),
      );
    } on FormatException {
      return _invalid();
    } on ArgumentError {
      return _invalid();
    }
  }

  Failure<ChapterContent> _invalid() => Failure(
    AppFailure(
      kind: FailureKind.parse,
      operation: Operation.chapter,
      context: FailureContext.invalidContent,
    ),
  );
}

// Read text from the selector DOM, without counting stylesheet/script data
// as a caption or material on a dedicated illustration page.
String _bodyText(Element root) {
  final text = StringBuffer();
  void collect(Node n) {
    if (n is Text) {
      text.write(n.data);
      return;
    }
    if (n is Element &&
        const {
          'style',
          'script',
          'template',
          'noscript',
          'iframe',
          'object',
        }.contains(n.localName)) {
      return;
    }
    for (final c in n.nodes) {
      collect(c);
    }
  }

  collect(root);
  return text.toString();
}

final class _Body {
  _Body(this.key, this.layout);
  final NativeProseLayout layout;
  Element? owner;
  Element? imageCaption;
  var visible = true;
  var active = const EpubRichStyle();
  final ChapterKey key;
  final blocks = <ContentBlock>[];
  Element? activeFloat;
  final floatSpans = <Element, (int, int)>{};
  late final text = ProseTextBuffer(
    onWrite: (a, b) {
      layout.record(active, a, b);
      if (activeFloat case final node?) {
        floatSpans[node] = (floatSpans[node]?.$1 ?? a, b);
      }
    },
  );
  final rubyRanges = ProseRubyRanges();
  var whitespace = ProseWhiteSpace.normal;
  void flush({bool empty = false, int? heading}) {
    final raw = text.rawText;
    var value = text.take();
    var indent = 0;
    while (value.startsWith('　') && indent < 8) {
      indent++;
      value = value.substring(1);
    }
    final ruby = rubyRanges.take(raw, value);
    final trim = raw.indexOf(value);
    final ranges = layout.takeRanges(
      value,
      trim,
      preserveNeutral: layout.box?.backgroundColor != null,
    );
    if (value.isEmpty && !empty) {
      floatSpans.clear();
      return;
    }
    final alignment = layout.alignment(owner);
    final size = layout.richStyles[owner]?.hasFontSize ?? false;
    final flow = layout.paragraphFlow(owner, value, heading, floatSpans.keys);
    final offsets = floatSpans[flow.label];
    final labelStart = offsets == null
        ? null
        : epubTrailingLabelStart(
            value,
            (offsets.$1 - trim).clamp(0, value.length),
            (offsets.$2 - trim).clamp(0, value.length),
          );
    floatSpans.clear();
    final local = layout.textLayout(owner, heading: heading != null);
    blocks.add(
      heading == null
          ? ParagraphBlock(
              text: value,
              leadingIndent: indent,
              inlineRuby: ruby,
              inlineStyles: ranges,
              box: layout.box,
              layout: local,
              authoredAlignment: alignment,
              authoredIndent: layout.indent(owner),
              hangingIndentEm: flow.hanging,
              trailingLabelStart: labelStart,
              hasAuthoredFontSize: size,
            )
          : HeadingBlock(
              text: value,
              level: heading,
              inlineRuby: ruby,
              inlineStyles: ranges,
              box: layout.box,
              layout: local,
              authoredAlignment: alignment,
              hasAuthoredFontSize: size,
            ),
    );
  }

  List<ContentBlock> parse(Element root) {
    visit(root, 0);
    flush();
    return blocks;
  }

  void visit(Node node, int depth) {
    if (depth > 128) throw const FormatException('Nesting limit');
    if (node is Text) {
      if (visible) text.text(node.data, whitespace);
      return;
    }
    if (node is! Element) {
      for (final child in node.nodes) {
        visit(child, depth + 1);
      }
      return;
    }
    final css = layout.styles[node];
    if (_ignored.contains(node.localName) ||
        _excluded(node) ||
        node == imageCaption) {
      return;
    }
    final previousVisible = visible,
        previousWhitespace = whitespace,
        previousStyle = active;
    visible = _visible(node, visible);
    active = layout.richStyles[node] ?? const EpubRichStyle();
    whitespace = proseWhiteSpace(
      css?['white-space'],
      node.localName == 'pre' ? ProseWhiteSpace.pre : whitespace,
    );
    final boxBlock =
        NativeProseLayout.containers.contains(node.localName) ||
        NativeProseLayout.paragraphs.contains(node.localName);
    final scope = layout.enter(
      node,
      flush: flush,
      count: () => blocks.length,
      eligible: visible,
      breakBlock: boxBlock,
      boxBlock: boxBlock,
      allowEdges: () =>
          node.text.trim().isEmpty && node.querySelectorAll('img').length == 1,
    );
    final oldFloat = activeFloat;
    if (!{null, 'none', 'initial'}.contains(css?['float'])) activeFloat = node;
    try {
      element(node, depth, boxBlock);
    } finally {
      activeFloat = oldFloat;
      layout.finishBreak(scope, flush, () => blocks.length);
      layout.restore(scope);
      visible = previousVisible;
      whitespace = previousWhitespace;
      active = previousStyle;
    }
  }

  static const _ignored = {
    'script',
    'style',
    'iframe',
    'object',
    'template',
    'noscript',
    'button',
    'input',
    'rp',
  };
  bool _excluded(Element node) =>
      node.attributes.containsKey('hidden') ||
      layout.styles[node]?['display'] == 'none';
  bool _visible(Element node, bool parent) =>
      switch (layout.styles[node]?['visibility']) {
        'hidden' || 'collapse' => false,
        'visible' || 'initial' => true,
        _ => parent,
      };

  // A caption may precede its image. Look ahead using the same subtree and
  // visibility rules as visit; nested figures own their own captions.
  bool _hasBodyImage(Element root, {Element? figureCaption}) {
    for (final image in root.querySelectorAll('img')) {
      final visibility = epubInheritedProperty(
        image,
        layout.styles,
        'visibility',
      );
      if (visibility == 'hidden' || visibility == 'collapse') continue;
      for (Element? node = image; node != null; node = node.parent) {
        if (node == root) return true;
        if (_ignored.contains(node.localName) || _excluded(node)) break;
        if (figureCaption != null &&
            (node == figureCaption || node.localName == 'figure')) {
          break;
        }
      }
    }
    return false;
  }

  String? _caption(Element caption) {
    for (var parent = caption.parent; parent != null; parent = parent.parent) {
      if (_excluded(parent)) return null;
    }
    final parentVisible = !{'hidden', 'collapse'}.contains(
      epubInheritedProperty(caption.parent, layout.styles, 'visibility'),
    );
    final value = plainDetailNode(
      caption,
      excluded: _excluded,
      inheritedVisible: parentVisible,
      visibility: _visible,
    );
    if (value.isNotEmpty) return value;
    // A present, empty caption is part of the legacy image bookmark key.
    return !_excluded(caption) &&
            _visible(caption, parentVisible) &&
            plainDetailNode(caption).isEmpty
        ? ''
        : null;
  }

  void element(Element node, int depth, bool boundary) {
    final tag = node.localName;
    if (!visible && {'img', 'hr', 'br', 'rt', 'rp'}.contains(tag)) return;
    if (tag == 'br') {
      text.write('\n');
      return;
    }
    if (tag == 'hr') {
      flush();
      blocks.add(
        DividerBlock(box: layout.box, layout: layout.dividerLayout(node)),
      );
      return;
    }
    if (tag == 'img') {
      flush();
      final src = node.attributes['data-src']?.trim().isNotEmpty == true
          ? node.attributes['data-src']
          : node.attributes['data-original']?.trim().isNotEmpty == true
          ? node.attributes['data-original']
          : node.attributes['src'];
      MediaRef media;
      try {
        final uri = lightNovelMediaUri(src);
        final locator = ContentIdentity.digest('lightnovel-image-locator', [
          uri.origin,
          uri.path,
        ]);
        media = MediaRef(
          sourceId: lightNovelSourceId,
          mediaId: 'image:v1:${key.novelKey.novelId}:${key.chapterId}:$locator',
        );
      } on LightNovelImageException {
        // A source-local placeholder, never an address to fetch. Preserve the
        // image position and surrounding prose without persisting the bad URL.
        media = MediaRef(
          sourceId: lightNovelSourceId,
          mediaId:
              'unavailable:v1:${key.novelKey.novelId}:${key.chapterId}:${blocks.length}',
        );
      }
      int? dimension(String name) {
        final n = int.tryParse(node.attributes[name] ?? '');
        return n != null && n > 0 ? n : null;
      }

      final caption = imageCaption;
      final geometry = layout.imageGeometry(node);
      layout.imageBoundary(node, 'break-before', blocks.length);
      blocks.add(
        ImageBlock(
          sizing: geometry.sizing,
          box: layout.box,
          layout: geometry.layout,
          media: media,
          width: dimension('width'),
          height: dimension('height'),
          alt: node.attributes['alt'],
          caption: caption == null ? null : _caption(caption),
        ),
      );
      layout.imageBoundary(node, 'break-after', blocks.length);
      return;
    }
    if (tag == 'ruby' && visible) {
      final pairs = whitespace == ProseWhiteSpace.normal
          ? proseRuby(
              node,
              annotationText: (rt) => layout.rubyAnnotation(rt, visible),
            )
          : null;
      if (pairs != null) {
        for (final pair in pairs) {
          final start = text.length;
          for (final child in pair.base) {
            visit(child, depth + 1);
          }
          rubyRanges.add(start, text.length, pair.annotation);
        }
        return;
      }
    }
    if (tag == 'rt') {
      text.write('（');
      for (final child in node.nodes) {
        visit(child, depth + 1);
      }
      text.write('）');
      return;
    }
    if (proseHeadingLevel(tag) != null && !_hasBodyImage(node)) {
      flush();
      final previous = owner;
      owner = node;
      for (final child in node.nodes) {
        visit(child, depth + 1);
      }
      flush(heading: proseHeadingLevel(tag)!);
      owner = previous;
      return;
    }
    if (boundary) flush();
    final previousOwner = owner;
    if (boundary) owner = node;
    final outerCaption = imageCaption;
    if (tag == 'figure') {
      final caption = node.children
          .where((e) => e.localName == 'figcaption')
          .firstOrNull;
      imageCaption =
          caption != null && _hasBodyImage(node, figureCaption: caption)
          ? caption
          : null;
    }
    final before = blocks.length;
    for (final child in node.nodes) {
      visit(child, depth + 1);
    }
    if (boundary) {
      flush(empty: visible && tag == 'p' && blocks.length == before);
    }
    imageCaption = outerCaption;
    owner = previousOwner;
    if (blocks.length > 20000) throw const FormatException('Block limit');
  }
}
