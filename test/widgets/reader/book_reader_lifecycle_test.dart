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
    final reader = await f.mount(
      tester,
      repositoryFactory: s.ReaderSearchRepository.new,
      onDetails: (context, key) => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Details')),
        ),
      ),
    );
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
