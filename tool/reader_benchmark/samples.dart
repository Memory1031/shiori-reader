import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:html/dom.dart' as dom;
import 'package:shiori/data/html/native_css.dart';
import 'package:shiori/data/local/epub/epub_parser.dart';
import 'package:shiori/data/local/epub/epub_zip.dart';
import 'package:shiori/domain/models/models.dart';

import '../../test/data/local/support/epub_fixtures.dart';

final _book = NovelKey(sourceId: SourceId('local'), novelId: 'a' * 64);

String _text(Random random, int length) => String.fromCharCodes(
  List.generate(length, (_) => 0x4e00 + random.nextInt(2000)),
);

const textSeed = 42, chapterLength = 12000;
const chunkLimit = 800, edgeLimit = 16;
const chunkCases = {
  'plain': (spans: 0, paragraphs: 1),
  'bold60': (spans: 60, paragraphs: 1),
  'bold300': (spans: 300, paragraphs: 1),
  'bold600': (spans: 600, paragraphs: 1),
  'bold1200': (spans: 1200, paragraphs: 1),
  'bold600-short': (spans: 600, paragraphs: 120),
};

/// Parse once outside the timer. Reject a generator or parser that lost styles.
ChapterContent richChapter({required int spans, required int paragraphs}) {
  final text = _text(Random(textSeed), chapterLength);
  final body = StringBuffer();
  final length = text.length ~/ paragraphs;
  for (var start = 0; start < text.length; start += length) {
    body.write('<p>');
    if (spans == 0) {
      body.write(text.substring(start, start + length));
    } else {
      final stride = text.length ~/ spans;
      for (var i = start; i < start + length; i += stride) {
        body.write('<b>${text.substring(i, i + 2)}</b>');
        body.write(text.substring(i + 2, i + stride));
      }
    }
    body.write('</p>');
  }
  final files = epubFiles(toc: false)
    ..['OPS/text/a.xhtml'] = utf8.encode('<html><body>$body</body></html>');
  final chapter = EpubParser(
    zipFiles(files),
    _book,
    'sample.epub',
  ).parse().content.chapters.first;
  final blocks = chapter.blocks.cast<ParagraphBlock>();
  final styles = blocks.expand((b) => b.inlineStyles);
  if (blocks.length != paragraphs ||
      blocks.map((b) => b.text).join() != text ||
      styles.length != spans ||
      styles.any((s) => s.bold != true || s.length != 2)) {
    throw StateError(
      'Unexpected sample: $spans spans / $paragraphs paragraphs',
    );
  }
  return chapter;
}

/// Each special range straddles a 16-code-point boundary. An ordinary style
/// may split, unlike a short superscript or a two-line stack.
Map<String, ChapterContent> edgeCases() {
  ChapterContent sample(String id, ParagraphBlock block, {bool txt = false}) =>
      ChapterContent(
        key: ChapterKey(novelKey: _book, chapterId: id),
        title: id,
        blocks: [block],
        lineSeparated: txt,
      );
  final lead = '前' * 15;
  final tail = '后' * 20;
  final styled = '$lead跨界字$tail';
  return {
    'combining': sample(
      'combining',
      ParagraphBlock(text: '${lead}e\u0301$tail'),
    ),
    'emoji': sample('emoji', ParagraphBlock(text: '$lead👩‍👩‍👧‍👦$tail')),
    'ruby': sample(
      'ruby',
      ParagraphBlock(
        text: '$lead漢字$tail',
        inlineRuby: [InlineRuby(start: 15, length: 2, annotation: 'かんじ')],
      ),
    ),
    'stack': sample(
      'stack',
      ParagraphBlock(
        text: '${lead}ab\n上下$tail',
        inlineStacks: [InlineStack(start: 15, length: 5, separator: 17)],
      ),
    ),
    'superscript': sample(
      'superscript',
      ParagraphBlock(
        text: styled,
        inlineStyles: [
          InlineTextStyle(start: 15, length: 3, superscript: true),
        ],
      ),
    ),
    'cross-style': sample(
      'cross-style',
      ParagraphBlock(
        text: styled,
        inlineStyles: [InlineTextStyle(start: 15, length: 3, bold: true)],
      ),
    ),
    'txt': sample('txt', ParagraphBlock(text: '$lead行\n'), txt: true),
    'label': sample(
      'label',
      ParagraphBlock(text: '$lead末尾标记', trailingLabelStart: 15),
    ),
    'table': sample(
      'table',
      ParagraphBlock(
        text: styled,
        tableRow: TableRowLayout(
          group: 0,
          leftEnd: 16,
          rightStart: 17,
          leftWidthEm: 4,
          leftPaddingEm: 0,
          rightPaddingEm: 0,
          dividerWidth: 0,
          dividerColor: 0,
        ),
      ),
    ),
  };
}

