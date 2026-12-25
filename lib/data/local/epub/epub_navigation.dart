part of 'epub_parser.dart';

// XML whitespace only: preserve intentional NBSP and ideographic spaces.
String _labelWhitespace(String value) => value
    .replaceAll(RegExp(r'[ \t\r\n]+'), ' ')
    .replaceAll(RegExp(r'^ | $'), '');

/// TOC targets may fall back to a chapter or a surviving child. Body links
/// use the same document index but never apply these navigation fallbacks.
final class _EpubNavigation {
  _EpubNavigation(this.index, this.diagnostics, this.countEntry);

  final _EpubDocumentIndex index;
  final EpubDiagnosticCollector diagnostics;
  final void Function() countEntry;
  final structural = <ChapterKey, EpubFrontMatter>{};
  var _entries = <LocalNavigationEntry>[];

  bool get isEmpty => _entries.isEmpty;

  void readGuide(XmlElement package, String opfPath) {
    final guide = packageChildren(package, 'guide').firstOrNull;
    if (guide == null) return;
    for (final reference in packageChildren(guide, 'reference')) {
      for (final type in (attr(reference, 'type') ?? '').split(
        RegExp(r'\s+'),
      )) {
        final matter = EpubFrontMatter.semantic(
          type,
          attr(reference, 'title') ?? '',
        );
        if (matter != null) {
          _frontMatterTarget(opfPath, attr(reference, 'href') ?? '', matter);
        }
      }
    }
  }

  void readNav(String path, dom.Document doc) {
    for (final landmarks
        in doc
            .querySelectorAll('nav')
            .where((e) => epubStructuralTypes(e).contains('landmarks'))) {
      for (final link in landmarks.querySelectorAll('a')) {
        for (final type in epubStructuralTypes(link)) {
          final matter = EpubFrontMatter.semantic(
            type,
            _labelWhitespace(_navigationLabel(link)),
          );
          if (matter != null) {
            _frontMatterTarget(path, link.attributes['href'] ?? '', matter);
          }
        }
      }
    }
    final toc = doc.querySelectorAll('nav').where(isToc).firstOrNull;
    final list = toc?.querySelector('ol');
    if (list != null) _entries = _nav(list, path, 0);
    if (isEmpty) {
      diagnostics.add(EpubDiagnosticCode.unusableNavigation);
    }
  }

  void readNcx(String path, XmlElement? ncxRoot) {
    if (ncxRoot != null &&
        ncxRoot.name.local == 'ncx' &&
        (ncxRoot.name.namespaceUri == null ||
            ncxRoot.name.namespaceUri ==
                'http://www.daisy.org/z3986/2005/ncx/')) {
      final map = packageChildren(ncxRoot, 'navMap').firstOrNull;
      if (map != null) _entries = _ncx(map, path, 0);
    }
    if (isEmpty) {
      diagnostics.add(EpubDiagnosticCode.unusableNavigation);
    }
  }

  List<LocalNavigationEntry> finish({
    required List<ChapterContent> chapters,
    required List<ChapterKey> readingOrder,
    required Map<ChapterKey, EpubFrontMatterDocument> frontMatter,
  }) {
    if (isEmpty) {
      diagnostics.add(EpubDiagnosticCode.syntheticNavigation);
      return [
        for (final c in chapters)
          LocalNavigationEntry(title: c.title, chapterKey: c.key),
      ];
    }
    // Landmarks on a source document also apply to its repeated occurrences.
    for (final chapter in chapters) {
      final first = index.byPath[index.paths[chapter.key]];
      final matter = structural[first?.key];
      if (matter != null) structural.putIfAbsent(chapter.key, () => matter);
    }
    return supplementEpubFrontMatter(
      chapters: chapters,
      navigation: _entries,
      readingOrder: readingOrder,
      documents: frontMatter,
      structural: structural,
      onAdd: countEntry,
    );
  }

  void _frontMatterTarget(String base, String href, EpubFrontMatter matter) {
    (String, String?)? ref;
    try {
      ref = href.isEmpty ? null : epubReference(base, href);
    } on LocalParseException catch (error) {
      if (error.problem != LocalParseProblem.invalid) rethrow;
      return;
    } on FormatException {
      return;
    }
    final target = index.lookup(ref?.$1, ref?.$2);
    if (target == null) return;
    // A landmark inside mixed chapter content is not a whole front-matter page.
    if (ref?.$2?.isNotEmpty == true &&
        target.blockKey != target.chapter.blocks.first.blockKey) {
      return;
    }
    structural.putIfAbsent(target.chapter.key, () => matter);
  }

  LocalNavigationEntry? _target(
    String base,
    String href,
    String title,
    List<LocalNavigationEntry> children,
  ) {
    countEntry();
    final ref = href.isEmpty ? null : epubReference(base, href);
    final target = index.lookup(ref?.$1, ref?.$2);
    if (target == null) {
      if (href.isNotEmpty) {
        diagnostics.add(EpubDiagnosticCode.missingNavigationTarget);
      }
      if (children.isEmpty) return null;
      return LocalNavigationEntry(
        title: title.trim().isEmpty ? children.first.title : title.trim(),
        chapterKey: children.first.chapterKey,
        blockKey: children.first.blockKey,
        children: children,
      );
    }
    if (ref?.$2?.isNotEmpty == true && target.blockKey == null) {
      diagnostics.add(EpubDiagnosticCode.missingFragment);
    }
    return LocalNavigationEntry(
      title: title.trim().isEmpty ? target.chapter.title : title.trim(),
      chapterKey: target.chapter.key,
      blockKey: target.blockKey,
      children: children,
    );
  }

  static String _navigationLabel(dom.Node node) {
    if (node is dom.Text) return node.data;
    if (node is dom.Element) {
      final accessible = node.attributes['aria-label'];
      if (accessible != null && _labelWhitespace(accessible).isNotEmpty) {
        return _labelWhitespace(accessible);
      }
      if (node.localName == 'img') return node.attributes['alt'] ?? '';
      if (node.localName == 'br') return ' ';
      if (node.localName == 'script' || node.localName == 'style') return '';
    }
    return node.nodes.map(_navigationLabel).join();
  }

  List<LocalNavigationEntry> _nav(dom.Element ol, String base, int depth) {
    if (depth > 32) zipLimit();
    final result = <LocalNavigationEntry>[];
    for (final li in ol.children.where((e) => e.localName == 'li')) {
      final a = li.children
          .where((e) => e.localName == 'a' || e.localName == 'span')
          .firstOrNull;
      final nested = li.children.where((e) => e.localName == 'ol').firstOrNull;
      final children = nested == null
          ? <LocalNavigationEntry>[]
          : _nav(nested, base, depth + 1);
      final entry = _target(
        base,
        a?.attributes['href'] ?? '',
        a == null ? '' : _labelWhitespace(_navigationLabel(a)),
        children,
      );
      if (entry != null) result.add(entry);
    }
    return result;
  }

  List<LocalNavigationEntry> _ncx(XmlElement node, String base, int depth) {
    if (depth > 32) zipLimit();
    final result = <LocalNavigationEntry>[];
    for (final point in packageChildren(node, 'navPoint')) {
      final label = packageChildren(point, 'navLabel').firstOrNull;
      final source = packageChildren(point, 'content').firstOrNull;
      final entry = _target(
        base,
        source == null ? '' : attr(source, 'src') ?? '',
        _labelWhitespace(label?.innerText ?? ''),
        _ncx(point, base, depth + 1),
      );
      if (entry != null) result.add(entry);
    }
    return result;
  }
}
