import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';

import 'link_return_test.dart' as f;
import 'local_search_test.dart' as s;

class _Use implements LocalBookUse {
  _Use(this.token);
  final CancellationToken token;
  int releases = 0;

  @override
  Future<void> release({bool? progressSaved}) async {
    releases++;
  }
}

class _Repository extends s.ReaderSearchRepository {
  _Repository(super.store);

  final uses = <_Use>[];
  final catalog = StreamController<Result<LoadResult<Catalog>>>.broadcast();
  Completer<void>? routeGate;
  int details = 0;

  @override
  Stream<Result<LoadResult<Catalog>>> catalogUpdates(NovelKey key) =>
      catalog.stream;

  @override
  Future<LocalBookUse> acquireBookUse(
    NovelKey key, {
    required CancellationToken cancellation,
  }) async {
    final use = _Use(cancellation);
    uses.add(use);
    // The opening chapter starts first. Let the route permit arrive late,
    // even if the caller cancelled while waiting for publication.
    if (uses.length == 2) await routeGate?.future;
    return use;
  }

  @override
  Future<Result<LoadResult<NovelDetail>>> loadDetail(
    NovelKey key, {
    required ReadMode mode,
    required CancellationToken cancellation,
  }) {
    details++;
    return super.loadDetail(key, mode: mode, cancellation: cancellation);
  }
}

Future<void> _drain(WidgetTester tester, {bool Function()? until}) async {
  await tester.pumpAndSettle();
  // Subscription cancellation and search worker shutdown use the real loop.
  for (var i = 0; i < 100; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    if (until == null || until()) return;
  }
  fail('Reader resources were not released');
}

Future<f.ReturnReader> _withDetails(WidgetTester tester) => f.mount(
  tester,
  repositoryFactory: s.ReaderSearchRepository.new,
  onDetails: (context, key) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('Details')),
    ),
  ),
);

void main() {
  for (final retry in [true, false]) {
    testWidgets(
      'search survives chapter failure and ${retry ? "retry" : "contents selection"}',
      (tester) async {
        late _Repository repository;
        final reader = await f.mount(
          tester,
          repositoryFactory: (store) {
            repository = _Repository(store)
              ..blocked = store.record.content.chapters
                  .firstWhere((chapter) => chapter.title == 'a opening')
                  .key
              ..fail = true;
            addTearDown(repository.catalog.close);
            return repository;
          },
        );
        await _drain(tester);
        expect(find.text('Retry'), findsOneWidget);
        expect(repository.uses.map((use) => use.releases), [1, 1]);
        repository.fail = false;
        if (retry) {
          await tester.tap(find.text('Retry'));
        } else {
          await tester.tap(find.text('View contents'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('b opening'));
        }
        await tester.pumpAndSettle();
        expect(reader.view(tester).content.key, reader.key(retry ? 'a' : 'b'));
        final state = s.search(reader, tester);
        await s.open(tester);
        await s.submit(tester, state, 'Readable');
        expect(state.hitAt(0), isNotNull);
        expect(repository.sessions, hasLength(1));
        await tester.pumpWidget(const SizedBox());
        await _drain(tester, until: () => repository.released != 0);
        expect(repository.released, 1);
        expect(repository.uses.map((use) => use.releases), everyElement(1));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  }

  testWidgets('returning from details keeps the book search usable', (
    tester,
  ) async {
    final reader = await _withDetails(tester);
    final search = s.search(reader, tester);
    reader.view(tester).actions.details!();
    await tester.pumpAndSettle();
    expect(find.text('Details'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(s.search(reader, tester), same(search));
    await s.submit(tester, search, 'annotation');
    expect(search.hitAt(0), isNotNull);
  });

  testWidgets(
    'details preserve the mixed return chain but not the temporary hint',
    (tester) async {
      final reader = await _withDetails(tester);
      final a = reader.position(tester);
      await reader.link(tester, 'B');
      final b = reader.position(tester);
      final search = s.search(reader, tester);
      await s.open(tester);
      await s.submit(tester, search, 'later');
      final index = List.generate(
        search.loadedCount,
        (i) => i,
      ).firstWhere((i) => search.hitAt(i)?.chapter == reader.key('c'));
      await s.select(tester, search, index);
      final c = reader.position(tester), session = reader.view(tester).session;
      expect(search.canReturn.value, isTrue);
      expect(f.quickButton.hitTestable(), findsOneWidget);
      reader.view(tester).actions.details!();
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(reader.view(tester).session, same(session));
      expect(reader.position(tester), c);
      expect(f.quickButton.hitTestable(), findsNothing);
      expect(search.canReturn.value, isTrue);
      await f.toggle(tester);
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back to search start'));
      await tester.pumpAndSettle();
      expect(reader.position(tester), b);
      expect(search.canReturn.value, isFalse);
      await reader.back(tester);
      expect(reader.position(tester), a);
      expect(reader.view(tester).actions.previousLocation, isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('invalidation under details retires the covered return chain', (
    tester,
  ) async {
    final reader = await _withDetails(tester);
    await reader.link(tester, 'B');
    final view = reader.view(tester);
    expect(view.actions.previousLocation, isNotNull);
    view.actions.details!();
    await tester.pumpAndSettle();
    expect(find.text('Details'), findsOneWidget);
    reader.repository.invalidationsController.add(view.content.key.novelKey);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(view.session!.isClosed, isTrue);
    expect(find.text('Reading paused'), findsOneWidget);
    expect(f.quickButton, findsNothing);
  });

  for (final delayed in [false, true]) {
    testWidgets(
      'invalidation retires the route before pop (late permit: $delayed)',
      (tester) async {
        late _Repository repository;
        final reader = await f.mount(
          tester,
          repositoryFactory: (store) {
            repository = _Repository(store);
            if (delayed) repository.routeGate = Completer<void>();
            addTearDown(repository.catalog.close);
            return repository;
          },
        );
        final session = reader.view(tester).session!;
        final search = s.search(reader, tester);
        if (!delayed) {
          await s.submit(tester, search, 'annotation');
          expect(search.hitAt(0), isNotNull);
        }
        final details = repository.details;
        expect(repository.catalog.hasListener, isTrue);
        repository.invalidationsController.add(session.chapter.novelKey);
        await tester.pumpAndSettle();
        repository.routeGate?.complete();
        await _drain(
          tester,
          until: () => repository.uses.every((use) => use.releases > 0),
        );

        expect(find.text('Reading paused'), findsOneWidget);
        expect(session.isClosed, isTrue);
        expect(repository.details, details);
        expect(repository.catalog.hasListener, isFalse);
        expect(repository.invalidationsController.hasListener, isFalse);
        expect(repository.released, delayed ? 0 : 1);
        expect(search.loadedCount, 0);
        expect(search.totalMatches, isNull);
        expect(repository.uses.every((use) => use.token.isCancelled), isTrue);
        expect(repository.uses.map((use) => use.releases), everyElement(1));
        await tester.pumpWidget(const SizedBox());
        await _drain(tester);
        expect(repository.uses.map((use) => use.releases), everyElement(1));
      },
    );
  }
}
