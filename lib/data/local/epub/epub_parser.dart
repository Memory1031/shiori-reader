import 'epub_inline_stack.dart';
import 'epub_paragraph_layout.dart';
import 'epub_table_layout.dart';
import 'epub_decoration_table.dart';
import '../../html/prose_semantics.dart';
import '../../html/prose_ruby.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:xml/xml.dart';
import '../../../domain/contracts/local_book_decoder.dart';
import '../../../domain/contracts/local_books.dart';
import '../../../domain/contracts/local_content_links.dart';
import '../../../domain/models/models.dart';
import '../txt/txt_decoder.dart';
import '../txt/txt_parser.dart' show filenameTitle;
import 'epub_zip.dart';
import '../../html/native_prose_layout.dart';
import 'epub_image_dimensions.dart';
import 'epub_audio.dart';
import 'epub_presentation.dart';
import 'epub_svg_presentation.dart';
import 'epub_text_styles.dart';
import 'epub_stylesheet_decoder.dart';
import 'epub_rich_styles.dart';
import 'epub_image_candidates.dart';
import 'epub_diagnostics.dart';
import 'epub_footnotes.dart';
import 'epub_fixed_image.dart';
import 'epub_svg_image_alignment.dart';
import 'epub_trace.dart';
import 'epub_native_assets.dart';
import 'epub_front_matter.dart';

part 'epub_parse_state.dart';
part 'epub_paragraph_builder.dart';
part 'epub_dom_walker.dart';
part 'epub_dom_media.dart';
part 'epub_dom_tables.dart';

final class ParsedEpub {
  ParsedEpub(this.content, this.media, this.diagnostics);
  final EpubDiagnostics diagnostics;
  final LocalBookContent content;
  final Map<String, Uint8List> media;
}

/// Only package-local references are returned. External resources are never
/// resolved or fetched. Percent decoding happens once, before containment.
(String, String?)? epubReference(String base, String reference) {
  final uri = Uri.tryParse(
    reference.replaceAll(RegExp(r'^[ \t\r\n\f]+|[ \t\r\n\f]+$'), ''),
  );
  if (uri == null || uri.hasScheme || uri.hasAuthority) {
    return null;
  }
  final raw = Uri.decodeComponent(uri.path);
  if (raw.startsWith('/') ||
      raw.contains('\\') ||
      raw.contains('\x00') ||
      raw.split('/').first.contains(':')) {
    invalidZip();
  }
  final parts = raw.isEmpty
      ? base.split('/')
      : [...base.split('/')..removeLast(), ...raw.split('/')];
  final normalized = <String>[];
  for (final part in parts) {
    if (part == '.' || part.isEmpty) continue;
    if (part == '..') {
      if (normalized.isEmpty) invalidZip();
      normalized.removeLast();
    } else {
      normalized.add(part);
    }
  }
  if (normalized.isEmpty) invalidZip();
  if (normalized.first.contains(':')) invalidZip();
  return (
    normalized.join('/'),
    uri.hasFragment ? Uri.decodeComponent(uri.fragment) : null,
  );
}

/// Optional styles may be malformed; never reinterpret an escaping path as
/// package-local. Structural and content references still use epubReference.
String? optionalEpubStyleReference(String base, String reference) {
  try {
    return epubReference(base, reference)?.$1;
  } on LocalParseException catch (error) {
    if (error.problem != LocalParseProblem.invalid) rethrow;
    return null;
  } on FormatException {
    // Invalid percent encoding is also an unusable optional reference.
    return null;
  }
}

Iterable<XmlElement> elements(XmlNode node, String name) =>
    node.descendants.whereType<XmlElement>().where((e) => e.name.local == name);
String? attr(XmlElement e, String name) {
  for (final a in e.attributes) {
    if (a.name.local == name && a.name.prefix == null) return a.value;
  }
  return null;
}

Iterable<XmlElement> packageChildren(XmlElement node, String name) =>
    node.childElements.where(
      (e) =>
          e.name.local == name && e.name.namespaceUri == node.name.namespaceUri,
    );

bool isToc(dom.Element node) {
  for (final entry in node.attributes.entries) {
    final name = entry.key.toString();
    final parts = name.split(':');
    if (parts.length != 2 || parts.last != 'type') continue;
    String? namespace;
    for (
      dom.Element? ancestor = node;
      ancestor != null;
      ancestor = ancestor.parent
    ) {
      namespace = ancestor.attributes['xmlns:${parts.first}'];
      if (namespace != null) break;
    }
    if ((namespace == 'http://www.idpf.org/2007/ops' ||
            namespace == null && parts.first == 'epub') &&
        entry.value.split(RegExp(r'\s+')).contains('toc')) {
      return true;
    }
  }
  return (node.attributes['type'] ?? '').split(RegExp(r'\s+')).contains('toc');
}

class EpubParser {
  EpubParser(
    this.bytes,
    this.book,
    this.filename, {
    this.includePresentations = false,
    this.trace,
  });
  final EpubTraceCollector? trace;
  final bool includePresentations;
  final Uint8List bytes;
  final NovelKey book;
  final String filename;
  late final zip = EpubZip(bytes);
  final _diagnostics = EpubDiagnosticCollector();
  final media = <String, Uint8List>{};
  final mediaByPath = <String, MediaRef>{};
  final imageSizes = <MediaRef, ({int width, int height})?>{};
  final imageDisplaySizes = <MediaRef, ({int width, int height})?>{};
  final items = <String, _Item>{};
  final chapters = <ChapterContent>[];
  final auxiliary = <ChapterContent>[];
  final primary = <ChapterKey>[];
  final _fixedChapters = <ChapterKey>{};
  final chapterPaths = <ChapterKey, String>{};
  final requestedPaths = <String>[];
  final _linksByPath = <String, _DocumentLinks>{};
  var linkCount = 0;
  final _noteDocuments = <String, Map<String, dom.Element>?>{};
  var _noteChars = 0;
  final presentations = <String, String>{};
  final _presentationInputs = <String, dom.Document>{};
  final _auxiliaryAttempted = <String>{};
  int _auxiliaryAttempts = 0;
  bool _retainPresentationInputs = false, _renderingForImport = false;
  bool get hasPresentationInputs => _presentationInputs.isNotEmpty;
  final byPath = <String, ChapterContent>{};
  final _frontMatter = <ChapterKey, EpubFrontMatterDocument>{};
  String _publicationTitle = '';
  List<String> _publicationAuthors = const [];
  final skippedEmptyPaths = <String>{};
  final fragments = <String, Map<String, (String, int)>>{};
  int mediaSize = 0, textSize = 0;
  int _fontBytes = 0;
  final _fontRefs = <String, MediaRef?>{};
  final _obfuscatedFonts = <String>{};

