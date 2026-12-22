import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/app.dart';
import 'package:shiori/app/routes.dart';
import 'package:shiori/dev/fixtures.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/reader/book_reader_screen.dart';
import 'package:shiori/features/reader/reader_screen.dart';
import 'package:shiori/features/reader/viewport/paper_turn.dart';
import 'package:shiori/l10n/generated/app_localizations.dart';

void main() {
  testWidgets(
    'queued chapter retry cannot revive an older failed request',
    (tester) async {
      tester.view
        ..physicalSize = const Size(1040, 780)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final env = FixtureEnvironment(scenario: FixtureScenario.multiVolume);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await env.close();
      });
      await env.settings.save(
        ReaderSettings(controlsHintSeen: true),
        cancellation: CancellationSource().token,
      );
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('en'),
          routes: AppRoutes(
            home: (_) => BookReaderScreen(
              chapter: fixtureChapterKey(FixtureScenario.multiVolume),
              repository: env.novels,
              library: env.library,
              settings: env.settings,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      ReaderContentView view() =>
          tester.widget<ReaderContentView>(find.byType(ReaderContentView));
      void fail() => env.source.controls.failNext(
        AppFailure(
          kind: FailureKind.network,
          operation: Operation.chapter,
          retryPolicy: RetryPolicy.manual,
        ),
      );
      fail();
      view().actions.navigateChapter!(1);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SnackBarAction, 'Retry'), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Volumes'));
      await tester.pumpAndSettle();
      final target = fixtureChapterKey(FixtureScenario.multiVolume, 2);
      await tester.scrollUntilVisible(find.byKey(ValueKey(target)), 200);
      fail();
      await tester.tap(find.byKey(ValueKey(target)));
      await tester.pumpAndSettle();
      final reads = env.source.controls.calls[Operation.chapter];
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(
        view().content.key,
        fixtureChapterKey(FixtureScenario.multiVolume),
      );
      expect(env.source.controls.calls[Operation.chapter], reads);
      expect(find.widgetWithText(SnackBarAction, 'Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(
        view().content.key,
        fixtureChapterKey(FixtureScenario.multiVolume, 2),
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'chrome and progress sheet share numbered title and content fallback',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final content = const FixtureData().content(FixtureScenario.shortChapter);
      const fullTitle = '第十二章 关于夏日结束以后我们再次相遇的故事';
      for (final catalogTitle in [fullTitle, null]) {
        await tester.pumpWidget(
          ShioriApp(
            locale: const Locale('zh'),
            routes: AppRoutes(
              home: (_) => ReaderContentView(
                key: ValueKey(catalogTitle),
                content: content,
                chapterTitle: catalogTitle,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final l = AppLocalizations.of(
          tester.element(find.byType(ReaderContentView)),
        );
        if (find.text(l.readerGotIt).evaluate().isNotEmpty) {
          await tester.tap(find.text(l.readerGotIt));
          await tester.pumpAndSettle();
        }
        if (find
            .byKey(const ValueKey('reader-chapter-title'))
            .evaluate()
            .isEmpty) {
          await tester.tapAt(tester.getCenter(find.byType(ReaderContentView)));
          await tester.pumpAndSettle();
        }
        final title = find.byKey(const ValueKey('reader-chapter-title'));
        expect(tester.widget<Text>(title).data, catalogTitle ?? content.title);
        expect(find.byTooltip(catalogTitle ?? content.title), findsOneWidget);
        // The compact toolbar may show just the percentage.
        final progress = find.descendant(
          of: find.byKey(const ValueKey('reader-progress-text')),
          matching: find.textContaining('0%'),
        );
        expect(
          tester.widget<Text>(progress).semanticsLabel,
          l.readerChapterPercent('0'),
        );
        await tester.tap(progress);
        await tester.pumpAndSettle();
        final sheet = find.byType(BottomSheet);
        expect(
          find.descendant(
            of: sheet,
            matching: find.text(catalogTitle ?? content.title),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: sheet,
            matching: find.byTooltip(catalogTitle ?? content.title),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'slow next chapter keeps current page until new layout is ready',
    (tester) async {
      final env = FixtureEnvironment(scenario: FixtureScenario.multiVolume);
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('en'),
          routes: AppRoutes(
            home: (_) => BookReaderScreen(
              chapter: fixtureChapterKey(FixtureScenario.multiVolume),
              repository: env.novels,
              library: env.library,
              settings: env.settings,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Keep the exact current page mounted throughout a slow chapter request.
      final before = tester.widget<ReaderContentView>(
        find.byType(ReaderContentView),
      );
      expect(
        before.chapterTitle,
        const FixtureData()
            .catalog(FixtureScenario.multiVolume)
            .flatChapters
            .first
            .title,
      );
      env.source.controls.delays[Operation.chapter] = const Duration(
        seconds: 2,
      );
      before.actions.nextChapter!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester
            .widget<ReaderContentView>(find.byType(ReaderContentView))
            .content
            .key,
        before.content.key,
      );
      await tester.pump(const Duration(seconds: 2));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byWidgetPredicate(
          (w) => w is ReaderContentView && w.key == before.key,
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widgetList<PaperTurnFold>(find.byType(PaperTurnFold))
            .any((fold) => fold.progress > 0 && fold.progress < 1),
        isTrue,
      );
      await tester.pumpAndSettle();
      final next = tester.widget<ReaderContentView>(
        find.byType(ReaderContentView),
      );
      expect(
        next.content.key,
        fixtureChapterKey(FixtureScenario.multiVolume, 1),
      );
      expect(
        next.chapterTitle,
        const FixtureData()
            .catalog(FixtureScenario.multiVolume)
            .flatChapters
            .elementAt(1)
            .title,
      );
      env.source.controls.delays.remove(Operation.chapter);
      next.actions.previousChapter!();
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await env.close();
    },
  );

  testWidgets(
    'cross chapter saves before switching; failure leaves previous progress; catalog chooses key',
    (tester) async {
      final env = FixtureEnvironment(scenario: FixtureScenario.multiVolume);
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('en'),
          routes: AppRoutes(
            home: (_) => BookReaderScreen(
              chapter: fixtureChapterKey(FixtureScenario.multiVolume),
              repository: env.novels,
              library: env.library,
              settings: env.settings,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (find.text('Got it').evaluate().isNotEmpty) {
        await tester.tap(find.text('Got it'));
        await tester.pumpAndSettle();
      }
      env.source.controls.failNext(
        AppFailure(
          kind: FailureKind.network,
          operation: Operation.chapter,
          retryPolicy: RetryPolicy.manual,
        ),
      );
      await tester.tap(find.textContaining('Chapter '));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ButtonStyleButton>(
              find.ancestor(
                of: find.text('Previous chapter'),
                matching: find.bySubtype<ButtonStyleButton>(),
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Next chapter'));
      await tester.pumpAndSettle();
      final saved =
          (await env.library.getProgress(
                    fixtureNovelKey(FixtureScenario.multiVolume),
                    cancellation: CancellationSource().token,
                  )
                  as Success<ReadingProgress?>)
              .value;
      expect(saved!.chapterKey, fixtureChapterKey(FixtureScenario.multiVolume));
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ReaderContentView>(find.byType(ReaderContentView))
            .content
            .key,
        fixtureChapterKey(FixtureScenario.multiVolume, 1),
      );
      if (find.byTooltip('In-volume contents').evaluate().isEmpty) {
        await tester.tapAt(tester.getCenter(find.byType(ReaderContentView)));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('In-volume contents'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Volumes'));
      await tester.pumpAndSettle();
      final target = fixtureChapterKey(FixtureScenario.multiVolume, 2);
      await tester.scrollUntilVisible(find.byKey(ValueKey(target)), 200);
      await tester.tap(find.byKey(ValueKey(target)));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ReaderContentView>(find.byType(ReaderContentView))
            .content
            .key,
        target,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await env.close();
    },
  );
}
