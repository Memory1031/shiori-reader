part of 'epub_parser.dart';

typedef _RasterSize = ({int width, int height});
typedef _ResolvedImage = ({
  MediaRef media,
  _RasterSize? size,
  _RasterSize? displaySize,
});

/// The book resolves package paths, validates resources and owns byte limits.
/// This adapter only decides how a resolved resource occupies native prose.
final class _DocumentMedia {
  const _DocumentMedia({
    required this.native,
    required this.resolveImage,
    required this.resolveAudio,
    required this.svgAlignmentStylesSafe,
  });

  final NativeProseLayout native;
  final _ResolvedImage? Function(dom.Element) resolveImage;
  final (MediaRef?, AudioFormat?, AudioUnavailable?) Function(dom.Element)
  resolveAudio;
  final bool svgAlignmentStylesSafe;
  Map<dom.Element, Map<String, String>> get styles => native.styles;

  AudioBlock audioBlock(dom.Element node) {
    final (media, format, unavailable) = resolveAudio(node);
    final label = node.attributes['aria-label'] ?? node.attributes['title'];
    String? audioAlignment;
    for (
      dom.Element? owner = node;
      owner != null && audioAlignment == null;
      owner = owner.parent
    ) {
      audioAlignment = styles[owner]?['text-align'];
    }
    return AudioBlock(
      media: media,
      format: format,
      unavailable: unavailable,
      alignment: switch (audioAlignment) {
        'right' || 'end' => ParagraphAlignment.end,
        'center' => ParagraphAlignment.center,
        _ => ParagraphAlignment.start,
      },
      label: label == null ? null : String.fromCharCodes(label.runes.take(200)),
      box: native.box,
      layout: epubBlockBox(
        // Native controls occupy a reader line. An author's small
        // inline audio width must not shrink its alignment/tap target.
        {
          for (final e in (styles[node] ?? const <String, String>{}).entries)
            if (e.key != 'width' && e.key != 'max-width') e.key: e.value,
        },
        0,
        native.richStyles[node] ?? const EpubRichStyle(),
        allowEdges: true,
        edgesOnly: true,
      ),
    );
  }

  bool writeInlineImage(
    dom.Element node,
    _ResolvedImage image,
    _ParagraphBuffer paragraph,
  ) {
    if (node.localName != 'img' ||
        {'block', 'none', 'flex', 'grid'}.contains(styles[node]?['display'])) {
      return false;
    }
    double? em(String? value) {
      if (value == null || !RegExp(r'^\d*\.?\d+em$').hasMatch(value)) {
        return null;
      }
      return double.tryParse(value.substring(0, value.length - 2));
    }

    final size = image.size;
    final authoredHeight = em(styles[node]?['height']);
    final authoredWidth = em(styles[node]?['width']);
    bool inlineAxis(String? value, double? length) =>
        value == null || value == 'auto' || length != null;
    if (size != null &&
        inlineAxis(styles[node]?['height'], authoredHeight) &&
        inlineAxis(styles[node]?['width'], authoredWidth) &&
        (authoredHeight != null || authoredWidth != null)) {
      final h = authoredHeight ?? authoredWidth! * size.height / size.width;
      final w = authoredWidth ?? h * size.width / size.height;
      if (h > 0 && h <= 4 && w > 0 && w <= 8) {
        paragraph.text.write('\uFFFC');
        paragraph.inlineImages.add(
          InlineImage(
            offset: paragraph.text.rawText.runes.length - 1,
            media: image.media,
            widthEm: w,
            heightEm: h,
            maxWidth: epubLayoutLength(styles[node]?['max-width']),
            // Inline percentage heights have no definite containing height.
            maxHeight: epubLayoutLength(
              styles[node]?['max-height'],
              percentage: false,
            ),
            stretch: authoredHeight != null && authoredWidth != null,
            alt: node.attributes['alt'],
          ),
        );

        return true;
      }
    }
    return false;
  }

  ImageBlock imageBlock(dom.Element node, _ResolvedImage image) {
    final geometry = native.imageGeometry(
      node,
      fallbackAlignment: () => _svgAlignment(node, image),
    );
    return ImageBlock(
      sizing: geometry.sizing,
      box: native.box,
      layout: geometry.layout,
      media: image.media,
      alt: node.attributes['alt'],
      width: image.size?.width,
      height: image.size?.height,
    );
  }

  ParagraphAlignment? _svgAlignment(dom.Element node, _ResolvedImage image) =>
      epubSvgImageAlignment(
        node,
        styles,
        image.displaySize,
        stylesSafe: svgAlignmentStylesSafe,
      );

  bool singleImageContainer(dom.Element owner, bool visible) {
    if (owner.text.trim().isNotEmpty ||
        native.excluded(owner) ||
        !native.visibility(owner, visible)) {
      return false;
    }
    final ordinary =
        owner.querySelectorAll('img,picture').length -
        owner.querySelectorAll('picture img').length;
    final svgs = owner.querySelectorAll('svg');
    if (svgs.isEmpty) return ordinary == 1;
    if (ordinary != 0 || svgs.length != 1) return false;
    final svg = svgs.single;
    if (svg.children.length != 1 || svg.children.single.localName != 'image') {
      return false;
    }
    final raster = svg.children.single;
    if (native.excluded(svg) ||
        native.excluded(raster) ||
        !native.visibility(raster, native.visibility(svg, true))) {
      return false;
    }
    final image = resolveImage(raster);
    return image != null && _svgAlignment(raster, image) != null;
  }
}
