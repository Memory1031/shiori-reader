import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/dev/fixtures.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/reader/reader_linked_text.dart';
import 'package:shiori/features/reader/viewport/page_boundaries.dart';
import 'package:shiori/features/reader/viewport/page_layout.dart';
import 'package:shiori/features/reader/viewport/paged_reader_viewport.dart';
import 'package:shiori/features/reader/viewport/render_chunk.dart';

const style = TextStyle(
  inherit: false,
  fontFamily: 'Ahem',
  fontSize: 20,
  height: 1,
);
ChapterContent chapter(bool headings, {int count = 52}) => ChapterContent(
  key: fixtureChapterKey(FixtureScenario.shortChapter),
  title: 'Canonical',
  blocks: [
    for (var i = 0; i < count; i++) ...[
      if (headings && i % 9 == 0) HeadingBlock(text: 'Heading $i', level: 1),
      ParagraphBlock(text: 'Line $i'),
    ],
  ],
);
PageLayout layout(
  ChapterContent content, {
  double height = 200,
  int columns = 1,
}) => PageLayout(
  index: ChunkIndex(content),
  columns: columns,
  width: 300,
  height: height,
  style: style,
  scaler: TextScaler.noScaling,
  direction: TextDirection.ltr,
  paragraphSpacing: 0,
);
List<ReaderPage> canonical(PageLayout layout) {
  final result = <ReaderPage>[];
  var cursor = const PageCursor(0, 0);
  while (true) {
    final page = layout.forward(cursor);
    if (page == null) return result;
    result.add(page);
    cursor = page.end;
  }
}

Widget view(
  ChapterContent content,
  PagedReaderController controller, {
  bool end = false,
  ReaderPosition? initial,
  double height = 200,
  TextStyle textStyle = style,
  int columns = 1,
  TxtBlankLineMode blankLines = TxtBlankLineMode.merge,
  Map<MediaRef, double> imageHeights = const {},
  void Function(ReaderPosition, bool)? onPosition,
  VoidCallback? onRestoreStart,
}) => MaterialApp(
  home: Center(
    child: SizedBox(
      width: 300,
      height: height,
      child: PagedReaderViewport(
        content: content,
        controller: controller,
        startAtEnd: end,
        imageHeights: imageHeights,
        initialPosition: initial,
        textStyle: textStyle,
        columns: columns,
        txtBlankLines: blankLines,
        paragraphSpacing: 0,
        onPosition: onPosition,
        onRestoreStart: onRestoreStart,
      ),
    ),
  ),
);
String visible(WidgetTester tester) => tester
    .widgetList<ReaderLinkedText>(find.byType(ReaderLinkedText))
    .map((w) => w.text)
    .join('|');
String expected(ReaderPage page) =>
    page.fragments.where((f) => f.text != '').map((f) => f.text).join('|');
Future<void> turn(
  WidgetTester tester,
  PagedReaderController c,
  bool next,
) async {
  final future = next ? c.next() : c.previous();
  await tester.pumpAndSettle();
  await future;
}

