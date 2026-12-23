import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/app.dart';
import 'package:shiori/app/routes.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/cache/cache_screen.dart';
import 'package:shiori/l10n/generated/app_localizations.dart';
import 'package:shiori/shared/widgets/state_views.dart';
import 'package:shiori/features/local_books/local_book_plate.dart';
import 'statistics_test.dart' show CacheImages;

class Cache implements CacheManagement {
  final novel = NovelKey(sourceId: SourceId('fixture'), novelId: 'book');
  int clears = 0;
  NovelKey? clearedNovel;
  CacheOverview? data;
  int inspections = 0;
  Result<void> clearResult = const Success(null);
  Completer<Result<void>>? clearing;
  Completer<Result<CacheOverview>>? pending;
  @override
  ReadingPrefetch? get prefetch => null;
  @override
  void Function() pinChapter(ChapterKey chapter) => () {};
  @override
  Future<Result<void>> clear({NovelKey? novel}) async {
    clears++;
    clearedNovel = novel;
    return clearing == null ? clearResult : clearing!.future;
  }

  @override
  Future<Result<CacheOverview>> inspect({NovelKey? novel}) async {
    inspections++;
    return pending != null
        ? await pending!.future
        : Success(
            data ??
                CacheOverview(
                  textBytes: 100,
                  imageBytes: 200,
                  books: {this.novel: 'Fixture book'},
                  chapters: clears > 0
                      ? []
                      : [
                          CachedChapter(
                            key: ChapterKey(
                              novelKey: this.novel,
                              chapterId: 'c',
                            ),
                            title: 'Volume 1',
                            imageCount: 2,
                            savedImages: 1,
                          ),
                        ],
                ),
          );
  }
}

class MaintenanceCache extends Cache implements CacheMaintenanceUpdates {
  final changes = StreamController<void>.broadcast();

  @override
  Stream<void> get maintenanceChanges => changes.stream;
}

Future<void> openStorageClear(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('cache-storage-actions')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('cache-clear-all')));
}

