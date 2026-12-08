import 'package:html/dom.dart' as dom;
import '../../domain/models/models.dart' show ParagraphAlignment;

/// Alignment of a block image within the surrounding text container.
ParagraphAlignment? nativeImageAlignment(
  dom.Element image,
  Map<dom.Element, Map<String, String>> styles,
) {
  for (var owner = image.parent; owner != null; owner = owner.parent) {
    final alignment = styles[owner]?['text-align'];
    if (alignment == null) continue;
    return switch (alignment) {
      'center' => ParagraphAlignment.center,
      'right' || 'end' => ParagraphAlignment.end,
      'left' || 'start' => ParagraphAlignment.start,
      _ => null,
    };
  }
  return null;
}

bool epubInPageFlow(Map<String, String>? css) =>
    !{'absolute', 'fixed'}.contains(css?['position']) &&
    !{'left', 'right', 'inline-start', 'inline-end'}.contains(css?['float']);

bool epubPageBreakBox(Map<String, String>? css) =>
    epubInPageFlow(css) &&
    !{
      'contents',
      'inline',
      'inline-block',
      'inline-flex',
      'inline-grid',
    }.contains(css?['display']);

bool epubForcesPageBreak(
  dom.Element node,
  String property,
  Map<dom.Element, Map<String, String>> styles,
) {
  for (dom.Element? owner = node; owner != null; owner = owner.parent) {
    final value = styles[owner]?[property];
    if (value != 'inherit') return value == 'page';
  }
  return false;
}

final _pageHeight = RegExp(r'^100(?:\.0+)?(vh|%)$');

bool _hasPageHeight(
  dom.Element element,
  Map<dom.Element, Map<String, String>> styles,
) {
  for (dom.Element? owner = element; owner != null; owner = owner.parent) {
    final css = styles[owner];
    final height = _pageHeight.firstMatch(css?['height'] ?? '')?.group(1);
    final cap = css?['max-height'];
    final capUnit = _pageHeight.firstMatch(cap ?? '')?.group(1);
    if (height == null ||
        !epubInPageFlow(css) ||
        {'contents', 'inline'}.contains(css?['display']) ||
        cap != null && cap != 'none' && capUnit == null) {
      return false;
    }
    // A percentage cap can make even a viewport-height box shorter.
    if (owner.localName == 'html' || height == 'vh' && capUnit != '%') {
      return true;
    }
  }
  return false;
}

bool epubIsImageOnlyWrapper(dom.Element owner, dom.Element child) =>
    owner.nodes.whereType<dom.Text>().every((t) => t.text.trim().isEmpty) &&
    owner.children.every(
      (e) =>
          e == child || owner.localName == 'picture' && e.localName == 'source',
    );

/// Recognize an authored full-height block, not a bitmap's intrinsic size.
/// Walk only its single-image wrappers, not a surrounding chapter's height.
bool epubViewportImage(
  dom.Element image,
  Map<dom.Element, Map<String, String>> styles,
) {
  if (image.localName != 'img' || !epubInPageFlow(styles[image])) return false;
  var child = image;
  for (
    var owner = image.parent;
    owner != null && !{'html', 'body'}.contains(owner.localName);
    owner = owner.parent
  ) {
    final css = styles[owner];
    if (!epubInPageFlow(css) || !epubIsImageOnlyWrapper(owner, child)) {
      return false;
    }
    final display = css?['display'];
    final block =
        {'block', 'flex', 'grid', 'flow-root'}.contains(display) ||
        (display == null || display == 'initial') &&
            {
              'div',
              'figure',
              'p',
              'section',
              'article',
              'main',
              'aside',
              'header',
              'footer',
              'blockquote',
            }.contains(owner.localName);
    if (block && _hasPageHeight(owner, styles)) {
      // A full-height child in a side-by-side layout is not a separate page.
      for (
        var parent = owner.parent, previous = owner;
        parent != null;
        parent = parent.parent
      ) {
        final parentCss = styles[parent];
        if (!epubInPageFlow(parentCss) ||
            {
              'hidden',
              'clip',
              'scroll',
              'auto',
            }.contains(parentCss?['overflow-y']) ||
            {
                  'flex',
                  'inline-flex',
                  'grid',
                  'inline-grid',
                }.contains(parentCss?['display']) &&
                !epubIsImageOnlyWrapper(parent, previous)) {
          return false;
        }
        previous = parent;
      }
      return true;
    }
    child = owner;
  }
  return false;
}
