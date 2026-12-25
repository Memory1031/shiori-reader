part of 'epub_parser.dart';

/// Both the initial parse and deferred HTML rendering number all anchors in
/// source order, including those that do not emit a native text range.
Map<dom.Element, int> _presentationAnchorIds(dom.Document document) {
  final nodes = document.body?.querySelectorAll('a[href]') ?? <dom.Element>[];
  if (nodes.length > 10000) zipLimit();
  return {for (final (index, node) in nodes.indexed) node: index};
}

typedef _LinkReference = ({
  String? path,
  String? fragment,
  LocalLinkUnavailable? unavailable,
});

/// Only unresolved data and book-wide budgets survive the document walk.
/// Both HTML links and SVG hotspots feed the same auxiliary document queue.
final class _BookLinks {
  final byPath = <String, _DocumentLinks>{};
  final requestedPaths = <String>[];
  int count = 0;
  int noteChars = 0;

  void countLink() {
    if (++count > 10000) zipLimit();
  }

  _LinkReference reference(String path, String href) {
    countLink();
    try {
      final ref = epubReference(path, href);
      return (
        path: ref?.$1,
        fragment: ref?.$2,
        unavailable: ref == null ? LocalLinkUnavailable.external : null,
      );
    } on FormatException {
      return (
        path: null,
        fragment: null,
        unavailable: LocalLinkUnavailable.unsupported,
      );
    }
  }

  int add(String path, _PendingLink link) {
    final links = byPath.putIfAbsent(path, _DocumentLinks.new).links;
    links.add(link);
    if (link.path case final target?) requestedPaths.add(target);
    return links.length - 1;
  }

  void addHotspots(String path, List<EpubSvgHotspot> hotspots) {
    for (final hotspot in hotspots) {
      final ref = reference(path, hotspot.href);
      add(
        path,
        _PendingLink(
          blockIndex: 0,
          label: hotspot.label,
          path: ref.path,
          fragment: ref.fragment,
          unavailable: ref.unavailable,
          region: hotspot.region,
        ),
      );
    }
  }
}

/// This collector lives for one document only. Do not retain the DOM or
/// loader with the pending links handed to the optional presentation worker.
final class _DocumentLinkCollector {
  _DocumentLinkCollector({
    required this.book,
    required this.path,
    required dom.Document document,
    required this.anchorIds,
    required this.externalNotes,
  }) : noteTargets = epubNoteTargets(document),
       authoredMarkers = RegExp(r'⁽[⁰¹²³⁴⁵⁶⁷⁸⁹]+⁾')
           .allMatches(document.documentElement?.text ?? '')
           .map((match) => match.group(0)!)
           .toSet();

  final _BookLinks book;
  final String path;
  final Map<dom.Element, int> anchorIds;
  final Map<String, dom.Element>? Function(String) externalNotes;
  final Map<String, dom.Element> noteTargets;
  final Set<String> authoredMarkers;
  int _noteNumber = 0;

  /// One authored link can span multiple paragraphs. Only the first range
  /// replaces the original slot; later ranges retain the same presentation ID.
  void recordRange(int blockIndex, int linkIndex, int offset, int length) {
    final links = book.byPath[path]!.links;
    final original = links[linkIndex];
    final range = original.inBlock(blockIndex, offset: offset, length: length);
    if (original.range == null) {
      links[linkIndex] = range;
    } else {
      book.countLink();
      links.add(range);
    }
  }

  /// A note consumes its subtree. For a normal link the walker visits the
  /// children and the paragraph builder reports the actual visible ranges.
  bool consume(
    dom.Element node, {
    required int blockIndex,
    required bool hasPresentation,
    required _ParagraphBuffer paragraph,
  }) {
    final href = node.attributes['href'];
    if (href == null ||
        hasPresentation && node.namespaceUri == 'http://www.w3.org/2000/svg') {
      return false;
    }
    final ref = book.reference(path, href);
    if (epubNoteref(node)) {
      final note = _note(ref, blockIndex);
      book.byPath.putIfAbsent(path, _DocumentLinks.new).notes.add(note);
      paragraph.text.write(note.marker);
      return true;
    }
    final label = node.text.trim();
    paragraph.activeLink = book.add(
      path,
      _PendingLink(
        blockIndex: blockIndex,
        label: label.isEmpty
            ? '↗'
            : String.fromCharCodes(label.runes.take(200)),
        path: ref.path,
        fragment: ref.fragment,
        unavailable: ref.unavailable,
        presentationId: anchorIds[node],
      ),
    );
    return false;
  }

  _PendingNote _note(_LinkReference ref, int blockIndex) {
    String? text;
    var unavailable = ref.unavailable;
    if (ref.path case final targetPath?) {
      final targets = targetPath == path
          ? noteTargets
          : externalNotes(targetPath);
      final element = targets?[ref.fragment];
      if (targets == null) {
        unavailable = LocalLinkUnavailable.missingDocument;
      } else if (element == null) {
        unavailable = LocalLinkUnavailable.missingAnchor;
      } else {
        text = epubFootnote(element) ? epubFootnoteText(element) : null;
        if (text == null) unavailable = LocalLinkUnavailable.unsupported;
      }
    }
    String marker;
    do {
      if (++_noteNumber > 10000) zipLimit();
      marker = epubFootnoteMarker(_noteNumber);
    } while (authoredMarkers.contains(marker));
    book.noteChars += text?.length ?? 0;
    if (book.noteChars > 1024 * 1024) zipLimit();
    return (
      blockIndex: blockIndex,
      marker: marker,
      text: text,
      unavailable: unavailable,
    );
  }
}
