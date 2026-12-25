import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/data/local/book_decoder.dart';
import 'package:shiori/data/local/epub/epub_parser.dart';
import 'package:shiori/data/local/epub/epub_trace.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/contracts/local_book_decoder.dart';
import 'package:shiori/domain/models/models.dart';

import 'epub_html_links_test.dart' show htmlLinkFiles;
import 'epub_svg_links_test.dart' show svgLinksParser;
import 'support/epub_fixtures.dart';
import 'support/oriented_jpeg.dart';

class _Session implements LocalImportSession, EpubPresentationSession {
  _Session(this.bytes, {this.mismatchAt})
    : key = LocalBookIdentity.book(sha256.convert(bytes).toString());
  final Uint8List bytes;
  final int? mismatchAt;
  @override
  final NovelKey key;
  int opens = 0, handoffs = 0;
  final written = <String>[];
  (LocalBookContent, Map<String, String>)? artifacts;
  @override
  Stream<List<int>> openOriginal() {
    opens++;
    return Stream.value(bytes);
  }

  @override
  Future<MediaRef> writeMedia(Stream<List<int>> chunks) async {
    final digest = (await sha256.bind(chunks).first).toString();
    written.add(digest);
    final id = written.length == mismatchAt ? written.first : digest;
    return MediaRef(sourceId: key.sourceId, mediaId: '${key.novelId}/$id');
  }

  @override
  void acceptPresentations((LocalBookContent, Map<String, String>)? value) {
    handoffs++;
    artifacts = value;
  }
}

