import 'dart:async';
import 'source_image_test.dart' show frames;
import 'dart:convert';
import 'package:shiori/data/media/local_image_repository.dart';
import 'package:shiori/features/reader/reader_image_preview.dart';
import 'package:shiori/shared/source_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/app.dart';
import 'package:shiori/app/routes.dart';
import 'package:shiori/data/local/epub/epub_parser.dart';
import 'package:shiori/data/repositories/local_reading_repository.dart';
import 'package:shiori/dev/fixtures.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/reader/book_reader_screen.dart';
import 'package:shiori/features/reader/continue_reading.dart';
import 'package:shiori/features/reader/reader_screen.dart';
import 'package:shiori/features/reader/viewport/page_turn.dart';
import 'package:shiori/features/local_books/local_catalog.dart';
import 'package:shiori/shared/widgets/book_list_tile.dart';
import '../../data/local/epub_front_matter_test.dart'
    show frontMatterFiles, page, picture;
import '../../data/local/support/epub_fixtures.dart';
import '../../data/local/support/mixed_epub_fixture.dart';
import '../../data/local/local_reading_test.dart' show ForbiddenOnline;

class MemoryBooks implements LocalBookStore {
  MemoryBooks(this.record, {this.media = const {}});
  final Map<String, Uint8List> media;
  @override
  Future<Result<Uint8List>> readMedia(
    MediaRef ref, {
    required CancellationToken cancellation,
  }) async => Success(media[ref.mediaId.split('/').last]!);
  final LocalBookRecord record;
  Completer<void>? delay;
  @override
  Future<Result<LocalBookRecord?>> read(
    NovelKey key, {
    required CancellationToken cancellation,
  }) async {
    await delay?.future;
    if (cancellation.isCancelled) {
      return Failure(
        AppFailure(kind: FailureKind.cancelled, operation: Operation.chapter),
      );
    }
    return Success(record);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  testWidgets(
    'first open starts at the first linear EPUB page and keeps the cover in contents',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = LocalBookIdentity.book('a' * 64);
      final parsed = EpubParser(
        zipFiles(
          frontMatterFiles(
            {
              'cover': page('Jacket', picture),
              'title': page(
                'Unknown',
                '<p>Edition details</p>',
                type: 'titlepage',
              ),
              'a': page('First', '<p>First chapter body.</p>'),
            },
            entries: const {'a': 'First'},
            guide: '<reference type="cover" href="text/cover.xhtml"/>',
            ncx: true,
            spine:
                '<itemref idref="cover" linear="no"/>'
                '<itemref idref="title"/><itemref idref="a"/>',
          ),
        ),
        key,
        'first-open.epub',
      ).parse();
      final book = parsed.content;
      final store = MemoryBooks(
        LocalBookRecord(
          content: book,
          format: LocalBookFormat.epub,
          importedAt: DateTime.utc(2026),
        ),
      );
      final library = FixtureLibraryRepository();
      addTearDown(library.close);
      final settings = FixtureSettingsStore();
      await settings.save(
        ReaderSettings(controlsHintSeen: true, pageTurn: PageTurnStyle.none),
        cancellation: CancellationSource().token,
      );
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('en'),
          routes: AppRoutes(
            home: (_) => ContinueReadingScreen(
              novel: key,
              repository: LocalReadingRepository(
                local: store,
                online: ForbiddenOnline(),
              ),
              library: library,
              settings: settings,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      ChapterKey activeChapter() => tester
          .widgetList<ReaderContentView>(find.byType(ReaderContentView))
          .singleWhere((view) => view.appearanceActive == true)
          .content
          .key;

      expect(activeChapter(), book.chapters[1].key);
      expect(
        find.textContaining('Edition details', findRichText: true),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(activeChapter(), book.chapters[2].key);

      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.list));
      await tester.pumpAndSettle();
      final contents = find.byType(LocalNavigationView);
      expect(
        find.descendant(of: contents, matching: find.text('Title page')),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(of: contents, matching: find.text('Cover')),
      );
      await tester.pumpAndSettle();
      expect(activeChapter(), book.chapters.first.key);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(activeChapter(), book.chapters[2].key);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
    testWidgets(
      'local contents turn by reading order on $platform',
      (tester) async {
        await tester.binding.setSurfaceSize(
          platform == TargetPlatform.windows
              ? const Size(1600, 900)
              : const Size(800, 600),
        );
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final files = epubFiles();
        files['OPS/text/a.xhtml'] = utf8.encode(
          '<html><body><h1>First</h1><p id="one">Anchor destination</p>'
          '${List.generate(60, (i) => '<p>Later $i. ${'Body text. ' * 20}</p>').join()}'
          '</body></html>',
        );
        final content = EpubParser(
          zipFiles(files),
          LocalBookIdentity.book('e' * 64),
          'direction.epub',
        ).parse().content;
        final store = MemoryBooks(
          LocalBookRecord(
            content: content,
            format: LocalBookFormat.epub,
            importedAt: DateTime.utc(2026),
          ),
        );
        final settings = FixtureSettingsStore();
        await settings.save(
          ReaderSettings(controlsHintSeen: true),
          cancellation: CancellationSource().token,
        );
        await tester.pumpWidget(
          ShioriApp(
            locale: const Locale('en'),
            routes: AppRoutes(
              home: (_) => BookReaderScreen(
                chapter: content.chapters.last.key,
                repository: LocalReadingRepository(
                  local: store,
                  online: ForbiddenOnline(),
                ),
                settings: settings,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        ReaderContentView view() =>
            tester.widget<ReaderContentView>(find.byType(ReaderContentView));
        Future<void> select(String label, int direction) async {
          if (find.byIcon(Icons.list).evaluate().isEmpty) {
            await tester.sendKeyEvent(LogicalKeyboardKey.f2);
            await tester.pumpAndSettle();
          }
          await tester.tap(find.byIcon(Icons.list));
          await tester.pumpAndSettle();
          final row = find.descendant(
            of: find.byType(LocalNavigationView),
            matching: find.text(label),
          );
          // Earlier TOC rows grow above the current-chapter scroll anchor.
          if (row.evaluate().isEmpty) {
            await tester.drag(
              find.descendant(
                of: find.byType(LocalNavigationView),
                matching: find.byType(CustomScrollView),
              ),
              const Offset(0, 250),
            );
            await tester.pumpAndSettle();
          }
          await tester.ensureVisible(row);
          store.delay = Completer<void>();
          await tester.tap(row);
          final waitBar = find.byKey(const ValueKey('cancel-chapter-turn'));
          for (var frame = 0; frame < 40; frame++) {
            await tester.pump(const Duration(milliseconds: 25));
            if (waitBar.evaluate().isNotEmpty) break;
          }
          expect(waitBar, findsOneWidget);
          final previous = view().content.key;
          store.delay!.complete();
          store.delay = null;
          final slots = find.ancestor(
            of: find.byType(ReaderContentView),
            matching: find.byType(PageTurnSlot),
          );
          for (var frame = 0; frame < 30; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
            if (tester
                .widgetList<PageTurnSlot>(slots)
                .any((slot) => slot.frame.turning)) {
              break;
            }
          }
          final turning = tester.widgetList<PageTurnSlot>(slots).toList();
          expect(turning, hasLength(2));
          for (final slot in turning) {
            expect(slot.frame.turning, isTrue);
            expect(slot.frame.direction, direction);
          }
          await tester.pumpAndSettle();
          expect(view().content.key, isNot(previous));
          expect(view().session!.startAtEnd, isFalse);
          expect(tester.takeException(), isNull);
        }

        // The fixture TOC lists chapter B before A; use spine reading order,
        // not TOC row order, while preserving each entry's fragment target.
        await select('第一段', -1);
        expect(view().content.key, content.chapters.first.key);
        expect(
          view().viewportController!.capture()!.blockKey,
          content.navigation.last.blockKey,
        );
        await select('先列第二章', 1);
        expect(view().content.key, content.chapters.last.key);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
      variant: TargetPlatformVariant({platform}),
    );
  }

  for (final ncx in [true, false]) {
    for (final toc in [true, false]) {
      testWidgets(
        'local chrome uses published ${ncx ? 'NCX' : 'nav'} title, toc=$toc',
        (tester) async {
          final files = epubFiles(ncx: ncx, toc: toc);
          files['OPS/text/a.xhtml'] = utf8.encode(
            '<html><body><p>第二十二章</p><h1>无头悬案</h1><p id="late">正文内容。</p></body></html>',
          );
          files['OPS/text/b.xhtml'] = utf8.encode(
            '<html><body><h1>后续故事</h1><p>下一章正文。</p></body></html>',
          );
          files['OPS/toc.ncx'] = utf8.encode(
            '''<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><navMap>
          <navPoint id="v"><navLabel><text>作品名称</text></navLabel><content src="text/a.xhtml"/>
            <navPoint id="a"><navLabel><text>第二十二章　无头悬案</text></navLabel><content src="text/a.xhtml"/>
              <navPoint id="s"><navLabel><text>正文小节</text></navLabel><content src="text/a.xhtml#late"/></navPoint>
            </navPoint>
            <navPoint id="b"><navLabel><text>第二十三章　后续故事</text></navLabel><content src="text/b.xhtml"/></navPoint>
          </navPoint></navMap></ncx>''',
          );
          files['OPS/nav.xhtml'] = utf8.encode(
            '''<html xmlns:epub="http://www.idpf.org/2007/ops"><body><nav epub:type="toc"><ol>
          <li><span>作品名称</span><ol>
            <li><a href="text/a.xhtml">第二十二章　无头悬案</a><ol><li><a href="text/a.xhtml#late">正文小节</a></li></ol></li>
            <li><a href="text/b.xhtml">第二十三章　后续故事</a></li>
          </ol></li></ol></nav></body></html>''',
          );
          final book = EpubParser(
            zipFiles(files),
            LocalBookIdentity.book('c' * 64),
            'titles.epub',
          ).parse().content;
          expect(book.catalog.flatChapters.first.title, '无头悬案');
          final library = FixtureLibraryRepository();
          addTearDown(library.close);
          final repository = LocalReadingRepository(
            local: MemoryBooks(
              LocalBookRecord(
                content: book,
                format: LocalBookFormat.epub,
                importedAt: DateTime.utc(2026),
              ),
            ),
            online: ForbiddenOnline(),
          );
          await tester.pumpWidget(
            ShioriApp(
              locale: const Locale('zh'),
              routes: AppRoutes(
                home: (_) => BookReaderScreen(
                  chapter: book.chapters.first.key,
                  repository: repository,
                  library: library,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          ReaderContentView view() =>
              tester.widget<ReaderContentView>(find.byType(ReaderContentView));
          final title = toc ? '第二十二章　无头悬案' : '无头悬案';
          expect(view().chapterTitle, title);
          // The published chapter title is in the toolbar, not the running header.
          await tester.sendKeyEvent(LogicalKeyboardKey.f2);
          await tester.pumpAndSettle();
          final heading = tester.widget<Text>(
            find.byKey(const ValueKey('reader-chapter-title')),
          );
          expect(heading.data, title);
          await view().session!.flushProgress();
          final saved =
              (await library.getProgress(
                        book.detail.summary.key,
                        cancellation: CancellationSource().token,
                      )
                      as Success<ReadingProgress?>)
                  .value!;
          expect(saved.chapterTitleSnapshot?.title, heading.data);
          view().actions.nextChapter!();
          await tester.pumpAndSettle();
          expect(view().chapterTitle, toc ? '第二十三章　后续故事' : '后续故事');
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        },
      );
    }
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
    testWidgets(
      'spine body files inherit title and contents selection on $platform',
      (tester) async {
        await tester.binding.setSurfaceSize(
          platform == TargetPlatform.windows
              ? const Size(1600, 900)
              : const Size(800, 600),
        );
        addTearDown(() => tester.binding.setSurfaceSize(null));
        // A common light-novel layout: navigation points at each chapter's
        // title page, and the body that follows is titled with the book name.
        const book = '明神凛音不会出错';
        String page(String body) =>
            '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>$book'
            '</title></head><body>$body</body></html>';
        final items = ['cover', 't1', 'b1', 't2', 'b2'];
        final files = <String, List<int>>{
          'mimetype': utf8.encode('application/epub+zip'),
          'META-INF/container.xml': utf8.encode(
            '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container">'
            '<rootfiles><rootfile full-path="OPS/book.opf" '
            'media-type="application/oebps-package+xml"/></rootfiles></container>',
          ),
          'OPS/book.opf': utf8.encode(
            '<package xmlns="http://www.idpf.org/2007/opf" version="3.0" '
            'unique-identifier="id"><metadata '
            'xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">'
            'ranges</dc:identifier><dc:title>$book</dc:title>'
            '<dc:language>zh</dc:language></metadata><manifest>'
            '<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" '
            'properties="nav"/>'
            '${[for (final i in items) '<item id="$i" href="text/$i.xhtml" media-type="application/xhtml+xml"/>'].join()}'
            '</manifest><spine>'
            '${[for (final i in items) '<itemref idref="$i"/>'].join()}'
            '</spine></package>',
          ),
          'OPS/nav.xhtml': utf8.encode(
            '<html xmlns:epub="http://www.idpf.org/2007/ops"><body>'
            '<nav epub:type="toc"><ol>'
            '<li><a href="text/t2.xhtml">第２话　逆鳞</a></li>'
            '<li><a href="text/t1.xhtml">第１话　证明</a></li>'
            '</ol></nav></body></html>',
          ),
          'OPS/text/cover.xhtml': utf8.encode(page('<p>封面</p>')),
          'OPS/text/t1.xhtml': utf8.encode(page('<p>第１话</p>')),
          'OPS/text/b1.xhtml': utf8.encode(page('<p>第１话　证明</p><p>第一话正文。</p>')),
          'OPS/text/t2.xhtml': utf8.encode(page('<p>第２话</p>')),
          'OPS/text/b2.xhtml': utf8.encode(page('<p>第２话　逆鳞</p><p>第二话正文。</p>')),
        };
        final content = EpubParser(
          zipFiles(files),
          LocalBookIdentity.book('d' * 64),
          'ranges.epub',
        ).parse().content;
        // The spine catalog alone would name the bodies after the book.
        expect(content.catalog.flatChapters.elementAt(2).title, book);
        final repository = LocalReadingRepository(
          local: MemoryBooks(
            LocalBookRecord(
              content: content,
              format: LocalBookFormat.epub,
              importedAt: DateTime.utc(2026),
            ),
          ),
          online: ForbiddenOnline(),
        );
        final library = FixtureLibraryRepository();
        addTearDown(library.close);
        final settings = FixtureSettingsStore();
        await settings.save(
          ReaderSettings(controlsHintSeen: true),
          cancellation: CancellationSource().token,
        );
        Widget app(ChapterKey chapter) => ShioriApp(
          locale: const Locale('zh'),
          routes: AppRoutes(
            home: (_) => BookReaderScreen(
              chapter: chapter,
              repository: repository,
              library: library,
              settings: settings,
            ),
          ),
        );
        await tester.pumpWidget(app(content.chapters.first.key));
        await tester.pumpAndSettle();
        ReaderContentView view() =>
            tester.widget<ReaderContentView>(find.byType(ReaderContentView));
        Future<void> checkContents(
          int chapterIndex,
          String? title, {
          bool select = false,
        }) async {
          final key = content.chapters[chapterIndex].key;
          expect(view().content.key, key);
          final position = view().viewportController!.capture();
          if (find.byIcon(Icons.list).evaluate().isEmpty) {
            await tester.sendKeyEvent(LogicalKeyboardKey.f2);
            await tester.pumpAndSettle();
          }
          await tester.tap(find.byIcon(Icons.list));
          await tester.pumpAndSettle();
          final selected = tester
              .widgetList<BookListItem>(
                find.descendant(
                  of: find.byType(LocalNavigationView),
                  matching: find.byType(BookListItem),
                ),
              )
              .where((tile) => tile.selected == true)
              .toList();
          expect(selected, hasLength(title == null ? 0 : 1));
          expect(
            find.descendant(
              of: find.byType(LocalNavigationView),
              matching: find.byIcon(Icons.menu_book_rounded),
            ),
            title == null ? findsNothing : findsOneWidget,
          );
          if (title != null) {
            expect(
              find.descendant(
                of: find.byWidget(selected.single),
                matching: find.text(title),
              ),
              findsOneWidget,
            );
            expect(
              find
                  .descendant(
                    of: find.byType(LocalNavigationView),
                    matching: find.text(title),
                  )
                  .hitTestable(),
              findsOneWidget,
            );
          }
          expect(view().content.key, key);
          expect(view().viewportController!.capture(), position);
          if (select) {
            await tester.tap(
              find.descendant(
                of: find.byType(LocalNavigationView),
                matching: find.text(title!),
              ),
            );
          } else {
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          }
          await tester.pumpAndSettle();
        }

        final titles = <String?>[view().chapterTitle];
        await checkContents(0, null);
        for (var i = 1; i < items.length; i++) {
          view().actions.nextChapter!();
          await tester.pumpAndSettle();
          titles.add(view().chapterTitle);
          await checkContents(i, i <= 2 ? '第１话　证明' : '第２话　逆鳞');
        }
        expect(titles, [
          // Before the first target nothing is inherited.
          book,
          '第１话　证明',
          '第１话　证明',
          '第２话　逆鳞',
          '第２话　逆鳞',
        ]);
        // Stepping back re-derives the same range title.
        view().actions.previousChapter!();
        await tester.pumpAndSettle();
        expect(view().chapterTitle, '第２话　逆鳞');
        await checkContents(3, '第２话　逆鳞');
        view().actions.previousChapter!();
        await tester.pumpAndSettle();
        expect(view().chapterTitle, '第１话　证明');
        await checkContents(2, '第１话　证明');
        await view().session!.flushProgress();
        final saved =
            (await library.getProgress(
                      content.chapters[2].key.novelKey,
                      cancellation: CancellationSource().token,
                    )
                    as Success<ReadingProgress?>)
                .value!;
        expect(saved.chapterKey, content.chapters[2].key);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await tester.pumpWidget(app(saved.chapterKey));
        await tester.pumpAndSettle();
        expect(view().initialPosition!.blockKey, saved.position.blockKey);
        await checkContents(2, '第１话　证明', select: true);
        expect(view().content.key, content.chapters[1].key);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
      variant: TargetPlatformVariant({platform}),
    );
  }

  testWidgets(
    'mixed fixed image pages participate in next and previous navigation',
    (tester) async {
      final key = LocalBookIdentity.book('b' * 64);
      final parsed = EpubParser(
        zipFiles(
          mixedEpub(
            body:
                '<main id="one"><svg><image href="../images/星 空.png"/>'
                '<a href="b.xhtml"><rect fill-opacity="0"/></a></svg></main>',
          ),
        ),
        key,
        'mixed.epub',
      ).parse();
      final content = parsed.content;
      final store = MemoryBooks(
        LocalBookRecord(
          content: content,
          format: LocalBookFormat.epub,
          importedAt: DateTime.now(),
        ),
        media: parsed.media,
      );
      final repository = LocalReadingRepository(
        local: store,
        online: ForbiddenOnline(),
      );
      final images = LocalImageRepository(
        local: store,
        online: ForbiddenOnline(),
      );
      final library = FixtureLibraryRepository();
      final settings = FixtureSettingsStore();
      await settings.save(
        ReaderSettings(mode: ReaderMode.paged, controlsHintSeen: true),
        cancellation: CancellationSource().token,
      );
      Widget app() => ShioriApp(
        locale: const Locale('en'),
        routes: AppRoutes(
          home: (_) => BookReaderScreen(
            chapter: content.chapters.first.key,
            repository: repository,
            images: images,
            library: library,
            settings: settings,
          ),
        ),
      );
      await tester.pumpWidget(app());
      await frames(tester);
      ReaderContentView view() =>
          tester.widget<ReaderContentView>(find.byType(ReaderContentView));
      final before = view().viewportController!.capture();
      await tester.tap(find.byType(SourceImage).first);
      await frames(tester);
      expect(find.byType(ReaderImagePreview), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await frames(tester);
      expect(view().viewportController!.capture(), before);
      await tester.pump(const Duration(seconds: 1));
      await view().session!.flushProgress();
      final saved =
          (await library.getProgress(
                    key,
                    cancellation: CancellationSource().token,
                  )
                  as Success<ReadingProgress?>)
              .value!;
      expect(saved.chapterKey, content.chapters.first.key);
      await tester.pumpWidget(const SizedBox());
      await frames(tester);
      await tester.pumpWidget(app());
      await frames(tester);
      expect(view().initialPosition!.blockKey, saved.position.blockKey);
      for (final index in [1, 2]) {
        view().actions.nextChapter!();
        await frames(tester);
        expect(view().content.key, content.chapters[index].key);
      }
      for (final index in [1, 0]) {
        view().actions.previousChapter!();
        await frames(tester);
        expect(view().content.key, content.chapters[index].key);
      }
      await tester.pumpWidget(const SizedBox());
      await frames(tester);
    },
  );

  for (final mode in [ReaderMode.paged]) {
    testWidgets(
      'local nested fragment, same chapter jump, previous/next and resume in ${mode.name}',
      (tester) async {
        final files = epubFiles();
        files['OPS/text/a.xhtml'] = utf8.encode(
          '<html><body><h1>First</h1><p id="one">Before target</p>${List.generate(50, (i) => '<p>Padding $i. ${'Offline body. ' * 10}</p>').join()}<h2 id="two">Anchor destination</h2><p>After target</p></body></html>',
        );
        final key = LocalBookIdentity.book('a' * 64);
        final content = EpubParser(
          zipFiles(files),
          key,
          'offline.epub',
        ).parse().content;
        final store = MemoryBooks(
          LocalBookRecord(
            content: content,
            format: LocalBookFormat.epub,
            importedAt: DateTime.now(),
          ),
        );
        final repository = LocalReadingRepository(
          local: store,
          online: ForbiddenOnline(),
        );
        final library = FixtureLibraryRepository();
        final settings = FixtureSettingsStore();
        await settings.save(
          ReaderSettings(mode: mode, controlsHintSeen: true),
          cancellation: CancellationSource().token,
        );
        Widget app({String? anchor}) => ShioriApp(
          locale: const Locale('en'),
          routes: AppRoutes(
            home: (_) => BookReaderScreen(
              chapter: content.chapters.first.key,
              repository: repository,
              library: library,
              settings: settings,
              initialBlockKey: anchor,
            ),
          ),
        );
        ReaderContentView view() =>
            tester.widget<ReaderContentView>(find.byType(ReaderContentView));
        await tester.pumpWidget(app());
        await tester.pumpAndSettle();
        final originalSession = view().session;
        // Tap the visible catalog action: local books bypass article headings.
        await tester.sendKeyEvent(LogicalKeyboardKey.f2);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Book contents'));
        await tester.pumpAndSettle();
        expect(find.byType(LocalNavigationView), findsOneWidget);
        // At 800 × 600 the catalog overlays the left page.
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('reader-panel')),
            matching: find.byType(LocalNavigationView),
          ),
          findsOneWidget,
        );
        expect(find.text('In-volume contents'), findsNothing);
        expect(
          tester
              .widget<BookListItem>(
                find.byKey(const ValueKey(('local-toc', 4))),
              )
              .selected,
          isTrue,
        );
        // The parser's null block target is the file start. Only its deepest
        // row owns this anchor; later targets in the same file are not selected.
        for (final row in [2, 3]) {
          expect(
            tester
                .widget<BookListItem>(find.byKey(ValueKey(('local-toc', row))))
                .selected,
            isFalse,
          );
        }
        await tester.tap(find.text('第二段'));
        await tester.pumpAndSettle();
        final target = content.navigation.last.children.first;
        expect(view().content.key, target.chapterKey);
        expect(view().session, same(originalSession));
        expect(view().viewportController!.capture()!.blockKey, target.blockKey);
        expect(
          find.textContaining('Anchor destination', findRichText: true),
          findsWidgets,
        );
        await tester.pump(const Duration(seconds: 1));
        await view().session!.flushProgress();
        final saved =
            (await library.getProgress(
                      key,
                      cancellation: CancellationSource().token,
                    )
                    as Success<ReadingProgress?>)
                .value!;
        expect(saved.position.blockIndex, greaterThan(45));
        // Recreate the screen: continue reading uses the persisted semantic position.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await tester.pumpWidget(app());
        await tester.pumpAndSettle();
        expect(view().initialPosition!.blockIndex, saved.position.blockIndex);
        view().actions.nextChapter!();
        await tester.pumpAndSettle();
        expect(view().content.key, content.chapters[1].key);
        view().actions.previousChapter!();
        await tester.pumpAndSettle();
        expect(view().content.key, content.chapters.first.key);
        if (find.byTooltip('Book contents').evaluate().isEmpty) {
          await tester.sendKeyEvent(LogicalKeyboardKey.f2);
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byTooltip('Book contents'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(LocalNavigationView),
            matching: find.text('缺锚点'),
          ),
        );
        await tester.pumpAndSettle();
        expect(view().viewportController!.capture()!.blockIndex, 0);
        // Late local reads must not update a disposed reader.
        store.delay = Completer<void>();
        view().actions.nextChapter!();
        await tester.pump();
        await tester.pumpWidget(const SizedBox());
        store.delay!.complete();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await library.close();
      },
    );
  }
}
