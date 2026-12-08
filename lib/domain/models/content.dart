import 'package:characters/characters.dart';

import '../content_identity.dart';
import 'identity.dart';
import 'table_row.dart';
export 'table_row.dart';
import 'value_model.dart';
import 'content_style.dart';
export 'content_style.dart';
import 'inline_ruby.dart';
export 'inline_ruby.dart';
import 'inline_stack.dart';
export 'inline_stack.dart';

enum ParagraphAlignment { start, center, end }

sealed class ContentBlock extends ValueModel {
  ContentBlock(
    int occurrence, {
    this.box,
    this.layout,
    this.hasAuthoredFontSize = false,
  }) : occurrence = nonNegative(occurrence, 'occurrence');
  final int occurrence;
  final BlockBox? box;

  /// Element-local geometry inside the one supported outer container.
  final BlockBox? layout;

  /// Effective size on the block itself, including inheritance; unrelated
  /// inline color or a child-only size never suppresses default heading size.
  final bool hasAuthoredFontSize;
  List<InlineTextStyle> get inlineStyles => const [];
  List<InlineImage> get inlineImages => const [];
  List<InlineRuby> get inlineRuby => const [];
  List<InlineStack> get inlineStacks => const [];
  Iterable<MediaRef> get mediaRefs sync* {
    if (this case ImageBlock(:final media)) yield media;
    if (this case AudioBlock(media: final media?)) yield media;
    for (final image in inlineImages) {
      yield image.media;
    }
    for (final background in [box?.backgroundImage, layout?.backgroundImage]) {
      if (background != null) yield background.media;
    }
    for (final style in inlineStyles) {
      for (final family in style.fonts) {
        yield* family.sources;
      }
    }
  }

  String get kind;
  List<Object?> get semanticFields;
  Map<String, Object?> get fieldsJson;
  ContentBlock withOccurrence(int occurrence);

  late final String semanticDigest = ContentIdentity.digest(
    kind,
    semanticFields,
  );
  late final String blockKey = ContentIdentity.digest('block', [
    kind,
    semanticFields,
    occurrence,
  ]);
  Map<String, Object?> toJson() => {
    'type': kind,
    ...fieldsJson,
    if (box != null) 'box': box!.toJson(),
    if (layout != null) 'layout': layout!.toJson(),
    if (hasAuthoredFontSize) 'hasAuthoredFontSize': true,
    'occurrence': occurrence,
    'blockKey': blockKey,
  };

