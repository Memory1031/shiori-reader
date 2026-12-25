import 'dart:convert';
import 'package:shiori/domain/bookmark_position.dart';
import 'package:shiori/features/reader/position/position_resolver.dart';
import 'package:shiori/features/reader/viewport/block_style.dart';
import 'package:shiori/features/reader/viewport/reader_box.dart'
    show readerBlockBoxes;
import 'package:flutter/material.dart'
    show Alignment, TextStyle, TextScaler, TextAlign, TextDirection, Size;
import 'dart:io';
import 'package:shiori/features/reader/reader_image.dart';
import 'package:shiori/data/local/database/user_database.dart'
    show UserDatabase;
import 'package:shiori/data/repositories/library_repository.dart';
import 'package:shiori/data/local/library_rows.dart';
import 'package:shiori/data/local/record_codec.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/data/local/database/cache_database.dart';
import 'package:shiori/data/local/novel_record_store.dart';
import 'package:shiori/data/repositories/novel_repository.dart';
import 'package:shiori/data/sources/source_registry.dart';
import 'package:shiori/data/network/request_scheduler.dart';
import 'package:shiori/data/sources/lightnovel/lightnovel_source.dart';
import 'package:shiori/data/sources/lightnovel/lightnovel_identity.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/shared/app_logger.dart';
import '../../network/network_test_support.dart';
import 'package:shiori/data/cache/reading_prefetch.dart';
import 'package:shiori/data/cache/cache_policy.dart';
import '../../cache/reading_prefetch_test.dart' as prefetch;

import '../../local/epub_structure_test.dart' as epub;
import '../../local/support/epub_fixtures.dart';

