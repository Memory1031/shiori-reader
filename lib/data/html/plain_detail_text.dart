import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

/// Decode HTML once; resulting text is never interpreted as markup again.
String plainDetailText(String input) =>
    plainDetailNode(html.parseFragment(input));

final _synopsisTag = RegExp(
  r'<(/?)(p|div|span|b|strong|i|em|a|ul|ol|li|section|h[1-6]|blockquote|br|hr|img|script|style|iframe|object|template|form|noscript)(?=[\s/>])[^<>]*>',
  caseSensitive: false,
);

/// An OPF description may be prose or a serialized HTML fragment. An entity
/// or an unmatched opening tag alone cannot distinguish the two.
String epubSynopsisText(String input) {
  final open = <String>{};
  for (final match in _synopsisTag.allMatches(input)) {
    final tag = match[2]!.toLowerCase();
    final closing = match[1] == '/';
    if ((!closing && {'br', 'hr', 'img'}.contains(tag)) ||
        (closing && open.contains(tag))) {
      return plainDetailNode(
        html.parseFragment(input),
        compactBlocks: true,
        excluded: (element) => element.attributes.containsKey('hidden'),
      );
    }
    if (!closing) open.add(tag);
  }
  return input;
}

String plainDetailNode(
  Node root, {
  bool Function(Element)? excluded,
  bool inheritedVisible = true,
  bool Function(Element, bool)? visibility,
  bool compactBlocks = false,
}) {
  const blocks = {'p', 'div', 'li', 'section'};
  const headings = {'h1', 'h2', 'h3'};
  const compactOnly = {'blockquote', 'ul', 'ol', 'h4', 'h5', 'h6', 'hr'};
  final buffer = StringBuffer();
  var pendingBreaks = 0;
  void lineBreak({bool explicit = false}) {
    if (!compactBlocks) {
      buffer.write('\n');
    } else if (pendingBreaks == 0 || explicit && pendingBreaks == 1) {
      pendingBreaks++;
    }
  }

  void visit(Node node, bool visible) {
    if (node is Text) {
      if (!visible) return;
      final text = compactBlocks
          ? node.data.replaceAll(RegExp(r'[ \t\r\n\f]+'), ' ')
          : node.data;
      if (pendingBreaks != 0) {
        if (text.isEmpty || text == ' ') return;
        buffer.write('\n' * pendingBreaks);
        pendingBreaks = 0;
      }
      buffer.write(text);
      return;
    }
    final tag = node is Element ? node.localName : null;
    final block = blocks.contains(tag);
    final heading = headings.contains(tag);
    final compactBlock = compactBlocks && compactOnly.contains(tag);
    if (node is Element) {
      if (excluded?.call(node) == true) return;
      visible = visibility?.call(node, visible) ?? visible;
      if (const {
        'script',
        'style',
        'iframe',
        'object',
        'template',
        'form',
        'noscript',
      }.contains(tag)) {
        return;
      }
      if (visible) {
        if (tag == 'br') {
          lineBreak(explicit: true);
        } else if (block || heading || compactBlock) {
          lineBreak();
        }
      }
    }
    for (final child in node.nodes) {
      visit(child, visible);
    }
    if (visible && (block || compactBlocks && heading || compactBlock)) {
      lineBreak();
    }
  }

  visit(root, inheritedVisible);
  return buffer
      .toString()
      .replaceAll(RegExp(r'[ \t\r\f]+'), ' ')
      .replaceAll(RegExp(r' *\n *'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}