  static ContentBlock fromJson(Map<String, dynamic> json) {
    final occurrence = json['occurrence'] as int;
    final box = json['box'] == null
        ? null
        : BlockBox.fromJson(json['box'] as Map<String, dynamic>);
    final layout = json['layout'] == null
        ? null
        : BlockBox.fromJson(json['layout'] as Map<String, dynamic>);
    final styles = (json['inlineStyles'] as List? ?? const []).map(
      (v) => InlineTextStyle.fromJson(v as Map<String, dynamic>),
    );
    final ContentBlock block = switch (json['type']) {
      'audio' => AudioBlock(
        media: json['media'] == null
            ? null
            : MediaRef.fromJson(json['media'] as Map<String, dynamic>),
        format: json['format'] == null
            ? null
            : AudioFormat.values.byName(json['format'] as String),
        unavailable: json['unavailable'] == null
            ? null
            : AudioUnavailable.values.byName(json['unavailable'] as String),
        label: json['label'] as String?,
        alignment: ParagraphAlignment.values.byName(
          json['alignment'] as String? ?? 'start',
        ),
        box: box,
        layout: layout,
        occurrence: occurrence,
      ),
      'paragraph' => ParagraphBlock(
        linkDecoration: json['linkDecoration'] == null
            ? null
            : LinkDecoration.fromJson(
                json['linkDecoration'] as Map<String, dynamic>,
              ),
        hasAuthoredFontSize: json['hasAuthoredFontSize'] as bool? ?? false,
        authoredGapEm: (json['authoredGapEm'] as num?)?.toDouble(),
        hangingIndentEm: (json['hangingIndentEm'] as num?)?.toDouble(),
        trailingLabelStart: json['trailingLabelStart'] as int?,
        tableRow: json['tableRow'] == null
            ? null
            : TableRowLayout.fromJson(
                Map<String, Object?>.from(json['tableRow'] as Map),
              ),
        inlineStyles: styles,
        inlineStacks: (json['inlineStacks'] as List? ?? const []).map(
          (v) => InlineStack.fromJson(v as Map<String, dynamic>),
        ),
        inlineRuby: (json['inlineRuby'] as List? ?? const []).map(
          (v) => InlineRuby.fromJson(v as Map<String, dynamic>),
        ),
        box: box,
        layout: layout,
        inlineImages: (json['inlineImages'] as List? ?? const []).map(
          (v) => InlineImage.fromJson(v as Map<String, dynamic>),
        ),
        text: json['text'] as String,
        authoredAlignment: json['authoredAlignment'] == null
            ? null
            : ParagraphAlignment.values.byName(
                json['authoredAlignment'] as String,
              ),
        authoredIndent: json['authoredIndent'] as int?,
        alignment: ParagraphAlignment.values.byName(
          json['alignment'] as String,
        ),
        leadingIndent: json['leadingIndent'] as int,
        occurrence: occurrence,
      ),
      'image' => ImageBlock(
        sizing: json['sizing'] == null
            ? null
            : ImageSizing.fromJson(json['sizing'] as Map<String, dynamic>),
        box: box,
        layout: layout,
        media: MediaRef.fromJson(json['media'] as Map<String, dynamic>),
        width: json['width'] as int?,
        height: json['height'] as int?,
        alt: json['alt'] as String?,
        caption: json['caption'] as String?,
        occurrence: occurrence,
      ),
      'heading' => HeadingBlock(
        hasAuthoredFontSize: json['hasAuthoredFontSize'] as bool? ?? false,
        inlineStyles: styles,
        inlineStacks: (json['inlineStacks'] as List? ?? const []).map(
          (v) => InlineStack.fromJson(v as Map<String, dynamic>),
        ),
        inlineRuby: (json['inlineRuby'] as List? ?? const []).map(
          (v) => InlineRuby.fromJson(v as Map<String, dynamic>),
        ),
        box: box,
        layout: layout,
        inlineImages: (json['inlineImages'] as List? ?? const []).map(
          (v) => InlineImage.fromJson(v as Map<String, dynamic>),
        ),
        text: json['text'] as String,
        level: json['level'] as int,
        authoredAlignment: json['authoredAlignment'] == null
            ? null
            : ParagraphAlignment.values.byName(
                json['authoredAlignment'] as String,
              ),
        alignment: json['alignment'] == null
            ? ParagraphAlignment.start
            : ParagraphAlignment.values.byName(json['alignment'] as String),
        occurrence: occurrence,
      ),
      'divider' => DividerBlock(
        occurrence: occurrence,
        box: box,
        layout: layout,
      ),
      _ => throw const FormatException('Unknown content block type'),
    };
    if (json['blockKey'] != block.blockKey) {
      throw const FormatException('Content block digest mismatch');
    }
    return block;
  }
}

/// A raster image at a U+FFFC code-point offset in a text block.
final class InlineImage extends ValueModel {
  InlineImage({
    required this.offset,
    required this.media,
    required this.widthEm,
    required this.heightEm,
    this.alt,
    this.maxWidth,
    this.maxHeight,
    this.stretch = false,
  }) {
    if (offset < 0 ||
        !widthEm.isFinite ||
        !heightEm.isFinite ||
        widthEm <= 0 ||
        widthEm > 8 ||
        heightEm <= 0 ||
        heightEm > 4) {
      throw ArgumentError('Invalid inline image');
    }
  }
  final int offset;
  final MediaRef media;
  final double widthEm, heightEm;
  final LayoutLength? maxWidth, maxHeight;
  final bool stretch;
  final String? alt;
  Map<String, Object?> toJson() => {
    'offset': offset,
    'media': media.toJson(),
    'widthEm': widthEm,
    'heightEm': heightEm,
    if (maxWidth != null) 'maxWidth': maxWidth!.toJson(),
    if (maxHeight != null) 'maxHeight': maxHeight!.toJson(),
    if (stretch) 'stretch': true,
    'alt': alt,
  };
  factory InlineImage.fromJson(Map<String, dynamic> json) => InlineImage(
    offset: json['offset'] as int,
    media: MediaRef.fromJson(json['media'] as Map<String, dynamic>),
    widthEm: (json['widthEm'] as num).toDouble(),
    heightEm: (json['heightEm'] as num).toDouble(),
    maxWidth: json['maxWidth'] == null
        ? null
        : LayoutLength.fromJson(json['maxWidth'] as Map<String, dynamic>),
    maxHeight: json['maxHeight'] == null
        ? null
        : LayoutLength.fromJson(json['maxHeight'] as Map<String, dynamic>),
    stretch: json['stretch'] as bool? ?? false,
    alt: json['alt'] as String?,
  );
  @override
  List<Object?> get values => [
    offset,
    media,
    widthEm,
    heightEm,
    alt,
    maxWidth,
    maxHeight,
    stretch,
  ];
}

