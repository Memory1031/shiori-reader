import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/data/local/epub/epub_parser.dart';
import 'package:shiori/domain/models/models.dart';
import 'support/epub_fixtures.dart';

void main() {
  test('retain EPUB native and special page output', () {
    final data = <Object?>[];
    for (final body in [
      null,
      '<style>div{border:2px solid red}p{padding:1em;text-align:center}section{break-after:page}figure{height:100vh}</style><div><p id="one">A😀<em>B</em></p><p>two</p></div><section>foo</section><figure><img src="../images/%E6%98%9F%20%E7%A9%BA.png"/></figure>',
      '<div style="position:absolute;top:20px"><p id="one">Title</p></div>',
    ]) {
      final files = epubFiles();
      if (body != null) {
        files['OPS/text/a.xhtml'] = utf8.encode(
          '<html><body>$body</body></html>',
        );
      }
      final parser = EpubParser(
        zipFiles(files),
        NovelKey(sourceId: SourceId('local'), novelId: 'baseline'),
        'fixture',
        includePresentations: true,
      );
      final b = parser.parse();
      data.add([
        b.content.chapters.map((c) => c.toJson()).toList(),
        parser.presentations,
        b.content.navigation
            .expand((n) => [n, ...n.children])
            .map((n) => [n.title, n.blockKey])
            .toList(),
        b.media,
      ]);
    }
    final expected = jsonDecode(
      File(
        'test/data/local/support/native_css_baseline.json',
      ).readAsStringSync(),
    );
    expect(jsonDecode(jsonEncode(data)), expected);
  });
}
