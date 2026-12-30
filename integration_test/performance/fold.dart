// Logical window changes inside the real Android surface, not a hinge emulator.
import 'dart:developer' show Timeline;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shiori/dev/fixtures.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/reader/reader_preferences.dart';
import 'package:shiori/features/reader/reader_screen.dart';
import 'package:shiori/features/reader/viewport/paged_reader_viewport.dart';
import 'package:shiori/shared/source_image.dart';

import 'measurement.dart';
import 'pagination.dart' show mount;

const _outer = Size(466, 678);
const _inner = Size(951, 669);
const _steps = [Size(530, 678), Size(620, 678), Size(710, 678), Size(810, 678)];

Widget _window(ValueNotifier<Size> size, Widget reader) =>
    ValueListenableBuilder<Size>(
      valueListenable: size,
      child: reader,
      builder: (context, value, child) => FittedBox(
        child: SizedBox.fromSize(
          size: value,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              size: value,
              padding: EdgeInsets.zero,
              viewPadding: EdgeInsets.zero,
              displayFeatures: const [],
              textScaler: TextScaler.noScaling,
            ),
            child: child!,
          ),
        ),
      ),
    );

Future<void> runFold(
  Measurements log,
  Json checks,
  Future<void> Function() checkpoint,
) async {
  for (final scenario in [
    FixtureScenario.extremeParagraph,
    FixtureScenario.longChapter,
  ]) {
    final single = scenario == FixtureScenario.extremeParagraph;
    final kind = single ? 'single' : 'short';
    final book = const FixtureData().content(scenario);
    final length = single ? 100000 : 50;
    const point = 93333;
    final index = point ~/ length;
    final target = ReaderPosition(
      contentRevision: book.contentRevision,
      blockKey: book.blocks[index].blockKey,
      blockIndex: index,
      blockFraction: (point % length) / length,
      chapterFraction: point / 100000,
    );
    // Start cold for each path; the preceding unfold must not prefill the
    // inner layout in the next sample.
    List<int>? outerPage, innerPage;
    for (final path in ['direct', 'burst', 'drag', 'font']) {
      final size = ValueNotifier(_outer);
      final prefs = ReaderPreferences(null);
      final c = PagedReaderController();
      final samples = <ReaderPosition>[];
      try {
        await prefs.ready;
        prefs.update(ReaderSettings(controlsHintSeen: true));
        mount(
          _window(
            size,
            ReaderContentView(
              content: book,
              preferences: prefs,
              viewportController: c,
              initialPosition: target,
              appearanceActive: true,
              onPosition: samples.add,
            ),
          ),
        );
        await waitFor(
          () => identical(active()?.viewportController, c),
          'mounted',
        );
        await idle();
        void verify() {
          check(
            c.capture() == target && !c.usedFallback && visible(c, target),
            'lost $kind $path anchor',
          );
          final outer = size.value == _outer;
          check(
            c.inspectDisplayedPage()!.columns == (outer ? 1 : 2),
            'wrong columns $kind $path',
          );
          if (outer) {
            outerPage ??= bounds(c);
            check(listEquals(outerPage, bounds(c)), 'outer page changed');
          } else if (path != 'font') {
            innerPage ??= bounds(c);
            check(listEquals(innerPage, bounds(c)), 'inner page changed');
          }
        }

        verify();
        Future<void> resize(String label, List<Size> windows) async {
          samples.clear();
          final name = 'P7.$kind.$label';
          var discarded = 0, lastStart = 0;
          await log.measure(name, () async {
            final original = c.layoutGeneration;
            for (final (i, window) in windows.indexed) {
              final old = c.layoutGeneration, chunks = c.measuredChunks;
              if (window == windows.last) lastStart = Timeline.now;
              size.value = window;
              if (path == 'font') {
                prefs.update(
                  prefs.value.copyWith(
                    fontSize: const [24.0, 26.0, 20.0, 24.0, 22.0][i],
                  ),
                );
              }
              await WidgetsBinding.instance.endOfFrame;
              // A capped column may span multiple window sizes. Count each
              // discarded generation once and exclude the starting layout.
              if (old != original && old != c.layoutGeneration) {
                discarded += chunks;
              }
            }
            await waitFor(
              () => !c.isRestoring && c.layoutGeneration != original,
              name,
            );
          });
          final sample = log.samples[name]!;
          sample['settleMs'] = ((sample['endUs'] as int) - lastStart) / 1000;
          sample['discardedChunks'] = discarded;
          verify();
          check(
            samples.isNotEmpty && samples.every((p) => p == target),
            'wrong position published: $name',
          );
          check(
            widgets<PagedReaderViewport>().single.textStyle.fontSize ==
                (path == 'font' ? 22 : 20),
            'wrong font',
          );
        }

        await resize(path, [
          if (path == 'burst' || path == 'font') ..._steps,
          if (path == 'drag')
            for (var w = 488; w <= 928; w += 22) Size(w.toDouble(), 678),
          _inner,
        ]);
        if (path == 'direct' || path == 'burst') {
          await resize('${path}Back', [
            if (path == 'burst') ..._steps.reversed,
            _outer,
          ]);
        }
      } finally {
        runApp(const SizedBox.shrink());
        await WidgetsBinding.instance.endOfFrame;
        prefs.dispose();
        size.dispose();
      }
      await checkpoint();
    }
  }
  await _mixed(log, checks);
}