void validateInlineImages(String text, List<InlineImage> images) {
  if (images.isEmpty) return;
  final runes = text.runes.toList();
  var previous = -1;
  for (final image in images) {
    if (image.offset <= previous ||
        image.offset >= runes.length ||
        runes[image.offset] != 0xfffc) {
      throw ArgumentError('Inline image must reference a unique placeholder');
    }
    previous = image.offset;
  }
}

final class ParagraphBlock extends ContentBlock {
  ParagraphBlock({
    required String text,
    Iterable<InlineImage> inlineImages = const [],
    Iterable<InlineRuby> inlineRuby = const [],
    Iterable<InlineStack> inlineStacks = const [],
    Iterable<InlineTextStyle> inlineStyles = const [],
    BlockBox? box,
    BlockBox? layout,
    bool hasAuthoredFontSize = false,
    this.authoredAlignment,
    this.alignment = ParagraphAlignment.start,
    this.authoredIndent,
    this.leadingIndent = 0,
    this.authoredGapEm,
    this.hangingIndentEm,
    this.trailingLabelStart,
    this.tableRow,
    this.linkDecoration,
    int occurrence = 0,
  }) : inlineStacks = List.unmodifiable(inlineStacks),
       inlineRuby = List.unmodifiable(inlineRuby),
       inlineStyles = List.unmodifiable(inlineStyles),
       inlineImages = List.unmodifiable(inlineImages),
       text = ContentIdentity.normalizeText(text),
       super(
         occurrence,
         layout: layout,
         box: box,
         hasAuthoredFontSize: hasAuthoredFontSize,
       ) {
    if (linkDecoration != null &&
        (this.text.isEmpty ||
            this.inlineImages.isNotEmpty ||
            this.inlineRuby.isNotEmpty ||
            this.inlineStacks.isNotEmpty ||
            tableRow != null ||
            hangingIndentEm != null ||
            trailingLabelStart != null)) {
      throw ArgumentError('Invalid decorated link paragraph');
    }
    if (authoredGapEm != null &&
        (!authoredGapEm!.isFinite ||
            authoredGapEm! <= 0 ||
            authoredGapEm! > 16 ||
            this.text.isNotEmpty)) {
      throw ArgumentError('Invalid authored gap');
    }
    if (hangingIndentEm != null &&
        (!hangingIndentEm!.isFinite ||
            hangingIndentEm! <= 0 ||
            hangingIndentEm! > 32 ||
            this.text.isEmpty)) {
      throw ArgumentError('Invalid hanging indent');
    }
    if (trailingLabelStart case final start?) {
      final runes = this.text.runes.toList();
      final boundaries = <int>{0};
      var end = 0;
      for (final cluster in this.text.characters) {
        end += cluster.runes.length;
        boundaries.add(end);
      }
      if (start <= 0 ||
          start >= runes.length ||
          runes.length - start > 64 ||
          !boundaries.contains(start) ||
          String.fromCharCodes(runes.skip(start)).trim().isEmpty ||
          runes.skip(start).any((r) => r == 10 || r == 0xfffc) ||
          this.inlineRuby.any((r) => r.end > start) ||
          this.inlineStacks.any((s) => s.end > start)) {
        throw ArgumentError('Invalid trailing label range');
      }
    }
    if (tableRow case final row?) {
      final boundaries = <int>{0};
      var offset = 0;
      for (final cluster in this.text.characters) {
        offset += cluster.runes.length;
        boundaries.add(offset);
      }
      if (row.rightStart >= offset ||
          !boundaries.contains(row.leftEnd) ||
          !boundaries.contains(row.rightStart) ||
          this.text.runes.take(row.leftEnd).any((r) => r == 10) ||
          String.fromCharCodes(
            this.text.runes.take(row.leftEnd),
          ).trim().isEmpty ||
          String.fromCharCodes(
            this.text.runes.skip(row.rightStart),
          ).trim().isEmpty ||
          hangingIndentEm != null ||
          trailingLabelStart != null ||
          authoredGapEm != null ||
          this.inlineImages.isNotEmpty ||
          this.inlineRuby.isNotEmpty ||
          this.inlineStacks.isNotEmpty) {
        throw ArgumentError('Invalid table row');
      }
    }
    validateInlineStacks(
      this.text,
      this.inlineStacks,
      this.inlineRuby.map((r) => (r.start, r.end)),
    );
    validateInlineRuby(this.text, this.inlineRuby);
    validateInlineStyles(this.text, this.inlineStyles);
    validateInlineImages(this.text, this.inlineImages);
    if (leadingIndent < 0 ||
        leadingIndent > 8 ||
        (authoredIndent ?? 0) < 0 ||
        (authoredIndent ?? 0) > 8) {
      throw ArgumentError('Indent must be 0..8 em');
    }
  }
  final String text;

