import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/theme.dart';
import 'package:shiori/dev/fixtures.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/bookshelf/bookshelf_view.dart';
import 'package:shiori/features/home/continue_reading_card.dart';
import 'package:shiori/features/home/continue_reading_row.dart';
import 'package:shiori/features/home/reading_home.dart';
import 'package:shiori/l10n/generated/app_localizations.dart';
import 'package:shiori/shared/source_image.dart';

import 'book_progress_test.dart' show seed;

class _CoverReads implements ImageRepository {
  final reads = <MediaRef>[];

  @override
  Future<Result<LoadResult<MediaLease>>> load(
    MediaRef ref, {
    required ReadMode mode,
    required CancellationToken cancellation,
  }) async {
    reads.add(ref);
    return Failure(
      AppFailure(kind: FailureKind.cache, operation: Operation.media),
    );
  }
}

void main() {
  for (final desktop in [false, true]) {
    testWidgets(
      'continue cover survives shelf layout changes on ${desktop ? 'desktop' : 'compact'}',
      (tester) async {
        tester.view
          ..physicalSize = desktop
              ? const Size(1280, 720)
              : const Size(390, 800)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final env = FixtureEnvironment();
        addTearDown(env.close);
        final summary = env.source.data.summary(FixtureScenario.shortChapter);
        await seed(env.library, summary, null);
        // Only the continue-reading snapshot needs a cover for this test.
        final token = CancellationSource().token;
        await env.library.putBookshelf(
          BookshelfEntry(
            snapshot: NovelSummary(key: summary.key, title: summary.title),
            addedAt: DateTime.utc(2026),
          ),
          cancellation: token,
        );
        for (var i = 0; i < 22; i++) {
          await env.library.putBookshelf(
            BookshelfEntry(
              snapshot: NovelSummary(
                key: NovelKey(
                  sourceId: summary.key.sourceId,
                  novelId: 'book-$i',
                ),
                title: 'Book $i',
              ),
              addedAt: DateTime.utc(2026),
            ),
            cancellation: token,
          );
        }
        final images = _CoverReads();
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: appTheme(Brightness.light),
            home: ReadingHome(
              repository: env.novels,
              library: env.library,
              sources: const [],
              images: images,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final header = find.byType(
          desktop ? ContinueReadingRow : ContinueReadingCard,
        );
        final cover = find.descendant(
          of: header,
          matching: find.byType(SourceImage),
        );
        final coverState = tester.state(cover);
        final strings = AppLocalizations.of(tester.element(header));
        final top = tester.getTopLeft(header).dy;
        final scrollable = find.descendant(
          of: find.byType(BookshelfView),
          matching: find.byType(Scrollable),
        );
        ScrollPosition position() =>
            tester.state<ScrollableState>(scrollable).position;
        Future<void> choose(bool grid) async {
          await tester.tap(
            find.byTooltip(grid ? strings.shelfGrid : strings.shelfList),
          );
          await tester.pump();
          expect(header, findsOneWidget);
          expect(tester.state(cover), same(coverState));
          await tester.pumpAndSettle();
          expect(find.byType(SliverGrid), grid ? findsOneWidget : findsNothing);
        }

        position().jumpTo(64);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(header).dy, closeTo(top - 64, .01));
        await choose(false);
        expect(position().pixels, 0);
        position().jumpTo(96);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(header).dy, closeTo(top - 96, .01));
        await choose(true);
        expect(position().pixels, 64);
        await choose(false);
        expect(position().pixels, 96);
        expect(images.reads, [summary.cover]);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final language in ['zh', 'en']) {
    for (final snapshot in [
      null,
      BookProgressSnapshot(fraction: .36, chapterCount: 120),
      BookProgressSnapshot(
        fraction: 1,
        chapterCount: 120,
        terminal: BookTerminalState.caughtUp,
      ),
    ]) {
      testWidgets(
        'continue card on narrow large-text home: $language ${snapshot?.terminal}',
        (tester) async {
          tester.view
            ..physicalSize = const Size(320, 640)
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final env = FixtureEnvironment();
          await seed(
            env.library,
            env.source.data.summary(FixtureScenario.longTitle),
            snapshot,
            title: snapshot == null
                ? null
                : (title: 'Chapter 3', generatedLabel: null),
          );
          Widget app(Widget child) => MaterialApp(
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: appTheme(
              language == 'zh' ? Brightness.light : Brightness.dark,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: child,
          );
          await tester.pumpWidget(
            app(
              ReadingHome(
                repository: env.novels,
                library: env.library,
                sources: [env.source.descriptor],
              ),
            ),
          );
          await tester.pumpAndSettle();
          final card = find.byType(ContinueReadingCard);
          expect(card, findsOneWidget);
          expect(
            tester.getSize(find.byType(BookshelfView)).height,
            greaterThan(0),
          );
          expect(tester.takeException(), isNull);
          expect(env.source.controls.calls, isEmpty);
          final bars = find.descendant(
            of: card,
            matching: find.byType(LinearProgressIndicator),
          );
          if (snapshot?.terminal != BookTerminalState.reading) {
            expect(bars, findsNothing);
          } else {
            expect(
              tester.widget<LinearProgressIndicator>(bars).value,
              snapshot!.fraction,
            );
          }
          final strings = AppLocalizations.of(tester.element(card));
          if (snapshot?.terminal == BookTerminalState.caughtUp) {
            expect(find.text(strings.bookCaughtUp), findsOneWidget);
          }

          final progress = tester.widget<ContinueReadingCard>(card).progress;
          var opens = 0;
          await tester.pumpWidget(
            app(
              Scaffold(
                body: ContinueReadingCard(
                  progress: progress,
                  onContinue: () => opens++,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (snapshot != null) {
            expect(find.text('Chapter 3'), findsOneWidget);
          } else {
            expect(
              find.textContaining(
                language == 'zh' ? RegExp(r' 阅读$') : 'Last read',
              ),
              findsOneWidget,
            );
            expect(find.text('0%'), findsNothing);
          }
          expect(find.byType(TextButton), findsNothing);
          await tester.tap(find.byIcon(Icons.chevron_right_rounded));
          await tester.pumpAndSettle();
          await tester.tap(find.text(progress.snapshot.title));
          await tester.pumpAndSettle();
          expect(opens, 2);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await tester.runAsync(env.close);
        },
      );
    }
  }
}