void main() {
  testWidgets('a smaller CJK subtitle does not narrow the following body', (
    tester,
  ) async {
    final content = ChapterContent(
      key: chapter(false).key,
      title: 'Cell width',
      blocks: [
        ParagraphBlock(text: '海边（Day 2）', authoredIndent: 0),
        ParagraphBlock(text: '文' * 15, authoredIndent: 0),
      ],
    );
    final together = layout(content).forward(const PageCursor(0, 0))!;
    final fresh = layout(content).forward(const PageCursor(1, 0))!;
    expect(together.fragments.last.height, fresh.fragments.single.height);
    expect(together.fragments.last.height, 20);
  });

  testWidgets('a plain retry keeps the complete slice and consumes it once', (
    tester,
  ) async {
    for (final txt in [false, true]) {
      final content = ChapterContent(
        key: chapter(false).key,
        title: 'Column break',
        lineSeparated: txt,
        blocks: [ParagraphBlock(text: 'x' * 36 + (txt ? '\n' : ''))],
      );
      final owner = layout(content, height: 40);
      final first = owner.forward(const PageCursor(0, 0))!;
      expect(first.end.offset, 30);
      final before = owner.measuredChunks;
      final second = owner.forward(first.end)!;
      expect(owner.measuredChunks, before);
      expect(second.fragments.single.text, 'x' * 6);
      expect(second.fragments.single.end, txt ? 37 : 36);
      expect(second.end.unit, 1);
      final fresh = owner.forward(first.end)!;
      expect(owner.measuredChunks, before + 1);
      expect(fresh.fragments.single.height, second.fragments.single.height);
      final spread = layout(
        content,
        height: 40,
        columns: 2,
      ).forward(const PageCursor(0, 0))!;
      expect(spread.columnBreak, 1);
      expect(expected(spread), '${expected(first)}|${expected(second)}');
    }
  });

  testWidgets('a retry never overrides a new target or styled text', (
    tester,
  ) async {
    final plain = layout(chapter(false, count: 3), height: 40);
    final first = plain.forward(const PageCursor(0, 0))!;
    final changed = plain.forward(PageCursor(first.end.unit, 2))!;
    expect(changed.fragments.single.text, 'ne 2');
    final before = plain.measuredChunks;
    expect(expected(plain.forward(first.end)!), 'Line 2');
    expect(plain.measuredChunks, before + 1);

    for (final block in [
      ParagraphBlock(text: 'Line', leadingIndent: 2),
      ParagraphBlock(
        text: 'Line',
        inlineStyles: [InlineTextStyle(start: 0, length: 2, bold: true)],
      ),
    ]) {
      final content = ChapterContent(
        key: chapter(false).key,
        title: 'Styled',
        blocks: [...chapter(false, count: 2).blocks, block],
      );
      final owner = layout(content, height: 40);
      final end = owner.forward(const PageCursor(0, 0))!.end;
      final before = owner.measuredChunks;
      expect(expected(owner.forward(end)!), 'Line');
      expect(owner.measuredChunks, greaterThan(before));
    }
  });

  testWidgets('a chain above the handoff limit is discarded, not truncated', (
    tester,
  ) async {
    final content = ChapterContent(
      key: fixtureChapterKey(FixtureScenario.longChapter),
      title: 'Page breaks',
      blocks: List.filled(2049, ParagraphBlock(text: 'x')),
      pageBreakBefore: List.generate(2048, (i) => i + 1),
    );
    final book = PageBoundaries(layout(content));
    var page = book.forward(const PageCursor(0, 0))!;
    late ForwardPagePrefix half;
    for (var i = 1; i < 2049; i++) {
      if (i == 1024) half = book.snapshotPrefix()!;
      if (i == 1025) {
        expect(half.fitsAlongside(half), isTrue);
        expect(half.fitsAlongside(book.snapshotPrefix()!), isFalse);
      }
      page = book.forward(page.end)!;
    }
    expect(page.end.unit, 2049);
    expect(book.snapshotPrefix(), isNull);
    expect(book.snapshotEnd(page), isNull);
  });

  testWidgets('returning to a layout follows reading beyond its prefix', (
    tester,
  ) async {
    final content = chapter(false, count: 450);
    final c = PagedReaderController();
    final owner = layout(content);
    final initial = owner.position(const PageCursor(341, 0));
    Future<void> resize(double height) async {
      await tester.pumpWidget(
        view(content, c, initial: initial, height: height),
      );
      await tester.pumpAndSettle();
    }

    await resize(200);
    expect(c.snapshotEnd(), isNull);
    expect(c.measuredChunks, greaterThan(300));
    await resize(120);
    expect(c.measuredChunks, greaterThan(300));
    for (var i = 0; i < 4; i++) {
      await turn(tester, c, true);
    }
    final moved = c.capture()!;
    expect(moved.blockIndex, greaterThan(350));
    final pages = canonical(owner);
    final index = pages.indexWhere(
      (p) => p.fragments.any((f) => f.unit == moved.blockIndex),
    );
    await resize(200);
    expect(c.measuredChunks, lessThan(80));
    expect(c.capture(), moved);
    expect(visible(tester), expected(pages[index]));
    await turn(tester, c, false);
    expect(visible(tester), expected(pages[index - 1]));
    await turn(tester, c, true);
    expect(visible(tester), expected(pages[index]));
    await resize(120);
    expect(c.measuredChunks, lessThan(50));
    await resize(160);
    await resize(200);
    expect(c.measuredChunks, greaterThan(300), reason: 'only one spare');
  });

  testWidgets(
    'only the latest interrupted reflow scans beyond its first page',
    (tester) async {
      final content = chapter(false, count: 450);
      final c = PagedReaderController();
      final initial = layout(content).position(const PageCursor(410, 2));
      final samples = <ReaderPosition>[];
      Future<void> resize(double height) => tester.pumpWidget(
        view(
          content,
          c,
          height: height,
          initial: initial,
          onPosition: (p, _) => samples.add(p),
        ),
      );
      await resize(200);
      await tester.pumpAndSettle();
      samples.clear();
      int firstPage(double height) {
        final owner = layout(content, height: height);
        owner.forward(const PageCursor(0, 0));
        return owner.measuredChunks;
      }

      await resize(160);
      expect(
        c.measuredChunks,
        greaterThan(firstPage(160)),
        reason: 'An isolated resize starts seeking immediately',
      );
      for (final height in [120.0, 140.0, 180.0]) {
        await resize(height);
        expect(c.isRestoring, isTrue);
        expect(c.measuredChunks, firstPage(height));
        expect(samples, isEmpty);
      }
      await tester.pump();
      expect(c.measuredChunks, greaterThan(firstPage(180)));
      await tester.pumpAndSettle();
      expect(samples, [initial]);
      expect(visible(tester), contains('Line 410'));
    },
  );

  testWidgets('a stepped fold can still return to either settled layout', (
    tester,
  ) async {
    final content = chapter(false, count: 450);
    final c = PagedReaderController();
    final initial = layout(content).position(const PageCursor(410, 2));
    Future<void> resize(double height, {int columns = 1}) => tester.pumpWidget(
      view(content, c, height: height, columns: columns, initial: initial),
    );
    await resize(200);
    await tester.pumpAndSettle();
    final outer = visible(tester);
    await resize(180, columns: 2);
    await tester.pumpAndSettle();
    final inner = visible(tester);
    expect(inner, isNot(outer));
    for (final (height, columns, expectedPage) in [
      (200.0, 1, outer),
      (200.0, 1, outer),
      (180.0, 2, inner),
    ]) {
      await resize(120);
      await resize(140);
      expect(c.isRestoring, isTrue);
      await resize(height, columns: columns);
      expect(c.isRestoring, isFalse);
      expect(c.capture(), initial);
      expect(visible(tester), expectedPage);
      expect(c.measuredChunks, lessThan(40));
    }
  });

  testWidgets('interrupted font changes keep the last settled spread', (
    tester,
  ) async {
    final content = chapter(false, count: 450);
    final c = PagedReaderController();
    final initial = layout(content).position(const PageCursor(341, 2));
    final samples = <ReaderPosition>[];
    Future<void> font(double size) => tester.pumpWidget(
      view(
        content,
        c,
        columns: 2,
        textStyle: style.copyWith(fontSize: size),
        initial: initial,
        onPosition: (p, _) => samples.add(p),
      ),
    );
    await font(20);
    await tester.pumpAndSettle();
    final original = visible(tester);
    samples.clear();
    for (final size in [23.0, 25.0, 27.0, 24.0]) {
      await font(size);
      expect(c.isRestoring, isTrue);
    }
    await font(20);
    await tester.pumpAndSettle();
    expect(samples, [initial]);
    expect(visible(tester), original);
    expect(c.measuredChunks, lessThan(50));
    await font(24);
    await tester.pumpAndSettle();
    await tester.binding.handleSystemMessage({'type': 'fontsChange'});
    await tester.pumpAndSettle();
    await font(20);
    await tester.pumpAndSettle();
    expect(c.measuredChunks, greaterThan(300));
  });

  testWidgets('returning to TXT respects the blank line mode', (tester) async {
    final original = ChapterContent(
      key: fixtureChapterKey(FixtureScenario.longChapter),
      title: 'Lines',
      lineSeparated: true,
      blocks: [
        for (var i = 0; i < 450; i++)
          ParagraphBlock(text: i % 5 == 0 ? '  ' : 'line $i'),
      ],
    );
    final initial = layout(original).position(const PageCursor(343, 0));
    final c = PagedReaderController();
    Future<void> show(
      double height, {
      TxtBlankLineMode lines = TxtBlankLineMode.merge,
    }) async {
      await tester.pumpWidget(
        view(original, c, initial: initial, height: height, blankLines: lines),
      );
      await tester.pumpAndSettle();
    }

    await show(200);
    final first = visible(tester);
    await show(120);
    await show(200);
    expect(c.measuredChunks, lessThan(50));
    expect(visible(tester), first);
    await show(120, lines: TxtBlankLineMode.preserve);
    expect(c.measuredChunks, greaterThan(200));
  });

  testWidgets('a changed image height or new chapter invalidates the spare', (
    tester,
  ) async {
    final ref = fixtureMediaRef(0);
    final base = chapter(false, count: 450);
    ChapterContent make(List<int> breaks) => ChapterContent(
      key: base.key,
      title: base.title,
      blocks: [
        ImageBlock(media: ref),
        ...base.blocks,
      ],
      pageBreakBefore: breaks,
    );
    final original = make([]);
    final initial = layout(original).position(const PageCursor(343, 0));
    final c = PagedReaderController();
    Future<void> show(
      ChapterContent content,
      double height,
      double image,
    ) async {
      await tester.pumpWidget(
        view(
          content,
          c,
          initial: initial,
          height: height,
          imageHeights: {ref: image},
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(original, 200, 40);
    await show(original, 120, 40);
    await show(original, 200, 120);
    expect(c.measuredChunks, greaterThan(200));
    final revised = make([2]);
    expect(revised.contentRevision, original.contentRevision);
    await show(revised, 120, 40);
    expect(c.measuredChunks, greaterThan(200));
  });

  testWidgets(
    'an equal TXT layout resumes on the visible line and invalidates on resize',
    (tester) async {
      final content = ChapterContent(
        key: fixtureChapterKey(FixtureScenario.longChapter),
        title: 'Lines',
        lineSeparated: true,
        blocks: [
          for (var i = 0; i < 206; i++)
            ParagraphBlock(text: i % 5 == 0 ? '  ' : 'line $i'),
        ],
      );
      final source = PagedReaderController();
      await tester.pumpWidget(view(content, source, end: true));
      await tester.pumpAndSettle();
      final snapshot = source.snapshotEnd()!;
      final anchor = source.capture();
      final last = visible(tester);
      await tester.pumpWidget(const SizedBox());
      final target = PagedReaderController(previousEnd: () => snapshot);
      await tester.pumpWidget(view(content, target, end: true));
      await tester.pumpAndSettle();
      expect(target.measuredChunks, lessThan(30));
      expect(target.capture(), anchor);
      expect(visible(tester), last);
      await tester.pumpWidget(view(content, target, end: true, height: 120));
      expect(target.isRestoring, isTrue);
      await tester.pumpAndSettle();
      final resized = layout(content, height: 120);
      expect(
        target.capture(),
        resized.position(canonical(resized).last.visibleStart),
      );
    },
  );

  testWidgets(
    'handed-off spreads retain every canonical predecessor without a prefix scan',
    (tester) async {
      final content = chapter(true, count: 500);
      PageBoundaries fresh() => PageBoundaries(layout(content, columns: 2));
      final source = fresh();
      final pages = <ReaderPage>[];
      var cursor = const PageCursor(0, 0);
      while (cursor.unit < source.layout.index.chunks.length) {
        final page = source.forward(cursor)!;
        pages.add(page);
        cursor = page.end;
      }
      final incomplete = fresh();
      final end = incomplete.forward(pages.last.start)!;
      expect(incomplete.snapshotPrefix(), isNull);
      expect(incomplete.snapshotEnd(end), isNull);
      final snapshot = source.snapshotEnd(pages.last)!;
      final restored = fresh();
      var page = restored.restoreEnd(snapshot)!;
      for (final original in pages.reversed) {
        expect(expected(page), expected(original));
        expect(page.columnBreak, original.columnBreak);
        expect(
          restored.layout.position(page.visibleStart),
          source.layout.position(original.visibleStart),
        );
        if (original == pages.first) break;
        final measured = restored.layout.measuredChunks;
        page = restored.backward(page.start)!;
        expect(restored.layout.measuredChunks - measured, lessThan(50));
      }
    },
  );

  testWidgets(
    'end handoff rejects equal revisions with new page breaks, geometry or image heights',
    (tester) async {
      final ref = fixtureMediaRef(0);
      final base = chapter(false, count: 253);
      ChapterContent make(List<int> breaks) => ChapterContent(
        key: base.key,
        title: base.title,
        blocks: [
          ImageBlock(media: ref),
          ...base.blocks,
        ],
        pageBreakBefore: breaks,
      );
      final original = make([]);
      final source = PagedReaderController();
      await tester.pumpWidget(
        view(original, source, end: true, imageHeights: {ref: 40}),
      );
      await tester.pumpAndSettle();
      final snapshot = source.snapshotEnd()!;
      for (final (content, height, image) in [
        (make([2]), 200.0, 40.0),
        (original, 180.0, 40.0),
        (original, 200.0, 120.0),
      ]) {
        expect(content.contentRevision, original.contentRevision);
        await tester.pumpWidget(const SizedBox());
        final cold = PagedReaderController();
        await tester.pumpWidget(
          view(
            content,
            cold,
            end: true,
            height: height,
            imageHeights: {ref: image},
          ),
        );
        await tester.pumpAndSettle();
        final coldAnchor = cold.capture();
        final coldText = visible(tester);
        await tester.pumpWidget(const SizedBox());
        final retry = PagedReaderController(previousEnd: () => snapshot);
        await tester.pumpWidget(
          view(
            content,
            retry,
            end: true,
            height: height,
            imageHeights: {ref: image},
          ),
        );
        expect(retry.isRestoring, isTrue);
        await tester.pumpAndSettle();
        expect(retry.measuredChunks, greaterThan(200));
        expect(retry.capture(), coldAnchor);
        expect(visible(tester), coldText);
      }
    },
  );

  testWidgets(
    'font invalidation cancels an indented end seek and releases the old layout',
    (tester) async {
      final content = ChapterContent(
        key: chapter(false).key,
        title: 'Indent',
        blocks: [
          for (var i = 0; i < 503; i++)
            ParagraphBlock(text: '「${'…' * 12}」', leadingIndent: 2),
        ],
      );
      final c = PagedReaderController();
      final samples = <ReaderPosition>[];
      var restores = 0;
      await tester.pumpWidget(
        view(
          content,
          c,
          end: true,
          onPosition: (p, _) => samples.add(p),
          onRestoreStart: () => restores++,
        ),
      );
      expect(c.isRestoring, isTrue);
      expect(samples, isEmpty);
      expect(c.measuredChunks, lessThan(503));
      expect(restores, 1);
      await tester.binding.handleSystemMessage({'type': 'fontsChange'});
      await tester.pump();
      expect(
        restores,
        2,
        reason: 'The font notification itself must invalidate layout',
      );
      expect(samples, isEmpty);
      await tester.pumpWidget(
        view(
          content,
          c,
          end: true,
          height: 240,
          onPosition: (p, _) => samples.add(p),
          onRestoreStart: () => restores++,
        ),
      );
      await tester.pumpAndSettle();
      expect(restores, 3);
      final owner = layout(content, height: 240);
      final last = canonical(owner).last;
      final fragments = find
          .byType(ReaderLinkedText)
          .evaluate()
          .where(
            (element) =>
                element.findAncestorWidgetOfExactType<ReaderLinkedText>() ==
                null,
          )
          .map((element) => (element.widget as ReaderLinkedText).text)
          .join('|');
      expect(fragments, expected(last));
      expect(samples, [owner.position(last.visibleStart)]);
      expect(owner.indentAttempts, greaterThan(0));
      await tester.pumpWidget(const SizedBox());
      await tester.binding.handleSystemMessage({'type': 'fontsChange'});
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('deep seek shows loading and retains old page during restore', (
    tester,
  ) async {
    final content = chapter(false, count: 2000);
    final controller = PagedReaderController();
    await tester.pumpWidget(view(content, controller));
    await tester.pumpAndSettle();
    final old = visible(tester);
    final target = layout(content).position(const PageCursor(1900, 0));
    controller.restore(target);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(visible(tester), old);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(visible(tester), contains('Line 1900'));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      view(content, PagedReaderController(), initial: target),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(visible(tester), contains('Line 1900'));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'seek inside text after a full-page image uses canonical containing page',
    (tester) async {
      final content = ChapterContent(
        key: fixtureChapterKey(FixtureScenario.shortChapter),
        title: 'Seek',
        blocks: [
          ...chapter(false, count: 35).blocks,
          ImageBlock(media: fixtureMediaRef(0), width: 300, height: 400),
          ParagraphBlock(text: 'Dialogue before request.'),
          ParagraphBlock(
            text: 'Here is the request followed by more prose. ' * 4,
          ),
          ...chapter(false, count: 20).blocks,
        ],
      );
      final l = layout(content);
      final pages = canonical(l);
      final target = l.position(const PageCursor(37, 5));
      final expectedIndex = pages.indexWhere(
        (p) =>
            p.fragments.any((f) => f.unit == 37 && f.start <= 5 && f.end > 5),
      );
      expect(expectedIndex, greaterThan(0));
      final c = PagedReaderController();
      await tester.pumpWidget(view(content, c));
      await tester.pumpAndSettle();
      c.restore(target);
      await tester.pumpAndSettle();
      expect(visible(tester), expected(pages[expectedIndex]));
      for (var i = expectedIndex - 1; i >= 0; i--) {
        await turn(tester, c, false);
        expect(c.capture(), l.position(pages[i].start));
      }
      final measured = c.measuredChunks;
      c.restore(target);
      await tester.pumpAndSettle();
      expect(visible(tester), expected(pages[expectedIndex]));
      expect(c.measuredChunks - measured, lessThan(10));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(view(content, c, initial: target));
      await tester.pumpAndSettle();
      expect(visible(tester), expected(pages[expectedIndex]));
    },
  );
  testWidgets('normal entry stays lazy and a later seek cancels pending seek', (
    tester,
  ) async {
    final content = chapter(false, count: 503);
    final l = layout(content);
    final c = PagedReaderController();
    await tester.pumpWidget(view(content, c));
    await tester.pumpAndSettle();
    expect(c.measuredChunks, lessThan(50));
    c.restore(l.position(const PageCursor(490, 2)));
    await tester.pump();
    expect(c.isRestoring, isTrue);
    c.restore(l.position(const PageCursor(21, 2)));
    await tester.pumpAndSettle();
    final page = canonical(
      l,
    ).firstWhere((p) => p.fragments.any((f) => f.unit == 21));
    expect(visible(tester), expected(page));
  });
  for (final headings in [false, true]) {
    testWidgets(
      'end entry and every reverse page equal forward chain (headings=$headings)',
      (tester) async {
        final content = chapter(headings);
        final l = layout(content);
        final pages = canonical(l);
        if (!headings) expect(pages.last.fragments, hasLength(2));
        final c = PagedReaderController();
        await tester.pumpWidget(view(content, c, end: true));
        await tester.pumpAndSettle();
        for (var i = pages.length - 1; i >= 0; i--) {
          expect(visible(tester), expected(pages[i]));
          expect(c.capture(), l.position(pages[i].start));
          expect(c.cachedPages, lessThanOrEqualTo(7));
          if (i > 0) await turn(tester, c, false);
        }
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'evicted pages and parent rebuild retain forward boundaries (headings=$headings)',
      (tester) async {
        final content = chapter(headings, count: 140);
        final pages = canonical(layout(content));
        expect(pages.length, greaterThan(7));
        final c = PagedReaderController();
        await tester.pumpWidget(view(content, c));
        await tester.pumpAndSettle();
        for (var i = 0; i < pages.length; i++) {
          expect(visible(tester), expected(pages[i]));
          if (i < pages.length - 1) await turn(tester, c, true);
        }
        final measured = c.measuredChunks;
        await tester.pumpWidget(view(content, c));
        await tester.pumpAndSettle();
        expect(c.measuredChunks, measured);
        for (var i = pages.length - 1; i >= 0; i--) {
          expect(visible(tester), expected(pages[i]));
          expect(c.cachedPages, lessThanOrEqualTo(7));
          if (i > 0) await turn(tester, c, false);
        }
      },
    );
  }
  testWidgets(
    'end seek yields, cancels on relayout and publishes only the final page',
    (tester) async {
      final content = chapter(false, count: 503);
      final c = PagedReaderController();
      final samples = <ReaderPosition>[];
      await tester.pumpWidget(
        view(content, c, end: true, onPosition: (p, _) => samples.add(p)),
      );
      expect(c.isRestoring, isTrue);
      expect(samples, isEmpty);
      expect(find.byType(ReaderLinkedText), findsNothing);
      expect(c.measuredChunks, lessThan(503));
      await tester.pumpWidget(
        view(
          content,
          c,
          end: true,
          height: 240,
          onPosition: (p, _) => samples.add(p),
        ),
      );
      await tester.pumpAndSettle();
      final l = layout(content, height: 240);
      expect(visible(tester), expected(canonical(l).last));
      expect(samples, [l.position(canonical(l).last.start)]);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(view(content, c, end: true));
      expect(c.isRestoring, isTrue);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
