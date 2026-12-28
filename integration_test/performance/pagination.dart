import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shiori/app/app.dart';
import 'package:shiori/app/routes.dart';
import 'package:shiori/dev/fixtures.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/features/reader/book_reader_screen.dart';
import 'package:shiori/features/reader/reader_screen.dart';
import 'package:shiori/features/reader/reader_preferences.dart';
import 'package:shiori/features/reader/reader_toolbars.dart';
import 'package:shiori/features/reader/viewport/paged_reader_viewport.dart';

import 'measurement.dart';
import 'completion_probe.dart' show elements, mixedChapter;

void mount(Widget child) => runApp(
  ShioriApp(
    key: UniqueKey(),
    locale: const Locale('en'),
    routes: AppRoutes(home: (_) => child),
  ),
);

Future<void> cancelDrag() async {
  final watch = Stopwatch()..start();
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  final size = view.physicalSize / view.devicePixelRatio;
  var pos = Offset(size.width * .8, size.height * .51);
  final binding = GestureBinding.instance;
  binding.handlePointerEvent(
    PointerDownEvent(pointer: 1, position: pos, timeStamp: watch.elapsed),
  );
  for (var j = 0; j < 12; j++) {
    await Future<void>.delayed(const Duration(milliseconds: 16));
    final delta = Offset(-size.width * .025, 0);
    pos += delta;
    binding.handlePointerEvent(
      PointerMoveEvent(
        pointer: 1,
        position: pos,
        delta: delta,
        timeStamp: watch.elapsed,
      ),
    );
  }
  check(active()!.viewportController!.isTurning, 'no drag');
  binding.handlePointerEvent(
    PointerCancelEvent(pointer: 1, position: pos, timeStamp: watch.elapsed),
  );
  await idle();
}

