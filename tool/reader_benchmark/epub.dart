// Run from the project root with the pinned Dart SDK:
// dart --packages=.dart_tool/package_config.json tool/reader_benchmark/epub.dart capture before
// After a parser change: ... epub.dart compare before after
// Use the original run's books/ directory as --input-dir for both audit scans.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:shiori/domain/contracts/local_book_decoder.dart';

import '../epub_audit/replay.dart';
import 'epub_samples.dart';
import 'main.dart' show git, output, read;
import 'snapshot.dart';

Future<Map<String, dynamic>> epubModel(Uint8List bytes) async {
  try {
    final result = await produce(bytes);
    // Keep producer provenance outside the equality check: the very purpose
    // of this comparison is to run different parsers on identical archives.
    return result.modelJson()
      ..remove('producer')
      ..['mediaSizes'] = {
        for (final e in result.parsed.media.entries) e.key: e.value.length,
      };
  } on LocalParseException catch (e) {
    return {'rejected': e.problem.name};
  }
}

Future<Map<String, dynamic>> captureModels(
  Directory out,
  Directory books,
) async {
  final models = <String, dynamic>{};
  final files =
      books
          .listSync(followLinks: false)
          .whereType<File>()
          .where((f) => f.path.endsWith('.epub'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  if (files.isEmpty) throw StateError('No EPUB fixtures');
  for (final file in files) {
    final name = file.uri.pathSegments.last;
    models[name] = await epubModel(await file.readAsBytes());
    stdout.writeln('$name: ${models[name]['rejected'] ?? 'parsed'}');
  }
  File('${out.path}/models.json').writeAsStringSync(jsonEncode(models));
  File('${out.path}/run.json').writeAsStringSync(
    jsonEncode({
      'revision': git(['rev-parse', 'HEAD']),
      'changes': git([
        'status',
        '--porcelain',
        '--',
        'lib',
        'tool/reader_benchmark',
        'tool/epub_audit',
      ]),
      'producer': await producerIdentity(),
      'source': books.path,
    }),
  );
  return models;
}

Future<void> main(List<String> args) async {
  Directory fresh(String name) {
    final out = output(name);
    if (out.existsSync()) throw StateError('Will not overwrite ${out.path}');
    return out..createSync(recursive: true);
  }

  switch (args) {
    case ['capture', final name]:
      final out = fresh(name);
      final books = Directory('${out.path}/books')..createSync();
      for (final entry in epubSamples().entries) {
        File('${books.path}/${entry.key}.epub').writeAsBytesSync(entry.value);
      }
      await captureModels(out, books);
    case ['compare', final source, final name]:
      final base = output(source);
      final before = read(File('${base.path}/models.json'));
      final after = await captureModels(
        fresh(name),
        Directory('${base.path}/books'),
      );
      requireEqual(before, after, 'epub');
      stdout.writeln(
        'All ${before.length} EPUB models and rejection outcomes match.',
      );
    default:
      stderr.writeln('Usage: epub.dart capture BASE | compare BASE NEW_RUN');
      exitCode = 64;
  }
}