  /// Relative height of explicit blank lines in an authored container.
  final double? authoredGapEm;

  /// LTR continuation inset; the first line remains at the ordinary origin.
  /// Layout metadata only, never a semantic indent or a persisted pixel value.
  final double? hangingIndentEm;

  /// Code point start of a short, right-aligned suffix ending at text.runes.length.
  final int? trailingLabelStart;
  final TableRowLayout? tableRow;
  final LinkDecoration? linkDecoration;
  @override
  final List<InlineImage> inlineImages;
  @override
  final List<InlineRuby> inlineRuby;
  @override
  final List<InlineStack> inlineStacks;
  @override
  final List<InlineTextStyle> inlineStyles;
  final ParagraphAlignment? authoredAlignment;
  ParagraphAlignment get effectiveAlignment => authoredAlignment ?? alignment;
  final ParagraphAlignment alignment;

  /// Semantic leading indent in em; presentation resolves actual pixels.
  final int? authoredIndent;
  final int leadingIndent;
  @override
  String get kind => 'paragraph';
  @override
  List<Object?> get semanticFields => [
    text,
    alignment.name,
    leadingIndent,
    if (inlineImages.isNotEmpty)
      inlineImages
          .map((i) => [i.offset, i.media.identityFields, i.alt])
          .toList(),
    if (inlineRuby.isNotEmpty)
      ['ruby', inlineRuby.map((r) => r.values).toList()],
  ];
  @override
  Map<String, Object?> get fieldsJson => {
    if (authoredIndent != null) 'authoredIndent': authoredIndent,
    if (authoredAlignment != null) 'authoredAlignment': authoredAlignment!.name,
    'text': text,
    if (inlineStacks.isNotEmpty)
      'inlineStacks': inlineStacks.map((s) => s.toJson()).toList(),
    if (inlineRuby.isNotEmpty)
      'inlineRuby': inlineRuby.map((r) => r.toJson()).toList(),
    if (authoredGapEm != null) 'authoredGapEm': authoredGapEm,
    if (hangingIndentEm != null) 'hangingIndentEm': hangingIndentEm,
    if (trailingLabelStart != null) 'trailingLabelStart': trailingLabelStart,
    if (tableRow != null) 'tableRow': tableRow!.toJson(),
    if (linkDecoration != null) 'linkDecoration': linkDecoration!.toJson(),
    if (inlineStyles.isNotEmpty)
      'inlineStyles': inlineStyles.map((s) => s.toJson()).toList(),
    if (inlineImages.isNotEmpty)
      'inlineImages': inlineImages.map((i) => i.toJson()).toList(),
    'alignment': alignment.name,
    'leadingIndent': leadingIndent,
  };
  @override
  ParagraphBlock withOccurrence(int occurrence) => ParagraphBlock(
    hasAuthoredFontSize: hasAuthoredFontSize,
    text: text,
    authoredGapEm: authoredGapEm,
    hangingIndentEm: hangingIndentEm,
    trailingLabelStart: trailingLabelStart,
    tableRow: tableRow,
    linkDecoration: linkDecoration,
    inlineImages: inlineImages,
    inlineRuby: inlineRuby,
    inlineStacks: inlineStacks,
    inlineStyles: inlineStyles,
    box: box,
    layout: layout,
    authoredAlignment: authoredAlignment,
    alignment: alignment,
    authoredIndent: authoredIndent,
    leadingIndent: leadingIndent,
    occurrence: occurrence,
  );
  @override
  List<Object?> get values => [
    ...semanticFields,
    authoredIndent,
    authoredAlignment,
    inlineStacks,
    inlineImages,
    inlineStyles,
    authoredGapEm,
    hangingIndentEm,
    trailingLabelStart,
    tableRow,
    linkDecoration,
    hasAuthoredFontSize,
    box,
    layout,
    occurrence,
  ];
}

