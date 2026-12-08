import 'package:html/dom.dart' as dom;
import '../../domain/models/models.dart';
import 'native_rich_styles.dart';
import 'native_page_rules.dart';
import 'native_paragraph_layout.dart';
import 'prose_semantics.dart';

ParagraphAlignment? nativeAlignment(String? css) => switch (css) {
  'center' => ParagraphAlignment.center,
  'right' => ParagraphAlignment.end,
  'start' || 'left' || 'initial' => ParagraphAlignment.start,
  _ => null,
};

int? nativeIndent(String? css) {
  if (css == null) return null;
  final n = css.endsWith('em')
      ? double.tryParse(css.substring(0, css.length - 2))
      : null;
  return n != null && n.isFinite
      ? n.round().clamp(0, 8)
      : const {'0', '0px', '0%'}.contains(css)
      ? 0
      : null;
}

typedef NativeBoxScope = ({BlockBox? previous, dom.Element? owner, bool after});

/// Per-document state shared by the chapter adapters. Scopes own box groups
/// and break boundaries; offsets refer to the text actually emitted.
class NativeProseLayout {
  static const containers = {
    'body',
    'div',
    'section',
    'article',
    'main',
    'header',
    'footer',
    'aside',
    'blockquote',
    'ul',
    'ol',
    'figure',
    'dl',
  };
  static const paragraphs = {'p', 'li', 'dt', 'dd', 'pre', 'figcaption', 'tr'};

  NativeProseLayout(
    this.doc,
    this.styles,
    this.richStyles, {
    this.bodyText,
    this.deferredIntegerImageHints,
  });
  final Map<dom.Element, Map<String, String>>? deferredIntegerImageHints;
  final String Function()? bodyText;
  late final dedicatedImage =
      doc.querySelectorAll('img,image').length == 1 &&
      (bodyText?.call() ?? doc.body!.text).trim().isEmpty;
  final dom.Document doc;
  final Map<dom.Element, Map<String, String>> styles;
  final Map<dom.Element, EpubRichStyle> richStyles;
  ({double? hanging, dom.Element? label}) paragraphFlow(
    dom.Element? owner,
    String text,
    int? heading,
    Iterable<dom.Element> floats,
  ) => text.isEmpty || heading != null
      ? (hanging: null, label: null)
      : epubParagraphLayout(owner, styles, floats, richStyles);

  String? rubyAnnotation(dom.Element rt, bool inheritedVisible) {
    if (rt.attributes.containsKey('hidden') ||
        styles[rt]?['display'] == 'none') {
      return null;
    }
    final annotationVisible = switch (styles[rt]?['visibility']) {
      'visible' || 'initial' => true,
      'hidden' || 'collapse' => false,
      _ => inheritedVisible,
    };
    final text = StringBuffer();
    void collect(dom.Node node, bool visible) {
      if (node is dom.Text) {
        if (visible) text.write(node.text);
        return;
      }
      if (node is! dom.Element ||
          node.attributes.containsKey('hidden') ||
          styles[node]?['display'] == 'none') {
        return;
      }
      final childVisible = switch (styles[node]?['visibility']) {
        'visible' || 'initial' => true,
        'hidden' || 'collapse' => false,
        _ => visible,
      };
      for (final child in node.nodes) {
        collect(child, childVisible);
      }
    }

    for (final child in rt.nodes) {
      collect(child, annotationVisible);
    }
    return text.toString().replaceAll(RegExp(r'[ \t\r\n\f]+'), ' ').trim();
  }

  BlockBox? dividerLayout(dom.Element node) => epubBlockBox(
    {
      'margin-left': styles[node]?['text-align'] == 'left' ? '0' : 'auto',
      'margin-right': styles[node]?['text-align'] == 'right' ? '0' : 'auto',
      ...?styles[node],
    },
    0,
    richStyles[node] ?? const EpubRichStyle(),
    allowEdges: true,
    edgesOnly: true,
  );
  void imageBoundary(dom.Element node, String property, int count) {
    if (epubPageBreakBox(styles[node]) &&
        epubForcesPageBreak(node, property, styles)) {
      _breaks.add(count);
    }
  }

