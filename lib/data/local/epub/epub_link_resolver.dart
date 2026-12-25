part of 'epub_parser.dart';

/// The import worker may discover additional SVG targets after native parsing.
/// Always resolve from the current index, in source occurrence order.
List<LocalContentLink> _resolveContentLinks({
  required Iterable<ChapterContent> sources,
  required _EpubDocumentIndex index,
  required Map<String, _DocumentLinks> collected,
  required Set<String> manifestText,
  required EpubDiagnosticCollector diagnostics,
}) {
  final links = <LocalContentLink>[];
  for (final source in sources) {
    if (index.fixed.contains(source.key)) continue;
    final pending = collected[index.paths[source.key]!];
    if (pending == null) continue;
    for (final note in pending.notes) {
      if (note.blockIndex >= source.blocks.length) continue;
      final sourceBlock = source.blocks[note.blockIndex];
      final text = switch (sourceBlock) {
        ParagraphBlock(:final text) || HeadingBlock(:final text) => text,
        _ => '',
      };
      final offset = text.indexOf(note.marker);
      if (offset < 0) continue;
      links.add(
        LocalContentLink(
          source: source.key,
          sourceBlockKey: sourceBlock.blockKey,
          label: note.marker,
          sourceOffset: text.substring(0, offset).runes.length,
          footnoteText: note.text,
          target: note.unavailable == null ? source.key : null,
          unavailable: note.unavailable,
        ),
      );
      if (links.length > 10000) zipLimit();
    }

    for (final raw in pending.links) {
      if (raw.blockIndex >= source.blocks.length) continue;
      final target = index.lookup(raw.path, raw.fragment, source: source);
      var unavailable = raw.unavailable;
      if (unavailable == null) {
        if (target == null) {
          unavailable = manifestText.contains(raw.path)
              ? LocalLinkUnavailable.missingDocument
              : LocalLinkUnavailable.unsupported;
        } else if (raw.fragment?.isNotEmpty == true &&
            target.blockKey == null) {
          unavailable = LocalLinkUnavailable.missingAnchor;
        }
      }
      if (unavailable != null) {
        diagnostics.add(EpubDiagnosticCode.unusableLinkTarget);
      }
      links.add(
        LocalContentLink(
          source: source.key,
          sourceBlockKey: source.blocks[raw.blockIndex].blockKey,
          label: raw.label,
          region: raw.region,
          presentationId: raw.presentationId,
          sourceOffset: raw.range?.offset,
          sourceLength: raw.range?.length,
          target: unavailable == null ? target?.chapter.key : null,
          targetBlockKey: unavailable == null ? target?.blockKey : null,
          targetOffset: unavailable == null ? target?.offset : null,
          unavailable: unavailable,
        ),
      );
      if (links.length > 10000) zipLimit();
    }
  }
  return links;
}