enum AudioFormat { mp3, wav }

enum AudioUnavailable { missing, unsupported, external }

/// A user-triggered package-local audio control; never a remote URL or autoplay.
final class AudioBlock extends ContentBlock {
  AudioBlock({
    this.media,
    this.format,
    this.unavailable,
    this.alignment = ParagraphAlignment.start,
    String? label,
    BlockBox? box,
    BlockBox? layout,
    int occurrence = 0,
  }) : label = label == null ? null : ContentIdentity.normalizeText(label),
       super(occurrence, box: box, layout: layout) {
    if ((media != null && format != null && unavailable == null) ||
        (media == null && format == null && unavailable != null)) {
      return;
    }
    throw ArgumentError(
      'Audio must have a local resource or an unavailable reason',
    );
  }
  final MediaRef? media;
  final AudioFormat? format;
  final AudioUnavailable? unavailable;
  final ParagraphAlignment alignment;
  final String? label;
  @override
  String get kind => 'audio';
  @override
  List<Object?> get semanticFields => [
    media?.identityFields,
    format?.name,
    unavailable?.name,
    label,
  ];
  @override
  Map<String, Object?> get fieldsJson => {
    'media': media?.toJson(),
    'format': format?.name,
    'unavailable': unavailable?.name,
    'alignment': alignment.name,
    'label': label,
  };
  @override
  AudioBlock withOccurrence(int occurrence) => AudioBlock(
    media: media,
    format: format,
    unavailable: unavailable,
    alignment: alignment,
    label: label,
    box: box,
    layout: layout,
    occurrence: occurrence,
  );
  @override
  List<Object?> get values => [
    ...semanticFields,
    alignment,
    box,
    layout,
    occurrence,
  ];
}

enum ImageRole { flow, page }

/// EPUB layout evidence. Null on old manifests and non-EPUB sources preserves
/// their existing image policy. Width constraints remain in the local box.
final class ImageSizing extends ValueModel {
  ImageSizing({
    this.role = ImageRole.flow,
    this.viewportPage = false,
    this.height,
    this.maxHeight,
    this.alignment,
    this.fontScale = 1,
  }) {
    if (!fontScale.isFinite || fontScale < .25 || fontScale > 4) {
      throw ArgumentError('Invalid image font scale');
    }
  }
  final ImageRole role;