  String? property(dom.Element? paragraphOwner, String name) {
    // A flattened single-cell row has one unambiguous text alignment.
    // Multi-cell rows still use the existing readable text fallback.
    var owner = paragraphOwner;
    if ((name == 'text-align' || name == 'text-indent') &&
        owner?.localName == 'tr' &&
        owner!.children.length == 1 &&
        {'td', 'th'}.contains(owner.children.single.localName)) {
      owner = owner.children.single;
    }
    for (var node = owner; node != null; node = node.parent) {
      if (styles[node]?[name] case final value?) return value;
    }
    return null;
  }

  ParagraphAlignment? alignment(dom.Element? node) =>
      nativeAlignment(property(node, 'text-align'));
  int? indent(dom.Element? node) => nativeIndent(property(node, 'text-indent'));
  BlockBox? textLayout(
    dom.Element? node, {
    required bool heading,
    bool special = false,
    bool includeBorders = false,
    Map<String, String> overrides = const {},
    BlockBackgroundImage? background,
  }) {
    if (node == boxOwner || !(heading || special || background != null)) {
      return null;
    }
    return epubBlockBox(
      {...?styles[node], ...overrides},
      0,
      richStyles[node] ?? const EpubRichStyle(),
      allowEdges: true,
      edgesOnly: !includeBorders,
      backgroundImage: background,
    );
  }

  final _spans = <(EpubRichStyle, int, int)>[];
  final _breaks = <int>{};
  Iterable<int> pageBoundaries(int count) =>
      _breaks.where((i) => i > 0 && i < count);
  BlockBox? box;
  dom.Element? boxOwner;
  int _group = 0;
  void record(EpubRichStyle style, int start, int end) {
    if (!style.isDefault) {
      if (_spans.isNotEmpty &&
          identical(_spans.last.$1, style) &&
          _spans.last.$3 == start) {
        final last = _spans.removeLast();
        _spans.add((style, last.$2, end));
      } else {
        _spans.add((style, start, end));
      }
    }
  }

  List<InlineTextStyle> takeRanges(
    String value,
    int trimStart, {
    bool preserveNeutral = false,
  }) {
    final result = <InlineTextStyle>[];
    var offset = 0, cp = 0;
    int at(int index) {
      cp += value.substring(offset, index).runes.length;
      offset = index;
      return cp;
    }

    for (final (style, from, to) in _spans) {
      final start = (from - trimStart).clamp(0, value.length);
      final end = (to - trimStart).clamp(0, value.length);
      if (end > start) {
        final i = at(start);
        final r = style.range(i, at(end) - i, preserveNeutral: preserveNeutral);
        if (!r.isNoOp) result.add(r);
      }
    }
    _spans.clear();
    return result;
  }

  NativeBoxScope enter(
    dom.Element node, {
    required void Function() flush,
    required int Function() count,
    required bool eligible,
    required bool breakBlock,
    required bool boxBlock,
    required bool Function() allowEdges,
    Map<String, String>? cssOverride,
    DecorationColumns? columns,
    BlockBackgroundImage? Function()? background,
    void Function(BlockBox)? onBox,
  }) {
    final css = styles[node];
    final tag = node.localName;
    final heading = proseHeadingLevel(tag) != null;
    final previous = box, owner = boxOwner;
    var after = false;
    if (eligible &&
        (css?.containsKey('break-before') == true ||
            css?.containsKey('break-after') == true) &&
        tag != 'img' &&
        tag != 'image' &&
        epubPageBreakBox(css) &&
        (breakBlock ||
            heading ||
            {'table', 'hr'}.contains(tag) ||
            {'block', 'flow-root', 'flex', 'grid'}.contains(css?['display']) ||
            tag == 'picture' &&
                node.parent != null &&
                epubIsImageOnlyWrapper(node.parent!, node))) {
      final before = epubForcesPageBreak(node, 'break-before', styles);
      after = epubForcesPageBreak(node, 'break-after', styles);
      if (before || after) flush();
      if (before) _breaks.add(count());
    }
    if (box == null && (boxBlock || heading) && tag != 'body') {
      final next = epubBlockBox(
        cssOverride ?? css ?? const {},
        _group,
        richStyles[node] ?? const EpubRichStyle(),
        backgroundImage: background?.call(),
        decorationColumns: columns,
        allowEdges: heading || allowEdges(),
      );
      if (next != null) {
        flush();
        box = next;
        boxOwner = node;
        _group++;
        onBox?.call(next);
      }
    }
    return (previous: previous, owner: owner, after: after);
  }

