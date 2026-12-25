part of 'epub_parser.dart';

/// A document may appear more than once in the spine. Keep its unresolved
/// destinations until each occurrence has a chapter key. Never retain DOM here.
final class _DocumentLinks {
  final links = <_PendingLink>[];
  final notes = <_PendingNote>[];
}

typedef _PendingNote = ({
  int blockIndex,
  String marker,
  String? text,
  LocalLinkUnavailable? unavailable,
});

/// One HTML anchor can produce multiple source ranges across paragraphs.
/// Its presentation ID travels with each range; SVG hotspots use a region.
final class _PendingLink {
  const _PendingLink({
    required this.blockIndex,
    required this.label,
    required this.path,
    required this.fragment,
    required this.unavailable,
    this.presentationId,
    this.region,
    this.range,
  });

  final int blockIndex;
  final String label;
  final String? path;
  final String? fragment;
  final LocalLinkUnavailable? unavailable;
  final int? presentationId;
  final LocalLinkRegion? region;
  final ({int offset, int length})? range;

  _PendingLink inBlock(int index, {required int offset, required int length}) =>
      _PendingLink(
        blockIndex: index,
        label: label,
        path: path,
        fragment: fragment,
        unavailable: unavailable,
        presentationId: presentationId,
        region: region,
        range: (offset: offset, length: length),
      );
}

/// DOM scopes can span a flush; their ranges cannot. Text spans use UTF-16
/// offsets in the raw buffer, while inline image offsets already count runes.
final class _ParagraphBuffer {
  _ParagraphBuffer(this._recordStyle);
  final void Function(EpubRichStyle, int, int) _recordStyle;
  late final text = ProseTextBuffer(onWrite: _record);

  EpubRichStyle activeStyle = const EpubRichStyle();
  dom.Element? activeCell;
  dom.Element? activeFloat;
  int? activeLink;

  final cellSpans = <dom.Element, (int, int)>{};
  final floatSpans = <dom.Element, (int, int)>{};
  final pendingAnchors = <String, int>{};
  final linkSpans = <({int linkIndex, int start, int end})>[];
  final stackSpans = <({int start, int end, EpubInlineStackStyle style})>[];
  final inlineImages = <InlineImage>[];
  final rubyRanges = ProseRubyRanges();
  double explicitGapEm = 0;

  // Text, ruby and native styles have their own consuming take methods.
  // Active DOM scopes (for example, a link around two paragraphs) survive.
  void clearRanges() {
    cellSpans.clear();
    floatSpans.clear();
    pendingAnchors.clear();
    linkSpans.clear();
    stackSpans.clear();
    inlineImages.clear();
    explicitGapEm = 0;
  }

  void _record(int start, int end) {
    if (activeCell case final cell?) {
      cellSpans[cell] = (cellSpans[cell]?.$1 ?? start, end);
    }
    if (activeFloat case final node?) {
      floatSpans[node] = (floatSpans[node]?.$1 ?? start, end);
    }
    _recordStyle(activeStyle, start, end);
    final link = activeLink;
    if (link == null) return;
    if (linkSpans.isNotEmpty &&
        linkSpans.last.linkIndex == link &&
        linkSpans.last.end == start) {
      start = linkSpans.removeLast().start;
    }
    linkSpans.add((linkIndex: link, start: start, end: end));
  }
}