Future<void> runCore(
  Measurements log,
  Json checks,
  Future<void> Function() checkpoint,
) async {
  const scenario = FixtureScenario.longChapter;
  final fixture = FixtureEnvironment(scenario: scenario);
  final token = CancellationSource().token;
  try {
    await fixture.settings.save(
      ReaderSettings(controlsHintSeen: true),
      cancellation: token,
    );
    // Passive chapter preparation reads the cache, not the fixture source.
    final repo = fixture.novels;
    final key = fixtureNovelKey(scenario);
    check(
      await repo.loadCatalog(
            key,
            mode: ReadMode.cacheFirst,
            cancellation: token,
          )
          is Success,
      'catalog',
    );
    check(
      await repo.loadDetail(key, mode: ReadMode.cacheFirst, cancellation: token)
          is Success,
      'detail',
    );
    for (var i = 0; i < 2; i++) {
      check(
        await repo.loadChapter(
              fixtureChapterKey(scenario, i),
              mode: ReadMode.cacheFirst,
              cancellation: token,
            )
            is Success,
        'chapter $i',
      );
    }
    mount(
      BookReaderScreen(
        chapter: fixtureChapterKey(scenario),
        offline: true,
        startAtBeginning: true,
        repository: fixture.novels,
        library: fixture.library,
        settings: fixture.settings,
      ),
    );
    await waitFor(() => active()?.session?.progress != null, 'open');
    await idle();
    final current = active()!;
    current.chrome!.value = false;
    final controller = current.viewportController!;
    final content = current.content;
    final session = current.session!;
    int writes() =>
        fixture.library.controls.calls[Operation.progressWrite] ?? 0;
    Future<void> verifySaved(String name) async {
      await session.flushProgress();
      final result = await fixture.library.getProgress(
        content.key.novelKey,
        cancellation: token,
      );
      final p = (result as Success<ReadingProgress?>).value!;
      check(
        p.chapterKey == content.key && p.position == controller.capture(),
        'wrong progress: $name',
      );
      checks[name] = anchor(p.position);
    }

    Future<void> turn() async {
      final before = controller.capture()!;
      await controller.next();
      await idle();
      check(
        controller.capture()!.chapterFraction > before.chapterFraction,
        'no advance',
      );
    }

    await Future<void>.delayed(const Duration(milliseconds: 400));
    await session.flushProgress();
    final before = writes();
    await log.measure('P1.first', turn);
    await log.measure('P1.continuous', () async {
      for (var i = 0; i < 8; i++) {
        await turn();
      }
    });
    await verifySaved('nineTurns');
    checks['writes'] = writes() - before;
    final stable = controller.capture()!;
    final beforeCancel = writes();
    await log.measure('P1.cancel', cancelDrag);
    await Future<void>.delayed(const Duration(milliseconds: 360));
    check(
      controller.capture() == stable && writes() == beforeCancel,
      'cancel advanced or wrote',
    );
    checks['cancelWrites'] = writes() - beforeCancel;
    await checkpoint();
    ReaderPosition at(int i, double fraction) => ReaderPosition(
      contentRevision: content.contentRevision,
      blockKey: content.blocks[i].blockKey,
      blockIndex: i,
      blockFraction: fraction,
      chapterFraction: (i + fraction) / content.blocks.length,
    );
    final deep = at(1499, .5);
    Future<void> seek(ReaderPosition p) async {
      check(
        await controller.restoreConfirmed(p, isCurrent: () => true) &&
            controller.capture() == p,
        'lost anchor',
      );
    }

    await log.measure('P2.first', () => seek(deep));
    final first = bounds(controller);
    check(visible(controller, deep), 'deep text missing');
    await seek(at(0, 0));
    await log.measure('P2.repeat', () => seek(deep));
    check(
      listEquals(first, bounds(controller)) && visible(controller, deep),
      'repeat page changed',
    );
    await reflow(log, current, deep);
    await verifySaved('afterReflow');
    await checkpoint();

    await seek(at(content.blocks.length - 1, 1));
    await crossChapter(log, content.key, fixtureChapterKey(scenario, 1));
    await checkpoint();
    await standalone(fixture, mixedChapter(fixture), (c) async {
      await log.measure('P1.mixed', () async {
        final start = c.capture();
        var decoded = 0;
        for (var i = 0; i < 8; i++) {
          await c.next();
          await idle();
          final v = c.inspectDisplayedPage()!;
          if (v.page.fragments.any(
            (f) =>
                active()!.content.blocks[v.chunks[f.unit].blockIndex]
                    is ImageBlock,
          )) {
            await waitFor(
              () => widgets<RawImage>().any((w) => w.image != null),
              'mixed image',
            );
            decoded++;
          }
        }
        check(
          c.capture() != start &&
              decoded > 0 &&
              (fixture.source.controls.calls[Operation.media] ?? 0) > 0,
          'mixed turn or image missing',
        );
        checks['imagePages'] = decoded;
      });
    });
  } finally {
    runApp(const SizedBox.shrink());
    await WidgetsBinding.instance.endOfFrame;
    await fixture.close();
  }
}

