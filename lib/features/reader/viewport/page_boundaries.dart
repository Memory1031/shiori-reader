import 'dart:typed_data';

import 'page_layout.dart';

/// Only cursors, never the old layout, its callbacks or rendered fragments.
/// Each end is also the next start; the first page always starts at zero.
final class ForwardPageChain {
  ForwardPageChain._(this._ends, this._visibleStart, this._columnBreak);
  final Uint32List _ends;
  final PageCursor _visibleStart;
  final int? _columnBreak;

  PageCursor _start(int index) => index == 0
      ? const PageCursor(0, 0)
      : PageCursor(_ends[2 * index - 2], _ends[2 * index - 1]);
}

/// Layout-scoped cursor bookkeeping, independent of the bounded rendered-page
/// cache. Unknown predecessors may be found backwards, but known pages retain
/// the direction and exact anchor that originally produced their boundaries.
class PageBoundaries {
  PageBoundaries(this.layout);
  final PageLayout layout;
  final _starts = <(int, int), _Boundary>{};
  final _ends = <(int, int), _Boundary>{};

  /// Never truncate the prefix: a cold reverse spread would synchronously
  /// replay it to recover column parity.
  ForwardPageChain? snapshotEnd(ReaderPage displayed) {
    if (_starts.isEmpty || _starts.length > 2048) return null;
    if (displayed.end.unit != layout.index.chunks.length) return null;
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
    if (cursor.unit != layout.index.chunks.length || cursor.offset != 0) {
      return null;
    }
    final chain = ForwardPageChain._(
      ends,
      displayed.visibleStart,
      displayed.columnBreak,
    );
    return compare(chain._start(_starts.length - 1), displayed.start) == 0
        ? chain
        : null;
  }

  /// The viewport has matched the content and geometry. Validate the final
  /// group against the new layout before installing either lookup table.
  ReaderPage? restoreEnd(ForwardPageChain chain) {
    final count = chain._ends.length ~/ 2;
    final end = chain._start(count);
    if (end.unit != layout.index.chunks.length) return null;
    final last = chain._start(count - 1);
    final page = layout.forward(last);
    if (page == null ||
        compare(page.start, last) != 0 ||
        compare(page.end, end) != 0 ||
        compare(page.visibleStart, chain._visibleStart) != 0 ||
        page.columnBreak != chain._columnBreak) {
      return null;
    }
    var start = chain._start(0);
    for (var i = 1; i <= count; i++) {
      final next = chain._start(i);
      _record(_Boundary(start, next, true));
      start = next;
    }
    return page;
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