  void finishBreak(
    NativeBoxScope scope,
    void Function() flush,
    int Function() count,
  ) {
    if (scope.after) {
      flush();
      _breaks.add(count());
    }
  }

  void restore(NativeBoxScope scope) {
    box = scope.previous;
    boxOwner = scope.owner;
  }

  ({ImageSizing? sizing, BlockBox? layout}) imageGeometry(
    dom.Element node, {
    ParagraphAlignment? Function()? fallbackAlignment,
  }) {
    final css = styles[node] ?? const <String, String>{};
    final imageAlignment = nativeImageAlignment(node, styles);
    var fillsDocument = false;
    if (dedicatedImage) {
      for (
        dom.Element? owner = node;
        owner != null && owner != doc.body;
        owner = owner.parent
      ) {
        fillsDocument |=
            styles[owner]?['width'] == '100%' ||
            styles[owner]?['height'] == '100%';
      }
    }
    final viewportPage = epubViewportImage(node, styles);
    final page = fillsDocument || viewportPage;
    final alignment = imageAlignment ?? fallbackAlignment?.call();
    final maxHeight = epubLayoutLength(css['max-height']);
    var height = epubLayoutLength(css['height']);
    BlockBox? imageBox(Map<String, String> css) => epubBlockBox(
      {
        // A bounded inline image still follows its parent's text
        // alignment after it becomes a native image block.
        if (imageAlignment == ParagraphAlignment.center &&
            epubLayoutLength(css['width']) != null &&
            css['margin-left'] == null &&
            css['margin-right'] == null &&
            !{'block', 'flex', 'grid'}.contains(css['display'])) ...{
          'margin-left': 'auto',
          'margin-right': 'auto',
        },
        ...css,
      },
      0,
      richStyles[node] ?? const EpubRichStyle(),
      allowEdges: true,
      edgesOnly: true,
    );
    var layout = imageBox(css);
    bool hasNativeLayout() =>
        page ||
        alignment != null ||
        height != null ||
        maxHeight != null ||
        layout != null;
    if (deferredIntegerImageHints != null) {
      final hints = deferredIntegerImageHints?[node];
      // The active container constrains the available width, not the image's own width.
      final hasContainerWidth =
          box?.widthLength != null || box?.maxWidthLength != null;
      // An explicit size (including auto) may leave the other axis to HTML.
      if (hints != null &&
          (hasNativeLayout() ||
              hasContainerWidth ||
              const {
                'width',
                'height',
                'max-width',
                'max-height',
                'min-width',
                'min-height',
              }.any(css.containsKey))) {
        if (hints.containsKey('width')) layout = imageBox({...hints, ...css});
        height ??= epubLayoutLength(hints['height']);
      }
      if (!hasNativeLayout()) return (sizing: null, layout: null);
    }
    return (
      sizing: ImageSizing(
        role: page ? ImageRole.page : ImageRole.flow,
        viewportPage: viewportPage,
        height: height,
        maxHeight: maxHeight,
        fontScale: richStyles[node]?.scale ?? 1,
        alignment: alignment,
      ),
      layout: layout,
    );
  }
}