Future<void> reflow(
  Measurements log,
  ReaderContentView current,
  ReaderPosition deep,
) async {
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  final controller = current.viewportController!;
  for (final size in [28.0, 20.0]) {
    final old = controller.layoutGeneration;
    await log.measure('P3.font${size.toInt()}', () async {
      current.preferences!.update(
        current.preferences!.value.copyWith(fontSize: size),
      );
      await waitFor(
        () => controller.layoutGeneration > old && !controller.isRestoring,
        'font',
      );
    });
    check(
      controller.capture() == deep && visible(controller, deep),
      'deep font anchor',
    );
  }
  try {
    for (final landscape in [true, false]) {
      final label = landscape ? 'landscape' : 'portrait';
      final epoch = controller.layoutGeneration;
      await log.measure('P3.$label', () async {
        await SystemChrome.setPreferredOrientations([
          landscape
              ? DeviceOrientation.landscapeLeft
              : DeviceOrientation.portraitUp,
        ]);
        await waitFor(
          () =>
              controller.layoutGeneration > epoch &&
              !controller.isRestoring &&
              ((view.physicalSize.width > view.physicalSize.height) ==
                  landscape),
          label,
        );
        await idle();
      });
      check(
        controller.capture() == deep && visible(controller, deep),
        'orientation anchor',
      );
    }
  } finally {
    await SystemChrome.setPreferredOrientations([]);
  }
  Future<void> panel(bool settings, Future<void> Function() action) async {
    active()!.chrome!.value = true;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final b = widgets<ReaderBottomBar>().first;
    if (settings) {
      b.onSettings!();
    } else {
      b.onProgress!();
    }
    await waitFor(() => widgets<Slider>().isNotEmpty, 'panel');
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await action();
    Navigator.of(elements().firstWhere((e) => e.widget is Slider)).pop();
    await Future<void>.delayed(const Duration(milliseconds: 450));
    active()!.chrome!.value = false;
    await idle();
  }

  await panel(false, () async {
    await log.measure('P2.panel', () async {
      final slider = widgets<Slider>().first;
      final epoch = controller.layoutGeneration;
      slider.onChangeStart?.call(.75);
      slider.onChanged!(.86);
      slider.onChangeEnd!(.86);
      await waitFor(
        () => controller.layoutGeneration > epoch && !controller.isRestoring,
        'progress',
      );
      await idle();
    });
    final p = controller.capture()!;
    check(p.blockIndex == 1720 && visible(controller, p), 'progress anchor');
    final s = widgets<Slider>().first;
    s.onChangeStart?.call(.86);
    s.onChanged!(deep.chapterFraction);
    s.onChangeEnd!(deep.chapterFraction);
    await idle();
  });
  final actual = controller.capture()!;
  check(actual.blockIndex == 1499, 'progress back anchor');
  await panel(true, () async {
    Slider font() =>
        widgets<Slider>().firstWhere((s) => s.min == 14 && s.max == 32);
    await log.measure('P3.rapid', () async {
      for (final size in [23.0, 25.0, 27.0, 24.0, 20.0]) {
        final prior = controller.layoutGeneration;
        font().onChanged!(size);
        await WidgetsBinding.instance.endOfFrame;
        check(controller.layoutGeneration > prior, 'missing reflow');
        await Future<void>.delayed(const Duration(milliseconds: 75));
      }
      await idle();
    });
    check(controller.capture() == actual && font().value == 20, 'stale reflow');
  });
  check(
    controller.capture() == actual && visible(controller, actual),
    'stale anchor',
  );
}

Future<void> crossChapter(
  Measurements log,
  ChapterKey original,
  ChapterKey target,
) async {
  PagedReaderController controller() => active()!.viewportController!;
  bool ready(ChapterKey key) {
    final c = widgets<ReaderContentView>()
        .where((r) => r.appearanceActive == false && r.content.key == key)
        .firstOrNull
        ?.viewportController;
    return c != null && !c.isRestoring && c.capture() != null;
  }

  await waitFor(() => ready(target), 'initial next prewarm');
  final last = bounds(controller());
  await controller().previous();
  await idle();
  final previous = bounds(controller());
  check(!listEquals(previous, last), 'missing previous page');
  await controller().next();
  await idle();
  check(listEquals(bounds(controller()), last), 'cannot return to end');
  for (final mode in ['immediate', 'warm']) {
    await waitFor(() => ready(target), 'next prewarm');
    await log.measure('P4.forward.$mode', () async {
      await controller().next();
      await waitFor(() => active()?.content.key == target, 'next chapter');
      await idle();
    });
    if (mode == 'warm') {
      await waitFor(() => ready(original), 'previous prewarm');
    }
    final wasReady = ready(original);
    await log.measure('P4.reverse.$mode', () async {
      await controller().previous();
      await waitFor(
        () => active()?.content.key == original,
        'previous chapter',
      );
      await idle();
    });
    log.samples['P4.reverse.$mode']!['readyAtStart'] = wasReady;
    check(listEquals(bounds(controller()), last), 'wrong last page');
    await log.measure('P4.predecessor.$mode', () async {
      await controller().previous();
      await idle();
    });
    check(listEquals(bounds(controller()), previous), 'wrong predecessor');
    await controller().next();
    await idle();
  }
}