  MediaRef? font(String path) => _fontRefs.putIfAbsent(path, () {
    final entry = zip.entries[path];
    if (entry == null ||
        entry.size > 8 * 1024 * 1024 ||
        _fontRefs.length >= 64 ||
        _obfuscatedFonts.contains(path)) {
      return null;
    }
    final b = zip.read(path, limit: 8 * 1024 * 1024);
    if (!epubNativeFontBytes(b) || _fontBytes + b.length > 32 * 1024 * 1024) {
      return null;
    }
    _fontBytes += b.length;
    final hash = sha256.convert(b).toString();
    if (!media.containsKey(hash)) {
      mediaSize += b.length;
      if (mediaSize > 128 * 1024 * 1024) zipLimit();
      media[hash] = b;
    }
    return MediaRef(sourceId: book.sourceId, mediaId: '${book.novelId}/$hash');
  });

  String text(String path, {int limit = 4 * 1024 * 1024, bool css = false}) {
    final b = zip.read(path, limit: limit);
    if (css) return decodeEpubStylesheet(b);
    final encoding = txtBom(b) ?? TxtEncoding.utf8;
    return decodeTxt(b, encoding);
  }

  XmlDocument xml(String path) {
    final input = text(path);
    // XML parser never receives DTD/entity declarations; no external resolver.
    if (RegExp(
      r'<!\s*ENTITY|<!\s*DOCTYPE[^>]*\[',
      caseSensitive: false,
    ).hasMatch(input)) {
      invalidZip();
    }
    final document = XmlDocument.parse(
      input.replaceAll(RegExp(r'<!DOCTYPE[^>]*>', caseSensitive: false), ''),
    );
    var count = 0;
    final stack = <(XmlNode, int)>[(document, 0)];
    while (stack.isNotEmpty) {
      final (node, depth) = stack.removeLast();
      if (++count > 100000 || depth > 128) zipLimit();
      stack.addAll(node.children.map((child) => (child, depth + 1)));
    }
    return document;
  }

  String requiredPath(String base, String href) =>
      epubReference(base, href)?.$1 ?? (invalidZip());

  MediaRef? image(String path) {
    if (mediaByPath.containsKey(path)) return mediaByPath[path];
    if (!zip.entries.containsKey(path)) {
      _diagnostics.add(EpubDiagnosticCode.missingImage);
      trace?.record('image.resource', path, reason: 'missing_package_resource');
      return null;
    }
    final b = zip.read(path);
    // Native raster decoder supports these formats; SVG is deliberately not
    // passed to a browser, and a missing/unsupported image stays a local gap.
    if (epubRasterMime(b) == null) {
      _diagnostics.add(EpubDiagnosticCode.unsupportedImage);
      trace?.record('image.resource', path, reason: 'unsupported_signature');
      return null;
    }
    final hash = sha256.convert(b).toString();
    if (!media.containsKey(hash)) {
      mediaSize += b.length;
      if (mediaSize > 128 * 1024 * 1024) zipLimit();
      media[hash] = b;
    }
    final ref = mediaByPath[path] = MediaRef(
      sourceId: book.sourceId,
      mediaId: '${book.novelId}/$hash',
    );
    imageSizes.putIfAbsent(ref, () => epubImageDimensions(b));
    imageDisplaySizes.putIfAbsent(ref, () => epubDisplayImageDimensions(b));
    return ref;
  }

  (MediaRef?, AudioFormat?, AudioUnavailable?) audio(
    String base,
    dom.Element node,
  ) {
    var reason = AudioUnavailable.missing;
    final candidates = node.attributes['src']?.trim().isNotEmpty == true
        ? [node.attributes['src']!]
        : node.children
              .where((e) => e.localName == 'source')
              .map((e) => e.attributes['src'] ?? '')
              .where((s) => s.trim().isNotEmpty);
    for (final candidate in candidates.take(128)) {
      (String, String?)? ref;
      try {
        ref = epubReference(base, candidate);
      } on LocalParseException catch (error) {
        if (error.problem != LocalParseProblem.invalid) rethrow;
        reason = AudioUnavailable.unsupported;
        continue;
      } on FormatException {
        reason = AudioUnavailable.unsupported;
        continue;
      }
      if (ref == null) {
        reason = AudioUnavailable.external;
        continue;
      }
      if (ref.$2 != null) {
        reason = AudioUnavailable.unsupported;
        continue;
      }
      if (!zip.entries.containsKey(ref.$1)) {
        reason = AudioUnavailable.missing;
        continue;
      }
      final declared = items.values
          .where((i) => i.path == ref!.$1)
          .firstOrNull
          ?.type;
      if (!{
        'audio/mpeg',
        'audio/wav',
        'audio/x-wav',
        'audio/wave',
      }.contains(declared)) {
        reason = AudioUnavailable.unsupported;
        continue;
      }
      final bytes = zip.read(ref.$1);
      final format = epubAudioFormat(bytes);
      if (format == null ||
          (format == AudioFormat.mp3) != (declared == 'audio/mpeg')) {
        reason = AudioUnavailable.unsupported;
        continue;
      }
      final hash = sha256.convert(bytes).toString();
      if (!media.containsKey(hash)) {
        mediaSize += bytes.length;
        if (mediaSize > 128 * 1024 * 1024) zipLimit();
        media[hash] = bytes;
      }
      return (
        MediaRef(sourceId: book.sourceId, mediaId: '${book.novelId}/$hash'),
        format,
        null,
      );
    }
    return (null, null, reason);
  }