  /// The author sized a pure image wrapper to fill the reading viewport.
  final bool viewportPage;
  final LayoutLength? height, maxHeight;
  final ParagraphAlignment? alignment;
  final double fontScale;
  Map<String, Object?> toJson() => {
    'role': role.name,
    if (viewportPage) 'viewportPage': true,
    if (height != null) 'height': height!.toJson(),
    if (maxHeight != null) 'maxHeight': maxHeight!.toJson(),
    if (alignment != null) 'alignment': alignment!.name,
    'fontScale': fontScale,
  };
  factory ImageSizing.fromJson(Map<String, dynamic> j) => ImageSizing(
    role: ImageRole.values.byName(j['role'] as String),
    viewportPage: j['viewportPage'] == true,
    height: j['height'] == null
        ? null
        : LayoutLength.fromJson(j['height'] as Map<String, dynamic>),
    maxHeight: j['maxHeight'] == null
        ? null
        : LayoutLength.fromJson(j['maxHeight'] as Map<String, dynamic>),
    alignment: j['alignment'] == null
        ? null
        : ParagraphAlignment.values.byName(j['alignment'] as String),
    fontScale: (j['fontScale'] as num?)?.toDouble() ?? 1,
  );
  ImageSizing asPage() => ImageSizing(
    role: ImageRole.page,
    viewportPage: viewportPage,
    height: height,
    maxHeight: maxHeight,
    alignment: alignment,
    fontScale: fontScale,
  );
  @override
  List<Object?> get values => [
    role,
    viewportPage,
    height,
    maxHeight,
    alignment,
    fontScale,
  ];
}

final class ImageBlock extends ContentBlock {
  ImageBlock({
    required this.media,
    BlockBox? box,
    BlockBox? layout,
    this.width,
    this.height,
    this.sizing,
    String? alt,
    String? caption,
    int occurrence = 0,
  }) : alt = alt == null ? null : ContentIdentity.normalizeText(alt),
       caption = caption == null
           ? null
           : ContentIdentity.normalizeText(caption),
       super(occurrence, layout: layout, box: box) {
    if ((width != null && width! <= 0) || (height != null && height! <= 0)) {
      throw ArgumentError('Known image dimensions must be positive');
    }
  }
  final MediaRef media;
  final int? width;
  final int? height;
  final ImageSizing? sizing;
  final String? alt;
  final String? caption;
  @override
  String get kind => 'image';
  // Dimensions are discoverable layout metadata, not semantic identity.
  @override
  List<Object?> get semanticFields => [media.identityFields, alt, caption];
  @override
  Map<String, Object?> get fieldsJson => {
    'media': media.toJson(),
    'width': width,
    'height': height,
    if (sizing != null) 'sizing': sizing!.toJson(),
    'alt': alt,
    'caption': caption,
  };
  @override
  ImageBlock withOccurrence(int occurrence) => ImageBlock(
    media: media,
    box: box,
    layout: layout,
    width: width,
    height: height,
    sizing: sizing,
    alt: alt,
    caption: caption,
    occurrence: occurrence,
  );
  @override
  List<Object?> get values => [
    media,
    width,
    height,
    sizing,
    alt,
    caption,
    box,
    layout,
    occurrence,
  ];
}

