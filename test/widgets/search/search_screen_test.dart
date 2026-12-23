import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/routes.dart';
import 'package:shiori/app/theme/shiori_theme.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/dev/ui/dev_app.dart';
import 'package:shiori/features/search/search_screen.dart';
import 'package:shiori/l10n/generated/app_localizations.dart';

import 'search_controller_test.dart' show Repository, sourceId, page;

Future<void> mount(
  WidgetTester tester,
  Repository repository, {
  String locale = 'en',
  String? sourceName,
  String? environmentLabel,
  double scale = 1,
  bool dark = false,
  AppRoutes routes = const AppRoutes(),
}) => tester.pumpWidget(
  MaterialApp(
    locale: Locale(locale),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: shioriTheme(dark ? Brightness.dark : Brightness.light),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: SearchScreen(
      repository: repository,
      sourceId: sourceId,
      routes: routes,
      sourceName: sourceName,
      environmentLabel: environmentLabel,
    ),
  ),
);

final input = find.byKey(const ValueKey('search-input'));
final clear = find.byKey(const ValueKey('search-clear'));
final submit = find.byKey(const ValueKey('search-submit'));
final more = find.byKey(const ValueKey('search-more'));

// Select the result list, never the TextField's horizontal Scrollable.
final resultScrollable = find.descendant(
  of: find.byType(CustomScrollView),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  ),
);

