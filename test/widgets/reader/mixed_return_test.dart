import 'dart:async';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/data/local/database/user_database.dart'
    show UserDatabase;
import 'package:shiori/data/repositories/user_bookmark_repository.dart';
import 'package:shiori/domain/bookmark_position.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/reader/reader_bookmarks.dart';
import 'package:shiori/features/reader/reader_commands.dart';
import 'package:shiori/features/reader/reader_location_transition.dart';
import 'package:shiori/features/reader/viewport/page_turn.dart';
import 'package:shiori/features/reader/viewport/paged_reader_viewport.dart';
import 'local_search_test.dart' as s;
import 'link_return_test.dart' as f;

class MixedReader {
  MixedReader(this.reader, this.bookmarks);
  final f.ReturnReader reader;
  final LocalUserBookmarkRepository bookmarks;
  Future<void> lookup(
    WidgetTester t,
    String chapter, {
    int block = 0,
    Future<void> Function()? afterTap,
  }) async {
    final id = block == 0 ? chapter : "$chapter-$block";
    final c = reader.book.chapters.firstWhere(
      (c) => c.key == reader.key(chapter),
    );
    final p = ReaderPosition(
      contentRevision: c.contentRevision,
      blockKey: c.blocks[block].blockKey,
      blockIndex: block,
      blockFraction: 0,
      chapterFraction: ReaderPosition.fractionFor(
        blockIndex: block,
        blockFraction: 0,
        blockCount: c.blocks.length,
      ),
    );
    await t.runAsync(() async {
      final before = await bookmarks.snapshot(c.key.novelKey);
      if (!before.bookmarks.any((b) => b.id == id)) {
        final result = await bookmarks.saveBookmark(
          UserBookmark(
            id: id,
            chapter: c.key,
            anchor: BookmarkPositionIndex([c]).capture(c.key, p)!,
            chapterTitle: c.title,
            createdAt: DateTime.utc(2026),
          ),
          revision: before.revision,
          cancellation: CancellationSource().token,
        );
        expect((result as Success<bool>).value, isTrue);
      }
    });
    await t.pumpAndSettle();
    reader.view(t).actions.showBookmarks!(
      t.element(find.byWidget(reader.view(t))),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(ValueKey('bookmark-$id')));
    await afterTap?.call();
    await t.pumpAndSettle();
    expect(find.byType(ReaderBookmarksPanel), findsNothing);
    expect(reader.view(t).content.key, c.key);
  }

  Future<void> search(WidgetTester t, String chapter) async {
    final state = s.search(reader, t);
    reader.view(t).chrome!.value = true;
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('reader-search-open')));
    await t.pumpAndSettle();
    if (state.submitted != 'later') await s.submit(t, state, 'later');
    final index = List.generate(
      state.loadedCount,
      (i) => i,
    ).firstWhere((i) => state.hitAt(i)!.chapter == reader.key(chapter));
    await s.select(t, state, index);
  }
}

Future<MixedReader> mount(
  WidgetTester t, {
  double scale = 1,
  bool searchable = true,
  PageTurnStyle pageTurn = PageTurnStyle.none,
  bool reduceMotion = false,
  bool directoryAuxiliary = false,
}) async {
  await s.fonts(t);
  final db = UserDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final repo = LocalUserBookmarkRepository(db);
  final reader = await f.mount(
    t,
    repositoryFactory: searchable ? s.ReaderSearchRepository.new : null,
    bookmarks: repo,
    scale: scale,
    pageTurn: pageTurn,
    reduceMotion: reduceMotion,
    directoryAuxiliary: directoryAuxiliary,
  );
  await t.runAsync(
    () => db.customStatement(
      'INSERT INTO local_books(digest,format,title,imported_at,manifest_hash) VALUES(?,?,?,?,?)',
      [reader.book.detail.summary.key.novelId, 'epub', 'Book', 0, 'a' * 64],
    ),
  );
  return MixedReader(reader, repo);
}

Future<void> drive(WidgetTester tester, Future<void> navigation) async {
  await tester.pumpAndSettle();
  await navigation;
}

bool revealing(WidgetTester t) => t
    .widgetList<Opacity>(
      find.descendant(
        of: find.byType(ReaderLocationTransition),
        matching: find.byType(Opacity),
      ),
    )
    .any((w) => w.opacity < 1);

