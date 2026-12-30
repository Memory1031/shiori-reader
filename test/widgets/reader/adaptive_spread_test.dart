import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/app.dart';
import 'package:shiori/app/routes.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/reader/reader_linked_text.dart';
import 'package:shiori/features/reader/reader_preferences.dart';
import 'package:shiori/features/reader/reader_screen.dart';
import 'package:shiori/features/reader/viewport/paged_reader_viewport.dart';

import 'desktop_reading_test.dart' show expectSourceVisible;
import 'restore_test.dart' show anchor;
import 'spread_test.dart' show chapter;

void main() {
  testWidgets(
    'unfolding, scaling type and folding retain the visible passage',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(466, 678);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final defaults = ReaderSettings(controlsHintSeen: true);
      final settings = ReaderPreferences(null)..value = defaults;
      final block = ParagraphBlock(text: '从渡船上望过去，灯光已经亮了。' * 300);
      final content = chapter([block]);
      final controller = PagedReaderController();
      await tester.pumpWidget(
        ShioriApp(
          routes: AppRoutes(
            home: (_) => ReaderContentView(
              content: content,
              preferences: settings,
              viewportController: controller,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final target = anchor(content, 0, .6);
      controller.restore(target);
      final viewport = find.byType(PagedReaderViewport);
      Future<void> check(int columns, double width) async {
        await tester.pumpAndSettle();
        final page = tester.widget<PagedReaderViewport>(viewport);
        expect(page.columns, columns);
        expect(page.textStyle.fontSize, settings.value.fontSize);
        expect(controller.inspectDisplayedPage()!.width, width);
        expect(controller.capture(), target);
        expectSourceVisible(
          tester,
          block,
          (block.text.runes.length * .6).round(),
        );
      }

      await check(1, 406);
      tester.view.physicalSize = const Size(951, 669);
      await check(2, 421.5);
      settings.update(defaults.copyWith(fontSize: 28));
      await check(1, 680);
      settings.update(defaults);
      await check(2, 421.5);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      await check(1, 680);
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.physicalSize = const Size(669, 951);
      await check(1, 609);
      tester.view.physicalSize = const Size(800, 720);
      await check(2, 346);
      settings.update(defaults.copyWith(horizontalPadding: 48));
      await check(1, 680);
      settings.update(defaults);
      tester.view.padding = const FakeViewPadding(left: 13);
      await check(1, 680);
      tester.view.padding = const FakeViewPadding(left: 12);
      await check(2, 340);
      tester.view.resetPadding();
      tester.view.physicalSize = const Size(900, 390);
      await check(1, 680);
      tester.view.physicalSize = const Size(1180, 820);
      await check(2, 524);
      tester.view.physicalSize = const Size(466, 678);
      await check(1, 406);
      await tester.pumpWidget(const SizedBox());
      settings.dispose();
    },
  );

  testWidgets(
    'an off-centre hinge stays between pages or outside a single page',
    (tester) async {
      void hinge(Rect rect) {
        tester.view.displayFeatures = [
          ui.DisplayFeature(
            bounds: rect,
            type: ui.DisplayFeatureType.hinge,
            state: ui.DisplayFeatureState.postureHalfOpened,
          ),
        ];
      }

      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(900, 660);
      addTearDown(tester.view.reset);
      hinge(const Rect.fromLTWH(400, 0, 40, 660));
      final settings = ReaderPreferences(null)
        ..value = ReaderSettings(controlsHintSeen: true);
      final content = chapter([ParagraphBlock(text: '读到这里。' * 500)]);
      await tester.pumpWidget(
        ShioriApp(
          routes: AppRoutes(
            home: (_) =>
                ReaderContentView(content: content, preferences: settings),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final viewport = find.byType(PagedReaderViewport);
      PagedReaderViewport page() =>
          tester.widget<PagedReaderViewport>(viewport);
      expect(page().columns, 2);
      expect(page().columnGap, 64);
      expect(tester.getRect(viewport).center.dx, 420);
      final lines = find
          .byType(ReaderLinkedText)
          .evaluate()
          .map((e) => tester.getRect(find.byWidget(e.widget)));
      expect(lines.any((r) => r.right <= 388), isTrue);
      expect(lines.any((r) => r.left >= 452), isTrue);
      expect(lines.every((r) => r.right <= 388 || r.left >= 452), isTrue);

      settings.update(settings.value.copyWith(fontSize: 28));
      await tester.pumpAndSettle();
      expect(page().columns, 1);
      expect(tester.getRect(viewport).left, 470);
      expect(page().contentOrigin, tester.getTopLeft(viewport));
      settings.update(settings.value.copyWith(fontSize: 20));
      hinge(const Rect.fromLTWH(0, 280, 900, 20));
      await tester.pumpAndSettle();
      expect(page().columns, 1);
      expect(tester.getRect(viewport).top, greaterThan(300));
      expect(page().contentOrigin, tester.getTopLeft(viewport));
      await tester.pumpWidget(const SizedBox());
      settings.dispose();
    },
  );
}