void main() {
  testWidgets(
    'empty storage still explains offline reading but cannot be cleared',
    (tester) async {
      final cache = Cache()
        ..data = CacheOverview(textBytes: 0, imageBytes: 0, chapters: []);
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('en'),
          routes: AppRoutes(home: (_) => CacheScreen(cache: cache)),
        ),
      );
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(tester.element(find.byType(CacheScreen)));
      expect(find.byTooltip(l.cacheRefresh), findsOneWidget);
      expect(find.text(l.cacheClearAll), findsNothing);
      expect(find.byKey(const ValueKey('cache-storage')), findsNothing);
      expect(find.text(l.offlineEmptyTitle), findsOneWidget);
      expect(find.text(l.offlineEmptyHint), findsOneWidget);
      expect(find.text(l.cacheCounts(0, 0)), findsNothing);
      await tester.tap(find.byTooltip(l.cacheAbout));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text(l.cacheOfflineHint),
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, l.readerGotIt));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(cache.clears, 0);
    },
  );

  testWidgets(
    'offline chapter states and reading marker use chapter identity',
    (tester) async {
      final cache = Cache();
      final images = CacheImages();
      final chapters = [
        for (final (i, saved) in [0, 0, 2, 6].indexed)
          CachedChapter(
            key: ChapterKey(novelKey: cache.novel, chapterId: '$i'),
            title: 'Chapter $i',
            imageCount: i == 0 ? 0 : 6,
            savedImages: saved,
          ),
      ];
      cache.data = CacheOverview(
        textBytes: 100,
        imageBytes: 10,
        books: {cache.novel: 'Book'},
        covers: {
          cache.novel: MediaRef(
            sourceId: cache.novel.sourceId,
            mediaId: 'cover',
          ),
        },
        chapters: chapters,
      );
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('zh'),
          routes: AppRoutes(
            home: (_) => CacheScreen(
              cache: cache,
              images: images,
              currentChapterOf: (key) => chapters[2].key,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(images.modes, [ReadMode.cacheOnly]);
      expect(find.byType(FileBookplate), findsOneWidget);
      expect(find.byIcon(Icons.expand_more), findsNothing);
      expect(find.text('插图已缓存 8/18'), findsOneWidget);
      await tester.tap(find.text('4 章'));
      await tester.pumpAndSettle();
      Finder row(int i) =>
          find.byKey(ValueKey(('cache-chapter', chapters[i].key)));
      expect(
        find.descendant(of: row(0), matching: find.byType(Text)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row(1), matching: find.text('仅缓存正文')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row(2), matching: find.text('插图已缓存 2/6')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
      expect(
        find.descendant(
          of: row(2),
          matching: find.byIcon(Icons.menu_book_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row(3), matching: find.text('插图已全部缓存')),
        findsOneWidget,
      );
    },
  );

  {
    const lang = 'en';
    const width = 320.0;
    testWidgets(
      'clear scope and counts in $lang at $width with large text',
      (tester) async {
        tester.view
          ..physicalSize = Size(width, 1000)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final cache = Cache();
        final other = NovelKey(sourceId: SourceId('fixture'), novelId: 'other');
        final metadata = NovelKey(
          sourceId: SourceId('fixture'),
          novelId: 'opaque-metadata',
        );
        final chapterOnly = NovelKey(
          sourceId: SourceId('fixture'),
          novelId: 'chapter-only',
        );
        CachedChapter chapter(NovelKey key, String id) => CachedChapter(
          key: ChapterKey(novelKey: key, chapterId: id),
          title: id,
          imageCount: 0,
          savedImages: 0,
        );
        final title = lang == 'zh'
            ? '一部需要换行展示的很长很长的示例小说书名'
            : 'A very long example book title that needs to wrap across lines';
        cache.data = CacheOverview(
          textBytes: 100,
          imageBytes: 200,
          books: {cache.novel: title, other: 'Other', metadata: ''},
          chapters: [
            chapter(cache.novel, 'one'),
            chapter(cache.novel, 'two'),
            chapter(other, 'three'),
            chapter(chapterOnly, 'four'),
          ],
        );
        await tester.pumpWidget(
          ShioriApp(
            locale: Locale(lang),
            overlayBuilder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(1.8)),
              child: child,
            ),
            routes: AppRoutes(home: (_) => CacheScreen(cache: cache)),
          ),
        );
        await tester.pumpAndSettle();
        final l = AppLocalizations.of(tester.element(find.byType(CacheScreen)));
        Future<void> openBook(NovelKey key) async {
          final menu = width >= 840
              ? find
                    .descendant(
                      of: find.byKey(ValueKey(('cache-book', key))),
                      matching: find.byType(IconButton),
                    )
                    .last
              : find.byKey(ValueKey(('cache-book-actions', key)));
          await tester.scrollUntilVisible(
            menu,
            200,
            scrollable: find.byType(Scrollable).first,
            maxScrolls: 30,
          );
          await tester.ensureVisible(menu);
          await tester.pumpAndSettle();
          await tester.tap(menu);
          await tester.pumpAndSettle();
          await tester.tap(find.text(l.cacheClearBook).last);
          await tester.pumpAndSettle();
        }

        await openBook(cache.novel);
        final dialog = find.byType(BottomSheet);
        expect(
          find.descendant(of: dialog, matching: find.text(title)),
          findsOneWidget,
        );
        expect(find.text(l.cacheClearBookTitle), findsOneWidget);
        expect(find.text(l.cacheClearBookCount(2)), findsOneWidget);
        expect(cache.inspections, 1);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(l.cacheCancel));
        await tester.pumpAndSettle();
        expect(cache.clears, 0);
        expect(find.byKey(ValueKey(('cache-book', metadata))), findsNothing);
        expect(find.textContaining('opaque-metadata'), findsNothing);
        await openBook(chapterOnly);
        expect(find.text(l.cacheUnnamedBook), findsOneWidget);
        expect(find.text(l.cacheClearBookCount(1)), findsOneWidget);
        await tester.tap(find.text(l.cacheCancel));
        await tester.pumpAndSettle();
        final all = find.byKey(const ValueKey('cache-storage-actions'));
        await tester.scrollUntilVisible(
          all,
          -200,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 30,
        );
        await tester.ensureVisible(all);
        await tester.pumpAndSettle();
        await openStorageClear(tester);
        await tester.pumpAndSettle();
        expect(find.text(l.cacheClearTitle), findsOneWidget);
        expect(find.text(l.cacheClearAllCount(3, 4)), findsOneWidget);
        expect(find.text(l.cacheClearAllExplanation), findsOneWidget);
        expect(cache.inspections, 1);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(l.cacheClearAll));
        await tester.pumpAndSettle();
        expect(cache.clears, 1);
        expect(cache.clearedNovel, isNull);
        expect(find.text('All cache cleared'), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  }

  testWidgets(
    'desktop Chinese clear confirmation keeps book and counts visible',
    (tester) async {
      tester.view
        ..physicalSize = const Size(1280, 1000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final cache = Cache();
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('zh'),
          overlayBuilder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.8)),
            child: child,
          ),
          routes: AppRoutes(home: (_) => CacheScreen(cache: cache)),
        ),
      );
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(tester.element(find.byType(CacheScreen)));
      await openStorageClear(tester);
      await tester.pumpAndSettle();
      expect(find.text(l.cacheClearAllCount(1, 1)), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(l.cacheCancel));
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byKey(ValueKey(('cache-book', cache.novel))),
              matching: find.byType(IconButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.cacheClearBook));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Fixture book'),
        ),
        findsOneWidget,
      );
      expect(find.text(l.cacheClearBookCount(1)), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(l.cacheCancel));
      await tester.pumpAndSettle();
      expect(cache.clears, 0);
      expect(cache.inspections, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'browsing-only books stay hidden but count in the clear confirmation',
    (tester) async {
      final cache = Cache()
        ..data = CacheOverview(
          textBytes: 10,
          imageBytes: 20,
          chapters: [],
          books: {
            NovelKey(sourceId: SourceId('fixture'), novelId: 'browsing'):
                'Browsing only',
          },
        );
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('en'),
          routes: AppRoutes(home: (_) => CacheScreen(cache: cache)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Browsing only'), findsNothing);
      expect(find.text('30\u00a0B', findRichText: true), findsOneWidget);
      await openStorageClear(tester);
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(tester.element(find.byType(CacheScreen)));
      expect(find.text(l.cacheClearAllCount(0, 0)), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('30\u00a0B'),
        ),
        findsOneWidget,
      );
      expect(cache.inspections, 1);
      await tester.tap(find.text(l.cacheCancel));
      await tester.pumpAndSettle();
      expect(cache.clears, 0);
    },
  );

  testWidgets(
    'automatic cleanup refreshes an open list after an in-flight read',
    (tester) async {
      final cache = MaintenanceCache();
      addTearDown(cache.changes.close);
      final earlier = (await cache.inspect() as Success<CacheOverview>).value;
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('en'),
          routes: AppRoutes(home: (_) => CacheScreen(cache: cache)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Fixture book'), findsOneWidget);
      final pending = cache.pending = Completer<Result<CacheOverview>>();
      await tester.tap(find.byKey(const ValueKey('cache-refresh')));
      await tester.pump();
      cache.data = CacheOverview(textBytes: 0, imageBytes: 0, chapters: []);
      cache.changes.add(null);
      await tester.pump();
      cache.pending = null;
      pending.complete(Success(earlier));
      await tester.pumpAndSettle();
      expect(find.text('Fixture book'), findsNothing);
      expect(find.text('No offline content yet'), findsOneWidget);
    },
  );

  testWidgets('scoped clear remains locked until failure returns', (
    tester,
  ) async {
    final cache = Cache()..clearing = Completer<Result<void>>();
    await tester.pumpWidget(
      ShioriApp(
        locale: const Locale('en'),
        routes: AppRoutes(
          home: (_) => CacheScreen(cache: cache, novel: cache.novel),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openStorageClear(tester);
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(CacheScreen)));
    expect(find.text(l.cacheClearBookTitle), findsOneWidget);
    await tester.tap(find.text(l.cacheClear));
    await tester.pump(const Duration(milliseconds: 300));
    expect(cache.clearedNovel, cache.novel);
    expect(
      tester
          .widget<PopupMenuButton<String>>(
            find.byKey(const ValueKey('cache-storage-actions')),
          )
          .enabled,
      isFalse,
    );
    expect(
      tester
          .widget<PopupMenuButton<String>>(
            find.byKey(ValueKey(('cache-book-actions', cache.novel))),
          )
          .enabled,
      isFalse,
    );
    expect(cache.clears, 1);
    cache.clearing!.complete(
      Failure(
        AppFailure(
          kind: FailureKind.cache,
          operation: Operation.libraryRead,
          retryPolicy: RetryPolicy.manual,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FailureView), findsOneWidget);
    expect(
      tester
          .widget<PopupMenuButton<String>>(
            find.byKey(const ValueKey('cache-storage-actions')),
          )
          .enabled,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('refresh preserves expanded chapters through failure and retry', (
    tester,
  ) async {
    final cache = Cache();
    final overview = (await cache.inspect() as Success<CacheOverview>).value;
    await tester.pumpWidget(
      ShioriApp(
        locale: const Locale('en'),
        routes: AppRoutes(home: (_) => CacheScreen(cache: cache)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fixture book'));
    await tester.pumpAndSettle();
    final state = tester.state(find.byType(ExpansionTile));
    cache.pending = Completer<Result<CacheOverview>>();
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();
    expect(find.text('Volume 1'), findsOneWidget);
    expect(tester.state(find.byType(ExpansionTile)), same(state));
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<PopupMenuButton<String>>(
            find.byKey(ValueKey(('cache-book-actions', cache.novel))),
          )
          .enabled,
      isFalse,
    );
    cache.pending!.complete(
      Failure(
        AppFailure(
          kind: FailureKind.cache,
          operation: Operation.libraryRead,
          retryPolicy: RetryPolicy.manual,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Volume 1'), findsOneWidget);
    expect(tester.state(find.byType(ExpansionTile)), same(state));
    cache.pending = Completer<Result<CacheOverview>>();
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();
    cache.pending!.complete(Success(overview));
    await tester.pumpAndSettle();
    expect(find.text('Volume 1'), findsOneWidget);
    expect(tester.state(find.byType(ExpansionTile)), same(state));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'narrow large-text overview counts storage but only lists readable books',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final cache = Cache();
      final metadata = NovelKey(
        sourceId: SourceId('fixture'),
        novelId: 'metadata',
      );
      cache.data = CacheOverview(
        textBytes: 1048576,
        imageBytes: 2097152,
        books: {
          cache.novel: 'A long book title that wraps across multiple lines',
          metadata: 'Metadata',
        },
        chapters: [
          CachedChapter(
            key: ChapterKey(novelKey: cache.novel, chapterId: 'first'),
            title: 'Text only chapter',
            imageCount: 0,
            savedImages: 0,
          ),
        ],
      );
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('en'),
          overlayBuilder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.6)),
            child: child,
          ),
          routes: AppRoutes(home: (_) => CacheScreen(cache: cache)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('3.0\u00a0MB', findRichText: true), findsOneWidget);
      expect(find.text('1 book · 1 chapter'), findsOneWidget);
      // The storage card fills a narrow, large-text screen; scroll to books.
      await tester.scrollUntilVisible(
        find.text('No illustrations'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('1 chapter'), findsOneWidget);
      expect(find.text('No illustrations'), findsOneWidget);
      expect(find.text('Text only chapter'), findsNothing);
      expect(find.text('Metadata'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  for (final locale in ['en']) {
    testWidgets(
      'cache status, offline entry and clear confirmation in $locale',
      (tester) async {
        final cache = Cache();
        ChapterKey? selected;
        await tester.pumpWidget(
          ShioriApp(
            locale: Locale(locale),
            routes: AppRoutes(
              home: (_) =>
                  CacheScreen(cache: cache, onRead: (key) => selected = key),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('300\u00a0B', findRichText: true), findsOneWidget);
        expect(find.text('Fixture book'), findsOneWidget);
        expect(find.textContaining(RegExp(r'1\s*/\s*2')), findsOneWidget);
        expect(find.text('Volume 1'), findsNothing);
        await tester.tap(find.text('Fixture book'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Volume 1'));
        expect(selected?.chapterId, 'c');
        await tester.ensureVisible(
          find.byKey(const ValueKey('cache-storage-actions')),
        );
        await tester.pumpAndSettle();
        await openStorageClear(tester);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(cache.clears, 0);
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        expect(cache.clears, 1);
        expect(cache.clearedNovel, isNull);
        expect(find.text('All cache cleared'), findsOneWidget);
        expect(find.text('Volume 1'), findsNothing);
      },
    );
  }
  testWidgets(
    'book menu confirms scoped clearing and cancellation keeps content',
    (tester) async {
      final cache = Cache();
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('en'),
          routes: AppRoutes(home: (_) => CacheScreen(cache: cache)),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> openClear() async {
        await tester.tap(
          find.byKey(ValueKey(('cache-book-actions', cache.novel))),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Clear book cache'));
        await tester.pumpAndSettle();
      }

      await openClear();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(cache.clears, 0);
      await openClear();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(cache.clearedNovel, cache.novel);
      expect(find.text('Book cache cleared'), findsOneWidget);
      expect(find.text('Fixture book'), findsNothing);
      expect(find.text('No cached chapters yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('storage bar splits text and images by size', (tester) async {
    final cache = Cache();
    cache.data = CacheOverview(
      textBytes: 1048576,
      imageBytes: 3145728,
      chapters: const [],
    );
    await tester.pumpWidget(
      ShioriApp(
        locale: const Locale('en'),
        routes: AppRoutes(home: (_) => CacheScreen(cache: cache)),
      ),
    );
    await tester.pumpAndSettle();
    final segments = tester
        .widgetList<Expanded>(
          find.descendant(
            of: find.byType(ClipRRect).first,
            matching: find.byType(Expanded),
          ),
        )
        .toList();
    expect(segments.map((e) => e.flex), [1048576, 3145728]);
    for (final segment
        in find
            .descendant(
              of: find.byType(ClipRRect).first,
              matching: find.byType(ColoredBox),
            )
            .evaluate()) {
      expect(tester.getSize(find.byWidget(segment.widget)).height, 8);
    }
  });
}
