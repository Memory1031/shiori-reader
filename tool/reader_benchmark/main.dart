// From the repository root using the pinned Dart SDK:
// dart --packages=.dart_tool/package_config.json tool/reader_benchmark/main.dart capture before
// Repeat with a new name, then use: ... main.dart compare before after
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:shiori/features/reader/viewport/render_chunk.dart';

import 'samples.dart';
import 'snapshot.dart';

typedef Json = Map<String, dynamic>;

Directory output(String name) {
  if (!RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.-]*$').hasMatch(name)) {
    throw ArgumentError('Expected a run name, not a path');
  }
  return Directory('.tooling/reader-benchmark/$name');
}

String git(List<String> args) {
  final process = Process.runSync('git', args);
  if (process.exitCode != 0) throw StateError(process.stderr);
  return (process.stdout as String).trim();
}

Json read(File file) => jsonDecode(file.readAsStringSync()) as Json;

// The callback owns the stopwatch. Sample generation, validation and JSON
// output must not contribute to a measurement.
Json benchmark(
  Iterable<String> names,
  int Function(String) timeUs, {
  required int warmups,
  required int rounds,
  required int seed,
  int batch = 1,
}) {
  final times = {for (final name in names) name: <int>[]};
  for (var i = 0; i < warmups + rounds; i++) {
    final order = names.toList()..shuffle(Random(seed + i));
    for (final name in order) {
      final us = timeUs(name);
      if (i >= warmups) times[name]!.add(us);
    }
  }
  return {
    'protocol': {
      'warmups': warmups,
      'rounds': rounds,
      'shuffleSeed': seed,
      'batch': batch,
    },
    'rawUs': times,
  };
}

