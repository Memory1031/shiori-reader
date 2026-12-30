import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/features/bookshelf/bookshelf_view.dart';
import 'package:shiori/features/bookshelf/desktop_shelf.dart';
import 'package:shiori/features/home/desktop_shell.dart';
import 'package:shiori/features/novel_detail/desktop_detail.dart';
import 'package:shiori/shared/widgets/book_cover.dart';
import 'package:shiori/shared/window_layout.dart';

import 'desktop_shell_test.dart' show ShellHarness;

const hinge = ui.DisplayFeature(
  bounds: Rect.fromLTWH(438, 0, 24, 660),
  type: ui.DisplayFeatureType.hinge,
  state: ui.DisplayFeatureState.postureHalfOpened,
);

void main() {
  test('only a separating display feature divides the workspace', () {
    WindowRegions regions(
      Rect bounds,
      ui.DisplayFeatureType type,
      ui.DisplayFeatureState state,
    ) => WindowRegions.of(
      MediaQueryData(
        size: const Size(900, 660),
        displayFeatures: [
          ui.DisplayFeature(bounds: bounds, type: type, state: state),
        ],
      ),
    );
    const seam = Rect.fromLTWH(420, 0, 0, 660);
    const fold = ui.DisplayFeatureType.fold;
    const half = ui.DisplayFeatureState.postureHalfOpened;
    expect(
      regions(seam, fold, ui.DisplayFeatureState.postureFlat).second,
      isNull,
    );
    expect(regions(seam, fold, half).second?.left, 420);
    expect(
      regions(
        const Rect.fromLTWH(410, 0, 40, 30),
        ui.DisplayFeatureType.cutout,
        ui.DisplayFeatureState.unknown,
      ).second,
      isNull,
    );
    final horizontal = regions(
      const Rect.fromLTWH(0, 360, 900, 20),
      ui.DisplayFeatureType.hinge,
      half,
    );
    expect(horizontal.sideBySide, isFalse);
    expect(horizontal.primary, const Rect.fromLTWH(0, 0, 900, 360));
  });

  testWidgets(
    'touch grid keeps the visible book and selection across the rail breakpoint',
    (tester) async {
      final h = ShellHarness(tester);
      addTearDown(h.close);
      await h.pump(size: const Size(390, 844), extraBooks: 100);
      final shelf = find.byType(BookshelfView);
      final scrollable = find
          .descendant(of: shelf, matching: find.byType(Scrollable))
          .first;
      final state = tester.state<ScrollableState>(scrollable);
      final viewport = h.workspace;
      state.position.jumpTo(2450);
      await tester.pumpAndSettle();
      final first = find.byType(BookCover).hitTestable().first;
      final anchor = tester.widget<BookCover>(first).book.key;
      Finder anchored() => find.byKey(ValueKey(anchor)).hitTestable();
      for (final w in [839.0, 840.0, 951.0]) {
        await h.resize(w, 700);
        final grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          6,
        );
        expect(h.workspace, same(viewport));
        expect(anchored(), findsOneWidget, reason: 'width $w');
      }
      await tester.tap(find.byKey(const ValueKey('book-multi-select')));
      await tester.pumpAndSettle();
      await tester.tap(anchored());
      await tester.pumpAndSettle();
      await h.resize(390, 844);
      expect(find.text(h.l.bookSelectedCount(1)), findsOneWidget);
      expect(anchored(), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('book-selection-exit')));
      await tester.pumpAndSettle();
      expect(h.workspace, same(viewport));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'touch actions work without hover, and an open detail survives folding',
    (tester) async {
      final h = ShellHarness(tester);
      addTearDown(h.close);
      await h.pump(size: const Size(951, 669), onShelf: true);
      await tester.longPress(find.byKey(ValueKey(h.book.key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(h.l.novelDetailsTitle));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('detail-side')), findsOneWidget);
      final detail = tester.element(find.byType(DesktopDetail));
      await h.resize(466, 678);
      expect(tester.element(find.byType(DesktopDetail)), same(detail));
      expect(find.byKey(const ValueKey('detail-side')), findsNothing);
      await h.resize(951, 669);
      expect(tester.element(find.byType(DesktopDetail)), same(detail));
      expect(find.byKey(const ValueKey('detail-side')), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'a short touch workspace uses reachable rail controls without reacting to the keyboard',
    (tester) async {
      final h = ShellHarness(tester);
      addTearDown(h.close);
      await h.pump(size: const Size(740, 360), extraBooks: 8, progress: true);
      final rail = find.byType(ShellNavigation);
      expect(tester.widget<ShellNavigation>(rail).layout, ShellLayout.rail);
      expect(
        tester.getSize(h.item(h.l.searchTitle)).height,
        greaterThanOrEqualTo(48),
      );
      expect(h.item(h.l.updateTitle).hitTestable(), findsOneWidget);
      final first = tester.getRect(
        find
            .descendant(
              of: find.byType(SliverGrid),
              matching: find.byType(BookCover),
            )
            .first,
      );
      expect(first.bottom, lessThanOrEqualTo(360));
      await h.resize(740, 190);
      final more = find.byKey(const ValueKey('rail-overflow'));
      expect(more.hitTestable(), findsOneWidget);
      await tester.tap(more);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(h.l.updateTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(h.l.updateTitle));
      await tester.pumpAndSettle();
      expect(find.text('updates page'), findsOneWidget);
      h.navigation.returnToShelf();
      await tester.pumpAndSettle();
      await h.resize(740, 700);
      tester.view.viewInsets = const FakeViewPadding(bottom: 360);
      await tester.pumpAndSettle();
      expect(rail, findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'the shelf spans a hinge without straddling it, and unfolds in place',
    (tester) async {
      final h = ShellHarness(tester);
      addTearDown(h.close);
      await h.pump(size: const Size(900, 660), extraBooks: 14, progress: true);
      final navigator = h.workspace;
      tester.view.displayFeatures = [hinge];
      await tester.pumpAndSettle();
      void checkSides(Finder items) {
        final rects = items
            .evaluate()
            .map((e) => tester.getRect(find.byWidget(e.widget)))
            .toList();
        expect(rects.any((r) => r.right <= 438), isTrue);
        expect(rects.any((r) => r.left >= 462), isTrue);
        expect(rects.where((r) => r.overlaps(hinge.bounds)), isEmpty);
      }

      checkSides(find.byType(BookCover));
      await tester.tap(find.byTooltip(h.l.shelfList));
      await tester.pumpAndSettle();
      checkSides(find.byType(DesktopBookRow));
      await tester.tap(find.byTooltip(h.l.shelfGrid));
      await tester.pumpAndSettle();
      await h.select(h.l.searchTitle);
      final input = find.byKey(const ValueKey('search-input'));
      expect(tester.getRect(input).overlaps(hinge.bounds), isFalse);
      await tester.enterText(input, 'fold');
      tester.view.resetDisplayFeatures();
      await tester.pumpAndSettle();
      expect(h.workspace, same(navigator));
      expect(find.text('fold'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  test(
    'touch lists and detail use inset space, not device size, and yield to large text',
    () {
      for (final scale in [1.0, 1.5]) {
        final scaler = TextScaler.linear(scale);
        expect(
          desktopShelfListColumns(831, scaler, touch: true),
          scale == 1 ? 2 : 1,
        );
        expect(
          desktopDetailLayout(879, 951, scaler, touch: true).columns,
          scale == 1,
        );
        expect(desktopDetailLayout(879, 951, scaler).columns, isFalse);
      }
    },
  );
}