final class HeadingBlock extends ContentBlock {
  HeadingBlock({
    required String text,
    Iterable<InlineImage> inlineImages = const [],
    Iterable<InlineRuby> inlineRuby = const [],
    Iterable<InlineStack> inlineStacks = const [],
    Iterable<InlineTextStyle> inlineStyles = const [],
    BlockBox? box,
    BlockBox? layout,
    bool hasAuthoredFontSize = false,
    this.level = 1,
    this.authoredAlignment,
    this.alignment = ParagraphAlignment.start,
    int occurrence = 0,
  }) : inlineStacks = List.unmodifiable(inlineStacks),
       inlineRuby = List.unmodifiable(inlineRuby),
       inlineStyles = List.unmodifiable(inlineStyles),
       inlineImages = List.unmodifiable(inlineImages),
       text = nonBlank(ContentIdentity.normalizeText(text), 'heading'),
       super(
         occurrence,
         layout: layout,
         box: box,
         hasAuthoredFontSize: hasAuthoredFontSize,
       ) {
    validateInlineStacks(
      this.text,
      this.inlineStacks,
      this.inlineRuby.map((r) => (r.start, r.end)),
    );
    validateInlineRuby(this.text, this.inlineRuby);
    validateInlineStyles(this.text, this.inlineStyles);
    validateInlineImages(this.text, this.inlineImages);
    if (level < 1 || level > 6) {
      throw ArgumentError('Heading level must be 1..6');
    }
  }
  final String text;
  @override
  final List<InlineImage> inlineImages;
  @override
  final List<InlineRuby> inlineRuby;
  @override
  final List<InlineStack> inlineStacks;
  @override
  final List<InlineTextStyle> inlineStyles;
  final int level;
  final ParagraphAlignment? authoredAlignment;
  ParagraphAlignment get effectiveAlignment => authoredAlignment ?? alignment;
  final ParagraphAlignment alignment;
  @override
  String get kind => 'heading';
  @override
  List<Object?> get semanticFields => [
    text,
    level,
    if (inlineImages.isNotEmpty)
      inlineImages
          .map((i) => [i.offset, i.media.identityFields, i.alt])
          .toList(),
    if (alignment != ParagraphAlignment.start) alignment.name,
    if (inlineRuby.isNotEmpty)
      ['ruby', inlineRuby.map((r) => r.values).toList()],
  ];
  @override
  Map<String, Object?> get fieldsJson => {
    if (authoredAlignment != null) 'authoredAlignment': authoredAlignment!.name,
    'text': text,
    if (inlineStacks.isNotEmpty)
      'inlineStacks': inlineStacks.map((s) => s.toJson()).toList(),
    if (inlineRuby.isNotEmpty)
      'inlineRuby': inlineRuby.map((r) => r.toJson()).toList(),
    if (inlineStyles.isNotEmpty)
      'inlineStyles': inlineStyles.map((s) => s.toJson()).toList(),
    if (inlineImages.isNotEmpty)
      'inlineImages': inlineImages.map((i) => i.toJson()).toList(),
    'level': level,
    if (alignment != ParagraphAlignment.start) 'alignment': alignment.name,
  };
  @override
  HeadingBlock withOccurrence(int occurrence) => HeadingBlock(
    hasAuthoredFontSize: hasAuthoredFontSize,
    text: text,
    inlineImages: inlineImages,
    inlineRuby: inlineRuby,
    inlineStacks: inlineStacks,
    inlineStyles: inlineStyles,
    box: box,
    layout: layout,
    level: level,
    authoredAlignment: authoredAlignment,
    alignment: alignment,
    occurrence: occurrence,
  );
  @override
  List<Object?> get values => [
    ...semanticFields,
    authoredAlignment,
    inlineStacks,
    inlineImages,
    inlineStyles,
    box,
    layout,
    hasAuthoredFontSize,
    occurrence,
  ];
}

final class DividerBlock extends ContentBlock {
  DividerBlock({int occurrence = 0, BlockBox? box, BlockBox? layout})
    : super(occurrence, layout: layout, box: box);
  @override
  String get kind => 'divider';
  @override
  List<Object?> get semanticFields => const [];
  @override
  Map<String, Object?> get fieldsJson => const {};
  @override
  DividerBlock withOccurrence(int occurrence) =>
      DividerBlock(occurrence: occurrence, box: box, layout: layout);
  @override
  List<Object?> get values => [box, layout, occurrence];
}

final class ChapterContent extends ValueModel {
  factory ChapterContent({
    required ChapterKey key,
    required String title,
    required Iterable<ContentBlock> blocks,
    bool lineSeparated = false,
    Iterable<int> pageBreakBefore = const [],
  }) {
    final occurrences = <String, int>{};
    final indexed = <ContentBlock>[];
    var readable = false;
    for (final block in blocks) {
      for (final media in block.mediaRefs) {
        if (media.sourceId != key.novelKey.sourceId) {
          throw ArgumentError('Body image belongs to another Source');
        }
      }
      if (block is ImageBlock || block is AudioBlock) {
        readable = true;
      } else if (block is ParagraphBlock && block.text.trim().isNotEmpty) {
        readable = true;
      }
      final digest = block.semanticDigest;
      final occurrence = occurrences[digest] ?? 0;
      occurrences[digest] = occurrence + 1;
      indexed.add(block.withOccurrence(occurrence));
    }
    if (!readable) throw ArgumentError('Chapter has no readable text or media');
    final boundaries = pageBreakBefore.toSet().toList()..sort();
    if (boundaries.any((i) => i <= 0 || i >= indexed.length)) {
      throw ArgumentError('Invalid page break boundary');
    }
    return ChapterContent._(
      key,
      nonBlank(ContentIdentity.normalizeText(title), 'title'),
      List.unmodifiable(indexed),
      lineSeparated,
      List.unmodifiable(boundaries),
    );
  }
  ChapterContent._(
    this.key,
    this.title,
    this.blocks,
    this.lineSeparated,
    this.pageBreakBefore, [
    this.previousRevision,
    this.ambiguousDigests = const {},
  ]);
  final ChapterKey key;
  final String title;
  final List<ContentBlock> blocks;

