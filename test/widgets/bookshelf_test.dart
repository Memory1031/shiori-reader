import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/dev/fixtures.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/contracts/local_book_decoder.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/bookshelf/library_controller.dart';
import 'package:shiori/features/bookshelf/book_batch_actions.dart';
import 'package:shiori/shared/widgets/book_list_tile.dart';
import 'package:shiori/features/bookshelf/bookshelf_view.dart';
import 'package:shiori/l10n/generated/app_localizations.dart';

class RemovalCache implements CacheManagement {
  final cleared = <NovelKey?>[];
  Completer<Result<void>>? pending;
  @override
  ReadingPrefetch? get prefetch => null;
  @override
  void Function() pinChapter(ChapterKey chapter) => () {};
  @override
  Future<Result<CacheOverview>> inspect({NovelKey? novel}) async =>
      Success(CacheOverview(textBytes: 0, imageBytes: 0, chapters: []));
  @override
  Future<Result<void>> clear({NovelKey? novel}) async {
    cleared.add(novel);
    return pending == null ? const Success(null) : await pending!.future;
  }
}

class ShelfLocalBooks implements LocalBookManagement {
  ShelfLocalBooks(this.repo);
  final LibraryRepository repo;
  final deleted = <NovelKey>[];
  @override
  Stream<Result<List<LocalBookInfo>>> watchBooks() =>
      Stream.value(const Success([]));
  @override
  Future<Result<LocalBookDeletion>> deleteBook(
    NovelKey key, {
    required CancellationToken cancellation,
  }) async {
    deleted.add(key);
    await repo.removeFromBookshelf(key, cancellation: cancellation);
    return const Success(LocalBookDeletion());
  }
}

