import 'package:shiori/shared/widgets/shiori_segmented_control.dart';
import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/theme/shiori_theme.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/contracts/import_source.dart';
import 'package:shiori/features/local_books/desktop_local_books.dart';
import 'package:shiori/features/local_books/local_reparse_flow.dart';
import 'package:shiori/features/bookshelf/book_batch_views.dart';
import 'package:shiori/features/local_books/local_book_plate.dart';
import 'package:shiori/shared/widgets/desktop_content_frame.dart';
import 'harness.dart';
import 'package:shiori/features/bookshelf/library_load_failure.dart';
import 'package:shiori/features/home/home_navigation.dart';
import 'package:shiori/features/local_books/local_books_screen.dart';

final windows = TargetPlatformVariant.only(TargetPlatform.windows);
Future<void> rightClick(WidgetTester tester, Offset at) async {
  final gesture = await tester.startGesture(
    at,
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await gesture.up();
  await tester.pumpAndSettle();
}

Future<void> menu(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(DesktopLocalBookRow).first,
      matching: find.byType(IconButton),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> confirm(WidgetTester tester, LocalHarness h) async {
  await menu(tester);
  await tester.tap(find.text(h.l.localReparse));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, h.l.localReparse).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

class _InitiallyUnavailable extends LocalStore {
  _InitiallyUnavailable() : super(count: 1);
  bool unavailable = true;

  @override
  Stream<Result<List<LocalBookInfo>>> watchBooks() => unavailable
      ? Stream.value(
          Failure(
            AppFailure(
              kind: FailureKind.database,
              operation: Operation.libraryRead,
            ),
          ),
        )
      : super.watchBooks();
}

void main() {
  testWidgets('failed local read is not an empty library and reload recovers', (
    tester,
  ) async {
    final store = _InitiallyUnavailable();
    final h = LocalHarness(tester, store: store);
    await h.pump(width: 390, height: 844);
    expect(find.text(h.l.localBooksLoadFailed), findsOneWidget);
    expect(find.text(h.l.localBooksEmpty), findsNothing);
    store.unavailable = false;
    await tester.tap(find.text(h.l.libraryReload));
    await tester.pumpAndSettle();
    expect(find.text(h.l.localBooksLoadFailed), findsNothing);
    expect(find.text('Book'), findsOneWidget);
    await h.close();
  });

  for (final failed in [false, true]) {
    testWidgets(
      'empty library has a single actionable pending state, failed=$failed',
      (tester) async {
        final h = LocalHarness(tester, store: LocalStore(count: 0));
        h.source.receive(
          name: 'Ocean.epub',
          error: failed ? ImportProblem.unsupported : null,
        );
        await h.importer.refresh();
        await h.pump(shell: true, width: 390, height: 844);
        final l = h.l;
        expect(find.text(l.localBooksEmpty), findsNothing);
        expect(find.text(l.importHint), findsNothing);
        expect(find.byKey(const ValueKey('local-books-import')), findsNothing);
        expect(
          find.text(failed ? l.importFailedCount(1) : l.importPendingCount(1)),
          findsOneWidget,
        );
        await tester.tap(
          find.text(failed ? l.importViewDetails : l.importResume),
        );
        await tester.pumpAndSettle();
        expect(h.importer.panelOpen, isTrue);
        expect(h.source.pickCalls, 0);
        h.importer.dismiss();
        await tester.pumpAndSettle();
        h.navigation.select(HomeSection.shelf);
        await tester.pumpAndSettle();
        expect(find.text(l.importResume), findsOneWidget);
        await tester.tap(find.text(l.importResume));
        await tester.pumpAndSettle();
        expect(h.importer.panelOpen, isTrue);
        expect(h.source.pickCalls, 0);
        await h.close();
      },
    );
  }

  // Shared chrome covers gutter geometry; retain feature-specific content
  // bounds in representative rail and sidebar layouts.
  for (final width in [900.0, 1920.0]) {
    testWidgets('centered local content and full viewport $width', (
      tester,
    ) async {
      final h = LocalHarness(tester);
      await h.pump(width: width, shell: true);
      final viewport = tester.getRect(h.view);
      final chrome = tester.getRect(find.byType(DesktopPageToolbar));
      expect(chrome.left, viewport.left + ShioriLayout.gutter(width));
      expect(chrome.right, viewport.right - ShioriLayout.gutter(width));
      final row = tester.getRect(find.byType(DesktopLocalBookRow).first);
      final frameWidth = (viewport.width - 2 * ShioriLayout.gutter(width))
          .clamp(0, ShioriLayout.shelfList);
      final columns = width == 900 ? 1 : 2;
      expect(
        row.width,
        closeTo(
          (frameWidth - ShioriSpace.section * (columns - 1)) / columns,
          .01,
        ),
      );
      expect(row.left, closeTo(viewport.center.dx - frameWidth / 2, .01));
      final tile = tester.getRect(find.byType(LocalBookPlate).first);
      final more = tester.getRect(
        find.descendant(
          of: find.byType(DesktopLocalBookRow).first,
          matching: find.byType(IconButton),
        ),
      );
      expect(more.center.dx, tile.right - kMinInteractiveDimension / 2);
      expect(more.center.dy, tile.center.dy);
      final second = tester.getRect(find.byType(DesktopLocalBookRow).at(1));
      if (columns == 1) {
        expect(second.top, row.bottom);
        expect(second.left, row.left);
      } else {
        expect(second.top, row.top);
        expect(second.left, row.right + ShioriSpace.section);
        expect(second.bottom, row.bottom);
      }
      expect(find.byKey(const ValueKey('local-library-summary')), findsNothing);
      for (final label in ['${h.l.localFilterAll} 45', 'TXT 22', 'EPUB 23']) {
        final filter = find.widgetWithText(TextButton, label);
        expect(filter, findsOneWidget);
        expect(tester.getRect(filter).bottom, lessThan(row.top));
      }
      expect(
        tester.getRect(find.byType(ShioriSegmentedControl).first).left,
        closeTo(row.left, ShioriSpace.tight),
      );
      expect(
        find.descendant(
          of: find.byType(DesktopPageToolbar),
          matching: find.text(h.l.localReparseAll),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(DesktopPageToolbar),
          matching: find.text(h.l.localBooksCount(45)),
        ),
        findsNothing,
      );
      final scrollbars = find.descendant(
        of: h.page,
        matching: find.byType(Scrollbar),
      );
      expect(scrollbars, findsOneWidget);
      expect(tester.getRect(scrollbars).right, viewport.right);
      expect(find.byType(DesktopLocalBookRow), findsWidgets);
      expect(find.textContaining('Imported'), findsWidgets);
      expect(tester.takeException(), isNull);
      await h.close();
    }, variant: windows);
  }
  for (final lang in ['en', 'zh']) {
    testWidgets('short large-text local toolbar $lang', (tester) async {
      if (lang == 'zh') {
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      }
      final h = LocalHarness(tester);
      await h.pump(width: 900, height: 500, scale: 2, lang: lang, shell: true);
      final import = tester.getRect(
        find.byKey(const ValueKey('local-books-import')),
      );
      expect(import.bottom, lessThan(500));
      expect(import.width, greaterThan(40));
      final frame = tester.getRect(find.byType(DesktopPageToolbar));
      expect(import.right, lessThanOrEqualTo(frame.right));
      expect(tester.takeException(), isNull);
      await h.close();
    }, variant: windows);
  }
  testWidgets('bounded shell uses own width for gutter', (tester) async {
    final h = LocalHarness(tester);
    await h.pump(width: 1920, bounded: 900, shell: true);
    final viewport = tester.getRect(h.view),
        frame = tester.getRect(find.byType(DesktopPageToolbar));
    expect(viewport.width, 828);
    expect(frame.left - viewport.left, 24);
    expect(frame.width, 780);
    await h.close();
  }, variant: windows);
  testWidgets(
    'margin wheel, draggable automatic edge scrollbar, identity/filter across breakpoints',
    (tester) async {
      final h = LocalHarness(tester);
      await h.pump(shell: true);
      await tester.tap(find.widgetWithText(TextButton, 'EPUB 23'));
      await tester.pumpAndSettle();
      final page = tester.element(h.page),
          view = tester.element(h.view),
          scroll = h.scroll,
          controller = tester.widget<CustomScrollView>(h.view).controller;
      final viewport = tester.getRect(h.view);
      await tester.sendEventToBinding(
        PointerScrollEvent(
          kind: PointerDeviceKind.mouse,
          position: Offset(viewport.right - 50, viewport.center.dy),
          scrollDelta: const Offset(0, 650),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        scroll.position.pixels,
        650.0.clamp(0, scroll.position.maxScrollExtent),
      );
      for (final width in [839.0, 840.0, 1199.0, 1200.0, 1920.0]) {
        await h.resize(width);
        expect(tester.element(h.page), same(page));
        expect(tester.element(h.view), same(view));
        expect(h.scroll, same(scroll));
        expect(
          tester.widget<CustomScrollView>(h.view).controller,
          same(controller),
        );
        expect(h.scroll.position.pixels, greaterThan(400));
        expect(storeVisible(tester), isNot(contains('Local book 1 with')));
      }
      expect(
        h.store.watches,
        2,
      ); // LibraryController plus the page, not resize.
      scroll.position.jumpTo(0);
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(
        location: Offset(viewport.right - 4, viewport.top + 16),
      );
      await mouse.moveTo(Offset(viewport.right - 4, viewport.top + 17));
      await tester.pumpAndSettle();
      await mouse.down(Offset(viewport.right - 4, viewport.top + 17));
      await mouse.moveBy(const Offset(0, 140));
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, greaterThan(0));
      await mouse.removePointer();
      await h.close();
    },
    variant: windows,
  );
  testWidgets(
    'row read, right click, menu keys, focus restoration and details',
    (tester) async {
      final h = LocalHarness(tester);
      await h.pump();
      final row = find.byType(DesktopLocalBookRow).first;
      await tester.tap(find.text('Book'));
      expect(h.reads, 1);
      await rightClick(tester, tester.getCenter(row));
      expect(h.reads, 1);
      expect(find.text(h.l.localReparse), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      final node = FocusManager.instance.primaryFocus!;
      expect(node.debugLabel, 'local-book-row');
      for (final key in [
        LogicalKeyboardKey.contextMenu,
        LogicalKeyboardKey.f10,
      ]) {
        if (key == LogicalKeyboardKey.f10) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        }
        await tester.sendKeyEvent(key);
        if (key == LogicalKeyboardKey.f10) {
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        }
        await tester.pumpAndSettle();
        expect(find.text(h.l.localReparse), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(node.hasFocus, isTrue);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(node.hasPrimaryFocus, isFalse);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(node.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(h.reads, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(h.reads, 3);
      await menu(tester);
      await tester.tap(find.text(h.l.novelDetailsTitle));
      await tester.pumpAndSettle();
      expect(h.details, 1);
      expect(h.reads, 3);
      await menu(tester);
      await tester.tapAt(const Offset(50, 500));
      await tester.pumpAndSettle();
      // No explicit row requestFocus on pointer dismissal (Navigator may restore its own scope).
      expect(find.byType(PopupMenuItem<String>), findsNothing);
      await h.close();
    },
    variant: windows,
  );
  testWidgets(
    'confirm single flight; Stop holds route and busy until service unwind',
    (tester) async {
      final h = LocalHarness(tester, store: LocalStore()..gate = Completer());
      await h.pump();
      await tester.tap(find.byKey(const ValueKey('book-multi-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('book-selection-all')));
      await tester.pumpAndSettle();
      final start = tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('book-selection-reparse')),
          )
          .onPressed!;
      start();
      start();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(h.store.calls, isEmpty);
      await tester.tap(
        find.widgetWithText(FilledButton, h.l.localReparse).last,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(h.store.calls, hasLength(1));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.tapAt(const Offset(2, 400));
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text(h.l.localReparseStop));
      await tester.pump();
      expect(h.store.calls.single.token.isCancelled, isTrue);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      start();
      await tester.pump();
      expect(h.store.calls, hasLength(1));
      h.store.gate!.complete(
        Failure(AppFailure.cancelled(Operation.libraryWrite)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BookBatchResultView), findsOneWidget);
      expect(find.text(h.l.bookBatchSummary(0, 0, 45, 0, 0)), findsOneWidget);
      await tester.tap(find.text(h.l.importDone));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      await h.close();
    },
    variant: windows,
  );
  testWidgets(
    'immediate encoding chooser stays above operation and cancel unwinds',
    (tester) async {
      final h = LocalHarness(tester, store: LocalStore()..prompt = true);
      await h.pump();
      await confirm(tester, h);
      expect(find.text('Sample'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, h.l.importCancel).last);
      await tester.pumpAndSettle();
      expect(h.store.calls.single.token.isCancelled, isTrue);
      expect(find.byType(LocalReparseResultView), findsOneWidget);
      expect(find.textContaining('database'), findsNothing);
      await tester.tap(find.text(h.l.importDone));
      await tester.pumpAndSettle();
      await h.close();
    },
    variant: windows,
  );
  testWidgets(
    'page disposal cancels delayed operation and produces no late UI',
    (tester) async {
      final h = LocalHarness(tester, store: LocalStore()..gate = Completer());
      await h.pump();
      await confirm(tester, h);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(h.store.calls.single.token.isCancelled, isTrue);
      h.store.gate!.complete(Success(LocalReparseResult(approximate: false)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await h.close();
    },
    variant: windows,
  );
  testWidgets(
    'delete confirms, removes row and reports cleanup; import uses root owner',
    (tester) async {
      final h = LocalHarness(tester, store: LocalStore()..cleanup = true);
      await h.pump(shell: true);
      final page = tester.element(h.page);
      await menu(tester);
      await tester.tap(find.text(h.l.localDeleteBook));
      await tester.pumpAndSettle();
      expect(h.store.deletes, 0);
      expect(find.text(h.l.localDeleteTitle), findsOneWidget);
      expect(find.text(h.l.localDeleteMessage), findsOneWidget);
      await tester.tap(
        find.widgetWithText(FilledButton, h.l.localDeleteConfirm),
      );
      await tester.pumpAndSettle();
      expect(h.store.deletes, 1);
      expect(find.text('Book'), findsNothing);
      expect(find.text(h.l.localCleanupPending), findsOneWidget);
      final button = find.byKey(const ValueKey('local-books-import'));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(h.imports, 1);
      expect(h.source.pickCalls, 1);
      expect(h.importer.interactionOpen, isFalse); // Picker cancelled.
      h.source.picking = Completer<void>();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(h.importer.interactionOpen, isFalse); // No intermediate dialog.
      await tester.tap(button);
      expect(h.source.pickCalls, 2);
      h.source.receive(name: 'New book.epub');
      h.source.picking!.complete();
      await tester.pumpAndSettle();
      expect(find.text('New book'), findsOneWidget);
      expect(h.importer.panelOpen, isTrue);
      expect(
        tester.element(find.byType(LocalBooksScreen, skipOffstage: false)),
        same(page),
      );
      expect(
        find.byKey(const ValueKey('import-dismiss-barrier')),
        findsOneWidget,
      );
      h.importer.dismiss();
      await tester.pumpAndSettle();
      expect(tester.element(h.page), same(page));
      expect(find.text(h.l.importPendingCount(1)), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('local-pending-imports')));
      await tester.pumpAndSettle();
      expect(find.text('New book'), findsOneWidget);
      expect(h.source.pickCalls, 2);
      await h.importer.discard();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('local-pending-imports')), findsNothing);
      await h.close();
    },
    variant: windows,
  );
  testWidgets('unsupported service omits both reparse entries', (tester) async {
    final h = LocalHarness(tester);
    await h.pump(supportsReparse: false);
    expect(find.byKey(const ValueKey('local-books-reparse-all')), findsNothing);
    await menu(tester);
    expect(find.text(h.l.localReparse), findsNothing);
    expect(find.text(h.l.localDeleteBook), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await h.close();
  }, variant: windows);
  testWidgets(
    'cancel confirmation makes no request; forced operation close cancels before another session',
    (tester) async {
      final h = LocalHarness(tester, store: LocalStore()..gate = Completer());
      await h.pump();
      await tester.tap(find.byKey(const ValueKey('book-multi-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('book-selection-all')));
      await tester.pumpAndSettle();
      final start = tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('book-selection-reparse')),
          )
          .onPressed!;
      start();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(h.store.calls, isEmpty);
      start();
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, h.l.localReparse).last,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final dialog = tester.element(find.byType(AlertDialog));
      Navigator.of(dialog).removeRoute(ModalRoute.of(dialog)!);
      await tester.pumpAndSettle();
      expect(h.store.calls.single.token.isCancelled, isTrue);
      start();
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing);
      expect(h.store.calls, hasLength(1));
      h.store.gate!.complete(
        Failure(AppFailure.cancelled(Operation.libraryWrite)),
      );
      await tester.pumpAndSettle();
      start();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await h.close();
    },
    variant: windows,
  );
  testWidgets(
    'inline single operation retains Cancel when resized into desktop and section exit cancels',
    (tester) async {
      final h = LocalHarness(tester, store: LocalStore()..gate = Completer());
      await h.pump(width: 839, shell: true);
      await tester.tap(
        find.byKey(ValueKey(('local-book-actions', h.store.books.first.key))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(h.l.localReparse));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, h.l.localReparse).last,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      tester.view.physicalSize = const Size(900, 720);
      await tester.pump();
      expect(find.byType(DesktopPageToolbar), findsOneWidget);
      expect(find.text(h.l.importCancel), findsOneWidget);
      await tester.tap(find.text(h.l.importCancel));
      await tester.pump();
      expect(h.store.calls.single.token.isCancelled, isTrue);
      h.navigation.select(HomeSection.shelf);
      await tester.pump();
      h.store.gate!.complete(
        Failure(AppFailure.cancelled(Operation.libraryWrite)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(h.store.calls, hasLength(1));
      await h.close();
    },
    variant: windows,
  );
  testWidgets('failure and empty retain the full viewport and toolbar', (
    tester,
  ) async {
    final h = LocalHarness(tester);
    await h.pump();
    final viewport = tester.element(h.view);
    h.store.updates.add(
      Failure(
        AppFailure(
          kind: FailureKind.database,
          operation: Operation.libraryRead,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LibraryLoadFailure), findsOneWidget);
    expect(find.text(h.l.libraryRefreshFailed), findsOneWidget);
    expect(find.byType(DesktopLocalBookRow), findsWidgets);
    final watches = h.store.watches;
    await tester.tap(find.text(h.l.libraryReload));
    await tester.pumpAndSettle();
    expect(h.store.watches, watches + 1);
    expect(find.byType(LibraryLoadFailure), findsNothing);
    expect(tester.element(h.view), same(viewport));
    expect(find.byType(DesktopPageToolbar), findsOneWidget);
    h.store.updates.add(const Success([]));
    await tester.pumpAndSettle();
    expect(find.text(h.l.localBooksEmpty), findsOneWidget);
    expect(find.byType(DesktopLocalBookRow), findsNothing);
    expect(tester.element(h.view), same(viewport));
    expect(find.byKey(const ValueKey('local-books-import')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await h.close();
  }, variant: windows);
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'wide $platform uses wide controls and retains primary position',
      (tester) async {
        final h = LocalHarness(tester);
        addTearDown(h.close);
        await h.pump();
        expect(find.byType(DesktopPageToolbar), findsOneWidget);
        expect(find.byType(AppBar), findsNothing);
        expect(find.byType(DesktopLocalBookRow), findsWidgets);
        final scaffold = tester.element(
          find.descendant(of: h.page, matching: find.byType(Scaffold)),
        );
        expect(
          PrimaryScrollController.of(scaffold).positions,
          contains(h.scroll.position),
        );
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}

String storeVisible(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((e) => e.data ?? '')
    .join('|');