  ParsedEpub parse({bool retainPresentationInputs = false}) {
    _retainPresentationInputs = retainPresentationInputs;
    if (utf8.decode(zip.read('mimetype', limit: 100)).trim() !=
        'application/epub+zip') {
      invalidZip();
    }
    // Some otherwise readable packages compress mimetype or add a newline.
    // EpubZip still verifies compression, declared length and CRC.
    if (zip.entries.containsKey('META-INF/encryption.xml')) {
      // Accepted font obfuscation remains readable through system fallback.
      final encryption = xml('META-INF/encryption.xml');
      for (final encrypted in elements(encryption, 'EncryptedData')) {
        final methods = elements(encrypted, 'EncryptionMethod');
        final refs = elements(encrypted, 'CipherReference');
        if (methods.length != 1 ||
            refs.length != 1 ||
            !{
              'http://www.idpf.org/2008/embedding',
              'http://ns.adobe.com/pdf/enc#RC',
            }.contains(attr(methods.single, 'Algorithm')) ||
            !RegExp(
              r'\.(?:otf|ttf|woff2?)$',
              caseSensitive: false,
            ).hasMatch(attr(refs.single, 'URI') ?? '')) {
          throw const LocalParseException(LocalParseProblem.drm);
        }
        final path = optionalEpubStyleReference(
          'encryption.xml',
          attr(refs.single, 'URI')!,
        );
        if (path != null) _obfuscatedFonts.add(path);
      }
    }
    final container = xml('META-INF/container.xml');
    final root = container.rootElement;
    if (root.name.local != 'container' ||
        root.name.namespaceUri != null &&
            root.name.namespaceUri !=
                'urn:oasis:names:tc:opendocument:xmlns:container') {
      invalidZip();
    }
    final roots = packageChildren(root, 'rootfiles')
        .expand((node) => packageChildren(node, 'rootfile'))
        .where((e) => attr(e, 'media-type') == 'application/oebps-package+xml');
    if (roots.isEmpty) invalidZip();
    final opfPath = requiredPath('', attr(roots.first, 'full-path') ?? '');
    final opf = xml(opfPath);
    if (opf.rootElement.name.local != 'package' ||
        opf.rootElement.name.namespaceUri != null &&
            opf.rootElement.name.namespaceUri !=
                'http://www.idpf.org/2007/opf') {
      invalidZip();
    }
    final package = opf.rootElement;
    final manifests = packageChildren(package, 'manifest').toList();
    final spines = packageChildren(package, 'spine').toList();
    final metadataNodes = packageChildren(package, 'metadata').toList();
    if (manifests.length != 1 ||
        spines.length != 1 ||
        metadataNodes.length > 1) {
      invalidZip();
    }
    final metadata = metadataNodes.firstOrNull;
    Iterable<XmlElement> metadataElements(String name) =>
        metadata?.childElements.where(
          (e) =>
              e.name.local == name &&
              (e.name.namespaceUri ==
                      (name == 'meta'
                          ? package.name.namespaceUri
                          : 'http://purl.org/dc/elements/1.1/') ||
                  e.name.namespaceUri == null),
        ) ??
        const <XmlElement>[];
    _publicationTitle = metadataElements('title').firstOrNull?.innerText ?? '';
    _publicationAuthors = metadataElements(
      'creator',
    ).map((e) => e.innerText).toList();
    for (final meta in metadataElements('meta')) {
      if (attr(meta, 'property') == 'rendition:layout' &&
              meta.innerText.trim() == 'pre-paginated' ||
          attr(meta, 'name') == 'fixed-layout' &&
              attr(meta, 'content') == 'true') {
        throw const LocalParseException(LocalParseProblem.fixedLayout);
      }
    }
    for (final e in packageChildren(manifests.single, 'item')) {
      final id = attr(e, 'id'), href = attr(e, 'href');
      if (id == null ||
          id.trim().isEmpty ||
          href == null ||
          href.trim().isEmpty ||
          items.containsKey(id)) {
        invalidZip();
      }
      final path = epubReference(opfPath, href)?.$1;
      items[id] = _Item(
        path,
        attr(e, 'media-type') ?? '',
        (attr(e, 'properties') ?? '').split(RegExp(r'\s+')).toSet(),
        attr(e, 'fallback'),
      );
    }
    final spine = spines.single;
    final occurrences = <String, int>{};
    var spineCount = 0;
    var repeatedBlocks = 0;
    final epub3 = attr(package, 'version') == '3.0';

    for (final ref in packageChildren(spine, 'itemref')) {
      final fixed = (attr(ref, 'properties') ?? '')
          .split(RegExp(r'\s+'))
          .contains('rendition:layout-pre-paginated');
      final chain = <_Item>{};
      var item = items[attr(ref, 'idref')];
      while (item != null &&
          !{'application/xhtml+xml', 'text/html'}.contains(item.type)) {
        if (chain.contains(item)) invalidZip();
        chain.add(item);
        item = items[item.fallback];
      }
      if (item == null ||
          item.path == null ||
          !{'application/xhtml+xml', 'text/html'}.contains(item.type)) {
        invalidZip();
      }
      final path = item.path!;
      final occurrence = occurrences.update(
        path,
        (n) => n + 1,
        ifAbsent: () => 0,
      );
      if (++spineCount > 10000) zipLimit();
      if (occurrence > 0 && !epub3) invalidZip();
      if (chain.isNotEmpty) _diagnostics.add(EpubDiagnosticCode.spineFallback);
      trace?.record(
        'document.spine',
        path,
        reason: fixed ? 'fixed_image' : 'native',
        data: {
          'linear': attr(ref, 'linear') != 'no',
          'occurrence': occurrence,
          'fallback': chain.isNotEmpty,
        },
      );
      if (fixed) {
        _fixedImageChapter(path, occurrence);
      } else if (occurrence == 0) {
        _chapter(path);
      } else if (byPath[path] case final original?) {
        repeatedBlocks += original.blocks.length;
        if (repeatedBlocks > 100000) zipLimit();
        final key = LocalBookIdentity.epubOccurrence(book, path, occurrence);
        chapterPaths[key] = path;
        if (_frontMatter[original.key] case final info?) {
          _frontMatter[key] = info;
        }
        chapters.add(
          ChapterContent(
            key: key,
            title: original.title,
            blocks: original.blocks,
            pageBreakBefore: original.pageBreakBefore,
          ),
        );
        if (presentations[original.key.chapterId] case final html?) {
          presentations[key.chapterId] = html;
        }
      }
      final current = LocalBookIdentity.epubOccurrence(book, path, occurrence);
      if (chapterPaths.containsKey(current) && attr(ref, 'linear') != 'no') {
        primary.add(current);
      }
      for (final alias in chain) {
        if (alias.path != null && byPath[item.path] != null) {
          byPath[alias.path!] = byPath[item.path]!;
          fragments[alias.path!] = fragments[item.path]!;
        }
      }
    }
    if (chapters.isEmpty) invalidZip();
    _parseAuxiliary();
    final links = _resolveLinks();
    final navItem = items.values
        .where((e) => e.properties.contains('nav'))
        .firstOrNull;
    var navigation = <LocalNavigationEntry>[];
    final structural = <ChapterKey, EpubFrontMatter>{};
    final guide = packageChildren(package, 'guide').firstOrNull;
    if (guide != null) {
      for (final reference in packageChildren(guide, 'reference')) {
        for (final type in (attr(reference, 'type') ?? '').split(
          RegExp(r'\s+'),
        )) {
          final matter = EpubFrontMatter.semantic(
            type,
            attr(reference, 'title') ?? '',
          );
          if (matter != null) {
            _frontMatterTarget(
              opfPath,
              attr(reference, 'href') ?? '',
              matter,
              structural,
            );
          }
        }
      }
    }
    if (navItem?.path case final path? when zip.entries.containsKey(path)) {
      final doc = _html(path);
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
              _frontMatterTarget(
                path,
                link.attributes['href'] ?? '',
                matter,
                structural,
              );
            }
          }
        }
      }
      final toc = doc.querySelectorAll('nav').where(isToc).firstOrNull;
      final list = toc?.querySelector('ol');
      if (list != null) navigation = _nav(list, path, 0);
      if (navigation.isEmpty) {
        _diagnostics.add(EpubDiagnosticCode.unusableNavigation);
      }
    } else if (navItem != null) {
      _diagnostics.add(EpubDiagnosticCode.missingNavigation);
    }
    if (navigation.isEmpty) {
      final ncx =
          items[attr(spine, 'toc')] ??
          items.values
              .where((e) => e.type == 'application/x-dtbncx+xml')
              .firstOrNull;
      if (ncx?.path case final path? when zip.entries.containsKey(path)) {
        XmlElement? ncxRoot;
        try {
          ncxRoot = xml(path).rootElement;
        } on XmlException {
          // A malformed optional TOC must not discard valid spine content.
          // ZIP integrity, entity and budget errors deliberately propagate.
        }
        if (ncxRoot != null &&
            ncxRoot.name.local == 'ncx' &&
            (ncxRoot.name.namespaceUri == null ||
                ncxRoot.name.namespaceUri ==
                    'http://www.daisy.org/z3986/2005/ncx/')) {
          final map = packageChildren(ncxRoot, 'navMap').firstOrNull;
          if (map != null) navigation = _ncx(map, path, 0);
        }
        if (navigation.isEmpty) {
          _diagnostics.add(EpubDiagnosticCode.unusableNavigation);
        }
      } else if (ncx != null) {
        _diagnostics.add(EpubDiagnosticCode.missingNavigation);
      }
    }
    if (navigation.isEmpty) {
      _diagnostics.add(EpubDiagnosticCode.syntheticNavigation);
      navigation = [
        for (final c in chapters)
          LocalNavigationEntry(title: c.title, chapterKey: c.key),
      ];
    } else {
      // Structural references name a source file, including every EPUB 3
      // occurrence of that file in the spine.
      for (final chapter in chapters) {
        final matter = structural[byPath[chapterPaths[chapter.key]]?.key];
        if (matter != null) {
          structural.putIfAbsent(chapter.key, () => matter);
        }
      }
      navigation = supplementEpubFrontMatter(
        chapters: chapters,
        navigation: navigation,
        readingOrder: primary,
        documents: _frontMatter,
        structural: structural,
        onAdd: () {
          if (++navCount > 10000) zipLimit();
        },
      );
    }
    MediaRef? cover;
    final coverMeta = metadataElements(
      'meta',
    ).where((e) => attr(e, 'name') == 'cover').firstOrNull;
    final candidates = <_Item>[
      ...items.values.where((e) => e.properties.contains('cover-image')),
      ?items[coverMeta == null ? null : attr(coverMeta, 'content')],
    ];
    for (final item in candidates) {
      if (item.path != null) cover = image(item.path!);
      if (cover != null) break;
    }
    if (cover == null) {
      final guide = packageChildren(package, 'guide').firstOrNull;
      final reference = guide == null
          ? null
          : packageChildren(guide, 'reference')
                .where(
                  (e) => (attr(e, 'type') ?? '')
                      .split(RegExp(r'\s+'))
                      .contains('cover'),
                )
                .firstOrNull;
      final path = reference == null
          ? null
          : epubReference(opfPath, attr(reference, 'href') ?? '')?.$1;
      if (path != null && zip.entries.containsKey(path)) {
        final item = items.values.where((e) => e.path == path).firstOrNull;
        if (item != null &&
            {'application/xhtml+xml', 'text/html'}.contains(item.type)) {
          final document = _html(path);
          for (final node in document.querySelectorAll('img, image')) {
            for (final href in epubImageCandidates(node).take(128)) {
              final imagePath = epubReference(path, href)?.$1;
              if (imagePath != null) cover = image(imagePath);
              if (cover != null) break;
            }
            if (cover != null) break;
          }
        } else {
          cover = image(path);
        }
      }
    }
    final titles = metadataElements(
      'title',
    ).map((e) => _labelWhitespace(e.innerText)).where((e) => e.isNotEmpty);
    // Promote only document-level evidence, never a fragment produced by
    // pagination. A lone unlabelled ornament remains a natural-size image.
    for (var i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];
      final images = chapter.blocks.whereType<ImageBlock>().toList();
      final matter =
          structural[chapter.key] ?? _frontMatter[chapter.key]?.matter;
      if (images.length != 1 ||
          chapter.blocks.any(
            (b) =>
                b is! ImageBlock &&
                !(b is ParagraphBlock && b.text.trim().isEmpty),
          )) {
        continue;
      }
      final image = images.single;
      if (image.media != cover &&
          matter?.kind != LocalNavigationLabel.cover &&
          matter?.kind != LocalNavigationLabel.illustrations) {
        continue;
      }
      final updated = ChapterContent(
        key: chapter.key,
        title: chapter.title,
        pageBreakBefore: chapter.pageBreakBefore,
        blocks: chapter.blocks.map(
          (b) => b == image
              ? ImageBlock(
                  media: image.media,
                  width: image.width,
                  height: image.height,
                  alt: image.alt,
                  caption: image.caption,
                  box: image.box,
                  layout: image.layout,
                  sizing: image.sizing?.asPage(),
                )
              : b,
        ),
      );
      chapters[i] = updated;
      if (byPath[chapterPaths[chapter.key]]?.key == chapter.key) {
        byPath[chapterPaths[chapter.key]!] = updated;
      }
    }
    final content = LocalBookContent(
      auxiliaryChapters: auxiliary,
      links: links,
      readingOrder: primary,
      detail: NovelDetail(
        summary: NovelSummary(
          key: book,
          title: titles.firstOrNull ?? filenameTitle(filename),
          cover: cover,
          authors: metadataElements('creator')
              .map((e) => _labelWhitespace(e.innerText))
              .where((e) => e.isNotEmpty),
        ),
        synopsis: metadataElements('description').firstOrNull?.innerText ?? '',
      ),
      catalog: Catalog(
        novelKey: book,
        volumes: [
          Volume(
            groupId: 'epub',
            isSynthetic: true,
            chapters: [
              for (var i = 0; i < chapters.length; i++)
                Chapter(
                  key: chapters[i].key,
                  title: chapters[i].title,
                  ordinal: i,
                  volumeGroupId: 'epub',
                ),
            ],
          ),
        ],
      ),
      chapters: chapters,
      navigation: navigation,
    );
    return ParsedEpub(content, media, _diagnostics.snapshot());
  }

  /// Reuses the native parse graph; only newly linked auxiliary documents parse.
  /// Runs in a separate worker so optional rendering may fail or time out safely.
  (LocalBookContent, Map<String, String>) renderForImport(
    LocalBookContent native,
  ) {
    _renderingForImport = true;
    for (final entry in _presentationInputs.entries) {
      final doc = entry.value, path = entry.key;
      final hotspots = <EpubSvgHotspot>[];
      final anchors = doc.body!.querySelectorAll('a[href]');
      final ids = {for (var i = 0; i < anchors.length; i++) anchors[i]: i};
      final html = _renderPresentation(doc, path, hotspots, ids);
      if (html != null) {
        presentations[byPath[path]!.key.chapterId] = html;
      }
      _appendSvgHotspots(path, hotspots);
    }
    _parseAuxiliary();
    final orderedPresentations = <String, String>{};
    for (final entry in chapterPaths.entries) {
      if (_fixedChapters.contains(entry.key)) continue;
      final original = byPath[entry.value];
      if (presentations[original?.key.chapterId] case final html?) {
        orderedPresentations[entry.key.chapterId] = html;
      }
    }
    presentations
      ..clear()
      ..addAll(orderedPresentations);
    if (presentations.values.fold<int>(0, (sum, html) => sum + html.length) >
        16 * 1024 * 1024) {
      zipLimit();
    }
    return (
      LocalBookContent(
        detail: native.detail,
        catalog: native.catalog,
        chapters: native.chapters,
        auxiliaryChapters: auxiliary,
        links: _resolveLinks(),
        navigation: native.navigation,
        readingOrder: native.readingOrder,
      ),
      presentations,
    );
  }

  String? _renderPresentation(
    dom.Document doc,
    String path,
    List<EpubSvgHotspot> hotspots,
    Map<dom.Element, int> ids,
  ) => epubPresentation(
    doc,
    path,
    (p) => zip.entries.containsKey(p) ? text(p, css: true) : '',
    (p) => zip.entries.containsKey(p)
        ? zip.read(p, limit: 8 * 1024 * 1024)
        : Uint8List(0),
    (base, href) => epubReference(base, href)?.$1,
    resolveStyle: optionalEpubStyleReference,
    onSvgHotspot: hotspots.add,
    linkId: (node) => epubNoteref(node) ? null : ids[node],
  );

  Set<String> get _manifestText => items.values
      .where(
        (i) =>
            i.path != null &&
            {'application/xhtml+xml', 'text/html'}.contains(i.type),
      )
      .map((i) => i.path!)
      .toSet();

  void _parseAuxiliary() {
    final manifestText = _manifestText;
    for (var i = 0; i < requestedPaths.length; i++) {
      final path = requestedPaths[i];
      if (byPath.containsKey(path) ||
          skippedEmptyPaths.contains(path) ||
          !_auxiliaryAttempted.add(path) ||
          !manifestText.contains(path) ||
          !zip.entries.containsKey(path)) {
        continue;
      }
      if (++_auxiliaryAttempts > 64) zipLimit();
      final before = chapters.length;
      try {
        _chapter(path);
      } on LocalParseException catch (error) {
        if (error.problem != LocalParseProblem.invalid) rethrow;
        _diagnostics.add(EpubDiagnosticCode.unusableLinkTarget);
      }
      if (chapters.length > before) auxiliary.add(chapters.removeLast());
    }
  }

  List<LocalContentLink> _resolveLinks() {
    final manifestText = _manifestText;
    final links = <LocalContentLink>[];
    for (final source in [...chapters, ...auxiliary]) {
      if (_fixedChapters.contains(source.key)) continue;
      final path = chapterPaths[source.key]!;
      final pending = _linksByPath[path];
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
        var unavailable = raw.unavailable;
        final destination = raw.path == path ? source : byPath[raw.path];
        (String, int)? anchor;
        if (unavailable == null) {
          if (destination == null) {
            unavailable = manifestText.contains(raw.path)
                ? LocalLinkUnavailable.missingDocument
                : LocalLinkUnavailable.unsupported;
          } else if (raw.fragment?.isNotEmpty == true) {
            anchor = fragments[raw.path]?[raw.fragment];
            if (anchor == null) {
              unavailable = LocalLinkUnavailable.missingAnchor;
            }
          }
        }
        if (unavailable != null) {
          _diagnostics.add(EpubDiagnosticCode.unusableLinkTarget);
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
            target: unavailable == null ? destination?.key : null,
            targetBlockKey: unavailable == null ? anchor?.$1 : null,
            targetOffset: unavailable == null ? anchor?.$2 : null,
            unavailable: unavailable,
          ),
        );
        if (links.length > 10000) zipLimit();
      }
    }
    return links;
  }

  void _appendSvgHotspots(String path, List<EpubSvgHotspot> svgHotspots) {
    for (final hotspot in svgHotspots) {
      if (++linkCount > 10000) zipLimit();
      (String, String?)? ref;
      LocalLinkUnavailable? unavailable;
      try {
        ref = epubReference(path, hotspot.href);
        if (ref == null) unavailable = LocalLinkUnavailable.external;
      } on FormatException {
        unavailable = LocalLinkUnavailable.unsupported;
      }
      final pending = _linksByPath.putIfAbsent(path, _DocumentLinks.new);
      pending.links.add(
        _PendingLink(
          blockIndex: 0,
          label: hotspot.label,
          path: ref?.$1,
          fragment: ref?.$2,
          unavailable: unavailable,
          region: hotspot.region,
        ),
      );
      if (ref != null) requestedPaths.add(ref.$1);
    }
  }

  dom.Document _html(String path) {
    final input = text(path);
    textSize += input.length;
    if (textSize > 12 * 1024 * 1024) zipLimit();
    if (RegExp(r'<!\s*ENTITY', caseSensitive: false).hasMatch(input)) {
      invalidZip();
    }
    // XHTML permits self-closing script/style elements; HTML's raw-text parser
    // otherwise swallows the rest of the document as script. Never execute it.
    final document = html.parse(
      input.replaceAll(
        RegExp(
          r'''<(?:script|style)\b(?:[^>"']|"[^"]*"|'[^']*')*/\s*>''',
          caseSensitive: false,
        ),
        '',
      ),
    );
    // Bound traversal and nesting before recursive rendering.
    var count = 0;
    final stack = <(dom.Node, int)>[(document, 0)];
    while (stack.isNotEmpty) {
      final (node, depth) = stack.removeLast();
      if (++count > 100000 || depth > 128) zipLimit();
      stack.addAll(node.nodes.map((n) => (n, depth + 1)));
    }
    return document;
  }

  void _fixedImageChapter(String path, int occurrence) {
    final doc = _html(path);
    final node = epubFixedImage(
      doc,
      epubDocumentStylesheets(
        doc,
        path,
        optionalEpubStyleReference,
        (p) => zip.entries.containsKey(p) ? text(p, css: true) : '',
        trace: trace,
      ).map((sheet) => sheet.$2),
    );
    MediaRef? media;
    for (final href in epubImageCandidates(node).take(128)) {
      final ref = epubReference(path, href);
      if (ref != null) media = image(ref.$1);
      if (media != null) break;
    }
    if (media == null) {
      throw const LocalParseException(LocalParseProblem.fixedLayout);
    }
    final size = imageSizes[media];
    final title = doc.querySelector('title')?.text.trim();
    final chapter = ChapterContent(
      key: LocalBookIdentity.epubOccurrence(book, path, occurrence),
      title: title?.isNotEmpty == true ? title! : filenameTitle(path),
      blocks: [
        ImageBlock(
          media: media,
          sizing: ImageSizing(
            role: ImageRole.page,
            alignment: ParagraphAlignment.center,
          ),
          alt: node.attributes['alt'],
          width: size?.width,
          height: size?.height,
        ),
      ],
    );
    _fixedChapters.add(chapter.key);
    _frontMatter[chapter.key] = inspectEpubFrontMatter(
      doc,
      chapter,
      bookTitle: _publicationTitle,
      authors: _publicationAuthors,
    );
    trace?.record('document.output', path, reason: 'fixed_image');
    chapters.add(chapter);
    chapterPaths[chapter.key] = path;
    if (!byPath.containsKey(path)) {
      byPath[path] = chapter;
      // Only the image and its containers are navigable anchors. Discarded
      // hotspot geometry must not create prose links or auxiliary chapters.
      final anchors = <String, (String, int)>{};
      for (dom.Element? e = node; e != null; e = e.parent) {
        if (e.id.isNotEmpty) {
          anchors.putIfAbsent(e.id, () => (chapter.blocks.single.blockKey, 0));
        }
      }
      fragments[path] = anchors;
    }
  }

  _ResolvedImage? _resolveDocumentImage(String path, dom.Element node) {
    for (final href in epubImageCandidates(node).take(128)) {
      final ref = epubReference(path, href);
      if (ref == null) continue;
      final media = image(ref.$1);
      if (media != null) {
        return (
          media: media,
          size: imageSizes[media],
          displaySize: imageDisplaySizes[media],
        );
      }
    }
    return null;
  }

  void _chapter(String path) {
    final doc = _html(path);
    var noteNumber = 0;
    final noteTargets = epubNoteTargets(doc);
    final authoredMarkers = RegExp(r'⁽[⁰¹²³⁴⁵⁶⁷⁸⁹]+⁾')
        .allMatches(doc.documentElement?.text ?? '')
        .map((match) => match.group(0)!)
        .toSet();
    final sheets = epubDocumentStylesheets(
      doc,
      path,
      optionalEpubStyleReference,
      (p) => zip.entries.containsKey(p) ? text(p, css: true) : '',
      trace: trace,
    ).toList();
    final fonts = EpubNativeFonts(sheets, optionalEpubStyleReference, font);
    final svgAlignmentStylesSafe = epubSvgAlignmentStylesSafe([
      ...sheets.map((s) => s.$2),
      ...doc.querySelectorAll('[style]').map((n) => n.attributes['style']!),
    ]);
    final styles = epubTextStyles(
      doc,
      sheets.map((sheet) => sheet.$2),
      trace: trace,
      path: path,
      stylesheetPaths: sheets.map((sheet) => sheet.$1),
      resolveAsset: optionalEpubStyleReference,
    );
    final richStyles = epubRichStyles(doc, styles, resolveFonts: fonts.resolve);
    final backgrounds = <dom.Element, BlockBackgroundImage?>{};
    BlockBackgroundImage? background(dom.Element? node) {
      if (node == null ||
          (styles[node]?['background-image'] ?? 'none') == 'none' ||
          !(node.localName == 'p' ||
              proseHeadingLevel(node.localName) != null) ||
          node.text.runes.length > 256 ||
          node.querySelector('img,picture,svg,table,ruby,p,div') != null) {
        return null;
      }
      return backgrounds.putIfAbsent(
        node,
        // The existing decorated-link surface owns its opaque background.
        // Keep its supported paint and hit geometry; omit the raster layer.
        () =>
            node.localName == 'p' &&
                epubLinkDecoration(node, styles, richStyles) != null
            ? null
            : epubBackgroundImage(
                styles[node] ?? const {},
                image,
                (ref) => imageSizes[ref],
              ),
      );
    }

    final native = NativeProseLayout(doc, styles, richStyles);
    final tables = _DocumentTables(native);
    final svgHotspots = <EpubSvgHotspot>[];
    final anchorNodes =
        doc.body?.querySelectorAll('a[href]') ?? <dom.Element>[];
    if (anchorNodes.length > 10000) zipLimit();
    final anchorIds = {
      for (var i = 0; i < anchorNodes.length; i++) anchorNodes[i]: i,
    };
    final presentation =
        (includePresentations || _renderingForImport) &&
            !native.hasNativeAudio(doc.body ?? doc.documentElement)
        ? _renderPresentation(doc, path, svgHotspots, anchorIds)
        : null;
    if (presentation != null) {
      presentations[LocalBookIdentity.chapter(book, 'epub:$path').chapterId] =
          presentation;
      trace?.record(
        'document.presentation',
        path,
        reason: 'generated',
        data: {
          'sha256': sha256.convert(utf8.encode(presentation)).toString(),
          'bytes': utf8.encode(presentation).length,
        },
      );
    }

    final blocks = <ContentBlock>[];
    final anchors = <String, (int, int)>{};
    late final pending = _linksByPath.putIfAbsent(path, _DocumentLinks.new);
    final builder = _ParagraphBuilder(
      native: native,
      background: background,
      onAnchor: (id, offset) => anchors[id] = (blocks.length, offset),
      onLink: (index, offset, length) {
        final original = pending.links[index];
        final range = original.inBlock(
          blocks.length,
          offset: offset,
          length: length,
        );
        if (original.range == null) {
          pending.links[index] = range;
        } else {
          pending.links.add(range);
          if (++linkCount > 10000) zipLimit();
        }
      },
    );
    // A note replaces its anchor with a marker. A normal link leaves the
    // children for the walker and records their ranges during paragraph flush.
    bool consumeLink(dom.Element node) {
      if (!node.attributes.containsKey('href') ||
          presentation != null &&
              node.namespaceUri == 'http://www.w3.org/2000/svg') {
        return false;
      }
      if (++linkCount > 10000) zipLimit();
      (String, String?)? ref;
      LocalLinkUnavailable? unavailable;
      try {
        ref = epubReference(path, node.attributes['href']!);
        if (ref == null) unavailable = LocalLinkUnavailable.external;
      } on FormatException {
        unavailable = LocalLinkUnavailable.unsupported;
      }
      if (epubNoteref(node)) {
        String? noteText;
        if (ref != null) {
          Map<String, dom.Element>? target;
          if (ref.$1 == path) {
            target = noteTargets;
          } else if (items.values.any(
                (item) =>
                    item.path == ref!.$1 &&
                    {'application/xhtml+xml', 'text/html'}.contains(item.type),
              ) &&
              zip.entries.containsKey(ref.$1)) {
            if (!_noteDocuments.containsKey(ref.$1)) {
              if (_noteDocuments.length >= 64) zipLimit();
              try {
                _noteDocuments[ref.$1] = epubNoteTargets(_html(ref.$1));
              } on LocalParseException catch (error) {
                if (error.problem != LocalParseProblem.invalid) rethrow;
                _noteDocuments[ref.$1] = null;
              }
            }
            target = _noteDocuments[ref.$1];
          }
          final element = ref.$2 == null ? null : target?[ref.$2];
          if (target == null) {
            unavailable = LocalLinkUnavailable.missingDocument;
          } else if (element == null) {
            unavailable = LocalLinkUnavailable.missingAnchor;
          } else if (!epubFootnote(element)) {
            unavailable = LocalLinkUnavailable.unsupported;
          } else {
            noteText = epubFootnoteText(element);
            if (noteText == null) {
              unavailable = LocalLinkUnavailable.unsupported;
            }
          }
        }
        String marker;
        do {
          if (++noteNumber > 10000) zipLimit();
          marker = epubFootnoteMarker(noteNumber);
        } while (authoredMarkers.contains(marker));
        _noteChars += noteText?.length ?? 0;
        if (_noteChars > 1024 * 1024) zipLimit();
        pending.notes.add((
          blockIndex: blocks.length,
          marker: marker,
          text: noteText,
          unavailable: unavailable,
        ));
        builder.paragraph.text.write(marker);
        return true;
      }
      final label = node.text.trim();
      builder.paragraph.activeLink = pending.links.length;
      pending.links.add(
        _PendingLink(
          blockIndex: blocks.length,
          label: label.isEmpty
              ? '↗'
              : String.fromCharCodes(label.runes.take(200)),
          path: ref?.$1,
          fragment: ref?.$2,
          unavailable: unavailable,
          presentationId: anchorIds[node],
        ),
      );
      if (ref != null) requestedPaths.add(ref.$1);

      return false;
    }

    final mediaNodes = _DocumentMedia(
      native: native,
      resolveImage: (node) => _resolveDocumentImage(path, node),
      resolveAudio: (node) => audio(path, node),
      svgAlignmentStylesSafe: svgAlignmentStylesSafe,
    );
    _EpubDomWalker(
      path: path,
      builder: builder,
      tables: tables,
      media: mediaNodes,
      blocks: blocks,
      anchors: anchors,
      consumeLink: consumeLink,
      diagnostics: _diagnostics,
      trace: trace,
    ).run(doc.body!);
    if (!blocks.any(
      (b) =>
          b is ImageBlock ||
          b is AudioBlock ||
          b is ParagraphBlock && b.text.trim().isNotEmpty,
    )) {
      for (var i = 0; i < blocks.length; i++) {
        if (blocks[i] case HeadingBlock(
          :final text,
          :final alignment,
          :final authoredAlignment,
        )) {
          blocks[i] = ParagraphBlock(
            hasAuthoredFontSize: blocks[i].hasAuthoredFontSize,
            text: text,
            alignment: alignment,
            authoredAlignment: authoredAlignment,
            inlineImages: blocks[i].inlineImages,
            inlineRuby: blocks[i].inlineRuby,
            inlineStacks: blocks[i].inlineStacks,
            inlineStyles: blocks[i].inlineStyles,
            box: blocks[i].box,
            layout: blocks[i].layout,
          );
        }
      }
    }
    if (!blocks.any(
      (b) =>
          b is ImageBlock ||
          b is AudioBlock ||
          b is ParagraphBlock && b.text.trim().isNotEmpty,
    )) {
      skippedEmptyPaths.add(path);
      trace?.record('document.output', path, reason: 'empty_skipped');
      presentations.remove(
        LocalBookIdentity.chapter(book, 'epub:$path').chapterId,
      );
      return;
    }
    // EPUB authors often use h4–h6 for the document's chapter heading.
    // Promote only an opening heading at the document's highest heading rank.
    // Ordinary authored blanks do not displace the opening heading.
    final openingIndex = blocks.indexWhere(
      (block) =>
          block is! ParagraphBlock ||
          block.text.isNotEmpty ||
          block.authoredGapEm == null ||
          block.box != null,
    );
    final opening = openingIndex < 0 ? null : blocks[openingIndex];
    if (opening case HeadingBlock(
      :final text,
      :final level,
      :final alignment,
    )) {
      if (level > 2 &&
          !blocks.whereType<HeadingBlock>().any((h) => h.level < level)) {
        blocks[openingIndex] = HeadingBlock(
          hasAuthoredFontSize: opening.hasAuthoredFontSize,
          text: text,
          level: 2,
          authoredAlignment: opening.authoredAlignment,
          alignment: alignment,
          inlineImages: opening.inlineImages,
          inlineRuby: opening.inlineRuby,
          inlineStacks: opening.inlineStacks,
          inlineStyles: opening.inlineStyles,
          box: opening.box,
          layout: opening.layout,
        );
      }
    }
    final title = doc
        .querySelectorAll('h1,h2,h3,h4,h5,h6')
        .where((heading) {
          for (dom.Element? node = heading; node != null; node = node.parent) {
            if (node.attributes.containsKey('hidden') ||
                styles[node]?['display'] == 'none') {
              return false;
            }
          }
          return true;
        })
        .firstOrNull
        ?.text
        .trim();
    final docTitle = doc.querySelector('title')?.text.trim();
    final chapter = ChapterContent(
      key: LocalBookIdentity.chapter(book, 'epub:$path'),
      title: title?.isNotEmpty == true
          ? title!
          : docTitle?.isNotEmpty == true
          ? docTitle!
          : filenameTitle(path),
      blocks: blocks,
      // A leading, trailing or coincident break needs no empty page.
      pageBreakBefore: native.pageBoundaries(blocks.length),
    );
    if (_retainPresentationInputs &&
        !_renderingForImport &&
        doc.body!.text.length <= 2000 &&
        !native.hasNativeAudio(doc.body)) {
      _presentationInputs[path] = doc;
    }
    _appendSvgHotspots(path, svgHotspots);
    chapters.add(chapter);
    chapterPaths[chapter.key] = path;
    byPath[path] = chapter;
    _frontMatter[chapter.key] = inspectEpubFrontMatter(
      doc,
      chapter,
      bookTitle: _publicationTitle,
      authors: _publicationAuthors,
    );
    trace?.record(
      'document.output',
      path,
      reason: presentation == null
          ? 'native'
          : 'presentation_with_native_fallback',
    );
    fragments[path] = {
      for (final e in anchors.entries)
        if (e.value.$1 < chapter.blocks.length)
          e.key: (chapter.blocks[e.value.$1].blockKey, e.value.$2),
    };
  }

  int navCount = 0;
  void _frontMatterTarget(
    String base,
    String href,
    EpubFrontMatter matter,
    Map<ChapterKey, EpubFrontMatter> structural,
  ) {
    (String, String?)? ref;
    try {
      ref = href.isEmpty ? null : epubReference(base, href);
    } on LocalParseException catch (error) {
      if (error.problem != LocalParseProblem.invalid) rethrow;
      return;
    } on FormatException {
      return;
    }
    final chapter = ref == null ? null : byPath[ref.$1];
    if (chapter == null) return;
    // A landmark inside mixed chapter content is not a whole front-matter page.
    if (ref!.$2?.isNotEmpty == true &&
        fragments[ref.$1]?[ref.$2]?.$1 != chapter.blocks.first.blockKey) {
      return;
    }
    structural.putIfAbsent(chapter.key, () => matter);
  }

  LocalNavigationEntry? _target(
    String base,
    String href,
    String title,
    List<LocalNavigationEntry> children,
  ) {
    if (++navCount > 10000) zipLimit();
    final ref = href.isEmpty ? null : epubReference(base, href);
    final chapter = ref == null ? null : byPath[ref.$1];
    if (chapter == null) {
      if (href.isNotEmpty) {
        _diagnostics.add(EpubDiagnosticCode.missingNavigationTarget);
      }
      if (children.isEmpty) return null;
      return LocalNavigationEntry(
        title: title.trim().isEmpty ? children.first.title : title.trim(),
        chapterKey: children.first.chapterKey,
        blockKey: children.first.blockKey,
        children: children,
      );
    }
    if (ref!.$2?.isNotEmpty == true && fragments[ref.$1]?[ref.$2] == null) {
      _diagnostics.add(EpubDiagnosticCode.missingFragment);
    }
    return LocalNavigationEntry(
      title: title.trim().isEmpty ? chapter.title : title.trim(),
      chapterKey: chapter.key,
      blockKey: fragments[ref.$1]?[ref.$2]?.$1,
      children: children,
    );
  }

  // XML whitespace only: preserve intentional NBSP and ideographic spaces.
  static String _labelWhitespace(String value) => value
      .replaceAll(RegExp(r'[ \t\r\n]+'), ' ')
      .replaceAll(RegExp(r'^ | $'), '');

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

class _Item {
  _Item(this.path, this.type, this.properties, this.fallback);
  final String? fallback;
  final String? path;
  final String type;
  final Set<String> properties;
}
