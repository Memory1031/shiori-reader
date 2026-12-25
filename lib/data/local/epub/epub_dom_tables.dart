part of 'epub_parser.dart';

/// Row recognition precedes traversal, but a group is only safe to publish
/// once all of its normalized ranges have survived paragraph construction.
final class _DocumentTables {
  _DocumentTables(NativeProseLayout native) {
    final doc = native.doc,
        styles = native.styles,
        richStyles = native.richStyles;
    rows = epubTableRows(doc, styles, richStyles);
    contentsRows = epubContentsRows(
      doc,
      styles,
      rows.values.fold(
        0,
        (n, row) => row.layout.group >= n ? row.layout.group + 1 : n,
      ),
    );
    rows.addAll(contentsRows);
    contentsCells = {
      for (final row in contentsRows.values) ...[row.left, row.right],
    };
    decorations = epubDecorationTables(doc, styles, richStyles);
  }

  late final Map<dom.Element, EpubTableRow> rows;
  late final Map<dom.Element, EpubTableRow> contentsRows;
  late final Set<dom.Element> contentsCells;
  late final Map<dom.Element, EpubDecorationTable> decorations;
  final pending = <int, TableRowLayout>{};

  bool isBreakBlock(dom.Element node) =>
      NativeProseLayout.containers.contains(node.localName) ||
      NativeProseLayout.paragraphs.contains(node.localName) &&
          !contentsCells.contains(node) ||
      contentsRows.containsKey(node);

  void enterCell(dom.Element node, _ParagraphBuffer paragraph) {
    if (contentsRows[node.parent]?.right == node &&
        contentsCells.contains(node)) {
      paragraph.text.write(' ');
    }
    if (node.localName == 'td' || contentsCells.contains(node)) {
      paragraph.activeCell = node;
    }
  }

  void publish(List<ContentBlock> blocks) {
    // Source normalization may reveal unsupported empty/range combinations.
    // Publish geometry atomically per group, only after every row validates.
    final expectedRows = <int, int>{};
    for (final row in rows.values) {
      expectedRows.update(row.layout.group, (n) => n + 1, ifAbsent: () => 1);
    }
    final groupedLayouts = <int, Map<int, TableRowLayout>>{};
    for (final entry in pending.entries) {
      (groupedLayouts[entry.value.group] ??= {})[entry.key] = entry.value;
    }
    for (final group in groupedLayouts.entries) {
      final entries = group.value.entries;
      if (entries.length != expectedRows[group.key]) continue;
      final converted = <int, ParagraphBlock>{};
      try {
        for (final entry in entries) {
          final b = blocks[entry.key] as ParagraphBlock;
          converted[entry.key] = ParagraphBlock(
            hasAuthoredFontSize: b.hasAuthoredFontSize,
            text: b.text,
            alignment: b.alignment,
            leadingIndent: b.leadingIndent,
            inlineStyles: b.inlineStyles,
            inlineImages: b.inlineImages,
            inlineRuby: b.inlineRuby,
            inlineStacks: b.inlineStacks,
            authoredGapEm: b.authoredGapEm,
            hangingIndentEm: b.hangingIndentEm,
            trailingLabelStart: b.trailingLabelStart,
            box: b.box,
            layout: b.layout,
            tableRow: entry.value,
            linkDecoration: b.linkDecoration,
          );
        }
      } on ArgumentError {
        continue;
      }
      for (final entry in converted.entries) {
        blocks[entry.key] = entry.value;
      }
    }
  }
}