void main() {
  late RequestScheduler scheduler;
  late LightNovelSource source;
  late TestAdapter adapter;
  late Map<String, dynamic> data;
  final key = lightNovelChapterKey(lightNovelKey(31607), 309555);
  final token = CancellationSource().token;
  setUp(() {
    scheduler = RequestScheduler(startInterval: Duration.zero);
    data = {
      'book_id': 31607,
      'chapter_id': 309555,
      'title': 'Synthetic chapter',
      'locked': 0,
      'body_snapshot': {'body_html': '<p>Text</p>', 'body_text': 'Text'},
    };
    adapter = TestAdapter(
      (_) =>
          response(bytes: utf8.encode(jsonEncode({'code': 0, 'data': data}))),
    );
    source = LightNovelSource(
      scheduler: scheduler,
      logger: AppLogger(),
      adapter: adapter,
    );
  });
  tearDown(() {
    source.close();
    scheduler.close();
  });
  Future<ChapterContent> load() async =>
      (await source.getChapter(key, cancellation: token)
              as Success<ChapterContent>)
          .value;
  ChapterContent localChapter(String body) {
    final files = epubFiles();
    files['OPS/text/a.xhtml'] = utf8.encode('<html><body>$body</body></html>');
    return epub.parse(files).content.chapters.first;
  }

  test(
    'hanging indent preserves the empty online paragraph without decorating it',
    () async {
      data['body_snapshot']['body_html'] =
          '<style>p{margin-left:2em;text-indent:-2em}</style><p>甲</p><p></p><p>乙</p>';
      final blocks = (await load()).blocks.cast<ParagraphBlock>();
      expect(blocks.map((b) => b.text), ['甲', '', '乙']);
      expect(blocks.map((b) => b.hangingIndentEm), [2, null, 2]);
    },
  );

  test(
    'container text retains its own frame and explicit start wins over heading defaults',
    () async {
      const body =
          '<h4 style="text-align:left">标题</h4><main style="text-align:center;border:1px solid red">甲</main><p>乙</p>';
      data['body_snapshot']['body_html'] = body;
      for (final chapter in [await load(), localChapter(body)]) {
        final heading = chapter.blocks.first as HeadingBlock;
        expect(heading.authoredAlignment, ParagraphAlignment.start);
        expect(
          readerBlockAlign(heading, chapter: chapter.key),
          TextAlign.start,
        );
        final p = chapter.blocks[1] as ParagraphBlock;
        expect(p.text, '甲');
        expect(p.effectiveAlignment, ParagraphAlignment.center);
        expect(p.box?.borders?.top?.color, 0xffff0000);
        expect(chapter.blocks[2].box, isNull);
      }
      for (final declaration in [' style="text-align:left"', '']) {
        final h = '<h2$declaration>标题</h2><p>正文</p>';
        data['body_snapshot']['body_html'] = h;
        for (final c in [await load(), localChapter(h)]) {
          expect(
            readerBlockAlign(c.blocks.first, chapter: c.key),
            declaration.isEmpty ? TextAlign.center : TextAlign.start,
          );
        }
      }
    },
  );

  test('CSS size or parent alignment preserves HTML image dimensions', () async {
    for (final (body, expectedSize, centered) in [
      (
        '<style>img{height:50px}</style><img width="100" height="200" src="SRC"/>',
        const Size(100, 50),
        false,
      ),
      (
        '<div style="text-align:center"><span><img width="100" height="200" src="SRC"/></span></div>',
        const Size(100, 200),
        true,
      ),
    ]) {
      data['body_snapshot']['body_html'] = body.replaceFirst(
        'SRC',
        '/img/image.png',
      );
      for (final c in [
        await load(),
        localChapter(
          body.replaceFirst('SRC', '../images/%E6%98%9F%20%E7%A9%BA.png'),
        ),
      ]) {
        final geometry = readerImageForColumn(
          c.blocks.single as ImageBlock,
          width: 400,
          height: 600,
          style: const TextStyle(fontSize: 20),
          scaler: TextScaler.noScaling,
          direction: TextDirection.ltr,
          content: c,
          blockIndex: 0,
          knownSize: const Size.square(800),
        );
        expect(geometry.size, expectedSize);
        if (centered) expect(geometry.alignment, Alignment.center);
      }
    }
  });

  test('sized figures preserve the child image frame in both readers', () async {
    const style = TextStyle(fontSize: 20);
    for (final declaration in [
      'width:300px',
      'max-width:75%',
      'height:100vh',
    ]) {
      final fullPage = declaration == 'height:100vh';
      final body =
          '<figure style="$declaration"><img width="100" height="200" src="SRC"/></figure>';
      data['body_snapshot']['body_html'] = body.replaceFirst('SRC', '/a.png');
      for (final c in [
        await load(),
        localChapter(
          body.replaceFirst('SRC', '../images/%E6%98%9F%20%E7%A9%BA.png'),
        ),
      ]) {
        final image = c.blocks.single as ImageBlock;
        if (!fullPage) {
          final boxes = readerBlockBoxes(
            image,
            400,
            style,
            TextScaler.noScaling,
            pageHeight: 600,
          );
          expect(boxes.outer?.contentWidth, 300);
        }
        final frame = readerImageForColumn(
          image,
          width: 400,
          height: 600,
          style: style,
          scaler: TextScaler.noScaling,
          direction: TextDirection.ltr,
          content: c,
          blockIndex: 0,
          knownSize: const Size(400, 800),
        );
        expect(frame.size, const Size(100, 200));
        if (fullPage) expect(image.sizing?.role, ImageRole.page);
        expect(image.sizing?.viewportPage, fullPage);
      }
    }
  });

  test(
    'captions honor hidden subtrees and visible descendants in the original DOM',
    () async {
      data['body_snapshot']['body_html'] =
          '<style>.hide{display:none}.invisible{visibility:hidden}</style>'
          '<figure><img src="/a.png"><figcaption class="hide">隐藏图注</figcaption></figure>'
          '<figure><img src="/b.png"><figcaption>甲<span class="hide">不显示</span><br>乙<span class="invisible">也不显示<b style="visibility:visible">丙</b></span></figcaption></figure>';
      expect(
        (await load()).blocks.whereType<ImageBlock>().map((b) => b.caption),
        [null, '甲\n乙丙'],
      );
    },
  );

  test('visible captions and headings survive an unrendered image', () async {
    for (final image in [
      '<img hidden src="/a.png">',
      '<span style="display:none"><img style="visibility:visible" src="/a.png"></span>',
      '<img style="visibility:hidden" src="/a.png">',
    ]) {
      const caption = '<figcaption>唯一可见的文字</figcaption>';
      for (final body in ['$image$caption', '$caption$image']) {
        data['body_snapshot']['body_html'] = '<figure>$body</figure>';
        expect(
          ((await load()).blocks.single as ParagraphBlock).text,
          '唯一可见的文字',
        );
      }
      data['body_snapshot']['body_html'] = '<h2>标题$image</h2><p>正文</p>';
      final blocks = (await load()).blocks;
      expect(blocks.map((b) => b.kind), ['heading', 'paragraph']);
      expect((blocks.first as HeadingBlock).text, '标题');
    }
    data['body_snapshot']['body_html'] =
        '<figure><figcaption>外层文字</figcaption><figure style="visibility:hidden">'
        '<figcaption style="visibility:visible">内层图注</figcaption>'
        '<img style="visibility:visible" src="/b.png"></figure></figure>';
    final blocks = (await load()).blocks;
    expect(blocks.map((b) => b.kind), ['paragraph', 'image']);
    expect((blocks.first as ParagraphBlock).text, '外层文字');
    expect((blocks.last as ImageBlock).caption, '内层图注');
  });

  test(
    'text color does not resize the single illustration in a chapter',
    () async {
      for (final body in [
        '<div style="color:red"><img width="100" height="200" src="/a.png"></div>',
        '<img style="color:red" width="100" height="200" src="/a.png">',
      ]) {
        data['body_snapshot']['body_html'] = body;
        final chapter = await load();
        final image = chapter.blocks.single as ImageBlock;
        expect(image.sizing, isNull);
        expect(
          readerImageForColumn(
            image,
            width: 400,
            height: 600,
            style: const TextStyle(fontSize: 20),
            scaler: TextScaler.noScaling,
            direction: TextDirection.ltr,
            content: chapter,
            blockIndex: 0,
          ).size,
          const Size(400, 600),
        );
      }
    },
  );

  test('visible empty caption retains a cached image bookmark exactly', () async {
    data['body_snapshot']['body_html'] =
        '<figure><img src="/a.png"><figcaption></figcaption></figure>';
    final fresh = await load();
    final image = fresh.blocks.single as ImageBlock;
    // The original online parser persisted an empty string, not a missing caption.
    final old = RecordCodec.readChapter(
      RecordCodec.chapter(
        ChapterContent(
          key: key,
          title: fresh.title,
          blocks: [ImageBlock(media: image.media, caption: '')],
        ),
      ),
    );
    final saved = BookmarkPositionIndex([old]).capture(
      key,
      ReaderPosition(
        contentRevision: old.contentRevision,
        blockKey: old.blocks.single.blockKey,
        blockIndex: 0,
        blockFraction: 0,
        chapterFraction: 0,
      ),
    )!;
    expect(image.caption, '');
    expect(image.blockKey, old.blocks.single.blockKey);
    expect(fresh.contentRevision, old.contentRevision);
    expect(
      BookmarkPositionIndex([fresh]).resolve(key, saved).location,
      BookmarkLocation.exact,
    );
    data['body_snapshot']['body_html'] =
        '<figure><img src="/a.png"><figcaption hidden></figcaption></figure>';
    expect(((await load()).blocks.single as ImageBlock).caption, isNull);
  });

  test(
    'evicting chapter cache keeps saved progress but never verifies a reused occurrence',
    () async {
      final db = CacheDatabase(NativeDatabase.memory()),
          users = UserDatabase(NativeDatabase.memory());
      final library = LocalLibraryRepository(users);
      final repo = DefaultNovelRepository(
        sources: SourceRegistry([source]),
        records: NovelRecordStore(db),
      );
      addTearDown(() async {
        await repo.close();
        await db.close();
        await users.close();
      });
      Future<ChapterContent> read(ReadMode mode) async =>
          (await repo.loadChapter(key, mode: mode, cancellation: token)
                  as Success<LoadResult<ChapterContent>>)
              .value
              .value;
      const body = '<p class="first">甲</p><p>乙</p><p>甲</p>';
      data['body_snapshot']['body_html'] = body;
      final old = await read(ReadMode.cacheFirst);
      final saved = ReaderPosition(
        contentRevision: old.contentRevision,
        blockKey: old.blocks.first.blockKey,
        blockIndex: 0,
        blockFraction: 0,
        chapterFraction: 0,
      );
      await writeProgressRow(
        users,
        ReadingProgress(
          snapshot: NovelSummary(key: key.novelKey, title: 'Book'),
          chapterKey: key,
          chapterOrdinalSnapshot: 0,
          catalogRevision: 'catalog',
          position: saved,
          completed: false,
          lastReadAt: DateTime.utc(2026),
        ),
        DateTime.utc(2026),
      );
      await db.customStatement('DELETE FROM chapter_cache');
      data['body_snapshot']['body_html'] =
          '<style>.first{display:none}</style>$body';
      await read(ReadMode.cacheFirst);
      final fresh = await read(ReadMode.cacheOnly);
      expect(fresh.blocks.last.blockKey, saved.blockKey);
      final retained =
          (await library.getProgress(key.novelKey, cancellation: token)
                  as Success<ReadingProgress?>)
              .value!
              .position;
      expect(retained, saved);
      final result = resolveReaderPosition(fresh, retained);
      expect(result.usedFallback, isTrue);
      expect(result.position.blockIndex, 0);
      expect(
        resolveReaderPosition(fresh, result.position).usedFallback,
        isFalse,
      );
    },
  );
  test('EPUB and online chapters preserve the mixed-selector cascade', () async {
    const body =
        '<style>'
        '@media screen{p.absent,p.used{font-weight:bold!important;color:blue}}'
        'p.used{font-weight:normal;color:red}'
        '@media print{p.used{font-style:italic!important;color:green}}'
        '</style><p class="other used">正文</p>';
    data['body_snapshot']['body_html'] = body;
    for (final chapter in [localChapter(body), await load()]) {
      final style = chapter.blocks.single.inlineStyles.single;
      expect(style.bold, isTrue);
      expect(style.italic, isNot(isTrue));
      expect(style.color, 0xffff0000);
    }
  });

  test('EPUB and online adapters agree on common prose semantics', () async {
    const body =
        '<h2>Heading</h2><p>A <span>B</span><br/>C</p><pre>  D\n E  </pre><p>tail</p>';
    data['body_snapshot']['body_html'] = body;
    final online = await load();
    final files = epubFiles();
    files['OPS/text/a.xhtml'] = utf8.encode('<html><body>$body</body></html>');
    final local = epub.parse(files).content.chapters.first;
    expect(
      online.blocks.map((e) => e.blockKey),
      local.blocks.map((e) => e.blockKey),
    );
  });

  test(
    'same selector DOM produces native text ranges, group geometry and page boundaries',
    () async {
      const css =
          '<style>body > div{border:2px solid red;padding:1em} .row{color:blue;color:red!important;text-indent:0;text-align:center} b em{font-weight:normal}figure{height:100vh}p.end{break-after:page}figure{break-before:page}</style>';
      const markup =
          '<div><p class="row">😀<b>甲<em>乙</em></b><ruby>雪<rt>ゆき</rt></ruby></p><p class="end">Second</p></div><figure><img src="IMAGE"/></figure><p>End</p>';
      data['body_snapshot']['body_html'] =
          css + markup.replaceFirst('IMAGE', '/img/a.png');
      final online = await load();
      final files = epubFiles();
      files['OPS/text/a.xhtml'] = utf8.encode(
        '<html><head>$css</head><body>${markup.replaceFirst('IMAGE', '../images/%E6%98%9F%20%E7%A9%BA.png')}</body></html>',
      );
      final local = epub.parse(files).content.chapters.first;
      expect(online.blocks.length, local.blocks.length);
      for (var i = 0; i < local.blocks.length; i++) {
        final a = online.blocks[i], b = local.blocks[i];
        expect(a.kind, b.kind);
        expect(a.inlineStyles, b.inlineStyles);
        expect(a.inlineRuby, b.inlineRuby);
        expect(a.box, b.box);
        expect(a.layout, b.layout);
        if (a is ParagraphBlock && b is ParagraphBlock) {
          expect(a.text, b.text);
          expect(a.effectiveAlignment, b.effectiveAlignment);
        }
        if (a is ImageBlock && b is ImageBlock) expect(a.sizing, b.sizing);
      }
      expect(online.blocks.first.box, isNotNull);
      final p = online.blocks.first as ParagraphBlock;
      expect(p.effectiveAlignment, ParagraphAlignment.center);
      expect(p.inlineRuby.single.start, 3);
      expect(
        p.inlineStyles.any(
          (r) => r.start == 2 && r.bold == false && r.italic == true,
        ),
        isTrue,
      );
      expect(online.pageBreakBefore, [2]);
      expect(online.pageBreakBefore, local.pageBreakBefore);
      expect((online.blocks[2] as ImageBlock).sizing!.viewportPage, isTrue);
      expect(
        ChapterContent.fromJson(jsonDecode(jsonEncode(online.toJson()))),
        online,
      );
    },
  );

  test(
    'author styling cannot replace online identity or fetch CSS assets',
    () async {
      const markup =
          '<p>　😀<strong>中文</strong></p><img src="/img/normal.png"/>';
      data['body_snapshot']['body_html'] = markup;
      final original = await load();
      data['body_snapshot']['body_html'] =
          '<link rel="stylesheet" href="https://other.invalid/s.css"><style>'
          '@import url(https://other.invalid/import.css);@font-face{font-family:X;src:url(https://other.invalid/font.ttf)}'
          'body>p{font-family:X;text-indent:0;background:red url(https://other.invalid/bg.jpg)}'
          '</style>$markup';
      final before = adapter.requests.length;
      final styled = await load();
      expect(adapter.requests.length, before + 1);
      expect(styled.contentRevision, original.contentRevision);
      expect(
        styled.blocks.expand((b) => b.mediaRefs),
        original.blocks.expand((b) => b.mediaRefs),
      );
      final p = styled.blocks.first as ParagraphBlock;
      // Drive the real prefetch planner: rejecting CSS URLs at parse time
      // must also keep them out of later image requests.
      final users = prefetch.GatedUsers();
      final coordinator = CacheCoordinator();
      final images = prefetch.Images();
      final engine = LocalReadingPrefetch(
        users: users,
        novels: prefetch.Novels(),
        images: images,
        coordinator: coordinator,
      );
      try {
        await engine.enter(styled, null);
        await prefetch.settle(engine);
        expect(images.calls, [
          original.blocks.whereType<ImageBlock>().single.media.mediaId,
        ]);
      } finally {
        await engine.close();
        await coordinator.close();
        await users.close();
      }
      expect(p.box?.backgroundColor, 0xffff0000);
      expect(p.leadingIndent, 1);
      expect(p.authoredIndent, 0);
      expect(
        readerIndentPrefix(
          p,
          true,
          350,
          const TextStyle(fontSize: 18),
          TextScaler.noScaling,
          chapter: key,
        ),
        '',
      );
      expect(p.inlineStyles.single.start, 1);
      expect(p.inlineStyles.single.length, 2);
      final pos = ReaderPosition(
        contentRevision: original.contentRevision,
        blockKey: original.blocks.first.blockKey,
        blockIndex: 0,
        blockFraction: .5,
        chapterFraction: .25,
      );
      expect(resolveReaderPosition(styled, pos).usedFallback, isFalse);
      final anchor = BookmarkPositionIndex([original]).capture(key, pos)!;
      expect(
        BookmarkPositionIndex([styled]).resolve(key, anchor).location,
        BookmarkLocation.exact,
      );
    },
  );

  test(
    'a known, unique old block restores precisely across online revisions',
    () async {
      data['body_snapshot']['body_html'] = '<p>甲</p><p>乙</p>';
      final old = await load();
      data['body_snapshot']['body_html'] = '<p>丙</p><p>甲</p><p>乙</p>';
      final fresh = (await load()).afterRefresh(old);
      final cached = ChapterContent.fromJson(
        jsonDecode(jsonEncode(fresh.toJson())),
      );
      final pos = ReaderPosition(
        contentRevision: old.contentRevision,
        blockKey: old.blocks.first.blockKey,
        blockIndex: 0,
        blockFraction: .5,
        chapterFraction: .25,
      );
      final result = resolveReaderPosition(cached, pos);
      expect(result.usedFallback, isFalse);
      expect(result.position.blockIndex, 1);
      expect(result.position.blockFraction, .5);
    },
  );
  test(
    'cached plain single image, capped boxes and hidden repeated anchors',
    () async {
      data['body_snapshot']['body_html'] =
          '<img width="320" height="480" src="/img/one.png"/>';
      expect(((await load()).blocks.single as ImageBlock).sizing, isNull);
      data['body_snapshot']['body_html'] =
          '<div style="max-height:100vh"><img src="/img/one.png"/></div><p>Text</p>';
      expect(
        ((await load()).blocks.first as ImageBlock).sizing?.viewportPage,
        isNot(true),
      );
      const body =
          '<p class="first">Repeat</p><p>Different</p><p>Repeat</p><p style="visibility:hidden">hidden<span style="visibility:visible">visible</span></p>';
      data['body_snapshot']['body_html'] = body;
      final old = await load();
      data['body_snapshot']['body_html'] =
          '<style>.first{display:none}</style>$body';
      final fresh = (await load()).afterRefresh(old);
      final chapter = ChapterContent.fromJson(
        jsonDecode(jsonEncode(fresh.toJson())),
      );
      expect(chapter.blocks.whereType<ParagraphBlock>().map((b) => b.text), [
        'Different',
        'Repeat',
        'visible',
      ]);
      final pos = ReaderPosition(
        contentRevision: old.contentRevision,
        blockKey: old.blocks.first.blockKey,
        blockIndex: 0,
        blockFraction: 0,
        chapterFraction: 0,
      );
      expect(resolveReaderPosition(chapter, pos).usedFallback, isTrue);
      expect(
        BookmarkPositionIndex([chapter])
            .resolve(key, BookmarkPositionIndex([old]).capture(key, pos)!)
            .location,
        isNot(BookmarkLocation.exact),
      );
    },
  );
  test(
    'existing synthetic fixture keeps paragraph image and ruby order',
    () async {
      data['body_snapshot']['body_html'] = File(
        'test/fixtures/lightnovel/synthetic/chapter-shape.html',
      ).readAsStringSync();
      final result = await load();
      expect(result.blocks.map((b) => b.kind), [
        'paragraph',
        'paragraph',
        'paragraph',
        'image',
        'paragraph',
      ]);
      expect((result.blocks[2] as ParagraphBlock).text, '一个语义段落包含测试注音。');
      expect(result.blocks[2].inlineRuby.single.annotation, 'test');
      expect((result.blocks[3] as ImageBlock).alt, '合成测试插图');
      expect(
        jsonDecode(utf8.decode(adapter.requests.single.data as List<int>)),
        {'book_id': '31607', 'chapter_id': '309555'},
      );
    },
  );
  test(
    'long semantic paragraph stays whole through codec, stable revision and duplicates',
    () async {
      final long = List.filled(20000, '长段，标点。').join();
      data['body_snapshot']['body_html'] =
          '<p>$long</p><p>repeat</p><p>repeat</p>';
      final a = await load(), b = await load();
      expect(a.blocks.length, 3);
      expect((a.blocks.first as ParagraphBlock).text, long);
      expect(a.blocks[1].blockKey, isNot(a.blocks[2].blockKey));
      expect(a.contentRevision, b.contentRevision);
      expect(ChapterContent.fromJson(a.toJson()), a);
    },
  );
  test(
    'empty lines, indent, headings, divider, emphasis and unknown inline text survive',
    () async {
      data['body_snapshot']['body_html'] =
          '<h2>Heading</h2><p>　　A<br>B &amp; C<strong>!</strong><custom>D</custom></p><p></p><hr><p>End</p>';
      final result = await load();
      expect(result.blocks.map((b) => b.kind), [
        'heading',
        'paragraph',
        'paragraph',
        'divider',
        'paragraph',
      ]);
      expect((result.blocks[1] as ParagraphBlock).leadingIndent, 2);
      expect((result.blocks[1] as ParagraphBlock).text, 'A\nB & C!D');
      expect((result.blocks[2] as ParagraphBlock).text, '');
    },
  );
  test(
    'lazy image-only chapter and caption; URL signatures never enter semantic identity',
    () async {
      data['body_snapshot']['body_html'] =
          '<figure><img src="data:placeholder" data-src="https://api.lightnovel.fun/upload/a.jpg?m=secret&amp;t=1" width="100" height="200"><figcaption>Caption <b>one</b></figcaption></figure>';
      final a = await load();
      final image = a.blocks.single as ImageBlock;
      expect(image.caption, 'Caption one');
      expect(image.width, 100);
      data['body_snapshot']['body_html'] =
          (data['body_snapshot']['body_html'] as String)
              .replaceAll('secret', 'newsecret')
              .replaceAll('t=1', 't=2');
      final b = await load();
      expect(a.contentRevision, b.contentRevision);
      expect(jsonEncode(a.toJson()), isNot(contains('secret')));
    },
  );
  test(
    'inline images split surrounding text without dropping it, script/style discarded',
    () async {
      data['body_snapshot']['body_html'] =
          '<p>Before<img src="/img/a.png">After<a href="https://example.test">link</a></p><script>secret</script><style>bad</style>';
      final result = await load();
      expect(result.blocks.map((b) => b.kind), [
        'paragraph',
        'image',
        'paragraph',
      ]);
      expect((result.blocks.last as ParagraphBlock).text, 'Afterlink');
    },
  );
  test('locked, preview-only, blank and login forms fail', () async {
    data['locked'] = 1;
    expect(
      (await source.getChapter(key, cancellation: token) as Failure)
          .failure
          .kind,
      FailureKind.accessRestricted,
    );
    data['locked'] = 0;
    final snapshot = data.remove('body_snapshot');
    data['render_preview'] = snapshot;
    expect(await source.getChapter(key, cancellation: token), isA<Failure>());
    for (final body in [
      '   ',
      '<p> </p>',
      '<script>only</script>',
      '<form>Login</form>',
    ]) {
      data['body_snapshot'] = {'body_html': body};
      expect(await source.getChapter(key, cancellation: token), isA<Failure>());
    }
  });
  test(
    'bad images preserve prose and become non-fetchable placeholders',
    () async {
      for (final image in [
        '<img>',
        '<img src="http://api.lightnovel.fun/x">',
        '<img src="https://evil.test/x?secret=private">',
        '<img src="https://api.lightnovel.fun:444/x">',
        '<img src="https://api.lightnovel.fun/x#">',
        '<img src="https://[invalid">',
      ]) {
        data['body_snapshot'] = {
          'body_html': '<p>before</p>$image<p>after</p>',
        };
        final chapter = await load();
        expect(chapter.blocks.map((b) => b.kind), [
          'paragraph',
          'image',
          'paragraph',
        ]);
        expect((chapter.blocks.first as ParagraphBlock).text, 'before');
        expect((chapter.blocks.last as ParagraphBlock).text, 'after');
        final ref = (chapter.blocks[1] as ImageBlock).media;
        expect(ref.mediaId, startsWith('unavailable:v1:'));
        expect(jsonEncode(chapter.toJson()), isNot(contains('secret=private')));
        final before = adapter.requests.length;
        expect(
          await source.openMedia(ref, maxBytes: 1024, cancellation: token),
          isA<Failure>(),
        );
        expect(adapter.requests.length, before);
        expect(ChapterContent.fromJson(chapter.toJson()), chapter);
      }
    },
  );
  test('plain snapshot text fallback and pre-cancel', () async {
    data['body_snapshot'] = {'body_text': 'One\r\n\r\nTwo'};
    expect((await load()).blocks.map((b) => (b as ParagraphBlock).text), [
      'One',
      '',
      'Two',
    ]);
    final before = adapter.requests.length;
    expect(
      (await source.getChapter(
                key,
                cancellation: (CancellationSource()..cancel()).token,
              )
              as Failure)
          .failure
          .isCancellation,
      true,
    );
    expect(adapter.requests.length, before);
  });
  test('bad refresh cannot replace persisted good chapter', () async {
    final db = CacheDatabase(NativeDatabase.memory());
    final records = NovelRecordStore(db);
    final repo = DefaultNovelRepository(
      sources: SourceRegistry([source]),
      records: records,
    );
    try {
      final good =
          (await repo.loadChapter(
                    key,
                    mode: ReadMode.refresh,
                    cancellation: token,
                  )
                  as Success<LoadResult<ChapterContent>>)
              .value
              .value;
      data['body_snapshot'] = {'body_html': '<p> </p>'};
      final stale =
          (await repo.loadChapter(
                    key,
                    mode: ReadMode.refresh,
                    cancellation: token,
                  )
                  as Success<LoadResult<ChapterContent>>)
              .value;
      expect(stale.value, good);
      expect(stale.isStale, true);
      expect(
        (await records.readChapter(key, cancellation: token)
                as Success<StoredRecord<ChapterContent>?>)
            .value!
            .value,
        good,
      );
    } finally {
      await repo.close();
      await db.close();
    }
  });
}