void main() {
  test('a mismatched second write stops the presentation handoff', () async {
    final files = epubFiles()
      ..['OPS/images/extra.jpg'] = plainOrientationJpeg()
      ..['OPS/text/b.xhtml'] = utf8.encode(
        '<html><body><img src="../images/extra.jpg"/></body></html>',
      );
    final session = _Session(zipFiles(files), mismatchAt: 2);
    await expectLater(
      const BookDecoder().decode(
        session,
        format: LocalBookFormat.epub,
        filename: 'book.epub',
        cancellation: CancellationSource().token,
        chooseEncoding: (_) async => TxtEncoding.utf8,
      ),
      throwsA(
        isA<LocalParseException>().having(
          (e) => e.problem,
          'problem',
          LocalParseProblem.invalid,
        ),
      ),
    );
    expect(session.written.toSet(), hasLength(2));
    expect(session.handoffs, 0);
  });

  test('released media retains identity, dimensions and the byte budget', () {
    final extra = plainOrientationJpeg();
    final files = epubFiles()
      ..['OPS/images/copy.png'] = tinyPng
      ..['OPS/images/extra.jpg'] = extra;
    final session = _Session(zipFiles(files));
    final parser = EpubParser(session.bytes, session.key, 'book.epub');
    final parsed = parser.parse(retainPresentationInputs: true);
    final image = parsed.content.chapters.first.blocks
        .whereType<ImageBlock>()
        .single;
    expect(parsed.media.values.single, tinyPng);
    parser.releaseWrittenMedia();

    expect(parsed.media, isEmpty);
    expect(parser.media, isEmpty);
    expect(parser.imageSizes[image.media], (width: 1, height: 1));
    expect(parser.imageDisplaySizes[image.media], (width: 1, height: 1));
    expect(parser.mediaByPath['OPS/images/星 空.png'], image.media);
    // A different archive path bypasses the path cache, not deduplication.
    expect(parser.image('OPS/images/copy.png'), image.media);
    expect(parser.media, isEmpty);
    expect(parser.mediaSize, tinyPng.length);

    final discovered = parser.image('OPS/images/extra.jpg')!;
    expect(parser.media[discovered.mediaId.split('/').last], extra);
    expect(parser.mediaSize, tinyPng.length + extra.length);
  });

  final cases = <String, Uint8List Function()>{
    'ordinary': () => zipFiles(epubFiles()),
    'long ordinary chapters': () {
      final files = epubFiles();
      for (final name in ['a', 'b']) {
        files['OPS/text/$name.xhtml'] = utf8.encode(
          '<html><body><p>${'Native prose. ' * 400}</p></body></html>',
        );
      }
      return zipFiles(files);
    },
    'authored HTML links': () => zipFiles(htmlLinkFiles()),
    'SVG links, repeated spine and auxiliary targets': () => svgLinksParser(
      targets: [
        'b.xhtml#b',
        '../notes.xhtml#note',
        '#missing',
        'https://example.test',
      ],
      repeat: true,
    ).bytes,
  };
  for (final entry in cases.entries) {
    test(
      '${entry.key}: reuse preserves native output and legacy renditions',
      () async {
        final session = _Session(entry.value());
        final native = EpubParser(
          session.bytes,
          session.key,
          'book.epub',
        ).parse();
        final legacy = EpubParser(
          session.bytes,
          session.key,
          'book.epub',
          includePresentations: true,
        );
        final legacyContent = legacy.parse().content;
        final trace = EpubTraceCollector();
        final reused = EpubParser(
          session.bytes,
          session.key,
          'book.epub',
          trace: trace,
        );
        final parsed = reused.parse(retainPresentationInputs: true);
        final before = trace.events
            .where((e) => e['kind'] == 'document.output')
            .toList();
        final artifacts = reused.renderForImport(parsed.content);
        for (final event in before) {
          expect(
            trace.events.where(
              (e) =>
                  e['kind'] == 'document.output' &&
                  e['document'] == event['document'],
            ),
            hasLength(1),
          );
        }
        expect(artifacts.$2, legacy.presentations);
        expect(jsonEncode(artifacts.$2), jsonEncode(legacy.presentations));
        expect(
          artifacts.$1.links
              .where((l) => l.region != null)
              .map((l) => l.toJson()),
          legacyContent.links
              .where((l) => l.region != null)
              .map((l) => l.toJson()),
        );
        final decoded = await const BookDecoder().decode(
          session,
          format: LocalBookFormat.epub,
          filename: 'book.epub',
          cancellation: CancellationSource().token,
          chooseEncoding: (_) async => TxtEncoding.utf8,
        );
        expect(decoded.chapters, native.content.chapters);
        expect(decoded.auxiliaryChapters, native.content.auxiliaryChapters);
        expect(
          decoded.navigation.map((n) => n.toJson()),
          native.content.navigation.map((n) => n.toJson()),
        );
        expect(
          decoded.links.map((l) => l.toJson()),
          native.content.links.map((l) => l.toJson()),
        );
        expect(session.opens, 1);
        expect(session.written, native.media.keys);
        expect(session.handoffs, 1);
        expect(session.artifacts!.$2, legacy.presentations);
        // Compare all deferred links, not just the SVG regions shared with
        // the single-pass renderer.
        expect(
          session.artifacts!.$1.links.map((link) => link.toJson()),
          artifacts.$1.links.map((link) => link.toJson()),
        );
        expect(
          session.artifacts!.$1.auxiliaryChapters,
          artifacts.$1.auxiliaryChapters,
        );
      },
    );
  }

  test(
    'optional resource failure retains native content and records a failed rendition attempt',
    () async {
      final files = epubFiles();
      files['OPS/text/a.xhtml'] = utf8.encode(
        '''<html><head><style>
.unused{background-image:url(../oversized.woff2)}
</style></head><body><p style="position:absolute">Native fallback.</p></body></html>''',
      );
      files['OPS/oversized.woff2'] = Uint8List(8 * 1024 * 1024 + 1);
      final session = _Session(zipFiles(files, compress: false));
      final native = EpubParser(
        session.bytes,
        session.key,
        'book.epub',
      ).parse().content;
      final result = await const BookDecoder().decode(
        session,
        format: LocalBookFormat.epub,
        filename: 'book.epub',
        cancellation: CancellationSource().token,
        chooseEncoding: (_) async => TxtEncoding.utf8,
      );
      expect(result.chapters, native.chapters);
      expect(session.handoffs, 1);
      expect(session.artifacts, isNull);
    },
  );
}