void main() {
  testWidgets('bookmark chapter turns and body link animations are preserved', (
    t,
  ) async {
    final m = await mount(t, searchable: false, pageTurn: PageTurnStyle.slide),
        r = m.reader;
    final origin = r.position(t);
    Future<void> frames({required bool chapterTurn}) async {
      var sawMotion = false;
      for (var i = 0; i < 80; i++) {
        await t.runAsync(() => Future<void>.delayed(Duration.zero));
        await t.pump(const Duration(milliseconds: 16));
        final turning = t
            .widgetList<PageTurnSlot>(find.byType(PageTurnSlot))
            .any(
              (w) => w.frame.style == PageTurnStyle.slide && w.frame.turning,
            );
        if (chapterTurn) {
          expect(
            revealing(t),
            isFalse,
            reason: 'Do not add a second chapter transition',
          );
        }
        sawMotion |= chapterTurn ? turning : revealing(t);
      }
      expect(sawMotion, isTrue);
    }

    await m.lookup(t, 'b', afterTap: () => frames(chapterTurn: true));
    r.view(t).actions.previousLocation!();
    await frames(chapterTurn: true);
    expect(r.position(t), origin);
    r.follow(t, 'Same file');
    await frames(chapterTurn: false);
    r.view(t).actions.previousLocation!();
    await frames(chapterTurn: false);
    expect(r.position(t), origin);
    r.follow(t, 'B');
    await frames(chapterTurn: true);
    expect(r.view(t).content.key, r.key('b'));
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
  });

  testWidgets(
    'backgrounding during bookmark dismissal cancels the late reveal',
    (t) async {
      final m = await mount(
            t,
            searchable: false,
            pageTurn: PageTurnStyle.slide,
          ),
          r = m.reader;
      await m.lookup(
        t,
        'a',
        block: 10,
        afterTap: () async {
          final sheet = ModalRoute.of<void>(
            t.element(find.byType(ReaderBookmarksPanel)),
          )!;
          for (
            var i = 0;
            i < 80 && sheet.animation!.status != AnimationStatus.reverse;
            i++
          ) {
            await t.runAsync(() => Future<void>.delayed(Duration.zero));
            await t.pump(const Duration(milliseconds: 16));
          }
          expect(sheet.animation!.status, AnimationStatus.reverse);
          expect(r.position(t).blockIndex, 10);
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          for (var i = 0; i < 40; i++) {
            await t.pump(const Duration(milliseconds: 16));
            expect(revealing(t), isFalse);
          }
        },
      );
      expect(r.view(t).actions.previousLocation, isNotNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );

  for (final config in [
    (false, PageTurnStyle.slide, false),
    (true, PageTurnStyle.slide, false),
    (false, PageTurnStyle.none, false),
    (false, PageTurnStyle.slide, true),
  ]) {
    testWidgets('bookmark position reveal survives panel dismissal $config', (
      t,
    ) async {
      final m = await mount(
            t,
            searchable: config.$1,
            pageTurn: config.$2,
            reduceMotion: config.$3,
          ),
          r = m.reader;
      final origin = r.position(t);
      final animated = config.$2 != PageTurnStyle.none && !config.$3;
      var phase = 'forward';
      Future<bool> frames({ModalRoute<void>? sheet}) async {
        var closed = sheet == null, sawReveal = false;
        sheet?.completed.then((_) => closed = true);
        for (var i = 0; i < 80; i++) {
          await t.runAsync(() => Future<void>.delayed(Duration.zero));
          await t.pump(const Duration(milliseconds: 16));
          if (revealing(t)) {
            expect(
              closed,
              isTrue,
              reason: 'Reveal must remain visible after dismissal',
            );
            if (!sawReveal) {
              await f.snapshot(
                t,
                r,
                'bookmark-reveal-$phase-middle-$config',
                pump: false,
              );
            }
            sawReveal = true;
          }
        }
        return sawReveal;
      }

      await f.snapshot(t, r, 'bookmark-reveal-before-$config');
      await m.lookup(
        t,
        'a',
        block: 10,
        afterTap: () async {
          final sheet = ModalRoute.of<void>(
            t.element(find.byType(ReaderBookmarksPanel)),
          )!;
          expect(await frames(sheet: sheet), animated);
        },
      );
      expect(r.position(t).blockIndex, 10);
      phase = 'return';
      r.view(t).actions.previousLocation!();
      expect(await frames(), animated);
      expect(r.position(t), origin);
      expect(r.view(t).actions.previousLocation, isNull);
      // Reopening and selecting the same page must not play another reveal.
      await m.lookup(t, 'a', block: 10);
      await m.lookup(
        t,
        'a',
        block: 10,
        afterTap: () async {
          expect(await frames(), isFalse);
        },
      );
      await f.snapshot(t, r, 'bookmark-reveal-settled-$config');
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    });
  }

  testWidgets(
    'bookmark data refresh failure does not undo confirmed navigation or its origin',
    (t) async {
      final m = await mount(t), r = m.reader;
      final a = r.position(t);
      await m.lookup(t, 'b');
      await r.back(t);
      final stored = await t.runAsync(
        () => m.bookmarks.snapshot(r.book.detail.summary.key),
      );
      final b = stored!.bookmarks.single;
      await t.runAsync(
        () => m.bookmarks.saveBookmark(
          b.resolved(b.chapter, b.anchor, BookmarkLocation.unavailable),
          revision: stored.revision,
          cancellation: CancellationSource().token,
        ),
      );
      await t.pumpAndSettle();
      await t.runAsync(
        () => m.bookmarks.db.customStatement(
          "CREATE TRIGGER fail_refresh BEFORE UPDATE ON user_bookmarks BEGIN SELECT RAISE(ABORT,'test refresh failure'); END",
        ),
      );
      await m.lookup(t, 'b');
      expect(r.view(t).content.key, r.key('b'));
      expect(r.view(t).actions.previousLocation, isNotNull);
      final after = await t.runAsync(
        () => m.bookmarks.snapshot(r.book.detail.summary.key),
      );
      expect(after!.bookmarks.single.location, BookmarkLocation.unavailable);
      await r.back(t);
      expect(r.position(t), a);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'return consumes the layer after ordinary reading reaches its origin',
    (t) async {
      final m = await mount(t), r = m.reader;
      final a = r.position(t);
      await m.lookup(t, 'a', block: 10);
      for (var i = 0; i < 30 && r.position(t) != a; i++) {
        unawaited(r.view(t).viewportController!.previous());
        await t.pumpAndSettle();
      }
      expect(r.position(t), a);
      expect(r.view(t).actions.previousLocation, isNotNull);
      await r.back(t);
      expect(r.position(t), a);
      expect(r.view(t).actions.previousLocation, isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'bookmark return label stays available after the quick hint expires',
    (t) async {
      final m = await mount(t, scale: 1.4), r = m.reader;
      await m.lookup(t, 'b');
      await t.pump(const Duration(seconds: 9));
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('reader-location-return')).hitTestable(),
        findsNothing,
      );
      r.view(t).chrome!.value = true;
      await t.pumpAndSettle();
      await t.tap(find.byType(PopupMenuButton<ReaderCommand>));
      await t.pumpAndSettle();
      expect(find.text('Back to previous reading position'), findsOneWidget);
      await f.snapshot(t, r, 'bookmark-return-menu-phone-en-large');
      await t.tap(find.text('Back to previous reading position'));
      await t.pumpAndSettle();
      expect(r.view(t).content.key, r.key('a'));
      expect(r.view(t).actions.previousLocation, isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
  for (final race in ['delete', 'background', 'slow save', 'close']) {
    testWidgets(
      'uncommitted bookmark $race cancels a controlled candidate without a return layer',
      (t) async {
        final m = await mount(t), r = m.reader;
        await m.lookup(t, 'b');
        await r.back(t);
        final controls = r.library.controls;
        const saveDelay = Duration(seconds: 10);
        late final int writes;
        if (race == 'slow save') {
          await r.view(t).session!.flushProgress();
          writes = controls.calls[Operation.progressWrite] ?? 0;
          controls.delays[Operation.progressWrite] = saveDelay;
          unawaited(r.view(t).viewportController!.next());
          await t.pumpAndSettle();
        }
        final a = r.position(t);
        final gate = Completer<void>(), entered = Completer<void>();
        addTearDown(() {
          if (!gate.isCompleted) gate.complete();
        });
        r.repository
          ..blocked = r.key('b')
          ..wait = gate
          ..entered = entered;
        r.view(t).actions.showBookmarks!(t.element(find.byWidget(r.view(t))));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const ValueKey('bookmark-b')));
        for (var i = 0; i < 20 && !entered.isCompleted; i++) {
          await t.pump();
          await t.runAsync(() => Future<void>.delayed(Duration.zero));
        }
        expect(entered.isCompleted, isTrue);
        // A second tap remains disabled while the first candidate owns the panel.
        await t.tap(
          find.byKey(const ValueKey('bookmark-b')),
          warnIfMissed: false,
        );
        if (race == 'delete') {
          final before = await t.runAsync(
            () => m.bookmarks.snapshot(r.book.detail.summary.key),
          );
          await t.runAsync(
            () => m.bookmarks.deleteBookmark(
              before!.bookmarks.single,
              cancellation: CancellationSource().token,
            ),
          );
          await t.pump();
        } else if (race == 'slow save') {
          expect(controls.calls[Operation.progressWrite], greaterThan(writes));
          controls.delays.clear();
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
          await t.pump();
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          await t.pump();
          await t.pump();
          // The bookmark panel must unlock before either pending task ends.
          final row = t.widget<ListTile>(
            find.byKey(const ValueKey('bookmark-b')),
          );
          expect(row.enabled, isTrue);
          await t.pump(saveDelay);
        } else if (race == 'background') {
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
          await t.pump();
        } else {
          await t.tapAt(const Offset(5, 5));
          await t.pump();
        }
        gate.complete();
        await t.pumpAndSettle();
        if (race == 'background') {
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          await t.pumpAndSettle();
        }
        expect(r.position(t), a);
        expect(r.view(t).actions.previousLocation, isNull);
        expect(find.byType(PagedReaderViewport), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        await t.pumpAndSettle();
      },
    );
  }
  testWidgets(
    'rapid return consumes once only after the controlled target confirms',
    (t) async {
      final m = await mount(t), r = m.reader;
      final a = r.position(t);
      await m.lookup(t, 'b');
      final gate = Completer<void>(), entered = Completer<void>();
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      r.repository
        ..blocked = r.key('a')
        ..wait = gate
        ..entered = entered;
      final back = r.view(t).actions.previousLocation!;
      back();
      back();
      for (var i = 0; i < 20 && !entered.isCompleted; i++) {
        await t.pump();
        await t.runAsync(() => Future<void>.delayed(Duration.zero));
      }
      expect(entered.isCompleted, isTrue);
      expect(r.view(t).content.key, r.key('b'));
      expect(r.view(t).actions.previousLocation, isNotNull);
      back();
      gate.complete();
      await t.pumpAndSettle();
      expect(r.position(t), a);
      expect(r.view(t).actions.previousLocation, isNull);
      expect(find.byType(PagedReaderViewport), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'same chapter bookmark restores its semantic origin in the existing viewport',
    (t) async {
      final m = await mount(t), r = m.reader;
      final a = r.position(t),
          viewport = t.state(find.byType(PagedReaderViewport));
      await m.lookup(t, 'a', block: 1);
      expect(r.position(t), isNot(a));
      expect(r.view(t).content.key, r.key('a'));
      await r.back(t);
      expect(r.position(t), a);
      expect(t.state(find.byType(PagedReaderViewport)), same(viewport));
      expect(r.view(t).actions.previousLocation, isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
  for (final type in ['search', 'bookmark']) {
    testWidgets('$type separated by a link starts a new lookup layer', (
      t,
    ) async {
      final m = await mount(t), r = m.reader;
      final a = r.position(t);
      if (type == 'search') {
        await m.search(t, 'b');
      } else {
        await m.lookup(t, 'b');
      }
      final b = r.position(t);
      await r.link(t, 'C');
      final c = r.position(t);
      if (type == 'search') {
        await m.search(t, 'd');
      } else {
        await m.lookup(t, 'd');
      }
      await r.back(t);
      expect(r.position(t), c);
      await r.back(t);
      expect(r.position(t), b);
      await r.back(t);
      expect(r.position(t), a);
      expect(r.view(t).actions.previousLocation, isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    });
  }

  testWidgets('search then link returns to link origin then search origin', (
    t,
  ) async {
    final m = await mount(t), r = m.reader;
    final a = r.position(t);
    await m.search(t, 'b');
    final b = r.position(t);
    await r.link(t, 'C');
    expect(r.view(t).actions.previousLocationLabel, isNull);
    expect(s.search(r, t).highlight.value, isNull);
    await r.back(t);
    expect(r.position(t), b);
    expect(r.view(t).actions.previousLocationLabel, 'Back to search start');
    await r.back(t);
    expect(r.position(t), a);
    expect(r.view(t).actions.previousLocation, isNull);
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
  });
  testWidgets('link then consecutive search hits preserve both outer origins', (
    t,
  ) async {
    final m = await mount(t), r = m.reader;
    final a = r.position(t);
    await r.link(t, 'B');
    final b = r.position(t);
    await m.search(t, 'c');
    await m.search(t, 'd');
    await r.back(t);
    expect(r.position(t), b);
    await r.back(t);
    expect(r.position(t), a);
    expect(r.view(t).actions.previousLocation, isNull);
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
  });
  testWidgets(
    'search from a directory auxiliary returns through it before an older bookmark',
    (t) async {
      final m = await mount(t, directoryAuxiliary: true), r = m.reader;
      final a = r.position(t);
      await m.lookup(t, 'b');
      final b = r.position(t);
      await f.selectContents(t, 'Supplement');
      final auxiliary = r.position(t);
      await m.search(t, 'c');
      expect(r.view(t).content.key, r.key('c'));
      await r.back(t);
      expect(r.view(t).content.key, r.key('notes'));
      expect(r.position(t), auxiliary);
      expect(r.view(t).actions.previousLocationLabel, 'Return to reading');
      await r.back(t);
      expect(r.view(t).content.key, r.key('b'));
      expect(r.position(t), b);
      expect(
        r.view(t).actions.previousLocationLabel,
        'Back to previous reading position',
      );
      await r.back(t);
      expect(r.view(t).content.key, r.key('a'));
      expect(r.position(t), a);
      expect(r.view(t).actions.previousLocation, isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
  testWidgets(
    'bookmark search bookmark only merges the current top and deletes no origins',
    (t) async {
      final m = await mount(t), r = m.reader;
      final a = r.position(t);
      await m.lookup(t, 'b');
      final b = r.position(t);
      await m.search(t, 'c');
      final c = r.position(t);
      await m.lookup(t, 'd');
      expect(
        r.view(t).actions.previousLocationLabel,
        'Back to previous reading position',
      );
      final stored = await t.runAsync(
        () => m.bookmarks.snapshot(r.book.detail.summary.key),
      );
      for (final mark in stored!.bookmarks) {
        await t.runAsync(
          () => m.bookmarks.deleteBookmark(
            mark,
            cancellation: CancellationSource().token,
          ),
        );
        await t.pumpAndSettle();
      }
      await t.pumpAndSettle();
      await r.back(t);
      expect(r.position(t), c);
      await r.back(t);
      expect(r.position(t), b);
      await r.back(t);
      expect(r.position(t), a);
      expect(r.view(t).actions.previousLocation, isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
  testWidgets(
    'continuous bookmarks keep A; ordinary reading is the next link origin',
    (t) async {
      final m = await mount(t), r = m.reader;
      final a = r.position(t);
      await m.lookup(t, 'b');
      await m.lookup(t, 'c');
      unawaited(r.view(t).viewportController!.next());
      await t.pumpAndSettle();
      final prime = r.position(t);
      await r.link(t, 'D');
      await r.back(t);
      expect(r.position(t), prime);
      await r.back(t);
      expect(r.position(t), a);
      expect(r.view(t).actions.previousLocation, isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
  testWidgets(
    'no-op explicit selection preserves a lookup but a real seek ends it',
    (t) async {
      final m = await mount(t), r = m.reader;
      await m.lookup(t, 'b');
      await drive(
        t,
        r.view(t).actions.navigatePosition!(r.position(t), () => true),
      );
      await t.pumpAndSettle();
      expect(r.view(t).actions.previousLocation, isNotNull);
      final c = r.view(t).content;
      final next = ReaderPosition(
        contentRevision: c.contentRevision,
        blockKey: c.blocks[3].blockKey,
        blockIndex: 3,
        blockFraction: 0,
        chapterFraction: ReaderPosition.fractionFor(
          blockIndex: 3,
          blockFraction: 0,
          blockCount: c.blocks.length,
        ),
      );
      await drive(t, r.view(t).actions.navigatePosition!(next, () => true));
      await t.pumpAndSettle();
      expect(r.view(t).actions.previousLocation, isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
}
