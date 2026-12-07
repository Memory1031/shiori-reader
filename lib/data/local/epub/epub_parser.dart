import 'epub_inline_stack.dart';
import 'epub_paragraph_layout.dart';
import 'epub_page_layout.dart';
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
  final rawLinks =
      <
        String,
        List<(int, String, String?, String?, LocalLinkUnavailable?, int?, int?)>
      >{};
  var linkCount = 0;
  final _linkRegions = <String, Map<int, LocalLinkRegion>>{};
  final _presentationLinkIds = <String, Map<int, int>>{};
  final _footnotes =
      <String, List<(int, String, String?, LocalLinkUnavailable?)>>{};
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
      for (final note
          in _footnotes[path] ??
              <(int, String, String?, LocalLinkUnavailable?)>[]) {
        if (note.$1 >= source.blocks.length) continue;
        final sourceBlock = source.blocks[note.$1];
        final text = switch (sourceBlock) {
          ParagraphBlock(:final text) || HeadingBlock(:final text) => text,
          _ => '',
        };
        final offset = text.indexOf(note.$2);
        if (offset < 0) continue;
        links.add(
          LocalContentLink(
            source: source.key,
            sourceBlockKey: sourceBlock.blockKey,
            label: note.$2,
            sourceOffset: text.substring(0, offset).runes.length,
            footnoteText: note.$3,
            target: note.$4 == null ? source.key : null,
            unavailable: note.$4,
          ),
        );
        if (links.length > 10000) zipLimit();
      }
      var rawIndex = -1;
      for (final raw
          in rawLinks[path] ??
              <
                (
                  int,
                  String,
                  String?,
                  String?,
                  LocalLinkUnavailable?,
                  int?,
                  int?,
                )
              >[]) {
        rawIndex++;
        if (raw.$1 >= source.blocks.length) continue;
        var unavailable = raw.$5;
        final destination = raw.$3 == path ? source : byPath[raw.$3];
        (String, int)? anchor;
        if (unavailable == null) {
          if (destination == null) {
            unavailable = manifestText.contains(raw.$3)
                ? LocalLinkUnavailable.missingDocument
                : LocalLinkUnavailable.unsupported;
          } else if (raw.$4?.isNotEmpty == true) {
            anchor = fragments[raw.$3]?[raw.$4];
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
            sourceBlockKey: source.blocks[raw.$1].blockKey,
            label: raw.$2,
            region: _linkRegions[path]?[rawIndex],
            presentationId: _presentationLinkIds[path]?[rawIndex],
            sourceOffset: raw.$6,
            sourceLength: raw.$7,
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
      final records = rawLinks[path] ??= [];
      (_linkRegions[path] ??= {})[records.length] = hotspot.region;
      records.add((
        0,
        hotspot.label,
        ref?.$1,
        ref?.$2,
        unavailable,
        null,
        null,
      ));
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

    final tableRows = epubTableRows(doc, styles, richStyles);
    final contentsRows = epubContentsRows(
      doc,
      styles,
      tableRows.values.fold(
        0,
        (n, row) => row.layout.group >= n ? row.layout.group + 1 : n,
      ),
    );
    tableRows.addAll(contentsRows);
    final contentsCells = {
      for (final row in contentsRows.values) ...[row.left, row.right],
    };
    final decorationTables = epubDecorationTables(doc, styles, richStyles);
    bool authoredFrontMatter(dom.Element? owner) {
      for (var node = owner; node != null; node = node.parent) {
        if (epubStructuralTypes(node).any(
          {
            'titlepage',
            'title-page',
            'contributors',
            'credits',
            'copyright-page',
          }.contains,
        )) {
          return true;
        }
      }
      return false;
    }

    dom.Element? activeCell;
    final cellSpans = <dom.Element, (int, int)>{};
    final pendingTableLayouts = <int, TableRowLayout>{};
    var activeStyle = const EpubRichStyle();
    BlockBox? activeBox;
    dom.Element? activeBoxOwner;
    final emittedBlankBorders = <dom.Element>{};
    var boxGroup = 0;
    final styleSpans = <(EpubRichStyle, int, int)>[];
    dom.Element? activeFloat;
    final floatSpans = <dom.Element, (int, int)>{};
    dom.Element? paragraphOwner;
    String? property(String name) {
      // A flattened single-cell row has one unambiguous text alignment.
      // Multi-cell rows still use the existing readable text fallback.
      var owner = paragraphOwner;
      if ((name == 'text-align' || name == 'text-indent') &&
          owner?.localName == 'tr' &&
          owner!.children.length == 1 &&
          {'td', 'th'}.contains(owner.children.single.localName)) {
        owner = owner.children.single;
      }
      for (var node = owner; node != null; node = node.parent) {
        if (styles[node]?[name] case final value?) return value;
      }
      return null;
    }

    BlockBox? blankBorder(bool visible) {
      final owner = paragraphOwner;
      if (activeBox == null ||
          !visible ||
          owner?.localName != 'p' ||
          owner!.parent != activeBoxOwner ||
          owner.children.any((e) => e.localName != 'br')) {
        return null;
      }
      final css = styles[owner] ?? const <String, String>{};
      // Only an existing blank block directly inside the outer box gains a
      // local border. Other decorations and complex geometry keep fallback.
      if (!{null, 'block', 'initial'}.contains(css['display']) ||
          !{null, 'static', 'initial'}.contains(css['position']) ||
          !{null, 'none'}.contains(css['transform']) ||
          !{null, 'horizontal-tb'}.contains(css['writing-mode']) ||
          css.keys.any(
            (key) => {
              'height',
              'min-height',
              'max-height',
              'min-width',
              'overflow',
              'overflow-x',
              'overflow-y',
              'background-color',
              'background-image',
              'border-radius',
            }.contains(key),
          )) {
        return null;
      }
      final box = epubBlockBox(
        css,
        0,
        richStyles[owner] ?? const EpubRichStyle(),
        allowEdges: true,
      );
      return box != null &&
              [
                box.borders!.top,
                box.borders!.right,
                box.borders!.bottom,
                box.borders!.left,
              ].any(
                (side) =>
                    side != null &&
                    side.style != BoxBorderStyle.none &&
                    side.width.value > 0,
              )
          ? box
          : null;
    }

    final svgHotspots = <EpubSvgHotspot>[];
    final anchorNodes =
        doc.body?.querySelectorAll('a[href]') ?? <dom.Element>[];
    if (anchorNodes.length > 10000) zipLimit();
    final anchorIds = {
      for (var i = 0; i < anchorNodes.length; i++) anchorNodes[i]: i,
    };
    bool excluded(dom.Element node) =>
        epubFootnote(node) ||
        {
          'script',
          'style',
          'noscript',
          'iframe',
          'object',
          'embed',
          'head',
          'video',
          'canvas',
        }.contains(node.localName) ||
        node.attributes.containsKey('hidden') ||
        styles[node]?['display'] == 'none';
    bool visibility(dom.Element node, bool inherited) =>
        switch (styles[node]?['visibility']) {
          'visible' || 'initial' => true,
          'hidden' || 'collapse' => false,
          _ => inherited,
        };
    // Match native traversal, including restored visibility and consumed audio
    // subtrees. WebView deliberately has no independent playback lifecycle.
    bool hasNativeAudio(dom.Element? node, [bool visible = true]) {
      if (node == null || excluded(node)) return false;
      visible = visibility(node, visible);
      if (node.localName == 'audio') {
        return visible && node.attributes.containsKey('controls');
      }
      if (!visible &&
          {'img', 'image', 'hr', 'br', 'rp'}.contains(node.localName)) {
        return false;
      }
      return node.children.any((child) => hasNativeAudio(child, visible));
    }

    final presentation =
        (includePresentations || _renderingForImport) &&
            !hasNativeAudio(doc.body ?? doc.documentElement)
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
    final pageBreakBefore = <int>{};
    final anchors = <String, (int, int)>{};
    final pendingAnchors = <String>[];
    int? activeLink;
    final spans = <(int, int, int)>[];
    final inlineImages = <InlineImage>[];
    final rubyRanges = ProseRubyRanges();
    final stackSpans =
        <(int, int, double?, double?, double, double, bool, bool)>[];
    var explicitGapEm = 0.0;
    final buffer = ProseTextBuffer(
      onWrite: (start, end) {
        if (activeCell case final cell?) {
          cellSpans[cell] = (cellSpans[cell]?.$1 ?? start, end);
        }
        if (activeFloat case final node?) {
          floatSpans[node] = (floatSpans[node]?.$1 ?? start, end);
        }
        if (!activeStyle.isDefault) {
          if (styleSpans.isNotEmpty &&
              identical(styleSpans.last.$1, activeStyle) &&
              styleSpans.last.$3 == start) {
            final last = styleSpans.removeLast();
            styleSpans.add((activeStyle, last.$2, end));
          } else {
            styleSpans.add((activeStyle, start, end));
          }
        }
        final link = activeLink;
        if (link == null) return;
        if (spans.isNotEmpty &&
            spans.last.$1 == link &&
            spans.last.$3 == start) {
          final last = spans.removeLast();
          spans.add((link, last.$2, end));
        } else {
          spans.add((link, start, end));
        }
      },
    );
    var whitespace = ProseWhiteSpace.normal;
    var visible = true;
    void flush({int? heading}) {
      // HTML source indentation is collapsible whitespace, not first-line
      // indentation. Preserve authored NBSP / ideographic spaces and pre text.
      final rawText = buffer.rawText;
      final value = buffer.take();
      final trimStart = rawText.indexOf(value);
      final ruby = rubyRanges.take(rawText, value);
      final stacks = <InlineStack>[];
      for (final span in stackSpans) {
        final start = (span.$1 - trimStart).clamp(0, value.length),
            end = (span.$2 - trimStart).clamp(0, value.length);
        final source = value.substring(start, end);
        final cpStart = value.substring(0, start).runes.length;
        final separator = source.indexOf('\n');
        if (stacks.length >= 64 ||
            source.runes.length > 512 ||
            separator <= 0 ||
            separator >= source.length - 1 ||
            source.substring(0, separator).runes.length > 256 ||
            source.substring(separator + 1).runes.length > 256 ||
            source.substring(0, separator).trim().isEmpty ||
            source.substring(separator + 1).trim().isEmpty) {
          continue;
        }
        try {
          final item = InlineStack(
            start: cpStart,
            length: source.runes.length,
            separator: cpStart + source.substring(0, separator).runes.length,
            upperLineHeightEm: span.$3,
            lowerLineHeightEm: span.$4,
            upperLineHeightBasisEm: span.$5,
            lowerLineHeightBasisEm: span.$6,
            upperLineHeightFromReader: span.$7,
            lowerLineHeightFromReader: span.$8,
          );
          validateInlineStacks(value, [
            ...stacks,
            item,
          ], ruby.map((r) => (r.start, r.end)));
          stacks.add(item);
        } on ArgumentError {
          /* Keep the ordinary source-text fallback. */
        }
      }
      stackSpans.clear();
      final flow = value.isEmpty || heading != null
          ? (hanging: null, label: null)
          : epubParagraphLayout(
              paragraphOwner,
              styles,
              floatSpans.keys,
              richStyles,
            );
      final labelRange = floatSpans[flow.label];
      final labelStart = labelRange == null
          ? null
          : epubTrailingLabelStart(
              value,
              (labelRange.$1 - trimStart).clamp(0, value.length),
              (labelRange.$2 - trimStart).clamp(0, value.length),
            );
      floatSpans.clear();
      TableRowLayout? tableLayout;
      if (tableRows[paragraphOwner] case final row?) {
        final l = cellSpans[row.left], r = cellSpans[row.right];
        if (l != null && r != null && value.isNotEmpty) {
          final leftEnd = value
              .substring(0, (l.$2 - trimStart).clamp(0, value.length))
              .runes
              .length;
          final rightStart = value
              .substring(0, (r.$1 - trimStart).clamp(0, value.length))
              .runes
              .length;
          if (leftEnd > 0 &&
              leftEnd <= 64 &&
              rightStart >= leftEnd &&
              rightStart <= 128 &&
              rightStart < value.runes.length) {
            final base = row.layout;
            tableLayout = TableRowLayout(
              group: base.group,
              leftEnd: leftEnd,
              rightStart: rightStart,
              leftWidthEm: base.leftWidthEm,
              leftPaddingEm: base.leftPaddingEm,
              rightPaddingEm: base.rightPaddingEm,
              dividerWidth: base.dividerWidth,
              dividerColor: base.dividerColor,
              gapAfterEm: base.gapAfterEm,
              stackWhenNarrow: base.stackWhenNarrow,
            );
          }
        }
      }
      cellSpans.clear();
      // Normalize against the emitted block, then convert UTF-16 to code points.
      for (final id in pendingAnchors) {
        final anchor = anchors[id]!;
        final offset = (anchor.$2 - trimStart).clamp(0, value.length);
        anchors[id] = (anchor.$1, value.substring(0, offset).runes.length);
      }
      pendingAnchors.clear();
      for (final span in spans) {
        final start = (span.$2 - trimStart).clamp(0, value.length);
        final end = (span.$3 - trimStart).clamp(0, value.length);
        if (end <= start || value.substring(start, end).trim().isEmpty) {
          continue;
        }
        final records = rawLinks[path]!;
        final original = records[span.$1];
        final range = (
          blocks.length,
          original.$2,
          original.$3,
          original.$4,
          original.$5,
          value.substring(0, start).runes.length,
          value.substring(start, end).runes.length,
        );
        if (original.$6 == null) {
          records[span.$1] = range;
        } else {
          if (_presentationLinkIds[path]?[span.$1] case final id?) {
            _presentationLinkIds[path]![records.length] = id;
          }
          records.add(range);
          if (++linkCount > 10000) zipLimit();
        }
      }
      final images = inlineImages
          .map(
            (image) => InlineImage(
              offset:
                  image.offset -
                  rawText
                      .substring(0, trimStart.clamp(0, rawText.length))
                      .runes
                      .length,
              media: image.media,
              widthEm: image.widthEm,
              heightEm: image.heightEm,
              maxWidth: image.maxWidth,
              maxHeight: image.maxHeight,
              stretch: image.stretch,
              alt: image.alt,
            ),
          )
          .toList();
      final textStyles = <InlineTextStyle>[];
      final wholeLink =
          spans.length == 1 &&
          spans.single.$2 <= trimStart &&
          spans.single.$3 >= trimStart + value.length;
      var decoration =
          heading == null &&
              wholeLink &&
              value.runes.length <= 256 &&
              images.isEmpty &&
              ruby.isEmpty &&
              stacks.isEmpty &&
              tableLayout == null &&
              flow.hanging == null &&
              flow.label == null
          ? epubLinkDecoration(paragraphOwner, styles, richStyles)
          : null;
      // A paragraph decoration cannot take ownership of an ancestor's box.
      if (decoration?.onBlock == true && paragraphOwner != activeBoxOwner) {
        decoration = null;
      }
      for (final span in styleSpans) {
        final start = (span.$2 - trimStart).clamp(0, value.length);
        final end = (span.$3 - trimStart).clamp(0, value.length);
        if (end > start) {
          textStyles.add(
            span.$1.range(
              value.substring(0, start).runes.length,
              value.substring(start, end).runes.length,
              preserveNeutral:
                  activeBox?.backgroundColor != null ||
                  activeBox?.backgroundImage != null ||
                  background(paragraphOwner) != null ||
                  decoration != null,
            ),
          );
        }
      }
      textStyles.removeWhere((s) => s.isNoOp);
      styleSpans.clear();
      inlineImages.clear();
      spans.clear();
      final gap = explicitGapEm;
      explicitGapEm = 0;
      if (value.trim().isEmpty) {
        if (gap > 0) {
          final border = blankBorder(visible);
          blocks.add(
            ParagraphBlock(
              text: '',
              box: activeBox,
              layout: border,
              authoredGapEm: gap.clamp(0, 16),
            ),
          );
          if (border != null) emittedBlankBorders.add(paragraphOwner!);
          if (blocks.length > 100000) invalidZip();
        }
        return;
      }
      if (tableLayout != null) pendingTableLayouts[blocks.length] = tableLayout;
      final decorationTable = decorationTables[activeBoxOwner];
      final inDecorationCell = decorationTable?.content == paragraphOwner;
      final ownerStyles = styles[paragraphOwner] ?? const <String, String>{};
      final styledFrontParagraph =
          paragraphOwner?.localName == 'p' &&
          authoredFrontMatter(paragraphOwner);
      final hasLocalBorder =
          styledFrontParagraph &&
          ['top', 'right', 'bottom', 'left'].any(
            (side) => !{
              null,
              'none',
              'hidden',
            }.contains(ownerStyles['border-$side-style']),
          );
      final hasFrontPadding =
          styledFrontParagraph &&
          ['top', 'right', 'bottom', 'left'].any(
            (side) =>
                (epubLayoutLength(ownerStyles['padding-$side'])?.value ?? 0) >
                0,
          );
      // Keep a small author's credit group aligned and sized as a group even
      // when its enclosing front-matter box already owns the outer geometry.
      final parent = paragraphOwner?.parent;
      final parentStyles = styles[parent] ?? const <String, String>{};
      final innerWidth =
          styledFrontParagraph &&
          parent?.localName == 'div' &&
          parent != activeBoxOwner &&
          parent!.children.every((e) => e.localName == 'p') &&
          parent.children.length <= 3 &&
          epubLayoutLength(ownerStyles['width']) == null &&
          epubLayoutLength(parentStyles['width']) != null;
      final innerHorizontal = <String, String>{
        if (innerWidth)
          for (final key in ['width', 'margin-left', 'margin-right'])
            key: ?parentStyles[key],
      };
      final localLayout =
          (heading != null ||
                  decoration != null ||
                  inDecorationCell ||
                  hasLocalBorder ||
                  hasFrontPadding ||
                  innerWidth ||
                  background(paragraphOwner) != null) &&
              paragraphOwner != activeBoxOwner
          ? epubBlockBox(
              {
                if (inDecorationCell) 'margin-left': '0',
                ...ownerStyles,
                ...innerHorizontal,
              },
              0,
              richStyles[paragraphOwner] ?? const EpubRichStyle(),
              allowEdges: true,
              edgesOnly: !hasLocalBorder,
              backgroundImage: background(paragraphOwner),
            )
          : null;
      blocks.add(
        heading == null
            ? ParagraphBlock(
                linkDecoration: decoration,
                hasAuthoredFontSize:
                    richStyles[paragraphOwner]?.hasFontSize ?? false,
                hangingIndentEm: flow.hanging,
                trailingLabelStart: labelStart,
                inlineImages: images,
                inlineRuby: ruby,
                inlineStacks: stacks,
                inlineStyles: textStyles,
                box: activeBox,
                layout: localLayout,
                text: value,
                alignment: switch (property('text-align')) {
                  'center' => ParagraphAlignment.center,
                  'right' => ParagraphAlignment.end,
                  _ => ParagraphAlignment.start,
                },
                leadingIndent: (() {
                  final indent = property('text-indent');
                  if (indent == null || !indent.endsWith('em')) return 0;
                  final value = double.tryParse(
                    indent.substring(0, indent.length - 2),
                  );
                  return value != null && value.isFinite
                      ? value.round().clamp(0, 8)
                      : 0;
                })(),
              )
            : HeadingBlock(
                hasAuthoredFontSize:
                    richStyles[paragraphOwner]?.hasFontSize ?? false,
                inlineImages: images,
                inlineRuby: ruby,
                inlineStacks: stacks,
                inlineStyles: textStyles,
                box: activeBox,
                layout: localLayout,
                text: value,
                level: heading,
                alignment: switch (property('text-align')) {
                  'center' => ParagraphAlignment.center,
                  'right' => ParagraphAlignment.end,
                  _ => ParagraphAlignment.start,
                },
              ),
      );
      trace?.record(
        'block.output',
        path,
        location: epubTraceLocation(paragraphOwner),
        reason: 'emitted',
        data: {
          'blockKey': blocks.last.blockKey,
          'fontSize': blocks.last.hasAuthoredFontSize,
          'styles': textStyles.length,
          'styleScales': textStyles.map((s) => s.fontScale).take(8).toList(),
          'box': activeBox != null,
          'layout': localLayout != null,
          'linkDecoration': decoration != null,
          'table': tableLayout != null,
          'hanging': flow.hanging != null,
          'label': labelStart != null,
          'ruby': ruby.length,
          'inlineImages': images.length,
        },
      );
      if (blocks.length > 100000) zipLimit();
    }

    const containers = {
      'body',
      'div',
      'section',
      'article',
      'main',
      'header',
      'footer',
      'aside',
      'blockquote',
      'ul',
      'ol',
      'figure',
      'dl',
    };
    const paragraphs = {'p', 'li', 'dt', 'dd', 'pre', 'figcaption', 'tr'};
    String? rubyAnnotation(dom.Element rt, bool inheritedVisible) {
      if (rt.attributes.containsKey('hidden') ||
          styles[rt]?['display'] == 'none') {
        return null;
      }
      final annotationVisible = switch (styles[rt]?['visibility']) {
        'visible' || 'initial' => true,
        'hidden' || 'collapse' => false,
        _ => inheritedVisible,
      };
      final text = StringBuffer();
      void collect(dom.Node node, bool visible) {
        if (node is dom.Text) {
          if (visible) text.write(node.text);
          return;
        }
        if (node is! dom.Element ||
            node.attributes.containsKey('hidden') ||
            styles[node]?['display'] == 'none') {
          return;
        }
        final childVisible = switch (styles[node]?['visibility']) {
          'visible' || 'initial' => true,
          'hidden' || 'collapse' => false,
          _ => visible,
        };
        for (final child in node.nodes) {
          collect(child, childVisible);
        }
      }

      for (final child in rt.nodes) {
        collect(child, annotationVisible);
      }
      return text.toString().replaceAll(RegExp(r'[ \t\r\n\f]+'), ' ').trim();
    }

    late void Function(dom.Node) walk;
    void visit(dom.Node node) {
      if (node is dom.Text) {
        activeStyle = richStyles[node.parent] ?? const EpubRichStyle();
        if (visible) buffer.text(node.text, whitespace);
        return;
      }
      if (node is! dom.Element) return;
      activeStyle = richStyles[node] ?? const EpubRichStyle();
      final tag = node.localName ?? '';
      if (excluded(node)) return;
      final heading = proseHeadingLevel(tag);
      final boundary =
          tag == 'hr' ||
          containers.contains(tag) ||
          paragraphs.contains(tag) && !contentsCells.contains(node) ||
          contentsRows.containsKey(node) ||
          heading != null;
      if (boundary) flush();
      final previousWhitespace = whitespace;
      final previousVisible = visible;
      whitespace = proseWhiteSpace(
        styles[node]?['white-space'],
        tag == 'pre' ? ProseWhiteSpace.pre : whitespace,
      );
      visible = visibility(node, visible);
      if (!visible &&
          {'img', 'image', 'hr', 'br', 'rp', 'audio'}.contains(tag)) {
        whitespace = previousWhitespace;
        visible = previousVisible;
        return;
      }
      final previousOwner = paragraphOwner;
      final previousLink = activeLink;
      if (tag == 'audio') {
        if (node.attributes.containsKey('controls')) {
          flush();
          final (media, format, unavailable) = audio(path, node);
          if (node.id.isNotEmpty) {
            anchors.putIfAbsent(node.id, () => (blocks.length, 0));
          }
          final label =
              node.attributes['aria-label'] ?? node.attributes['title'];
          String? audioAlignment;
          for (
            dom.Element? owner = node;
            owner != null && audioAlignment == null;
            owner = owner.parent
          ) {
            audioAlignment = styles[owner]?['text-align'];
          }
          blocks.add(
            AudioBlock(
              media: media,
              format: format,
              unavailable: unavailable,
              alignment: switch (audioAlignment) {
                'right' || 'end' => ParagraphAlignment.end,
                'center' => ParagraphAlignment.center,
                _ => ParagraphAlignment.start,
              },
              label: label == null
                  ? null
                  : String.fromCharCodes(label.runes.take(200)),
              box: activeBox,
              layout: epubBlockBox(
                // Native controls occupy a reader line. An author's small
                // inline audio width must not shrink its alignment/tap target.
                {
                  for (final e
                      in (styles[node] ?? const <String, String>{}).entries)
                    if (e.key != 'width' && e.key != 'max-width')
                      e.key: e.value,
                },
                0,
                richStyles[node] ?? const EpubRichStyle(),
                allowEdges: true,
                edgesOnly: true,
              ),
            ),
          );
          trace?.record(
            'audio.output',
            path,
            location: epubTraceLocation(node),
            reason: unavailable?.name ?? 'native',
            data: {if (media != null) 'hash': media.mediaId.split('/').last},
          );
        }
        whitespace = previousWhitespace;
        visible = previousVisible;
        return;
      }
      if (paragraphs.contains(tag) && !contentsCells.contains(node) ||
          contentsRows.containsKey(node) ||
          containers.contains(tag) ||
          heading != null) {
        paragraphOwner = node;
      }
      final id = node.id.isNotEmpty ? node.id : node.attributes['name'];
      if (id != null && id.isNotEmpty && visible) {
        if (!anchors.containsKey(id)) {
          anchors[id] = (blocks.length, buffer.length);
          pendingAnchors.add(id);
        }
      }
      if (tag == 'a' &&
          visible &&
          node.attributes.containsKey('href') &&
          !(presentation != null &&
              node.namespaceUri == 'http://www.w3.org/2000/svg')) {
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
                      {
                        'application/xhtml+xml',
                        'text/html',
                      }.contains(item.type),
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
          (_footnotes[path] ??= []).add((
            blocks.length,
            marker,
            noteText,
            unavailable,
          ));
          buffer.write(marker);
          whitespace = previousWhitespace;
          visible = previousVisible;
          paragraphOwner = previousOwner;
          return;
        }
        final label = node.text.trim();
        activeLink = (rawLinks[path] ??= []).length;
        if (anchorIds[node] case final id?) {
          (_presentationLinkIds[path] ??= {})[activeLink!] = id;
        }
        (rawLinks[path] ??= []).add((
          blocks.length,
          label.isEmpty ? '↗' : String.fromCharCodes(label.runes.take(200)),
          ref?.$1,
          ref?.$2,
          unavailable,
          null,
          null,
        ));
        if (ref != null) requestedPaths.add(ref.$1);
      }
      if (tag == 'img' || tag == 'image') {
        whitespace = previousWhitespace;
        visible = previousVisible;
        MediaRef? img;
        for (final href in epubImageCandidates(node).take(128)) {
          final ref = epubReference(path, href);
          if (ref != null) img = image(ref.$1);
          if (img != null) break;
        }
        if (img != null &&
            tag == 'img' &&
            paragraphOwner != null &&
            !{
              'block',
              'none',
              'flex',
              'grid',
            }.contains(styles[node]?['display'])) {
          double? em(String? value) {
            if (value == null || !RegExp(r'^\d*\.?\d+em$').hasMatch(value)) {
              return null;
            }
            return double.tryParse(value.substring(0, value.length - 2));
          }

          final size = imageSizes[img];
          final authoredHeight = em(styles[node]?['height']);
          final authoredWidth = em(styles[node]?['width']);
          bool inlineAxis(String? value, double? length) =>
              value == null || value == 'auto' || length != null;
          if (size != null &&
              inlineAxis(styles[node]?['height'], authoredHeight) &&
              inlineAxis(styles[node]?['width'], authoredWidth) &&
              (authoredHeight != null || authoredWidth != null)) {
            final h =
                authoredHeight ?? authoredWidth! * size.height / size.width;
            final w = authoredWidth ?? h * size.width / size.height;
            if (h > 0 && h <= 4 && w > 0 && w <= 8) {
              buffer.write('\uFFFC');
              inlineImages.add(
                InlineImage(
                  offset: buffer.rawText.runes.length - 1,
                  media: img,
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
              trace?.record(
                'image.output',
                path,
                location: epubTraceLocation(node),
                reason: 'inline',
                data: {'hash': img.mediaId.split('/').last},
              );
              return;
            }
          }
        }
        flush();
        final css = styles[node] ?? const <String, String>{};
        final breakBox = epubPageBreakBox(css);
        if (breakBox && epubForcesPageBreak(node, 'break-before', styles)) {
          pageBreakBefore.add(blocks.length);
        }
        if (id != null && id.isNotEmpty) anchors[id] = (blocks.length, 0);
        if (img != null) {
          final size = imageSizes[img];
          String? imageAlignment;
          for (
            dom.Element? owner = node.parent;
            owner != null && imageAlignment == null;
            owner = owner.parent
          ) {
            imageAlignment = styles[owner]?['text-align'];
          }
          final dedicatedImage =
              doc.body!.text.trim().isEmpty &&
              doc.querySelectorAll('img,image').length == 1;
          var fillsDocument = false;
          if (dedicatedImage) {
            for (
              dom.Element? owner = node;
              owner != null && owner != doc.body;
              owner = owner.parent
            ) {
              fillsDocument |=
                  styles[owner]?['width'] == '100%' ||
                  styles[owner]?['height'] == '100%';
            }
          }
          final viewportPage = epubViewportImage(node, styles);
          blocks.add(
            ImageBlock(
              sizing: ImageSizing(
                role: fillsDocument || viewportPage
                    ? ImageRole.page
                    : ImageRole.flow,
                viewportPage: viewportPage,
                height: epubLayoutLength(css['height']),
                maxHeight: epubLayoutLength(css['max-height']),
                fontScale: richStyles[node]?.scale ?? 1,
                alignment: switch (imageAlignment) {
                  'center' => ParagraphAlignment.center,
                  'right' || 'end' => ParagraphAlignment.end,
                  'left' || 'start' => ParagraphAlignment.start,
                  _ => epubSvgImageAlignment(
                    node,
                    styles,
                    imageDisplaySizes[img],
                    stylesSafe: svgAlignmentStylesSafe,
                  ),
                },
              ),
              box: activeBox,
              layout: epubBlockBox(
                {
                  // A bounded inline image still follows its parent's text
                  // alignment after it becomes a native image block.
                  if (imageAlignment == 'center' &&
                      epubLayoutLength(css['width']) != null &&
                      css['margin-left'] == null &&
                      css['margin-right'] == null &&
                      !{'block', 'flex', 'grid'}.contains(css['display'])) ...{
                    'margin-left': 'auto',
                    'margin-right': 'auto',
                  },
                  ...css,
                },
                0,
                richStyles[node] ?? const EpubRichStyle(),
                allowEdges: true,
                edgesOnly: true,
              ),
              media: img,
              alt: node.attributes['alt'],
              width: size?.width,
              height: size?.height,
            ),
          );
          trace?.record(
            'image.output',
            path,
            location: epubTraceLocation(node),
            reason: 'block',
            data: {'hash': img.mediaId.split('/').last},
          );
        } else {
          trace?.record(
            'image.output',
            path,
            location: epubTraceLocation(node),
            reason: 'no_usable_candidate',
          );
          _diagnostics.add(EpubDiagnosticCode.noUsableImage);
          // Visible per-image gap; remaining text and images still import.
          final alt = node.attributes['alt']?.trim();
          blocks.add(
            ParagraphBlock(text: alt?.isNotEmpty == true ? '[$alt]' : '[▧]'),
          );
        }
        if (breakBox && epubForcesPageBreak(node, 'break-after', styles)) {
          pageBreakBefore.add(blocks.length);
        }
        return;
      }
      if (tag == 'hr') {
        whitespace = previousWhitespace;
        visible = previousVisible;
        flush();
        blocks.add(
          DividerBlock(
            box: activeBox,
            layout: epubBlockBox(
              {
                'margin-left': styles[node]?['text-align'] == 'left'
                    ? '0'
                    : 'auto',
                'margin-right': styles[node]?['text-align'] == 'right'
                    ? '0'
                    : 'auto',
                ...?styles[node],
              },
              0,
              richStyles[node] ?? const EpubRichStyle(),
              allowEdges: true,
              edgesOnly: true,
            ),
          ),
        );
        return;
      }
      if (tag == 'br') {
        explicitGapEm += (richStyles[node] ?? const EpubRichStyle()).scale;
        whitespace = previousWhitespace;
        visible = previousVisible;
        buffer.write('\n');
        return;
      }
      if (tag == 'ruby') {
        final pairs = whitespace == ProseWhiteSpace.normal
            ? proseRuby(
                node,
                annotationText: (rt) => rubyAnnotation(rt, visible),
              )
            : null;
        if (pairs != null) {
          for (final pair in pairs) {
            final start = buffer.length;
            for (final child in pair.base) {
              walk(child);
            }
            rubyRanges.add(start, buffer.length, pair.annotation);
          }
          activeLink = previousLink;
          paragraphOwner = previousOwner;
          whitespace = previousWhitespace;
          visible = previousVisible;
          return;
        }
      }
      if (tag == 'rp') {
        whitespace = previousWhitespace;
        visible = previousVisible;
        return;
      }
      if (tag == 'rt') {
        whitespace = previousWhitespace;
        visible = previousVisible;
        final annotation = rubyAnnotation(node, previousVisible);
        if (annotation != null && annotation.isNotEmpty) {
          buffer.write('（$annotation）');
        }
        return;
      }
      final stackStyle =
          !boundary && activeLink == null && stackSpans.length < 64
          ? epubInlineStack(node, styles, richStyles, previousVisible)
          : null;
      final stackStart = buffer.length;
      for (final child in node.nodes) {
        walk(child);
      }
      if (stackStyle != null) {
        stackSpans.add((
          stackStart,
          buffer.length,
          stackStyle.upper,
          stackStyle.lower,
          stackStyle.upperBasis,
          stackStyle.lowerBasis,
          stackStyle.upperFromReader,
          stackStyle.lowerFromReader,
        ));
      }
      if (boundary) flush(heading: heading);
      activeLink = previousLink;
      paragraphOwner = previousOwner;
      whitespace = previousWhitespace;
      visible = previousVisible;
    }

    bool singleImageContainer(dom.Element owner) {
      if (owner.text.trim().isNotEmpty ||
          excluded(owner) ||
          !visibility(owner, visible)) {
        return false;
      }
      final ordinary =
          owner.querySelectorAll('img,picture').length -
          owner.querySelectorAll('picture img').length;
      final svgs = owner.querySelectorAll('svg');
      if (svgs.isEmpty) return ordinary == 1;
      if (ordinary != 0 || svgs.length != 1) return false;
      final svg = svgs.single;
      if (svg.children.length != 1 ||
          svg.children.single.localName != 'image') {
        return false;
      }
      final raster = svg.children.single;
      if (excluded(svg) ||
          excluded(raster) ||
          !visibility(raster, visibility(svg, true))) {
        return false;
      }
      for (final href in epubImageCandidates(raster).take(128)) {
        final reference = epubReference(path, href);
        if (reference == null) continue;
        final media = image(reference.$1);
        if (media == null) continue;
        return epubSvgImageAlignment(
              raster,
              styles,
              imageDisplaySizes[media],
              stylesSafe: svgAlignmentStylesSafe,
            ) !=
            null;
      }
      return false;
    }

    walk = (node) {
      final previousBox = activeBox;
      final previousBoxOwner = activeBoxOwner;
      var breakAfter = false;
      if (node is dom.Element) {
        final tag = node.localName;
        final css = styles[node];
        final display = css?['display'];
        if ((css?.containsKey('break-before') == true ||
                css?.containsKey('break-after') == true) &&
            !excluded(node) &&
            visibility(node, visible) &&
            tag != 'img' &&
            tag != 'image' &&
            epubPageBreakBox(css) &&
            (containers.contains(tag) ||
                paragraphs.contains(tag) && !contentsCells.contains(node) ||
                contentsRows.containsKey(node) ||
                proseHeadingLevel(tag ?? '') != null ||
                {'table', 'hr'}.contains(tag) ||
                {'block', 'flow-root', 'flex', 'grid'}.contains(display) ||
                tag == 'picture' &&
                    node.parent != null &&
                    epubIsImageOnlyWrapper(node.parent!, node))) {
          final breakBefore = epubForcesPageBreak(node, 'break-before', styles);
          breakAfter = epubForcesPageBreak(node, 'break-after', styles);
          if (breakBefore || breakAfter) flush();
          if (breakBefore) pageBreakBefore.add(blocks.length);
        }
      }
      // A single decorated container is shared across its flattened blocks.
      // Element-local blank borders do not introduce another container group.
      if (node is dom.Element &&
          activeBox == null &&
          (containers.contains(node.localName) ||
              paragraphs.contains(node.localName) ||
              proseHeadingLevel(node.localName) != null ||
              decorationTables.containsKey(node)) &&
          node.localName != 'body') {
        final box = epubBlockBox(
          decorationTables[node]?.css ?? styles[node] ?? const {},
          boxGroup,
          richStyles[node] ?? const EpubRichStyle(),
          backgroundImage: background(node),
          decorationColumns: decorationTables[node]?.columns,
          allowEdges:
              proseHeadingLevel(node.localName) != null ||
              singleImageContainer(node),
        );
        if (box != null) {
          flush();
          activeBox = box;
          activeBoxOwner = node;
          boxGroup++;
          trace?.record(
            'box.output',
            path,
            location: epubTraceLocation(node),
            reason: 'emitted',
            data: {'radius': box.radius != null},
          );
        }
      }
      final previousFloat = activeFloat;
      if (node is dom.Element &&
          !{null, 'none', 'initial'}.contains(styles[node]?['float'])) {
        activeFloat = node;
      }
      final previousCell = activeCell;
      if (node is dom.Element) {
        if (contentsRows[node.parent]?.right == node &&
            contentsCells.contains(node)) {
          buffer.write(' ');
        }
        if (node.localName == 'td' || contentsCells.contains(node)) {
          activeCell = node;
        }
      }
      visit(node);
      if (breakAfter) {
        flush();
        pageBreakBefore.add(blocks.length);
      }
      if (trace != null &&
          node is dom.Element &&
          activeBox != null &&
          node != activeBoxOwner &&
          (containers.contains(node.localName) ||
              paragraphs.contains(node.localName))) {
        if (epubBlockBox(
              styles[node] ?? const {},
              0,
              richStyles[node] ?? const EpubRichStyle(),
            ) !=
            null) {
          trace?.record(
            'box.output',
            path,
            location: epubTraceLocation(node),
            reason: emittedBlankBorders.contains(node)
                ? 'emitted'
                : 'nested_not_emitted',
            data: {'radius': false},
          );
        }
      }
      activeCell = previousCell;
      activeFloat = previousFloat;
      activeBox = previousBox;
      activeBoxOwner = previousBoxOwner;
    };
    walk(doc.body!);
    flush();
    // Source normalization may reveal unsupported empty/range combinations.
    // Publish geometry atomically per group, only after every row validates.
    final expectedRows = <int, int>{};
    for (final row in tableRows.values) {
      expectedRows.update(row.layout.group, (n) => n + 1, ifAbsent: () => 1);
    }
    final groupedLayouts = <int, Map<int, TableRowLayout>>{};
    for (final entry in pendingTableLayouts.entries) {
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
    if (!blocks.any(
      (b) =>
          b is ImageBlock ||
          b is AudioBlock ||
          b is ParagraphBlock && b.text.trim().isNotEmpty,
    )) {
      for (var i = 0; i < blocks.length; i++) {
        if (blocks[i] case HeadingBlock(:final text, :final alignment)) {
          blocks[i] = ParagraphBlock(
            hasAuthoredFontSize: blocks[i].hasAuthoredFontSize,
            text: text,
            alignment: alignment,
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
      pageBreakBefore: pageBreakBefore.where((i) => i > 0 && i < blocks.length),
    );
    if (_retainPresentationInputs &&
        !_renderingForImport &&
        doc.body!.text.length <= 2000 &&
        !hasNativeAudio(doc.body)) {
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