Future<void> _mixed(Measurements log, Json checks) async {
  final fixture = FixtureEnvironment(scenario: FixtureScenario.twentyImages);
  final c = PagedReaderController();
  final size = ValueNotifier(_outer);
  final chapter = ChapterContent(
    key: fixtureChapterKey(FixtureScenario.twentyImages),
    title: 'Mixed',
    blocks: [
      ImageBlock(media: fixtureMediaRef(0), width: 64, height: 48),
      ParagraphBlock(text: '星河里的书签。' * 250),
    ],
  );
  try {
    await fixture.settings.save(
      ReaderSettings(controlsHintSeen: true),
      cancellation: CancellationSource().token,
    );
    mount(
      _window(
        size,
        SourceImageDecodeScope(
          child: ReaderContentView(
            content: chapter,
            settings: fixture.settings,
            images: fixture.images,
            viewportController: c,
            appearanceActive: true,
          ),
        ),
      ),
    );
    await waitFor(
      () => identical(active()?.viewportController, c),
      'mounted mixed',
    );
    await idle();
    final start = c.capture(), page = bounds(c);
    Object? previous;
    var rasters = 0;
    Future<void> decoded() async {
      await waitFor(
        () => widgets<RawImage>().any((w) => w.image != null),
        'illustration',
      );
      final image = widgets<RawImage>().single.image!;
      check(image.width == 64 && image.height == 48, 'wrong raster');
      if (!identical(previous, image)) rasters++;
      previous = image;
    }

    await decoded();
    await log.measure('P7.mixed', () async {
      for (var i = 0; i < 5; i++) {
        for (final value in [_inner, _outer]) {
          size.value = value;
          await WidgetsBinding.instance.endOfFrame;
          await idle();
          await decoded();
          check(
            c.capture() == start &&
                c.inspectDisplayedPage()!.columns == (value == _inner ? 2 : 1),
            'mixed anchor',
          );
          if (value == _outer) check(listEquals(page, bounds(c)), 'mixed page');
        }
      }
    });
    checks['mediaRequests'] =
        fixture.source.controls.calls[Operation.media] ?? 0;
    checks['rasters'] = rasters;
    check(
      checks['mediaRequests'] == 1 && fixture.source.activeBodies == 0,
      'unexpected media reads',
    );
  } finally {
    runApp(const SizedBox.shrink());
    await WidgetsBinding.instance.endOfFrame;
    size.dispose();
    await fixture.close();
  }
}
