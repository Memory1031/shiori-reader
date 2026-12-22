import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/domain/contracts/import_source.dart';
import 'package:shiori/features/import/import_controller.dart';
import 'import_flow_test.dart' show openDiscard;
import 'import_progress_test.dart'
    show Harness, cleanup, mount, shot, strings, tick, readFile, commit;

void main() {
  Finder remove(String id) => find.byKey(ValueKey(('import-remove', id)));

  testWidgets(
    'undo restores order across refresh and single-book layout; expiry releases only removed files',
    (tester) async {
      final h = Harness();
      cleanup(tester, h);
      for (final id in ['A', 'B', 'C']) {
        h.source.stage(id);
      }
      final c = h.controller;
      await c.start();
      await c.beginImport();
      await mount(tester, h, GlobalKey());
      await tester.tap(remove('B'));
      await tick(tester);
      await tester.tap(remove('A'));
      await tick(tester);
      expect(c.items.single.candidate.id, 'C');
      expect(find.text(strings(tester).importStart), findsOneWidget);
      expect(remove('C'), findsNothing);
      h.source.stage('D');
      await c.refresh();
      await tick(tester);
      expect(c.items.map((e) => e.candidate.id), ['C', 'D']);
      expect(h.source.acked, isEmpty);
      await tester.tap(find.byKey(const ValueKey('import-undo')));
      await tick(tester);
      expect(c.items.map((e) => e.candidate.id), ['A', 'B', 'C', 'D']);
      await tester.tap(remove('C'));
      await tick(tester);
      c.dismiss();
      await tester.pump(ImportController.undoWindow);
      await tick(tester);
      expect(h.source.acked, ['C']);
      expect(c.interactionOpen, isFalse);
      await c.beginImport();
      expect(c.items.map((e) => e.candidate.id), ['A', 'B', 'D']);
      expect(h.source.pickCalls, 0);
    },
  );

  testWidgets('undo stays reachable above actions on a short window', (
    tester,
  ) async {
    final h = Harness();
    cleanup(tester, h);
    for (var i = 0; i < 12; i++) {
      h.source.stage('A long book name $i');
    }
    await h.controller.start();
    await h.controller.beginImport();
    await mount(tester, h, GlobalKey(), width: 320, scale: 1.6);
    tester.view.physicalSize = const Size(320, 320);
    await tester.pumpAndSettle();
    final file = remove('A long book name 6');
    await tester.ensureVisible(file);
    await tester.pumpAndSettle();
    await tester.tap(file);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import-undo')).hitTestable());
    await tester.pumpAndSettle();
    expect(h.controller.pendingCount, 12);
    expect(h.source.acked, isEmpty);
  });

  testWidgets(
    'confirmation freezes remaining books while removal settles; failures restore unacknowledged files',
    (tester) async {
      final h = Harness();
      cleanup(tester, h);
      final first = h.source.stage('A');
      h.source.stage('B');
      h.source.stage('C');
      final c = h.controller;
      await c.start();
      await c.beginImport();
      await mount(tester, h, GlobalKey());
      c.removePending(c.items.last);
      c.removePending(c.items.last);
      h.source.failAckIds.add('B');
      h.source.ackGate = Completer<void>();
      final failing = c.submit();
      final stopping = c.cancel();
      h.source.ackGate!.complete();
      await Future.wait([failing, stopping]);
      await tick(tester);
      expect(c.panelOpen, isTrue);
      expect(h.store.gates, isEmpty);
      expect(h.source.acked, ['C']);
      expect(c.items.map((e) => e.candidate.id), ['A', 'B']);
      expect(find.text(strings(tester).importRemovalFailed), findsOneWidget);
      c.removePending(c.items.last);
      h.source.ackGate = Completer<void>();
      final run = c.submit();
      await tick(tester);
      h.source.stage('D');
      c.undoRemoval();
      expect(h.store.gates, isEmpty);
      h.source.ackGate!.complete();
      await tick(tester);
      expect(h.source.acked, ['C', 'B']);
      expect(c.importingItem?.candidate.id, 'A');
      await readFile(tester, first);
      await commit(tester, h.store.gates.single);
      await run;
      expect(h.source.inbox.single.id, 'D');
      expect(c.items.single.candidate.id, 'D');
    },
  );

  testWidgets(
    'stop reports actual commits and opens remaining receipts without picking',
    (tester) async {
      final h = Harness();
      cleanup(tester, h);
      final first = h.source.stage('A');
      h.source.stage('B');
      h.source.stage('C');
      final c = h.controller;
      await c.start();
      await c.beginImport();
      await mount(tester, h, GlobalKey());
      final l = strings(tester);
      final run = c.submit();
      await tick(tester);
      expect(remove('C'), findsNothing);
      await readFile(tester, first);
      await commit(tester, h.store.gates.first);
      await tester.tap(find.text(l.importStop));
      unawaited(h.source.streams['B']!.close());
      await tick(tester);
      await run;
      await tester.pumpAndSettle();
      expect(h.source.acked, ['A']);
      expect(find.textContaining(l.importStopAdded(1)), findsOneWidget);
      expect(find.textContaining(l.importStopRemaining(2)), findsOneWidget);
      await tester.tap(find.text(l.importReview));
      await tester.pumpAndSettle();
      expect(find.text(l.importResume), findsOneWidget);
      expect(h.source.pickCalls, 0);
    },
  );

  for (final count in [1, 3]) {
    testWidgets(
      'Later preserves $count files without starting or acknowledging',
      (tester) async {
        final h = Harness(), capture = GlobalKey();
        cleanup(tester, h);
        for (var i = 0; i < count; i++) {
          h.source.stage('Book$i');
        }
        await h.controller.start();
        h.controller.open();
        await mount(tester, h, capture);
        final l = strings(tester);
        await tester.tap(find.text(l.importLater));
        await tick(tester);
        expect(h.controller.interactionOpen, isFalse);
        expect(h.source.acked, isEmpty);
        expect(h.source.inbox, hasLength(count));
        expect(h.store.gates, isEmpty);
        h.controller.open();
        await tick(tester);
        expect(h.controller.items, hasLength(count));
        expect(find.text('Book0'), findsOneWidget);
        expect(h.store.gates, isEmpty);
      },
    );
  }

  for (final dismiss in ['keep', 'enter', 'escape', 'backdrop', 'drag']) {
    testWidgets(
      '$dismiss closes only discard confirmation and preserves files',
      (tester) async {
        final h = Harness(), capture = GlobalKey();
        cleanup(tester, h);
        h.source.stage('Book');
        await h.controller.start();
        h.controller.open();
        await mount(tester, h, capture);
        final l = strings(tester);
        await openDiscard(tester);
        await tick(tester);
        expect(find.text(l.importDiscardTitle(1)), findsOneWidget);
        expect(find.text(l.importDiscardMessage), findsOneWidget);
        expect(
          Focus.of(
            tester.element(find.text(l.importKeepFiles)),
          ).hasPrimaryFocus,
          isTrue,
        );
        expect(
          find.byKey(const ValueKey('import-dismiss-barrier')),
          findsOneWidget,
        );
        expect(h.source.acked, isEmpty);
        switch (dismiss) {
          case 'keep':
            await tester.tap(find.text(l.importKeepFiles));
          case 'escape':
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          case 'enter':
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          case 'backdrop':
            await tester.tapAt(const Offset(5, 5));
          case 'drag':
            await tester.drag(
              find.text(l.importDiscardTitle(1)),
              const Offset(0, 250),
            );
            await tester.pumpAndSettle();
        }
        await tick(tester);
        expect(find.text(l.importDiscardTitle(1)), findsNothing);
        expect(find.text('Book').hitTestable(), findsOneWidget);
        expect(h.controller.panelOpen, isTrue);
        expect(h.source.acked, isEmpty);
        expect(h.store.gates, isEmpty);
      },
    );
  }

  testWidgets(
    'confirmation consumes only captured receipts and waits for cleanup',
    (tester) async {
      final h = Harness(), capture = GlobalKey();
      cleanup(tester, h);
      h.source.stage('Old');
      await h.controller.start();
      h.controller.open();
      await mount(tester, h, capture);
      final l = strings(tester);
      await openDiscard(tester);
      await tick(tester);
      h.source.stage('New');
      await h.controller.refresh();
      await tick(tester);
      h.source.ackGate = Completer<void>();
      await tester.tap(find.text(l.importDiscardFiles));
      await tick(tester);
      expect(h.controller.discarding, isTrue);
      expect(h.source.acked, isEmpty);
      expect(find.text(l.importDiscardFiles), findsNothing);
      expect(find.text(l.importLater), findsNothing);
      h.source.ackGate!.complete();
      await tick(tester);
      expect(h.source.acked, ['Old']);
      expect(h.source.inbox.map((item) => item.id), ['New']);
      expect(h.controller.items.map((item) => item.candidate.id), ['New']);
      expect(h.store.gates, isEmpty);
    },
  );

  testWidgets(
    'partial cleanup failure remains visible and needs new confirmation',
    (tester) async {
      final h = Harness(), capture = GlobalKey();
      cleanup(tester, h);
      h.source.stage('A');
      h.source.stage('B');
      h.source.failAckIds.add('B');
      await h.controller.start();
      h.controller.open();
      await mount(tester, h, capture);
      final l = strings(tester);
      await openDiscard(tester);
      await tick(tester);
      await tester.tap(find.text(l.importDiscardFiles));
      await tick(tester);
      expect(h.source.acked, ['A']);
      expect(h.source.inbox.map((item) => item.id), ['B']);
      expect(h.controller.problem, ImportProblem.storage);
      expect(find.text(l.importStorage), findsOneWidget);
      await tester.tap(find.text(l.importLater));
      await tick(tester);
      h.controller.open();
      await tick(tester);
      expect(find.text(l.importStorage), findsOneWidget);
      await openDiscard(tester);
      await tick(tester);
      expect(h.source.acked, ['A']);
      await tester.tap(find.text(l.importDiscardFiles));
      await tick(tester);
      expect(h.source.acked, ['A', 'B']);
    },
  );

  testWidgets(
    'partial failure offers Later and discard remaining without losing success',
    (tester) async {
      final h = Harness(), capture = GlobalKey();
      cleanup(tester, h);
      final first = h.source.stage('Good');
      h.source.stage('Failed');
      await h.controller.start();
      h.controller.open();
      await mount(tester, h, capture);
      final run = h.controller.submit();
      await tick(tester);
      await readFile(tester, first);
      await commit(tester, h.store.gates.first);
      final bad = h.source.streams['Failed']!;
      bad.addError(const ImportSourceException(ImportProblem.unreadable));
      unawaited(bad.close());
      await tick(tester);
      await run;
      final l = strings(tester);
      expect(h.controller.succeededCount, 1);
      expect(h.controller.failedCount, 1);
      await mount(tester, h, capture, width: 320, scale: 1.6);
      tester.view.physicalSize = const Size(320, 320);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Failed'));
      await tester.pumpAndSettle();
      expect(find.text('Failed').hitTestable(), findsOneWidget);
      expect(find.text(l.importRetryFailed).hitTestable(), findsOneWidget);
      await mount(tester, h, capture);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('import-more')), findsOneWidget);
      await shot(tester, capture, 'import-actions-partial-result');
      await tester.tap(find.text(l.importLater));
      await tick(tester);
      expect(h.source.acked, ['Good']);
      expect(h.store.saved, hasLength(1));
      h.controller.open();
      await tick(tester);
      await openDiscard(tester, remaining: true);
      await tick(tester);
      expect(find.text(l.importDiscardTitle(1)), findsOneWidget);
      await tester.tap(find.text(l.importDiscardFiles));
      await tick(tester);
      expect(h.source.inbox, isEmpty);
      expect(h.store.saved, hasLength(1));
    },
  );

  testWidgets('a protected file explains replacement without promoting retry', (
    tester,
  ) async {
    final h = Harness();
    cleanup(tester, h);
    h.source.receive(name: 'Locked.epub', error: ImportProblem.drm);
    await h.controller.start();
    h.controller.open();
    await mount(tester, h, GlobalKey());
    final l = strings(tester);
    expect(find.text(l.importDrm), findsOneWidget);
    expect(find.text(l.importRetry), findsNothing);
    await tester.tap(find.byKey(const ValueKey('import-more')));
    await tester.pumpAndSettle();
    expect(find.text(l.importRetry), findsOneWidget);
    await tester.tap(find.text(l.importDiscardFiles));
    await tester.pumpAndSettle();
    expect(find.text(l.importDiscardTitle(1)), findsOneWidget);
    expect(h.source.acked, isEmpty);
  });

  testWidgets(
    'importing has only stop and all completed files have only Done',
    (tester) async {
      final h = Harness(), capture = GlobalKey();
      cleanup(tester, h);
      final input = h.source.stage('Book');
      await h.controller.start();
      h.controller.open();
      await mount(tester, h, capture);
      final l = strings(tester);
      final run = h.controller.submit();
      await tick(tester);
      expect(find.text(l.importLater), findsNothing);
      expect(find.text(l.importDiscardFiles), findsNothing);
      expect(find.text(l.importStop), findsOneWidget);
      expect(
        tester.widget<BottomSheet>(find.byType(BottomSheet)).enableDrag,
        isFalse,
      );
      await readFile(tester, input);
      await commit(tester, h.store.gates.single);
      await run;
      expect(find.text(l.importDone), findsOneWidget);
      expect(find.text(l.importLater), findsNothing);
      expect(find.text(l.importDiscardFiles), findsNothing);
      expect(find.text(l.importStop), findsNothing);
    },
  );

  for (final view in [
    (lang: 'zh', width: 360.0, brightness: Brightness.light),
    (lang: 'en', width: 360.0, brightness: Brightness.dark),
    (lang: 'zh', width: 1000.0, brightness: Brightness.dark),
    (lang: 'en', width: 1000.0, brightness: Brightness.light),
  ]) {
    testWidgets(
      '${view.lang} ${view.width} actions and confirmation fit large text',
      (tester) async {
        final h = Harness(), capture = GlobalKey();
        cleanup(tester, h);
        h.source.stage('Book');
        await h.controller.start();
        h.controller.open();
        await mount(
          tester,
          h,
          capture,
          lang: view.lang,
          width: view.width,
          brightness: view.brightness,
          scale: 1.6,
        );
        final l = strings(tester);
        final prefix = 'import-actions-${view.lang}-${view.width.toInt()}';
        await shot(tester, capture, '$prefix-single');
        h.source.stage('Next');
        await h.controller.refresh();
        await tick(tester);
        await shot(tester, capture, '$prefix-batch');
        await openDiscard(tester);
        await tick(tester);
        await shot(tester, capture, '$prefix-confirmation');
        await tester.ensureVisible(find.text(l.importKeepFiles));
        expect(find.text(l.importKeepFiles).hitTestable(), findsOneWidget);
        await tester.ensureVisible(find.text(l.importDiscardFiles));
        expect(find.text(l.importDiscardFiles).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
