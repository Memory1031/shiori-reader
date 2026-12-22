import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/app.dart';
import 'package:shiori/app/routes.dart';
import 'package:shiori/domain/contracts/import_source.dart';
import 'package:shiori/features/import/import_overlay.dart';
import 'package:shiori/features/reader/reader_feedback.dart';

import 'import_progress_test.dart' show Harness, cleanup;

Future<void> mount(
  WidgetTester tester,
  Harness h, {
  bool reading = false,
}) async {
  cleanup(tester, h);
  final chrome = ValueNotifier(false);
  addTearDown(chrome.dispose);
  await h.controller.start();
  const page = Scaffold(body: Text('Page'));
  await tester.pumpWidget(
    ShioriApp(
      locale: const Locale('en'),
      navigatorKey: h.navigatorKey,
      overlayBuilder: (_, child) => ImportOverlay(
        controller: h.controller,
        navigatorKey: h.navigatorKey,
        child: child,
      ),
      routes: AppRoutes(
        home: (_) =>
            reading ? ReaderFeedback(chrome: chrome, child: page) : page,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final origin in ImportDelivery.values) {
    testWidgets('cold $origin goes to confirmation only once without parsing', (
      tester,
    ) async {
      final h = Harness();
      h.source.receive(delivery: origin);
      await mount(tester, h);
      expect(find.text('Import'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      h.controller.dismiss();
      await tester.pumpAndSettle();
      await h.controller.refresh();
      await tester.pumpAndSettle();
      expect(h.controller.panelOpen, isFalse);
      expect(h.controller.pendingCount, 1);
      expect(h.store.gates, isEmpty);
      expect(h.source.acked, isEmpty);
    });
  }

  testWidgets(
    'returning from the iOS extension opens confirmation once for new files',
    (tester) async {
      final h = Harness();
      h.source.receive(id: 'old');
      await mount(tester, h);
      expect(h.controller.panelOpen, isFalse);
      expect(find.byType(SnackBar), findsNothing);

      // The extension writes to the shared inbox without a Dart event.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      h.source.inbox.add(
        const ImportCandidate(
          id: 'new',
          name: 'Ocean.epub',
          size: 1024,
          delivery: ImportDelivery.shareExtension,
        ),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Ocean'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(h.controller.pendingCount, 2);
      expect(h.store.gates, isEmpty);

      h.controller.dismiss();
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(h.controller.panelOpen, isFalse);
      expect(find.byType(SnackBar), findsNothing);
      expect(h.source.acked, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'in the reader, extension notices count only fresh receipts and expire',
    (tester) async {
      final h = Harness();
      h.source.receive(id: 'old');
      await mount(tester, h, reading: true);
      expect(h.controller.pendingCount, 1);
      expect(find.byType(SnackBar), findsNothing);
      h.source.receive(id: '1', delivery: ImportDelivery.shareExtension);
      await tester.pumpAndSettle();
      expect(find.text('1 new · 2 files pending'), findsOneWidget);
      h.source.receive(id: '2', delivery: ImportDelivery.shareExtension);
      await tester.pumpAndSettle();
      expect(find.text('2 new · 3 files pending'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      await h.controller.refresh();
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(h.controller.panelOpen, isFalse);
      h.source.receive(id: '3', delivery: ImportDelivery.shareExtension);
      await tester.pumpAndSettle();
      expect(find.text('1 new · 4 files pending'), findsOneWidget);
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(h.controller.panelOpen, isTrue);
      expect(h.store.gates, isEmpty);
    },
  );

  testWidgets(
    'duplicate-only share offers review without a second confirmation',
    (tester) async {
      final h = Harness();
      h.source.receive(id: 'old');
      await mount(tester, h);
      h.source.events.add(const ImportSourceEvent(copiedBytes: 0));
      await tester.pump();
      h.source.events.add(
        const ImportSourceEvent(
          completed: true,
          duplicates: (added: 0, skipped: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('This file is already awaiting import.'),
        findsOneWidget,
      );
      expect(h.controller.panelOpen, isFalse);
      expect(h.controller.pendingCount, 1);
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(find.text('Import'), findsOneWidget);
      expect(find.text('This file is already awaiting import.'), findsNothing);
      expect(h.source.acked, isEmpty);
    },
  );

  for (final reading in [false, true]) {
    testWidgets(
      'mixed share reports new and skipped files once, reading=$reading',
      (tester) async {
        final h = Harness();
        await mount(tester, h, reading: reading);
        h.source.events.add(const ImportSourceEvent(copiedBytes: 0));
        await tester.pump();
        h.source.receive(id: '1', delivery: ImportDelivery.share);
        h.source.receive(id: '2', delivery: ImportDelivery.share);
        h.source.events.add(
          const ImportSourceEvent(
            completed: true,
            duplicates: (added: 2, skipped: 1),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Received 2 · Skipped 1 duplicate'),
          findsOneWidget,
        );
        expect(h.controller.panelOpen, !reading);
        expect(h.controller.pendingCount, 2);
        if (reading) {
          await tester.tap(find.text('Review'));
          await tester.pumpAndSettle();
        }
        h.controller.dismiss();
        await tester.pumpAndSettle();
        h.controller.open();
        await tester.pumpAndSettle();
        expect(find.textContaining('Skipped'), findsNothing);
        expect(h.store.gates, isEmpty);
      },
    );
  }

  testWidgets('picker reports skipped items even when just one book remains', (
    tester,
  ) async {
    final h = Harness();
    await mount(tester, h);
    final picker = h.source.picking = Completer<void>();
    final operation = h.controller.beginImport();
    h.source.events.add(const ImportSourceEvent(copiedBytes: 0));
    await tester.pump();
    h.source.receive();
    h.source.events.add(
      const ImportSourceEvent(
        completed: true,
        duplicates: (added: 1, skipped: 2),
      ),
    );
    picker.complete();
    await operation;
    await tester.pumpAndSettle();
    expect(find.text('Received 1 · Skipped 2 duplicates'), findsOneWidget);
    expect(find.text('Import'), findsOneWidget);
    expect(h.controller.pendingCount, 1);
    expect(h.store.gates, isEmpty);
    await h.controller.discard();
    await tester.pumpAndSettle();
    expect(h.controller.pendingCount, 0);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets(
    'a reader panel defers delivery; rapid shares update a single review action',
    (tester) async {
      final h = Harness();
      await mount(tester, h, reading: true);
      final navigator = h.navigatorKey.currentState!;
      showModalBottomSheet<void>(
        context: navigator.overlay!.context,
        builder: (_) => const Text('Contents'),
      );
      await tester.pumpAndSettle();
      h.source.receive(id: '1', delivery: ImportDelivery.open);
      await tester.pumpAndSettle();
      expect(find.text('Contents'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(h.controller.panelOpen, isFalse);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('Received “Book”'), findsOneWidget);
      for (final origin in [
        ImportDelivery.share,
        ImportDelivery.shareExtension,
        ImportDelivery.desktop,
      ]) {
        h.source.receive(id: origin.name, delivery: origin);
        await tester.pumpAndSettle();
      }
      expect(find.text('Received 4 files'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(h.controller.panelOpen, isFalse);
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(h.controller.panelOpen, isTrue);
      expect(h.controller.pendingCount, 4);
      expect(h.store.gates, isEmpty);
    },
  );

  testWidgets(
    'queued arrivals never overwrite reader feedback or replay superseded notices',
    (tester) async {
      final h = Harness();
      await mount(tester, h, reading: true);
      tester
          .state<ReaderFeedbackState>(find.byType(ReaderFeedback))
          .show(message: 'Bookmark saved');
      await tester.pumpAndSettle();
      for (final id in ['1', '2']) {
        h.source.receive(id: id, delivery: ImportDelivery.share);
        await tester.pumpAndSettle();
      }
      expect(find.text('Bookmark saved'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Received 2 files'), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets(
    'a long external copy offers stop without opening or retrying a file',
    (tester) async {
      final h = Harness();
      await mount(tester, h, reading: true);
      h.source.events.add(const ImportSourceEvent(copiedBytes: 0));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(h.controller.panelOpen, isFalse);
      await tester.tap(find.byType(SnackBarAction));
      await tester.pumpAndSettle();
      expect(h.source.cancelCopyCalls, 1);
      h.source.events.add(
        const ImportSourceEvent(problem: ImportProblem.cancelled),
      );
      h.source.events.add(const ImportSourceEvent(completed: true));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(h.controller.busy, isFalse);
      h.source.events.add(
        const ImportSourceEvent(problem: ImportProblem.unsupported),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Only TXT and EPUB files are supported.'),
        findsOneWidget,
      );
      expect(find.byType(SnackBarAction), findsNothing);
      expect(h.store.gates, isEmpty);
    },
  );

  testWidgets(
    'a rejection waits for the inbox count and is not attributed to a pending book',
    (tester) async {
      final h = Harness();
      await mount(tester, h);
      final scan = h.source.pendingGate = Completer<List<ImportCandidate>>();
      final refresh = h.controller.refresh();
      h.source.events.add(const ImportSourceEvent(problem: ImportProblem.busy));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      scan.complete(const [
        ImportCandidate(id: 'a', name: 'Book.txt', size: 1024),
      ]);
      await refresh;
      await tester.pumpAndSettle();
      expect(find.text('Review the pending file first.'), findsOneWidget);
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(find.text('Import'), findsOneWidget);
      expect(find.byKey(const ValueKey('import-error')), findsNothing);
      expect(h.source.acked, isEmpty);
    },
  );
}