void main() {
  testWidgets('empty shelf offers search and import without overflow menu', (
    tester,
  ) async {
    final repo = FixtureLibraryRepository();
    final controller = LibraryController(repo)..onStart();
    var searches = 0;
    var imports = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (_, _) => BookshelfView(
              controller: controller,
              onOpen: (_) {},
              onSearch: () => searches++,
              onImport: () => imports++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.ancestor(
        of: find.text('Search'),
        matching: find.byWidgetPredicate((w) => w is TextButton),
      ),
    );
    await tester.tap(
      find.ancestor(
        of: find.text('Import book'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
    );
    expect(searches, 1);
    expect(imports, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      controller.onDelete();
      await controller.resourcesReleased;
      controller.dispose();
      await repo.close();
    });
  });

  testWidgets('empty shelf keeps search primary when import is unavailable', (
    tester,
  ) async {
    final repo = FixtureLibraryRepository();
    final controller = LibraryController(repo)..onStart();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      controller.onDelete();
      await controller.resourcesReleased;
      controller.dispose();
      await repo.close();
    });
    var searches = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BookshelfView(
            controller: controller,
            onOpen: (_) {},
            onSearch: () => searches++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Import book'), findsNothing);
    await tester.tap(
      find.ancestor(
        of: find.text('Search'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
    );
    expect(searches, 1);
  });

  for (final grid in [true, false]) {
    testWidgets(
      'local removal requires confirmation in ${grid ? "grid" : "list"}',
      (tester) async {
        final repo = FixtureLibraryRepository();
        final management = ShelfLocalBooks(repo);
        final cache = RemovalCache();
        final controller = LibraryController(
          repo,
          localBooks: management,
          cache: cache,
        )..onStart();
        final book = NovelSummary(
          key: LocalBookIdentity.book('b' * 64),
          title: 'Imported book',
        );
        await controller.add(book);
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ListenableBuilder(
                listenable: controller,
                builder: (_, _) => BookshelfView(
                  controller: controller,
                  onOpen: (_) {},
                  onSearch: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (!grid) {
          await tester.tap(find.byTooltip('List'));
          await tester.pumpAndSettle();
        }
        Future<void> request() async {
          if (grid) {
            await tester.longPress(find.byKey(ValueKey(book.key)));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Delete local book'));
          } else {
            await tester.drag(
              find.byKey(ValueKey(book.key)),
              const Offset(-200, 0),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('Delete'));
          }
          await tester.pumpAndSettle();
        }

        await request();
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(management.deleted, isEmpty);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(controller.contains(book.key), isTrue);
        await request();
        await tester.tap(find.text('Delete book'));
        await tester.pumpAndSettle();
        expect(management.deleted, [book.key]);
        expect(cache.cleared, isEmpty);
        expect(controller.contains(book.key), isFalse);
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() async {
          controller.onDelete();
          await controller.resourcesReleased;
          controller.dispose();
          await repo.close();
        });
      },
    );
  }

  test(
    'removal waits for scoped cleanup; cleanup failure keeps entry for retry',
    () async {
      final repo = FixtureLibraryRepository();
      final cache = RemovalCache()..pending = Completer<Result<void>>();
      final c = LibraryController(repo, cache: cache)..onStart();
      final book = const FixtureData().summary(FixtureScenario.shortChapter);
      final other = const FixtureData().summary(FixtureScenario.longChapter);
      await c.add(book);
      await c.add(other);
      await Future<void>.delayed(Duration.zero);
      final attempt = c.remove(book.key);
      expect(cache.cleared, [book.key]);
      expect(c.contains(book.key), isTrue);
      expect(await c.remove(other.key), isFalse);
      cache.pending!.complete(
        Failure(
          AppFailure(
            kind: FailureKind.cache,
            operation: Operation.libraryWrite,
          ),
        ),
      );
      expect(await attempt, isFalse);
      expect(c.contains(book.key), isTrue);
      expect(c.writeFailure?.kind, FailureKind.cache);
      cache.pending = null;
      expect(await c.remove(book.key), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(c.contains(book.key), isFalse);
      expect(c.contains(other.key), isTrue);
      expect(cache.cleared, [book.key, book.key]);
      c.onDelete();
      await c.resourcesReleased;
      c.dispose();
      await repo.close();
    },
  );

  for (final language in ['zh', 'en']) {
    testWidgets('local provenance in grid and list: $language large text', (
      tester,
    ) async {
      final repo = FixtureLibraryRepository();
      final c = LibraryController(repo)..onStart();
      final local = NovelSummary(
        key: NovelKey(
          sourceId: LocalBookIdentity.sourceId,
          novelId: 'local-book',
        ),
        title: 'Local book with a long title',
      );
      final online = const FixtureData().summary(FixtureScenario.shortChapter);
      c.localFormats = {local.key: LocalBookFormat.epub};
      await c.add(local);
      await c.add(online);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: BookshelfView(controller: c, onOpen: (_) {}, onSearch: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('EPUB'), findsOneWidget);
      expect(find.text('online'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip(language == 'zh' ? '列表' : 'List'));
      await tester.pumpAndSettle();
      expect(find.text('EPUB'), findsOneWidget);
      expect(find.text('online'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        c.onDelete();
        await c.resourcesReleased;
        c.dispose();
        await repo.close();
      });
    });
  }

  testWidgets(
    'grid taps read, long press offers details; swipe reveals actions without removing',
    (tester) async {
      final repo = FixtureLibraryRepository();
      final c = LibraryController(repo)..onStart();
      final book = const FixtureData().summary(FixtureScenario.shortChapter);
      await c.add(book);
      var reads = 0, details = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListenableBuilder(
              listenable: c,
              builder: (_, _) => BookshelfView(
                controller: c,
                onOpen: (_) => reads++,
                onDetails: (_) => details++,
                onSearch: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(book.key)));
      expect(reads, 1);
      final card = find.byKey(ValueKey(book.key));
      final title = find.descendant(
        of: card,
        matching: find.byType(AnimatedDefaultTextStyle),
      );
      Color? titleColor() =>
          tester.widget<AnimatedDefaultTextStyle>(title).style.color;
      final restingColor = titleColor();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(card));
      await tester.pumpAndSettle();
      expect(titleColor(), isNot(restingColor));
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(titleColor(), restingColor);
      final press = await tester.startGesture(tester.getCenter(card));
      await tester.pump(const Duration(milliseconds: 150));
      expect(titleColor(), isNot(restingColor));
      await press.cancel();
      await tester.pumpAndSettle();
      expect(titleColor(), restingColor);
      final focus = Focus.of(tester.element(title));
      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(titleColor(), isNot(restingColor));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(reads, 2);
      focus.unfocus();
      await tester.pumpAndSettle();
      expect(titleColor(), restingColor);
      await tester.longPress(find.byKey(ValueKey(book.key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Novel details'));
      await tester.pumpAndSettle();
      expect(details, 1);
      await tester.tap(find.byTooltip('List'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(('shelf-more', book.key))));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Novel details'));
      await tester.pumpAndSettle();
      expect(details, 2);
      expect(reads, 2);
      // A slow nudge below the commit distance must not reveal row actions.
      await tester.timedDrag(
        find.byKey(ValueKey(book.key)),
        const Offset(-20, 0),
        const Duration(milliseconds: 400),
      );
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsNothing);
      await tester.drag(find.byKey(ValueKey(book.key)), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(c.books.length, 1);
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      expect(details, 3);
      await tester.drag(find.byKey(ValueKey(book.key)), const Offset(-200, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(c.books, hasLength(1));
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();
      expect(c.books, isEmpty);
      expect(find.text('Undo removal'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        c.onDelete();
        await c.resourcesReleased;
        c.dispose();
        await repo.close();
      });
    },
  );
  test('add is idempotent; failed removal preserves shelf entry', () async {
    final repo = FixtureLibraryRepository();
    final c = LibraryController(repo)..onStart();
    final book = const FixtureData().summary(FixtureScenario.shortChapter);
    await c.add(book);
    await c.add(book);
    await Future<void>.delayed(Duration.zero);
    expect(c.books.length, 1);
    await c.remove(book.key);
    await Future<void>.delayed(Duration.zero);
    expect(c.books, isEmpty);
    await c.add(book);
    await Future<void>.delayed(Duration.zero);
    expect(c.books.single.snapshot, book);
    repo.controls.failNext(
      AppFailure(kind: FailureKind.database, operation: Operation.libraryWrite),
    );
    expect(await c.remove(book.key), isFalse);
    expect(c.writeFailure, isNotNull);
    expect(c.books.length, 1);
    c.onDelete();
    await c.resourcesReleased;
    c.dispose();
    await repo.close();
  });
  testWidgets('500 book grid is lazy and large text layout toggles', (
    tester,
  ) async {
    final repo = FixtureLibraryRepository();
    final c = LibraryController(repo)..onStart();
    await tester.runAsync(() async {
      for (var i = 0; i < 500; i++) {
        await c.add(
          NovelSummary(
            key: NovelKey(sourceId: SourceId('fixture'), novelId: '$i'),
            title: 'Book $i',
          ),
        );
      }
    });
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: BookshelfView(controller: c, onOpen: (_) {}, onSearch: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Book ').evaluate().length,
      inInclusiveRange(1, 39),
    );
    await tester.tap(find.byTooltip('List'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      c.onDelete();
      await c.resourcesReleased;
      c.dispose();
      await repo.close();
    });
  });

  for (final direction in TextDirection.values) {
    testWidgets('list follows drag and restores cancellation in $direction', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = FixtureLibraryRepository();
      final controller = LibraryController(repo)..onStart();
      final actions = BookBatchActions(controller, bindShelf: true);
      final layout = ValueNotifier(false);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        actions.dispose();
        layout.dispose();
        controller.onDelete();
        await controller.resourcesReleased;
        controller.dispose();
        await repo.close();
      });
      for (var i = 0; i < 12; i++) {
        await controller.add(
          NovelSummary(
            key: NovelKey(sourceId: SourceId('fixture'), novelId: '$i'),
            title: 'Book $i',
          ),
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: BookshelfView(
                controller: controller,
                batchActions: actions,
                layout: layout,
                onOpen: (_) {},
                onSearch: () {},
                onDetails: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final key = controller.sorted.first.snapshot.key;
      final row = find.byKey(ValueKey(key));
      final tile = find.descendant(
        of: row,
        matching: find.byType(BookListTile),
      );
      final other = find.byType(BookListTile).at(1);
      final otherWidget = tester.widget(other);
      final origin = tester.getTopLeft(tile).dx;
      final sign = direction == TextDirection.ltr ? -1.0 : 1.0;
      Future<TestGesture> start() async {
        final gesture = await tester.startGesture(tester.getCenter(row));
        await gesture.moveBy(Offset(sign * 22, 0));
        await tester.pump();
        return gesture;
      }

      var gesture = await start();
      await gesture.moveBy(Offset(sign * 60, 0));
      await tester.pump();
      expect(tester.getTopLeft(tile).dx - origin, closeTo(sign * 60, .01));
      expect(identical(tester.widget(other), otherWidget), isTrue);
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tile).dx, closeTo(origin, .01));

      gesture = await start();
      await gesture.moveBy(Offset(sign * 30, 0));
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tile).dx, closeTo(origin, .01));

      gesture = await start();
      await gesture.moveBy(Offset(sign * 100, 0));
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pumpAndSettle();
      final opened = tester.getTopLeft(tile).dx;
      expect(opened - origin, closeTo(sign * 148, .01));
      gesture = await start();
      await gesture.moveBy(Offset(-sign * 70, 0));
      await tester.pump();
      expect(tester.getTopLeft(tile).dx - opened, closeTo(-sign * 70, .01));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tile).dx, closeTo(opened, .01));

      gesture = await start();
      await gesture.moveBy(Offset(-sign * 70, 0));
      await tester.pump();
      actions.enter(key);
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tile).dx, closeTo(origin, .01));
      await tester.drag(row, Offset(sign * 200, 0));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tile).dx, closeTo(origin, .01));
      actions.selection.exit();
      await tester.pumpAndSettle();
      await tester.fling(row, Offset(sign * 60, 0), 600);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tile).dx - origin, closeTo(sign * 148, .01));
      gesture = await start();
      await gesture.moveBy(Offset(-sign * 40, 0));
      await tester.pump();
      layout.value = true;
      await tester.pumpAndSettle();
      await gesture.up();
      layout.value = false;
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(tile).dx, closeTo(origin, .01));
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      await tester.drag(row, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, greaterThan(0));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('list swipe mirrors in right-to-left layouts', (tester) async {
    final repo = FixtureLibraryRepository();
    final c = LibraryController(repo)..onStart();
    final book = const FixtureData().summary(FixtureScenario.shortChapter);
    await c.add(book);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListenableBuilder(
              listenable: c,
              builder: (_, _) => BookshelfView(
                controller: c,
                onOpen: (_) {},
                onDetails: (_) {},
                onSearch: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('List'));
    await tester.pumpAndSettle();
    final row = find.byKey(ValueKey(book.key));
    // Toward the trailing edge does nothing; toward the leading edge reveals.
    await tester.drag(row, const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Details'), findsNothing);
    await tester.drag(row, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Details'), findsOneWidget);
    expect(
      tester.getCenter(find.text('Details')).dx,
      lessThan(tester.getCenter(row).dx),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      c.onDelete();
      await c.resourcesReleased;
      c.dispose();
      await repo.close();
    });
  });

  testWidgets('touch sheet offers the pointer menu actions, reparse included', (
    tester,
  ) async {
    final repo = FixtureLibraryRepository();
    final book = NovelSummary(
      key: LocalBookIdentity.book('c' * 64),
      title: 'Imported book',
      authors: const ['Author'],
    );
    final local = ShelfReparseBooks(repo, book);
    final controller = LibraryController(repo, localBooks: local)..onStart();
    await controller.add(book);
    final opened = <NovelKey>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (_, _) => BookshelfView(
              controller: controller,
              localReparse: local,
              onOpen: opened.add,
              onDetails: (_) {},
              onSearch: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(ValueKey(book.key)));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    for (final label in [
      'Start reading',
      'Novel details',
      'Reparse',
      'Delete local book',
    ]) {
      expect(
        find.descendant(of: sheet, matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(of: sheet, matching: find.text('Author')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('TXT')),
      findsOneWidget,
    );
    // A short viewport must keep the final action reachable at larger scales.
    tester.view
      ..physicalSize = const Size(740, 360)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete local book'));
    await tester.pumpAndSettle();
    expect(find.text('Delete local book').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Reparse'));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: find.text(book.title)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('TXT')),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Reparse'));
    await tester.pumpAndSettle();
    expect(local.reparsed, [book.key]);
    // The shelf has no inline progress, so the result stays in the sheet.
    expect(
      find.text('Reparsed. Your reading position is preserved.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(ValueKey(book.key)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start reading'));
    await tester.tap(find.text('Start reading'));
    await tester.pumpAndSettle();
    expect(opened, [book.key]);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      controller.onDelete();
      await controller.resourcesReleased;
      controller.dispose();
      await repo.close();
    });
  });
}

class ShelfReparseBooks extends ShelfLocalBooks implements LocalBookReparse {
  ShelfReparseBooks(super.repo, this.book);
  final NovelSummary book;
  final reparsed = <NovelKey>[];
  @override
  Stream<Result<List<LocalBookInfo>>> watchBooks() => Stream.value(
    Success([
      LocalBookInfo(
        key: book.key,
        title: book.title,
        format: LocalBookFormat.txt,
        importedAt: DateTime.utc(2025),
      ),
    ]),
  );
  @override
  Stream<NovelKey> get invalidations => const Stream.empty();
  @override
  Stream<NovelKey> get changes => const Stream.empty();
  @override
  Future<Result<LocalReparseResult>> reparseBook(
    NovelKey key, {
    required ChooseTxtEncoding chooseEncoding,
    TxtEncoding? encoding,
    bool reviewText = false,
    required CancellationToken cancellation,
  }) async {
    reparsed.add(key);
    return const Success(LocalReparseResult(approximate: false));
  }
}