Future<void> standalone(
  FixtureEnvironment fixture,
  ChapterContent book,
  Future<void> Function(PagedReaderController) action,
) async {
  final prefs = ReaderPreferences(null);
  await prefs.ready;
  prefs.update(ReaderSettings(controlsHintSeen: true));
  final ctrl = PagedReaderController();
  try {
    mount(
      ReaderContentView(
        content: book,
        settings: fixture.settings,
        preferences: prefs,
        images: fixture.images,
        viewportController: ctrl,
        appearanceActive: true,
      ),
    );
    await waitFor(() => identical(active()?.content, book), 'standalone');
    await idle();
    await action(ctrl);
  } finally {
    runApp(const SizedBox.shrink());
    await WidgetsBinding.instance.endOfFrame;
    prefs.dispose();
  }
}

Future<void> runStress(
  Measurements log,
  Future<void> Function() checkpoint,
) async {
  const scenario = FixtureScenario.extremeParagraph;
  final fixture = FixtureEnvironment(scenario: scenario);
  try {
    final raw =
        (fixture.source.data.content(scenario).blocks.single as ParagraphBlock)
            .text;
    check(raw.length == 100000, 'wrong sample');
    for (final (kind, len) in [
      ('single', 100000),
      ('long', 5000),
      ('short', 50),
      ('txt', 100000),
      ('rich', 5000),
    ]) {
      final local = kind == 'txt';
      final book = ChapterContent(
        key: local
            ? ChapterKey(
                novelKey: NovelKey(
                  sourceId: SourceId('local'),
                  novelId: 'synthetic',
                ),
                chapterId: 'sample',
              )
            : fixtureChapterKey(scenario),
        title: kind,
        lineSeparated: local,
        blocks: [
          for (var i = 0; i < raw.length; i += len)
            ParagraphBlock(
              text: raw.substring(i, i + len),
              inlineStyles: [
                if (kind == 'rich')
                  for (var j = 0; j < len; j += 100)
                    InlineTextStyle(start: j, length: 20, bold: true),
              ],
            ),
        ],
      );
      await standalone(fixture, book, (ctrl) async {
        final ix = 74999 ~/ len;
        final dest = ReaderPosition(
          contentRevision: book.contentRevision,
          blockKey: book.blocks[ix].blockKey,
          blockIndex: ix,
          blockFraction: (74999 % len + .5) / len,
          chapterFraction: .749995,
        );
        await log.measure('P5.$kind.seek', () async {
          check(
            await ctrl.restoreConfirmed(dest, isCurrent: () => true),
            'seek $kind',
          );
        });
        check(ctrl.capture() == dest && visible(ctrl, dest), 'bad seek $kind');
        final generation = ctrl.layoutGeneration;
        await log.measure('P5.$kind.font', () async {
          final prefs = active()!.preferences!;
          prefs.update(prefs.value.copyWith(fontSize: 28));
          await waitFor(
            () => ctrl.layoutGeneration > generation && !ctrl.isRestoring,
            'font $kind',
          );
        });
        check(
          ctrl.capture() == dest &&
              visible(ctrl, dest) &&
              ctrl.measuredChunks > 0,
          'bad font $kind',
        );
        final page = bounds(ctrl);
        await ctrl.next();
        await idle();
        check(
          ctrl.capture()!.chapterFraction > dest.chapterFraction,
          'next $kind',
        );
        await ctrl.previous();
        await idle();
        check(listEquals(bounds(ctrl), page), 'back $kind');
      });
      await checkpoint();
    }
  } finally {
    await fixture.close();
  }
}