  /// Only the previous online revision can establish whether an occurrence
  /// key was reused after hiding or removing an identical paragraph.
  final String? previousRevision;
  final Set<String> ambiguousDigests;
  ChapterContent afterRefresh(ChapterContent? old) {
    if (old == null || old.key != key) return this;
    if (old.contentRevision == contentRevision) {
      return old.previousRevision == null
          ? this
          : _withRecovery(old.previousRevision!, old.ambiguousDigests);
    }
    // Keep cache-only migration hints bounded even in highly repetitive books.
    final duplicates = <String>{};
    for (final chapter in [old, this]) {
      for (final block in chapter.blocks) {
        if (block.occurrence == 0) continue;
        duplicates.add(block.semanticDigest);
        if (duplicates.length > 256) {
          return _withRecovery(old.contentRevision, {'*'});
        }
      }
    }
    // Even an empty set is evidence: both revisions were available.
    return _withRecovery(old.contentRevision, duplicates);
  }

  ChapterContent _withRecovery(String revision, Set<String> ambiguous) =>
      ChapterContent._(
        key,
        title,
        blocks,
        lineSeparated,
        pageBreakBefore,
        revision,
        Set.unmodifiable(ambiguous),
      );

  /// Each text block represents one source line. Its terminal newline is a
  /// structural separator, retained in source offsets but not painted as a row.
  /// Layout metadata only; content identity remains based on the original text.
  final bool lineSeparated;

  /// Forced pagination at these block indices, independent of source identity.
  final List<int> pageBreakBefore;
  late final String contentRevision = ContentIdentity.digest('chapter', [
    title,
    [for (final block in blocks) block.blockKey],
  ]);

  /// Domain representation only; timestamps/parser/cache codec versions belong
  /// to a future storage envelope, not to this normalized content identity.
  Map<String, Object?> toJson() => {
    if (previousRevision != null)
      'recovery': {
        'from': previousRevision,
        'ambiguous': ambiguousDigests.toList(),
      },
    'normalizationVersion': ContentIdentity.normalizationVersion,
    'key': key.toJson(),
    'title': title,
    'blocks': blocks.map((b) => b.toJson()).toList(),
    if (lineSeparated) 'lineSeparated': true,
    if (pageBreakBefore.isNotEmpty) 'pageBreakBefore': pageBreakBefore,
    'contentRevision': contentRevision,
  };

  factory ChapterContent.fromJson(Map<String, dynamic> json) {
    if (json['normalizationVersion'] != ContentIdentity.normalizationVersion) {
      throw const FormatException('Unsupported content normalization version');
    }
    final input = (json['blocks'] as List<dynamic>)
        .map((b) => ContentBlock.fromJson(b as Map<String, dynamic>))
        .toList();
    final content = ChapterContent(
      key: ChapterKey.fromJson(json['key'] as Map<String, dynamic>),
      title: json['title'] as String,
      blocks: input,
      lineSeparated: json['lineSeparated'] as bool? ?? false,
      pageBreakBefore:
          (json['pageBreakBefore'] as List?)?.cast<int>() ?? const [],
    );
    if (json['contentRevision'] != content.contentRevision ||
        List.generate(
          input.length,
          (i) => input[i] == content.blocks[i],
        ).contains(false)) {
      throw const FormatException('Chapter digest or occurrence mismatch');
    }
    final recovery = json['recovery'];
    if (recovery is Map<String, dynamic>) {
      return content._withRecovery(
        recovery['from'] as String,
        (recovery['ambiguous'] as List).cast<String>().toSet(),
      );
    }
    return content;
  }
  @override
  List<Object?> get values => [
    key,
    title,
    blocks,
    lineSeparated,
    pageBreakBefore,
    previousRevision,
    ambiguousDigests.toList(),
  ];
}
