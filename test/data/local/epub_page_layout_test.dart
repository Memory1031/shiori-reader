import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/domain/models/models.dart';

import 'epub_authored_layout_test.dart' show authoredContent;

const image = '<img src="../images/%E6%98%9F%20%E7%A9%BA.png"/>';

void main() {
  test(
    'CSS page breaks preserve container edges and coalesce adjacent rules',
    () {
      const body =
          '<p style="break-before:page">First</p>'
          '<p class="end">Before section</p>'
          '<section style="break-before:page;page-break-after:always">'
          '<h2>Heading</h2><p>Inside section</p></section>'
          '<div hidden style="break-after:page">Hidden</div>'
          '<p class="reset">After section</p>'
          '<p class="same">Same page</p>'
          '<p style="break-inside:avoid;break-before:column">Another block</p>'
          '<span epub:type="pagebreak" role="doc-pagebreak" id="printed"></span>'
          '<p style="break-after:page">Last</p>';
      final chapter = authoredContent(
        body,
        '.end{break-after:page}.reset{break-before:page-break-invalid}'
        '.same{break-before:page;page-break-before:auto}',
      ).chapters.first;
      final plain = authoredContent(
        body.replaceAll(RegExp(r' style="[^"]+"'), ''),
      ).chapters.first;
      expect(chapter.pageBreakBefore, [2, 4]);
      expect(chapter.contentRevision, plain.contentRevision);
      expect(
        ChapterContent.fromJson(jsonDecode(jsonEncode(chapter.toJson()))),
        chapter,
      );
      expect(plain.pageBreakBefore, isEmpty);
      expect(plain.toJson(), isNot(contains('pageBreakBefore')));
    },
  );

  test('height evidence can identify pure full-page images anywhere in prose', () {
    final chapter = authoredContent(
      '<p>Before</p>'
          '<figure class="viewport">$image</figure><p>Text</p>'
          '<section class="viewport"><figure class="percentage">$image</figure></section>'
          '<div><figure class="percentage">$image</figure></div>'
          '<figure style="max-height:100vh">$image</figure>'
          '<figure class="viewport capped">$image</figure>'
          '<div style="height:20em"><figure class="viewport" style="max-height:100%">$image</figure></div>'
          '<figure class="viewport">$image<figcaption>Caption</figcaption></figure>'
          '<figure>$image</figure><h2>Heading following a PNG</h2>'
          '<div class="side-by-side viewport"><figure class="percentage">$image</figure><p>Alongside</p></div>'
          '<p>End</p>',
      '.viewport{height:100vh}.percentage{height:100%}'
          '.capped{max-height:20em}.side-by-side{display:flex}',
    ).chapters.first;
    final images = chapter.blocks.whereType<ImageBlock>().toList();
    expect(images.map((b) => b.sizing!.role), [
      ImageRole.page,
      ImageRole.page,
      ...List.filled(7, ImageRole.flow),
    ]);
    expect(images.where((b) => b.sizing!.viewportPage), images.take(2));
    expect(chapter.pageBreakBefore, isEmpty);
  });

  test(
    'explicit image breaks apply on the requested side without changing image role',
    () {
      final chapter = authoredContent(
        '<p>Before</p>'
        '${image.replaceFirst('<img', '<img style="break-before:page"')}'
        '<p>Between</p>'
        '<figure style="page-break-after:always">$image</figure>'
        '<p>After</p>',
      ).chapters.first;
      expect(chapter.pageBreakBefore, [1, 4]);
      expect(
        chapter.blocks.whereType<ImageBlock>().every(
          (b) => b.sizing!.role == ImageRole.flow,
        ),
        isTrue,
      );
    },
  );
}
