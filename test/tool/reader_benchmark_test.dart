import 'package:shiori/features/reader/viewport/render_chunk.dart';
import 'package:test/test.dart';

import '../../tool/reader_benchmark/samples.dart';
import '../../tool/reader_benchmark/snapshot.dart';

void main() {
  test('edge fixtures actually exercise the intended split decisions', () {
    final ends = {
      for (final e in edgeCases().entries)
        e.key: snapshot(ChunkIndex(e.value, maxCodePoints: 16)).first['end'],
    };
    expect(ends, {
      'combining': 15,
      'emoji': 15,
      'ruby': 17,
      'stack': 20,
      'superscript': 18,
      'cross-style': 16,
      'txt': 17,
      'label': 19,
      'table': 18,
    });
  });

  test('comparison rejects a one-point move even when all text survives', () {
    final chapter = edgeCases()['cross-style']!;
    final a = snapshot(ChunkIndex(chapter, maxCodePoints: 16));
    final b = snapshot(ChunkIndex(chapter, maxCodePoints: 17));
    String join(List<Map<String, Object?>> rows) =>
        rows.map((c) => c['text']).join();
    expect(join(a), join(b));
    expect(a.length, b.length);
    expect(
      () => requireEqual(a, b, 'chunks'),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'difference',
          'chunks[0].end: 16 -> 17',
        ),
      ),
    );
  });
}