void capture(Directory out) {
  if (out.existsSync()) throw StateError('Will not overwrite ${out.path}');
  final cache = File(Platform.resolvedExecutable).parent.parent.parent;
  final sdk = read(File('${cache.path}/flutter.version.json'));
  final flutter = File(
    '${cache.parent.path}/flutter${Platform.isWindows ? ".bat" : ""}',
  );
  final revision = git(['rev-parse', 'HEAD']);
  final changes = git([
    'status',
    '--porcelain',
    '--untracked-files=all',
    '--',
    'lib',
    'pubspec.yaml',
    'pubspec.lock',
    'test/data/local/support/epub_fixtures.dart',
    'tool/reader_benchmark',
  ]);
  out.createSync(recursive: true);
  File('pubspec.lock').copySync('${out.path}/pubspec.lock');

  final chapters = {
    for (final entry in chunkCases.entries)
      entry.key: richChapter(
        spans: entry.value.spans,
        paragraphs: entry.value.paragraphs,
      ),
  };
  final sources = {...chapters, ...edgeCases()};
  final chunks = {
    for (final e in sources.entries)
      e.key: snapshot(
        ChunkIndex(
          e.value,
          maxCodePoints: chapters.containsKey(e.key) ? chunkLimit : edgeLimit,
        ),
      ),
  };
  File('${out.path}/chunks.json').writeAsStringSync(
    jsonEncode({
      'inputs': {for (final e in sources.entries) e.key: e.value.toJson()},
      'chunks': chunks,
    }),
  );

  const repeats = 3;
  final indexTimes = benchmark(
    chapters.keys,
    (name) {
      final chapter = chapters[name]!;
      final batch = <ChunkIndex>[];
      final watch = Stopwatch()..start();
      for (var i = 0; i < repeats; i++) {
        batch.add(ChunkIndex(chapter, maxCodePoints: chunkLimit));
      }
      watch.stop();
      if (batch.any((index) => index.chunks.length != chunks[name]!.length)) {
        throw StateError('Unstable chunk count for $name');
      }
      return watch.elapsedMicroseconds;
    },
    warmups: 3,
    rounds: 7,
    seed: 0,
    batch: repeats,
  );
  final books = {for (final name in cssCases.keys) name: cssBook(name)};
  final parseTimes = benchmark(
    books.keys,
    (name) {
      final bytes = books[name]!;
      final watch = Stopwatch()..start();
      final result = parseBook(bytes);
      watch.stop();
      checkCss(name, result);
      return watch.elapsedMicroseconds;
    },
    warmups: 1,
    rounds: 5,
    seed: 41,
  );

  final viewport = File('${out.path}/viewport.json');
  final probe = Process.runSync(
    flutter.path,
    [
      'test',
      '--no-pub',
      '--reporter',
      'expanded',
      'tool/reader_benchmark/viewport_test.dart',
    ],
    environment: {'SHIORI_VIEWPORT_REPORT': viewport.absolute.path},
  );
  if (probe.exitCode != 0) throw StateError('${probe.stdout}\n${probe.stderr}');
  final data = read(viewport);
  final report = {
    'revision': revision,
    'changes': changes,
    'environment': {
      'flutter': sdk['frameworkVersion'],
      'engine': sdk['engineRevision'],
      'dart': Platform.version,
      'os': Platform.operatingSystemVersion,
      'mode': 'Dart VM JIT',
      'viewport': data['settings'],
    },
    'samples': {
      'chunks': {
        'seed': textSeed,
        'codePoints': chapterLength,
        'limit': chunkLimit,
        'edgeLimit': edgeLimit,
        'cases': {
          for (final e in chunkCases.entries)
            e.key: [e.value.spans, e.value.paragraphs],
        },
      },
      'css': {
        'seed': cssSeed,
        'chapters': chapterCount,
        'paragraphs': paragraphCount,
        'length': paragraphLength,
        'rules': {
          for (final e in cssCases.entries)
            e.key: [e.value.prefix, e.value.count],
        },
      },
    },
    'timings': {'chunks': indexTimes, 'css': parseTimes},
    'cssDocumentQueries': books.map(
      (name, bytes) => MapEntry(name, cssDocumentQueries(bytes)),
    ),
  };
  File(
    '${out.path}/report.json',
  ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
  stdout.writeln(
    'Captured ${out.path} at $revision (${sources.length} chunk cases)',
  );
  stdout.writeln(data['work']);
}

Map<String, double> medians(Json report) {
  final result = <String, double>{};
  for (final group in (report['timings'] as Json).entries) {
    final batch = group.value['protocol']['batch'] as int;
    for (final sample in (group.value['rawUs'] as Json).entries) {
      final times = List<int>.from(sample.value)..sort();
      requireEqual(
        group.value['protocol']['rounds'],
        times.length,
        '${group.key}.${sample.key}.rounds',
      );
      result['${group.key}.${sample.key}'] =
          times[times.length ~/ 2] / (batch * 1000);
    }
  }
  return result;
}

void compare(Directory base, Directory candidate) {
  final a = read(File('${base.path}/report.json'));
  final b = read(File('${candidate.path}/report.json'));
  requireEqual(
    File('${base.path}/pubspec.lock').readAsStringSync(),
    File('${candidate.path}/pubspec.lock').readAsStringSync(),
    'pubspec.lock',
  );
  for (final key in ['environment', 'samples']) {
    requireEqual(a[key], b[key], key);
  }
  for (final group in ['chunks', 'css']) {
    requireEqual(
      a['timings'][group]['protocol'],
      b['timings'][group]['protocol'],
      '$group.protocol',
    );
  }
  requireEqual(
    read(File('${base.path}/chunks.json')),
    read(File('${candidate.path}/chunks.json')),
    'partition',
  );
  final first = read(File('${base.path}/viewport.json'));
  final second = read(File('${candidate.path}/viewport.json'));
  requireEqual(first['anchors'], second['anchors'], 'viewport.anchors');
  final before = medians(a), after = medians(b);
  requireEqual(
    before.keys.toList()..sort(),
    after.keys.toList()..sort(),
    'timing cases',
  );
  stdout.writeln(
    'Same sample settings, chunk boundaries, text and viewport anchors.',
  );
  for (final e in before.entries) {
    stdout.writeln(
      '${e.key}: ${e.value.toStringAsFixed(2)} -> ${after[e.key]!.toStringAsFixed(2)} ms',
    );
  }
  if ((a['cssDocumentQueries'], b['cssDocumentQueries']) case (
    final Json beforeCounts,
    final Json afterCounts,
  )) {
    for (final e in beforeCounts.entries) {
      stdout.writeln(
        'CSS DOM queries ${e.key}: ${e.value} -> ${afterCounts[e.key]}',
      );
    }
  }
  for (final e in (first['work'] as Json).entries) {
    stdout.writeln('${e.key}: ${e.value} -> ${second['work'][e.key]}');
  }
}

void main(List<String> args) {
  try {
    switch (args) {
      case ['capture', final name]:
        capture(output(name));
      case ['compare', final a, final b]:
        compare(output(a), output(b));
      default:
        stderr.writeln('Usage: capture NAME | compare BASE CANDIDATE');
        exitCode = 64;
    }
  } on StateError catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  }
}
