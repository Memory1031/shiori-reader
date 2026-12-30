import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/app.dart';
import 'package:shiori/app/routes.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/reader/reader_screen.dart';
import 'package:shiori/features/reader/viewport/paged_reader_viewport.dart';
import 'package:shiori/features/reader/viewport/page_turn.dart';

import 'cross_chapter_drag_test.dart' as book;
import 'desktop_reading_test.dart' show expectSourceVisible;
import 'restore_test.dart' show anchor;
import 'settings_test.dart' show Store;
import 'spread_test.dart' show chapter;

const _outer = Size(466, 678);
const _inner = Size(951, 669);
const _frame = Duration(milliseconds: 16);

// One frame per intermediate geometry, with no wait for repagination.
Future<void> _resize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  await tester.pump(_frame);
}

void main() {
  testWidgets(
    'a new fold between locating and painting cannot replace a deep target with the page start',
    (tester) async {
      final h = book.Harness();
      addTearDown(() => h.close(tester));
      final block = ParagraphBlock(
        text: List.generate(1100, (i) => '第$i段：海面上亮起一盏灯。').join(),
      );
      final content = ChapterContent(
        key: h.key(0),
        title: 'Reflow',
        blocks: [block],
      );
      h.repository.contents[h.key(0)] = content;
      await h.open(tester);
      final view = book.active(tester);
      final controller = view.viewportController!;
      final deep = anchor(content, 0, .901);
      final origin = controller.capture()!;
      final restore = controller.restoreConfirmed(deep, isCurrent: () => true);
      // At the end of the locating frame the next paint is still pending.
      for (var i = 0; i < 200; i++) {
        await tester.pump(_frame);
        if (controller.inspectDisplayedPage() != null) break;
      }
      expect(controller.inspectDisplayedPage(), isNotNull);
      expect(controller.isRestoring, isTrue);
      await _resize(tester, _outer);
      for (final width in [530, 710, 787, 788, 820, 951, 788, 787, 788, 466]) {
        await _resize(tester, Size(width.toDouble(), 678));
      }
      final prefs = view.preferences!;
      prefs.update(prefs.value.copyWith(fontSize: 28));
      await _resize(tester, _inner);
      prefs.update(prefs.value.copyWith(fontSize: 22));
      await tester.pumpAndSettle();
      expect(await restore, isTrue);
      expect(controller.capture(), deep);
      expect(controller.inspectDisplayedPage()!.columns, 2);
      expect(
        tester
            .widget<PagedReaderViewport>(find.byType(PagedReaderViewport))
            .textStyle
            .fontSize,
        22,
      );
      final cp = (deep.blockFraction * block.text.runes.length).round();
      expectSourceVisible(tester, block, cp);
      expect(await view.session!.saveForExit(), isTrue);
      expect(h.library.writes.last.position, deep);
      expect(
        h.library.writes.map((p) => p.position),
        everyElement(isIn([origin, deep])),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await h.open(tester);
      expect(book.active(tester).viewportController!.capture(), deep);
      expectSourceVisible(tester, block, cp);
    },
  );

  testWidgets(
    'unfolding during a reverse turn lands on the original in-page anchor',
    (tester) async {
      final h = book.Harness();
      addTearDown(() => h.close(tester));
      final block = ParagraphBlock(text: '那道光在海面上转了一圈。' * 450);
      final content = ChapterContent(
        key: h.key(0),
        title: 'Reverse',
        blocks: [block],
      );
      h.repository.contents[h.key(0)] = content;
      await h.open(tester);
      final controller = book.active(tester).viewportController!;
      final origin = anchor(content, 0, .551);
      controller.restore(origin);
      await tester.pumpAndSettle();
      final forward = controller.next();
      await tester.pumpAndSettle();
      await forward;
      expect(controller.capture()!.blockFraction, greaterThan(.551));
      final back = controller.previous();
      await tester.pump();
      expect(controller.isTurning, isTrue);
      await _resize(tester, _inner);
      await tester.pumpAndSettle();
      await back;
      expect(controller.capture(), origin);
      expectSourceVisible(
        tester,
        block,
        (block.text.runes.length * .551).round(),
      );
      await book.active(tester).session!.flushProgress();
      expect(h.library.writes.last.position, origin);
    },
  );

  for (final phase in [
    'held',
    'rebound',
    'released',
    'queued tap',
    'hinge',
    'safe area',
  ]) {
    testWidgets(
      'reflow resolves a $phase turn before painting a different column count',
      (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = _inner;
        addTearDown(tester.view.reset);
        final block = ParagraphBlock(text: '折叠时保留原有位置，确认翻页只前进一页。' * 340);
        final content = chapter([block]);
        final controller = PagedReaderController();
        final samples = <ReaderPosition>[];
        var commits = 0;
        await tester.pumpWidget(
          ShioriApp(
            routes: AppRoutes(
              home: (_) => ReaderContentView(
                content: content,
                viewportController: controller,
                settings: Store()
                  ..value = ReaderSettings(controlsHintSeen: true),
                actions: ReaderActions(pageTurnCommitted: () => commits++),
                onPosition: samples.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final start = controller.capture()!;
        final page = controller.inspectDisplayedPage()!;
        expect(page.columns, 2);
        final end = page.page.end;
        final next = anchor(
          content,
          0,
          (page.chunks[end.unit].start + end.offset) / block.text.runes.length,
        );
        final confirmed = phase == 'released' || phase == 'queued tap';
        final expected = confirmed ? next : start;
        final label = find.byKey(const ValueKey('reader-progress-text'));
        String progress() => tester
            .widget<Text>(
              find.descendant(of: label, matching: find.byType(Text)),
            )
            .data!;
        final originalLabel = progress();
        samples.clear();
        TestGesture? held;
        if (phase == 'queued tap') {
          await tester.tapAt(const Offset(820, 330));
          await tester.pump();
          await tester.tapAt(const Offset(820, 330));
        } else {
          final gesture = await book.drag(
            tester,
            1,
            distance: phase == 'rebound' ? 96 : 330,
          );
          if (phase == 'held' || phase == 'hinge' || phase == 'safe area') {
            held = gesture;
          } else {
            await gesture.up();
          }
        }
        await tester.pump(_frame);
        expect(controller.isTurning, isTrue);
        if (phase == 'safe area') {
          tester.view.padding = const FakeViewPadding(right: 175);
          await tester.pump(_frame);
        } else if (phase == 'hinge') {
          tester.view.displayFeatures = [
            const ui.DisplayFeature(
              bounds: Rect.fromLTWH(310, 0, 20, 669),
              type: ui.DisplayFeatureType.hinge,
              state: ui.DisplayFeatureState.postureHalfOpened,
            ),
          ];
          await tester.pump(_frame);
        } else {
          await _resize(tester, _outer);
        }
        expect(controller.isTurning, isFalse);
        // Check the first paint, before deferred visual notifications run.
        expect(
          tester
              .widgetList<PageTurnOverlay>(find.byType(PageTurnOverlay))
              .any((o) => o.frame.turning),
          isFalse,
        );
        expect(progress(), originalLabel);
        expect(
          tester
              .widget<PagedReaderViewport>(find.byType(PagedReaderViewport))
              .columns,
          1,
        );
        await held?.up();
        tester.view.resetPadding();
        tester.view.resetDisplayFeatures();
        await _resize(tester, const Size(510, 660));
        await _resize(tester, _outer);
        await tester.pumpAndSettle();
        expect(commits, confirmed ? 1 : 0);
        expect(controller.capture(), expected);
        expect(samples, isNotEmpty);
        expect(samples, everyElement(expected));
        expectSourceVisible(
          tester,
          block,
          (expected.blockFraction * block.text.runes.length).round(),
        );
        final turn = controller.next();
        await tester.pumpAndSettle();
        await turn;
        expect(
          controller.capture()!.blockFraction,
          greaterThan(expected.blockFraction),
        );
      },
    );
  }

  testWidgets(
    'a fold discards a pending chapter even when both load and save finish late',
    (tester) async {
      final h = book.Harness();
      final load = Completer<Result<LoadResult<ChapterContent>>>();
      final save = Completer<Result<bool>>();
      addTearDown(() async {
        if (!load.isCompleted) load.complete(h.repository.result(h.key(1)));
        if (!save.isCompleted) save.complete(const Success(true));
        await h.close(tester);
      });
      h.repository.holds[h.key(1)] = load;
      h.library.save = save;
      await h.open(tester);
      final original = book.active(tester);
      final position = original.viewportController!.capture();
      final drag = await book.drag(tester, 1);
      await drag.up();
      await book.layoutFrames(tester);
      expect(h.library.saveCalls, greaterThan(0));
      final wait = find.byKey(const ValueKey('cancel-chapter-turn'));
      expect(wait, findsOneWidget);
      final request = h.repository.requests.lastWhere((r) => r.$1 == h.key(1));
      await _resize(tester, _inner);
      await _resize(tester, _outer);
      expect(request.$3.isCancelled, isTrue);
      load.complete(h.repository.result(h.key(1)));
      save.complete(const Success(true));
      await tester.pumpAndSettle();
      expect(wait, findsNothing);
      expect(book.active(tester).session, same(original.session));
      expect(original.viewportController!.capture(), position);
      expect(h.library.sessions, 1);
      expect(h.library.writes, isNotEmpty);
      expect(
        h.library.writes.every(
          (w) => w.chapterKey == h.key(0) && w.position == position,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'a fold before chapter commit cancels; after commit it retains the new session',
    (tester) async {
      final h = book.Harness();
      addTearDown(() => h.close(tester));
      await h.open(tester);
      final old = book.active(tester).session;
      final drag = await book.drag(tester, 1);
      await drag.up();
      await book.layoutFrames(tester);
      await tester.pump(_frame);
      expect(book.frame(tester).progress, inExclusiveRange(0, 1));
      await _resize(tester, _inner);
      await tester.pumpAndSettle();
      expect(book.active(tester).session, same(old));
      expect(h.library.sessions, 1);
      expect(book.frame(tester).progress, 0);
      book.active(tester).actions.nextChapter!();
      await tester.pumpAndSettle();
      final committed = book.active(tester);
      expect(committed.content.key, h.key(1));
      final anchor = committed.viewportController!.capture();
      await _resize(tester, _outer);
      await _resize(tester, _inner);
      await tester.pumpAndSettle();
      expect(book.active(tester).session, same(committed.session));
      expect(committed.viewportController!.capture(), anchor);
      expect(h.library.sessions, 2);
      expect(await committed.session!.saveForExit(), isTrue);
      expect(h.library.writes.last.chapterKey, h.key(1));
      expect(h.library.writes.last.position, anchor);
    },
  );
}
