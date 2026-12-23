import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/app.dart';
import 'package:shiori/app/routes.dart';
import 'package:shiori/dev/fixtures.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/features/home/reading_home.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/l10n/generated/app_localizations.dart';

class _ShelfStream implements LibraryRepository, NovelRepository {
  late MultiStreamController<Result<List<BookshelfEntry>>> shelf;
  int attempts = 0, listeners = 0;

  @override
  Stream<Result<List<BookshelfEntry>>> watchBookshelf() => Stream.multi((sink) {
    attempts++;
    listeners++;
    shelf = sink;
    sink.onCancel = () {
      listeners--;
    };
  });

  @override
  Stream<Result<List<ReadingProgress>>> watchRecentReading() =>
      Stream.value(const Success([]));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  testWidgets(
    'shelf retries replace the subscription and distinguish failure from empty',
    (tester) async {
      final library = _ShelfStream();
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('en'),
          homeBuilder: (_, app) => ReadingHome(
            repository: library,
            library: library,
            sources: const [],
            onImport: () {},
          ),
        ),
      );
      await tester.pump();
      final l = AppLocalizations.of(tester.element(find.byType(ReadingHome)));
      final error = Failure<List<BookshelfEntry>>(
        AppFailure(
          kind: FailureKind.database,
          operation: Operation.libraryRead,
        ),
      );
      library.shelf.add(error);
      await tester.pumpAndSettle();
      expect(find.text(l.shelfLoadFailed), findsOneWidget);
      expect(find.text(l.shelfEmpty), findsNothing);
      expect(find.byTooltip(l.shelfList), findsNothing);
      await tester.tap(find.text(l.libraryReload));
      await tester.pump();
      expect(library.attempts, 2);
      expect(library.listeners, 1);
      final book = NovelSummary(
        key: fixtureNovelKey(FixtureScenario.shortChapter),
        title: 'A quiet harbour',
      );
      library.shelf.add(
        Success([BookshelfEntry(snapshot: book, addedAt: DateTime.utc(2026))]),
      );
      await tester.pumpAndSettle();
      expect(find.text(book.title), findsOneWidget);
      expect(find.byTooltip(l.shelfList), findsOneWidget);
      library.shelf.add(error);
      await tester.pumpAndSettle();
      expect(find.text(l.libraryRefreshFailed), findsOneWidget);
      expect(find.text(book.title), findsOneWidget);
      await tester.tap(find.text(l.libraryReload));
      await tester.pump();
      expect(find.text(book.title), findsOneWidget);
      library.shelf.add(const Success([]));
      await tester.pumpAndSettle();
      expect(find.text(l.shelfEmpty), findsOneWidget);
      expect(find.byTooltip(l.moreActions), findsNothing);
      expect(find.byTooltip(l.shelfList), findsNothing);
      await tester.pumpWidget(const SizedBox());
      expect(library.listeners, 0);
    },
  );

  for (final locale in ['en', 'zh']) {
    testWidgets('$locale narrow large text keeps home and search usable', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final env = FixtureEnvironment();
      await env.library.putBookshelf(
        BookshelfEntry(
          snapshot: env.source.data.summary(FixtureScenario.longTitle),
          addedAt: DateTime.now(),
        ),
        cancellation: CancellationSource().token,
      );
      await tester.pumpWidget(
        ShioriApp(
          locale: Locale(locale),
          homeBuilder: (context, _) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: ReadingHome(
              repository: env.novels,
              library: env.library,
              sources: [env.source.descriptor],
              environmentLabel: AppLocalizations.of(context).offlineEnvironment,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byKey(
          ValueKey(env.source.data.summary(FixtureScenario.longTitle).key),
        ),
        100,
        scrollable: find.descendant(
          of: find.byKey(const PageStorageKey('shelf-grid')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.longPressAt(
        tester.getTopLeft(
              find.byKey(
                ValueKey(
                  env.source.data.summary(FixtureScenario.longTitle).key,
                ),
              ),
            ) +
            const Offset(30, 30),
      );
      await tester.pumpAndSettle();
      final remove = locale == 'zh' ? '移出书架' : 'Remove from bookshelf';
      await tester.tap(find.text(remove));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      final search = locale == 'zh' ? '搜索' : 'Search';
      await tester.tap(find.byTooltip(search));
      await tester.pumpAndSettle();
      expect(
        find.text(
          locale == 'zh' ? '离线演示 · 仅含测试书籍' : 'Offline demo · sample books only',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('search-input')), findsOneWidget);
      expect(env.source.controls.calls, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(env.close);
    });
  }
  for (final supported in [false, true]) {
    testWidgets('home is local first, discover capability=$supported', (
      tester,
    ) async {
      final env = FixtureEnvironment();
      await tester.pumpWidget(
        ShioriApp(
          locale: const Locale('en'),
          routes: AppRoutes(
            home: (_) => ReadingHome(
              repository: env.novels,
              library: env.library,
              sources: [
                SourceDescriptor(
                  sourceId: fixtureSourceId,
                  displayName: 'LightNovel.fun',
                  supportsDiscover: supported,
                  supportsSearchPaging: true,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(env.source.controls.calls, isEmpty);
      expect(find.text('Your bookshelf is empty.'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationDestination), findsNWidgets(2));
      expect(find.text('Discover'), findsNothing);
      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('search-input')), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Online source'), findsNothing);
      expect(find.text('LightNovel.fun'), findsOneWidget);
      expect(env.source.controls.calls, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(env.close);
    });
  }
}
