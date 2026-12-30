import 'dart:typed_data';

import 'page_layout.dart';

/// Only cursors, never the old layout, its callbacks or rendered fragments.
/// Each end is also the next start; the first page always starts at zero.
final class ForwardPagePrefix {
  ForwardPagePrefix._(this._ends);
  static const _limit = 2048;
  final Uint32List _ends;
  int get _count => _ends.length ~/ 2;

  bool fitsAlongside(ForwardPagePrefix other) =>
      _count + other._count <= _limit;

  PageCursor _start(int index) => index == 0
      ? const PageCursor(0, 0)
      : PageCursor(_ends[2 * index - 2], _ends[2 * index - 1]);
}

/// Cross-chapter handoff additionally requires a verified final spread.
final class ForwardPageChain {
  ForwardPageChain._(this._prefix, this._visibleStart, this._columnBreak);
  final ForwardPagePrefix _prefix;
  final PageCursor _visibleStart;
  final int? _columnBreak;
}

/// Layout-scoped cursor bookkeeping, independent of the bounded rendered-page
/// cache. Unknown predecessors may be found backwards, but known pages retain
/// the direction and exact anchor that originally produced their boundaries.
class PageBoundaries {
  PageBoundaries(this.layout, {ForwardPagePrefix? prefix}) {
    if (prefix != null) _install(prefix);
  }
  final PageLayout layout;
  final _starts = <(int, int), _Boundary>{};
  final _ends = <(int, int), _Boundary>{};

  /// Only a continuous forward chain preserves the pairing of columns.
  ForwardPagePrefix? snapshotPrefix() {
    if (_starts.isEmpty || _starts.length > ForwardPagePrefix._limit) {
      return null;
    }
    final ends = Uint32List(_starts.length * 2);
    var cursor = const PageCursor(0, 0);
    for (var i = 0; i < ends.length; i += 2) {
      final edge = _starts[(cursor.unit, cursor.offset)];
      if (edge == null || !edge.forward || compare(edge.end, cursor) <= 0) {
        return null;
      }
      cursor = edge.end;
      ends[i] = cursor.unit;
      ends[i + 1] = cursor.offset;
    }
    return ForwardPagePrefix._(ends);
  }

  ForwardPageChain? snapshotEnd(ReaderPage displayed) {
    if (displayed.end.unit != layout.index.chunks.length) return null;
    final prefix = snapshotPrefix();
    if (prefix == null) return null;
    final end = prefix._start(prefix._count);
    if (end.unit != layout.index.chunks.length ||
        end.offset != 0 ||
        compare(prefix._start(prefix._count - 1), displayed.start) != 0) {
      return null;
    }
    return ForwardPageChain._(
      prefix,
      displayed.visibleStart,
      displayed.columnBreak,
    );
  }

  /// The viewport has matched the content and geometry. Validate the final
  /// group against the new layout before installing either lookup table.
  ReaderPage? restoreEnd(ForwardPageChain chain) {
    final prefix = chain._prefix;
    final end = prefix._start(prefix._count);
    if (end.unit != layout.index.chunks.length) return null;
    final last = prefix._start(prefix._count - 1);
    final page = layout.forward(last);
    if (page == null ||
        compare(page.start, last) != 0 ||
        compare(page.end, end) != 0 ||
        compare(page.visibleStart, chain._visibleStart) != 0 ||
        page.columnBreak != chain._columnBreak) {
      return null;
    }
    _install(prefix);
    return page;
  }

  void _install(ForwardPagePrefix prefix) {
    var start = prefix._start(0);
    for (var i = 1; i <= prefix._count; i++) {
      final next = prefix._start(i);
      _record(_Boundary(start, next, true));
      start = next;
    }
  }

  static int compare(PageCursor a, PageCursor b) => a.unit == b.unit
      ? a.offset.compareTo(b.offset)
      : a.unit.compareTo(b.unit);

  /// Reuse a known forward anchor, never invent a page at the target character.
  PageCursor seekStart(PageCursor target) {
    var best = const PageCursor(0, 0);
    for (final boundary in _starts.values) {
      if (boundary.forward &&
          compare(boundary.start, target) <= 0 &&
          compare(boundary.start, best) > 0) {
        best = boundary.start;
      }
    }
    return best;
  }

  ReaderPage? forward(PageCursor start) {
    final known = _starts[(start.unit, start.offset)];
    if (known != null) return _rebuild(known);
    return _remember(layout.forward(start), true);
  }

  ReaderPage? backward(PageCursor end) {
    final known = _ends[(end.unit, end.offset)];
    if (known != null) return _rebuild(known);
    return _remember(layout.backward(end), false);
  }

  ReaderPage? _rebuild(_Boundary boundary) => boundary.forward
      ? layout.forward(boundary.start)
      : layout.backward(boundary.end);

  ReaderPage? _remember(ReaderPage? page, bool forward) {
    if (page == null) return null;
    _record(_Boundary(page.start, page.end, forward));
    return page;
  }

  void _record(_Boundary boundary) {
    _starts[(boundary.start.unit, boundary.start.offset)] = boundary;
    _ends[(boundary.end.unit, boundary.end.offset)] = boundary;
  }
}

class _Boundary {
  const _Boundary(this.start, this.end, this.forward);
  final PageCursor start, end;
  final bool forward;
}
