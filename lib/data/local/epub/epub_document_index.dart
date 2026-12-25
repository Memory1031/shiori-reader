part of 'epub_parser.dart';

/// One physical document may have several spine occurrences and fallback
/// aliases. Its anchors are independent of the occurrence used for a jump.
final class _EpubDocumentIndex {
  final paths = <ChapterKey, String>{};
  final byPath = <String, ChapterContent>{};
  final fragments = <String, Map<String, (String, int)>>{};
  final skipped = <String>{};
  final fixed = <ChapterKey>{};

  void register(
    String path,
    ChapterContent chapter,
    Map<String, (int, int)> anchors,
  ) {
    paths[chapter.key] = path;
    byPath[path] = chapter;
    fragments[path] = {
      for (final e in anchors.entries)
        if (e.value.$1 < chapter.blocks.length)
          e.key: (chapter.blocks[e.value.$1].blockKey, e.value.$2),
    };
  }

  void registerFixed(String path, ChapterContent chapter, dom.Element image) {
    fixed.add(chapter.key);
    if (byPath.containsKey(path)) {
      paths[chapter.key] = path;
      return;
    }
    // Discarded SVG hotspots cannot create native targets on a fixed page.
    final anchors = <String, (int, int)>{};
    for (dom.Element? e = image; e != null; e = e.parent) {
      if (e.id.isNotEmpty) anchors.putIfAbsent(e.id, () => (0, 0));
    }
    register(path, chapter, anchors);
  }

  void registerAlias(String? alias, String path) {
    final chapter = byPath[path];
    if (alias == null || chapter == null) return;
    byPath[alias] = chapter;
    fragments[alias] = fragments[path]!;
  }

  void updateFirst(ChapterContent chapter) {
    final path = paths[chapter.key]!;
    if (byPath[path]?.key == chapter.key) byPath[path] = chapter;
  }

  /// Only an in-document link follows the active occurrence. TOC entries,
  /// landmarks and cross-document links always refer to the first one.
  /// Callers decide how to handle a known chapter with an absent fragment.
  ({ChapterContent chapter, String? blockKey, int? offset})? lookup(
    String? path,
    String? fragment, {
    ChapterContent? source,
  }) {
    if (path == null) return null;
    final chapter = source != null && paths[source.key] == path
        ? source
        : byPath[path];
    if (chapter == null) return null;
    final anchor = fragments[path]?[fragment];
    return (chapter: chapter, blockKey: anchor?.$1, offset: anchor?.$2);
  }
}
