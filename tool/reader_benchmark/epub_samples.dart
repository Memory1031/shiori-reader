import 'dart:convert';
import 'dart:typed_data';

import '../../test/data/local/support/authored_epub.dart';
import '../../test/data/local/support/epub_fixtures.dart';
import '../../test/data/local/support/mixed_epub_fixture.dart';
import '../../test/data/local/support/synthetic_audio.dart';
import '../../test/data/local/support/synthetic_font.dart';

/// Self-authored inputs only. Save the original ZIP bytes once: repacking a
/// fixture can change its identity even when the XHTML has not changed.
Map<String, Uint8List> epubSamples() => {
  'navigation': zipFiles(epubFiles()),
  'authored': authoredEpub(),
  'repeated': zipFiles(mixedEpub(repeat: true)),
  'inline': _inline(),
  'front': _front(),
  'styles': _styles(),
  'hotspot': _hotspot(),
  'audio': audioEpubBytes(
    '<p>Before</p><audio controls src="../audio/test.wav"></audio>'
    '<audio controls src="missing.wav"></audio><p>After</p>',
  ),
  'fixed-text': zipFiles(mixedEpub(body: '<p>Fixed text</p>')),
  'too-deep': zipFiles(
    epubFiles()
      ..['OPS/text/a.xhtml'] = utf8.encode(
        '<html><body>${'<div>' * 130}<p>Nested</p>${'</div>' * 130}</body></html>',
      ),
  ),
};

Uint8List _inline() {
  final files = epubFiles();
  files['OPS/text/a.xhtml'] = utf8.encode('''
<html xmlns:epub="http://www.idpf.org/2007/ops"><body>
<h1 id="one">序章</h1><p>😀前<ruby>星<rt>ほし</rt></ruby><sup>注</sup>
<span style="display:inline-block;text-align:center;text-indent:0;line-height:1em">上<br/>下</span>尾</p>
<p><br/></p><p><a href="#two">同章</a>、<a href="b.xhtml#b">跨章</a>、
<a epub:type="noteref" href="#note">1</a></p>
<aside hidden epub:type="footnote" id="note"><p>第一行</p><p>第二行</p></aside>
<p style="break-before:page" id="two">${'长段落😀' * 3000}</p>
</body></html>''');
  return zipFiles(files);
}

Uint8List _front() {
  final files = epubFiles(ncx: true);
  files['OPS/book.opf'] = utf8.encode(
    utf8
        .decode(files['OPS/book.opf']!)
        .replaceFirst('</manifest>', '''
<item id="front" href="text/front.xhtml" media-type="application/xhtml+xml"/>
<item id="extra" href="text/extra.xhtml" media-type="application/xhtml+xml"/>
</manifest>''')
        .replaceFirst(
          '<itemref idref="a"/>',
          '<itemref idref="front"/><itemref idref="a"/><itemref idref="extra" linear="no"/>',
        ),
  );
  files['OPS/text/front.xhtml'] = utf8.encode(
    '<html xmlns:epub="http://www.idpf.org/2007/ops"><body epub:type="cover"><img src="../images/星 空.png"/></body></html>',
  );
  files['OPS/text/extra.xhtml'] = utf8.encode(
    '<html><body><p id="x">附录</p></body></html>',
  );
  files['OPS/text/a.xhtml'] = utf8.encode(
    '<html><body><h1 id="one">前言</h1><p id="two"><a href="extra.xhtml#x">附录</a></p></body></html>',
  );
  return zipFiles(files);
}

Uint8List _styles() {
  final files = epubFiles();
  files['OPS/fonts/fixture.ttf'] = syntheticFont(cjk: true);
  files['OPS/style.css'] = utf8.encode(
    '@import "base.css"; @import "absent.css";'
    '@font-face{font-family:Fixture;src:url(fonts/fixture.ttf)}'
    'p.used{font-family:Fixture;color:blue}',
  );
  files['OPS/base.css'] = utf8.encode(
    '@import "style.css"; @media screen{p.missing,p.used{color:red!important}}',
  );
  for (final id in ['a', 'b']) {
    files['OPS/text/$id.xhtml'] = utf8.encode(
      '<html><head><link rel="stylesheet" href="../style.css"/></head>'
      '<body><p id="$id" class="used">样本 $id</p><img src="missing.png"/></body></html>',
    );
  }
  return zipFiles(files);
}

Uint8List _hotspot() {
  final files = epubFiles();
  files['OPS/text/a.xhtml'] = utf8.encode('''
<html><body><svg xmlns="http://www.w3.org/2000/svg" viewBox="10 20 100 200">
<image x="10" y="20" width="100" height="200" href="../images/星 空.png"/>
<a href="b.xhtml#b"><rect x="10" y="60" width="30" height="10" fill-opacity="0"/>
<text x="10" y="65">Go</text></a></svg></body></html>''');
  return zipFiles(files);
}