Future<Repository> mountMobileResults(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1
    ..padding = const FakeViewPadding(top: 44)
    ..viewPadding = const FakeViewPadding(top: 44);
  addTearDown(tester.view.reset);
  final repository = Repository();
  await mount(tester, repository);
  await tester.enterText(input, 'query');
  await tester.testTextInput.receiveAction(TextInputAction.search);
  repository.calls.single.pending.complete(
    Success(page(List.generate(40, (index) => 'Book $index'))),
  );
  await tester.pumpAndSettle();
  expect(find.byType(AppBar), findsOneWidget);
  expect(tester.widget<TextField>(input).focusNode!.hasFocus, isFalse);
  return repository;
}

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'mobile result position belongs to the route primary controller',
      (tester) async {
        final repository = await mountMobileResults(tester);
        final position = tester
            .state<ScrollableState>(resultScrollable)
            .position;
        final scaffold = tester.state<ScaffoldState>(
          find.descendant(
            of: find.byType(SearchScreen),
            matching: find.byType(Scaffold),
          ),
        );
        // Scaffold's context sees the route primary, above the ScrollView's
        // PrimaryScrollController.none boundary when inheritance succeeds.
        final primary = PrimaryScrollController.of(scaffold.context);
        expect(primary.positions, orderedEquals([position]));
        await tester.drag(resultScrollable, const Offset(0, -1200));
        await tester.pumpAndSettle();
        expect(position.pixels, greaterThan(500));
        expect(primary.position, same(position));
        expect(input.hitTestable(), findsNothing);
        await tester.drag(resultScrollable, const Offset(0, 160));
        await tester.pumpAndSettle();
        expect(position.pixels, greaterThan(0));
        expect(input.hitTestable(), findsOneWidget);
        expect(repository.calls.length, 1);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'iOS status bar tap returns search results to top without resubmitting',
    (tester) async {
      final repository = await mountMobileResults(tester);
      final text = tester.widget<TextField>(input).controller!;
      final value = text.value;
      final position = tester.state<ScrollableState>(resultScrollable).position;
      await tester.drag(resultScrollable, const Offset(0, -1200));
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(500));
      expect(find.text('Book 0'), findsNothing);

      // Flutter 3.38.10 Scaffold installs an opaque tap target in the top
      // padding on iOS. Exercise its actual hit-test path, not animateTo().
      await tester.tapAt(const Offset(100, 20));
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(0, .01));
      expect(
        tester.state<ScrollableState>(resultScrollable).position,
        same(position),
      );
      expect(tester.widget<TextField>(input).controller, same(text));
      expect(text.value, value);
      expect(find.text('Book 0'), findsOneWidget);
      expect(find.text('40 books'), findsOneWidget);
      expect(find.text('Search results'), findsOneWidget);
      final scrollable = tester.state<ScrollableState>(resultScrollable);
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text('Book 39'), findsOneWidget);
      expect(repository.calls.length, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('source label names the source unless environment overrides it', (
    tester,
  ) async {
    await mount(tester, Repository(), sourceName: 'Test library');
    await tester.pumpAndSettle();
    expect(find.text('Test library'), findsOneWidget);
    await mount(
      tester,
      Repository(),
      sourceName: 'Test library',
      environmentLabel: 'Offline fixture',
    );
    await tester.pumpAndSettle();
    expect(find.text('Offline fixture'), findsOneWidget);
    expect(find.text('Test library'), findsNothing);
  });

  testWidgets(
    'hardware Enter submits; editing cancels and late results stay hidden',
    (tester) async {
      final repo = Repository();
      await mount(tester, repo);
      await tester.enterText(input, '拼音');
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '拼音',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 2),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(repo.calls, isEmpty);
      await tester.enterText(input, 'old');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(repo.calls.length, 1);
      await tester.enterText(input, 'new');
      await tester.pump();
      expect(repo.calls.first.token.isCancelled, isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      repo.calls.last.pending.complete(Success(page(['current'])));
      await tester.pumpAndSettle();
      repo.calls.first.pending.complete(Success(page(['outdated'])));
      await tester.pumpAndSettle();
      expect(find.text('current'), findsOneWidget);
      expect(find.text('outdated'), findsNothing);
    },
  );

  testWidgets('dev menu opens real offline search with pagination', (
    tester,
  ) async {
    await tester.pumpWidget(createDevApp(locale: const Locale('en')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dev-search')));
    await tester.pumpAndSettle();
    await tester.enterText(input, 'a');
    await tester.pump();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      more,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'typing waits; button and keyboard submit, loading and empty differ',
    (tester) async {
      final repo = Repository();
      await mount(tester, repo);
      expect(find.text('Recent searches will appear here.'), findsOneWidget);
      await tester.enterText(input, ' first ');
      await tester.pump(const Duration(seconds: 1));
      expect(repo.calls, isEmpty);
      await tester.pump();
      await tester.tap(submit);
      await tester.pump();
      expect(repo.calls.single.query, 'first');
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      repo.calls.last.pending.complete(Success(page([])));
      await tester.pumpAndSettle();
      expect(
        find.text('No novels found. Try another keyword.'),
        findsOneWidget,
      );
      await tester.enterText(input, 'second');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(repo.calls.length, 2);
      repo.calls.last.pending.complete(Success(page(['book'])));
      await tester.pumpAndSettle();
      expect(find.text('book'), findsOneWidget);
      expect(find.text('All results shown'), findsOneWidget);
    },
  );

  testWidgets(
    'pagination failure stays below results; explicit retry appends',
    (tester) async {
      final repo = Repository();
      await mount(tester, repo);
      await tester.enterText(input, 'query');
      await tester.pump();
      await tester.tap(submit);
      repo.calls.last.pending.complete(Success(page(['one'], next: 'next')));
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pump();
      expect(find.text('one'), findsOneWidget);
      repo.calls.last.pending.complete(
        Failure(
          AppFailure(
            kind: FailureKind.network,
            operation: Operation.search,
            retryPolicy: RetryPolicy.manual,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('one'), findsOneWidget);
      await tester.ensureVisible(find.text('Retry'));
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(repo.calls.length, 3);
      repo.calls.last.pending.complete(Success(page(['two'])));
      await tester.pumpAndSettle();
      expect(find.text('one'), findsOneWidget);
      expect(find.text('two'), findsOneWidget);
      expect(find.text('All results shown'), findsOneWidget);
    },
  );

  testWidgets(
    'editing back restores paging without a request; opaque key still navigates',
    (tester) async {
      final repo = Repository();
      final result = page(['same/title', 'other:opaque'], next: 'next');
      Object? selected;
      await mount(
        tester,
        repo,
        routes: AppRoutes(
          novel: (_, key) {
            selected = key;
            return const Scaffold(body: Text('destination'));
          },
        ),
      );
      await tester.enterText(input, 'old');
      await tester.pump();
      await tester.tap(submit);
      repo.calls.last.pending.complete(Success(result));
      await tester.pumpAndSettle();
      await tester.enterText(input, 'new');
      await tester.pump();
      expect(find.text('Results for “old”'), findsOneWidget);
      expect(more, findsNothing);
      await tester.enterText(input, 'old');
      await tester.pump();
      expect(more, findsOneWidget);
      expect(repo.calls.length, 1);
      await tester.tap(more);
      expect(repo.calls.last.query, 'old');
      expect(repo.calls.last.cursor, result.nextCursor);
      repo.calls.last.pending.complete(Success(page(['last'])));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('All results shown'),
        200,
        scrollable: resultScrollable,
      );
      expect(find.text('All results shown'), findsOneWidget);
      await tester.ensureVisible(find.text('other:opaque'));
      await tester.tap(find.text('other:opaque'));
      await tester.pumpAndSettle();
      expect(selected, result.items.last.key);
      expect(find.text('destination'), findsOneWidget);
      Navigator.of(tester.element(find.text('destination'))).pop();
      await tester.pumpAndSettle();
      expect(find.text('Search results'), findsOneWidget);
      expect(find.text('3 books'), findsOneWidget);
      expect(tester.widget<TextField>(input).controller!.text, 'old');
      expect(repo.calls.length, 2);
    },
  );

  testWidgets(
    'completed single-page results clear the draft notice when restored',
    (tester) async {
      final repo = Repository();
      await mount(tester, repo);
      await tester.enterText(input, '魔女');
      await tester.pump();
      await tester.tap(submit);
      repo.calls.last.pending.complete(Success(page(['one'])));
      await tester.pumpAndSettle();
      final notice = AppLocalizations.of(
        tester.element(input),
      ).searchDraftNotice;
      expect(find.text('All results shown'), findsOneWidget);
      await tester.enterText(input, '魔女a');
      await tester.pump();
      expect(find.text(notice), findsOneWidget);
      expect(find.text('All results shown'), findsNothing);
      await tester.enterText(input, '魔女');
      await tester.pump();
      expect(find.text(notice), findsNothing);
      expect(find.text('All results shown'), findsOneWidget);
      expect(find.text('one'), findsOneWidget);
      expect(more, findsNothing);
      expect(repo.calls.length, 1);
    },
  );

  for (final kind in [
    FailureKind.network,
    FailureKind.unsupported,
    FailureKind.accessRestricted,
  ]) {
    testWidgets('initial ${kind.name} failure respects retry policy', (
      tester,
    ) async {
      final repo = Repository();
      await mount(tester, repo);
      await tester.enterText(input, 'query');
      await tester.pump();
      await tester.tap(submit);
      repo.calls.last.pending.complete(
        Failure(
          AppFailure(
            kind: kind,
            operation: Operation.search,
            retryPolicy: kind == FailureKind.network
                ? RetryPolicy.manual
                : RetryPolicy.never,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Retry'),
        kind == FailureKind.network ? findsOneWidget : findsNothing,
      );
      expect(find.byType(TextField), findsOneWidget);
      if (kind == FailureKind.network) {
        await tester.tap(find.text('Retry'));
        await tester.pump();
        expect(repo.calls.length, 2);
      }
      await tester.pumpWidget(const SizedBox());
      expect(repo.calls.last.token.isCancelled, kind == FailureKind.network);
    });
  }

  for (final locale in ['en', 'zh']) {
    testWidgets(
      '$locale small screen, keyboard and large text keep actions scrollable',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        final repo = Repository();
        await mount(
          tester,
          repo,
          locale: locale,
          scale: 2,
          dark: locale == 'zh',
        );
        await tester.enterText(input, 'long');
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pump();
        await tester.ensureVisible(submit);
        await tester.pump();
        await tester.tap(submit);
        expect(repo.calls.length, 1);
        tester.view.resetViewInsets();
        repo.calls.last.pending.complete(
          Success(page([List.filled(12, '很长的书名 Long title').join()])),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text(locale == 'en' ? 'Search' : '搜索'), findsWidgets);
      },
    );
  }

  testWidgets(
    'recent searches replay only on tap; delete and clear never submit',
    (tester) async {
      final repo = Repository();
      await mount(tester, repo);
      for (final query in [' First ', 'Second']) {
        await tester.enterText(input, query);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        repo.calls.last.pending.complete(Success(page(['a'], next: 'next')));
        await tester.pumpAndSettle();
        expect(find.text('1 book loaded'), findsOneWidget);
        await tester.tap(clear);
        await tester.pumpAndSettle();
      }
      Finder chip(String value) => find.byKey(ValueKey(('recent', value)));
      expect(
        tester.getTopLeft(chip('Second')).dx,
        lessThan(tester.getTopLeft(chip('First')).dx),
      );
      await tester.enterText(input, 'draft');
      await tester.pump();
      expect(chip('draft'), findsNothing);
      await tester.tap(find.text('First'));
      await tester.pump();
      expect(repo.calls.map((c) => c.query), ['First', 'Second', 'First']);
      expect(tester.widget<TextField>(input).controller!.text, 'First');
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(repo.calls.last.token.isCancelled, isTrue);
      expect(find.byType(InputChip), findsNWidgets(2));
      expect(
        tester.getTopLeft(chip('First')).dx,
        lessThan(tester.getTopLeft(chip('Second')).dx),
      );
      await tester.tap(
        find.descendant(
          of: chip('First'),
          matching: find.byIcon(Icons.close_rounded),
        ),
      );
      await tester.pumpAndSettle();
      expect(chip('First'), findsNothing);
      expect(chip('Second'), findsOneWidget);
      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Clear recent searches?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(chip('Second'), findsOneWidget);
      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Clear history'));
      await tester.pumpAndSettle();
      expect(find.byType(InputChip), findsNothing);
      expect(repo.calls, hasLength(3));
    },
  );

  testWidgets(
    'clear button cancels in-flight search, clears draft and refocuses',
    (tester) async {
      final repo = Repository();
      await mount(tester, repo);
      expect(clear, findsNothing);
      await tester.enterText(input, 'query');
      await tester.pump();
      expect(clear, findsOneWidget);
      await tester.tap(submit);
      await tester.pump();
      expect(repo.calls, hasLength(1));
      expect(repo.calls.single.token.isCancelled, isFalse);

      await tester.tap(clear);
      await tester.pump();
      expect(repo.calls.single.token.isCancelled, isTrue);
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      expect(clear, findsNothing);
      expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
      expect(tester.widget<TextButton>(submit).onPressed, isNull);
    },
  );
}