const cssCases = {
  'base': (prefix: '', count: 0),
  'bare200': (prefix: '.extra', count: 200),
  'compound50': (prefix: 'p.extra', count: 50),
  'compound200': (prefix: 'p.extra', count: 200),
  'compound500': (prefix: 'p.extra', count: 500),
  'matched': (prefix: 'p.used', count: 1),
};
const cssSeed = 45,
    chapterCount = 24,
    paragraphCount = 120,
    paragraphLength = 48;
final _paragraphs = () {
  final random = Random(cssSeed);
  return List.generate(
    chapterCount * paragraphCount,
    (_) => _text(random, paragraphLength),
  );
}();

Uint8List cssBook(String name) {
  final files = epubFiles(toc: false)
    ..remove('OPS/text/a.xhtml')
    ..remove('OPS/text/b.xhtml');
  final opf = utf8.decode(files['OPS/book.opf']!).split('<manifest>').first;
  final manifest = StringBuffer(), spine = StringBuffer();
  for (var i = 0; i < chapterCount; i++) {
    manifest.write(
      '<item id="c$i" href="c$i.xhtml" media-type="application/xhtml+xml"/>',
    );
    spine.write('<itemref idref="c$i"/>');
    final body = _paragraphs
        .getRange(i * paragraphCount, (i + 1) * paragraphCount)
        .map((p) => '<p class="used">$p</p>')
        .join();
    files['OPS/c$i.xhtml'] = utf8.encode(
      '<html xmlns="http://www.w3.org/1999/xhtml"><head><link rel="stylesheet" href="s.css"/></head><body>$body</body></html>',
    );
  }
  files['OPS/book.opf'] = utf8.encode(
    '$opf<manifest><item id="cover" href="images/星 空.png" media-type="image/png" properties="cover-image"/>'
    '<item id="s" href="s.css" media-type="text/css"/>$manifest</manifest><spine>$spine</spine></package>',
  );
  final (:prefix, :count) = cssCases[name]!;
  final extra = name == 'matched'
      ? '$prefix{font-style:italic;}'
      : List.generate(count, (i) => '$prefix$i{font-style:italic;}').join('\n');
  files['OPS/s.css'] = utf8.encode('.used{font-weight:bold;}$extra');
  return zipFiles(files);
}

ParsedEpub parseBook(Uint8List bytes) =>
    EpubParser(bytes, _book, 'demo.epub').parse(retainPresentationInputs: true);

class _CountingDocument extends dom.Document {
  int queries = 0;

  @override
  List<dom.Element> querySelectorAll(String selector) {
    queries++;
    return super.querySelectorAll(selector);
  }
}

/// Replay only the native style pass outside the timed parse. Count all
/// document queries, including class discovery, inline styles and images.
int cssDocumentQueries(Uint8List bytes) {
  final zip = EpubZip(bytes);
  final sheet = utf8.decode(zip.read('OPS/s.css'));
  var queries = 0;
  for (var i = 0; i < chapterCount; i++) {
    final page = dom.Document.html(utf8.decode(zip.read('OPS/c$i.xhtml')));
    final doc = _CountingDocument()..append(page.documentElement!);
    epubTextStyles(doc, [sheet]);
    queries += doc.queries;
  }
  return queries;
}

void checkCss(String name, ParsedEpub result) {
  final chapters = result.content.chapters;
  if (chapters.length != chapterCount ||
      chapters.any((c) => c.blocks.length != paragraphCount)) {
    throw StateError('$name: chapter or paragraph count changed');
  }
  for (final (i, block) in chapters.expand((c) => c.blocks).indexed) {
    final style = block.inlineStyles.single;
    if ((block as ParagraphBlock).text != _paragraphs[i] ||
        style.start != 0 ||
        style.length != paragraphLength ||
        style.bold != true ||
        (style.italic == true) != (name == 'matched')) {
      throw StateError('$name: text or CSS changed at paragraph $i');
    }
  }
}
