import 'package:characters/characters.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/reader/viewport/render_chunk.dart';

/// Store source-relative code points, not UTF-16 code units or page numbers.
/// Check the partition independently before accepting it as a reference.
List<Map<String, Object?>> snapshot(ChunkIndex index) {
  final rows = <Map<String, Object?>>[];
  for (final (number, block)
      in index.content.blocks.cast<ParagraphBlock>().indexed) {
    final points = block.text.runes.toList();
    final boundaries = <int>{0};
    var end = 0;
    for (final cluster in block.text.characters) {
      end += cluster.runes.length;
      boundaries.add(end);
    }
    var start = 0;
    while (start < points.length) {
      final unit = rows.length;
      final c = index.chunks[unit];
      if (c.blockIndex != number ||
          c.blockKey != block.blockKey ||
          c.total != points.length ||
          c.start != start ||
          c.end <= start ||
          !boundaries.contains(c.end) ||
          c.text != String.fromCharCodes(points, start, c.end)) {
        throw StateError('Invalid slice at paragraph $number, chunk $unit');
      }
      for (final offset in [start, c.end - 1]) {
        final position = index.position(unit, offset / c.total);
        final resolved = index.resolve(position);
        if (resolved.chunk != unit ||
            resolved.usedFallback ||
            position.blockIndex != number ||
            position.blockKey != block.blockKey ||
            resolved.fraction != offset / c.total) {
          throw StateError('Wrong anchor at paragraph $number, offset $offset');
        }
      }
      rows.add({
        'blockIndex': number,
        'blockKey': c.blockKey,
        'start': c.start,
        'end': c.end,
        'total': c.total,
        'text': c.text,
      });
      start = c.end;
    }
  }
  if (rows.length != index.chunks.length) throw StateError('Extra chunks');
  return rows;
}

/// Only for deterministic JSON data. Timing and layout-work counters are
/// reported separately; different revisions can have identical results.
void requireEqual(Object? before, Object? after, String path) {
  if (before is Map && after is Map) {
    for (final key in {...before.keys, ...after.keys}) {
      if (!before.containsKey(key) || !after.containsKey(key)) {
        throw StateError('$path.$key: missing field');
      }
      requireEqual(before[key], after[key], '$path.$key');
    }
  } else if (before is List && after is List) {
    requireEqual(before.length, after.length, '$path.length');
    for (var i = 0; i < before.length; i++) {
      requireEqual(before[i], after[i], '$path[$i]');
    }
  } else if (before != after) {
    if (before is String || after is String) {
      throw StateError('$path: value changed');
    }
    throw StateError('$path: $before -> $after');
  }
}
