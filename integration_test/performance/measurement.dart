import 'dart:async';
import 'dart:developer' show Timeline;
import 'dart:io';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/material.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/reader/position/position_resolver.dart';
import 'package:shiori/features/reader/reader_linked_text.dart';
import 'package:shiori/features/reader/reader_screen.dart';
import 'package:shiori/features/reader/viewport/paged_reader_viewport.dart';
import 'completion_probe.dart' show elements;

typedef Json = Map<String, Object?>;

void check(bool ok, String message) {
  if (!ok) throw StateError(message);
}

Future<void> waitFor(bool Function() condition, String label) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed.inSeconds >= 25) throw TimeoutException(label);
    await WidgetsBinding.instance.endOfFrame;
  }
}

Iterable<T> widgets<T extends Widget>() =>
    elements().map((e) => e.widget).whereType<T>();
ReaderContentView? active() => widgets<ReaderContentView>()
    .where((r) => r.appearanceActive == true)
    .firstOrNull;

Future<void> idle() => waitFor(() {
  final r = active(), c = r?.viewportController;
  return c != null &&
      !c.isRestoring &&
      !c.isTurning &&
      !r!.crossChapterTurning &&
      c.inspectDisplayedPage() != null;
}, 'active reader');

List<Object> anchor(ReaderPosition p) => [
  p.blockIndex,
  p.blockFraction,
  p.chapterFraction,
  p.blockKey,
  p.contentRevision,
];

List<int> bounds(PagedReaderController c) {
  final page = c.inspectDisplayedPage()!.page;
  return [page.start.unit, page.start.offset, page.end.unit, page.end.offset];
}

bool visible(PagedReaderController controller, ReaderPosition target) {
  final v = controller.inspectDisplayedPage();
  if (v == null) return false;
  final mounted = widgets<ReaderLinkedText>().map((w) => w.text).toSet();
  return v.page.fragments.any((f) {
    final ch = v.chunks[f.unit];
    if (ch.blockIndex != target.blockIndex || ch.total == 0) return false;
    final offset = readerCharacterOffset(
      target.blockFraction,
      ch.total,
    ).clamp(0, ch.total - 1);
    return ch.start + f.start <= offset &&
        ch.start + f.end > offset &&
        mounted.contains(f.text);
  });
}

// FrameTiming is delivered in delayed batches. Attribute by engine timestamp,
// never by callback time; do not insert a drain between consecutive turns.
class Measurements {
  final samples = <String, Json>{};
  final _frames = <FrameTiming>[];
  final _binding = WidgetsBinding.instance;
  late final Timer _timer;
  int _peak = 0;
  void _sampleRss() {
    final rss = ProcessInfo.currentRss;
    if (rss > _peak) _peak = rss;
  }

  void start() {
    _binding.addTimingsCallback(_frames.addAll);
    _timer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _sampleRss(),
    );
  }

  Future<void> measure(
    String name,
    Future<void> Function() action, {
    int? since,
    bool reader = true,
  }) async {
    _peak = ProcessInfo.currentRss;
    final begin = since ?? Timeline.now;
    await action();
    final end = Timeline.now;
    _sampleRss();
    final c = reader ? active()!.viewportController! : null;
    samples[name] = {
      'startUs': begin,
      'endUs': end,
      'elapsedMs': (end - begin) / 1000,
      'peakRss': _peak,
      if (c != null) ...{
        'position': anchor(c.capture()!),
        'page': bounds(c),
        'measuredChunks': c.measuredChunks,
      },
    };
  }

  Future<void> finish() async {
    try {
      if (samples.isEmpty) return;
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      for (final entry in samples.entries) {
        final sample = entry.value;
        final timings = <List<int>>[];
        for (final f in _frames) {
          final t = f.timestampInMicroseconds(FramePhase.buildStart);
          if (t >= (sample['startUs'] as int) && t < (sample['endUs'] as int)) {
            timings.add([
              f.timestampInMicroseconds(FramePhase.vsyncStart),
              f.buildDuration.inMicroseconds,
              f.rasterDuration.inMicroseconds,
            ]);
          }
        }
        sample['timingsUs'] = timings;
        check(timings.isNotEmpty, 'No native frames: ${entry.key}');
      }
    } finally {
      _timer.cancel();
      _binding.removeTimingsCallback(_frames.addAll);
    }
  }
}
