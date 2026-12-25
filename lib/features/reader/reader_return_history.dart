import '../../domain/models/models.dart';

enum ReaderReturnKind { link, search, bookmark, directoryAuxiliary }

enum ReaderLocationIntent {
  link(ReaderReturnKind.link),
  search(ReaderReturnKind.search),
  bookmark(ReaderReturnKind.bookmark),
  directoryAuxiliary(ReaderReturnKind.directoryAuxiliary),
  sequential,
  explicit,
  returnLocation;

  const ReaderLocationIntent([this.lookup]);
  final ReaderReturnKind? lookup;
}

/// Only a newly pushed entry can be the boundary of an auxiliary route.
enum ReaderReturnChange { stale, unchanged, pushed, updated }

/// Layout-free semantic position; scope identifies an ephemeral Reader surface.
class ReaderReturnPoint {
  const ReaderReturnPoint(this.chapter, this.position, {required this.scope});
  final ChapterKey chapter;
  final ReaderPosition position;
  final Object scope;
  bool sameLocation(ReaderReturnPoint other) =>
      chapter == other.chapter && position == other.position;
}

final class ReaderReturnEntry {
  ReaderReturnEntry(this.kind, this.origin, {this.directoryScope});
  final ReaderReturnKind kind;
  final ReaderReturnPoint origin;
  final Object? directoryScope;
}

/// One book session's confirmed history. Tickets reject late navigation commits.
final class ReaderReturnHistory {
  final _entries = <ReaderReturnEntry>[];
  int _version = 0;
  int get version => _version;
  ReaderReturnEntry? get top => _entries.lastOrNull;
  List<ReaderReturnEntry> get entries => List.unmodifiable(_entries);

  bool hasDirectoryScope(Object scope) =>
      _entries.any((entry) => identical(entry.directoryScope, scope));

  bool accepts(int ticket, [ReaderReturnEntry? returning]) =>
      ticket == _version && (returning == null || identical(top, returning));

  /// Record a confirmed navigation. Successful positioning and a history
  /// change are distinct: searches can hit the current point, and an explicit
  /// return can consume the top even after reading back to its origin.
  ReaderReturnChange commit(
    ReaderLocationIntent intent,
    ReaderReturnPoint? origin,
    ReaderReturnPoint? destination, {
    required int ticket,
    ReaderReturnEntry? returning,
  }) {
    if (!accepts(ticket, returning)) return ReaderReturnChange.stale;
    if (origin == null || destination == null) {
      return ReaderReturnChange.unchanged;
    }
    if (intent.lookup case final kind?) {
      final previous = top;
      if (!forward(kind, origin, destination, ticket)) {
        return ReaderReturnChange.unchanged;
      }
      return identical(previous, top)
          ? ReaderReturnChange.updated
          : ReaderReturnChange.pushed;
    }
    if (intent == ReaderLocationIntent.returnLocation) {
      if (returning == null || !consume(returning, ticket)) {
        return ReaderReturnChange.stale;
      }
    } else if (intent == ReaderLocationIntent.explicit) {
      explicit(origin, destination, ticket);
    }
    return ticket == _version
        ? ReaderReturnChange.unchanged
        : ReaderReturnChange.updated;
  }

  bool forward(
    ReaderReturnKind kind,
    ReaderReturnPoint origin,
    ReaderReturnPoint destination,
    int ticket,
  ) {
    if (ticket != _version || origin.sameLocation(destination)) return false;
    if ((kind == ReaderReturnKind.search ||
            kind == ReaderReturnKind.bookmark) &&
        top?.kind == kind) {
      _version++;
      return true;
    }
    _entries.add(
      ReaderReturnEntry(
        kind,
        origin,
        directoryScope: kind == ReaderReturnKind.directoryAuxiliary
            ? destination.scope
            : null,
      ),
    );
    // Opening a directory document must not evict a previous lookup.
    final lookups = _entries.where((entry) => entry.directoryScope == null);
    if (lookups.length > 8) {
      _entries.removeRange(0, _entries.indexOf(lookups.first) + 1);
    }
    _version++;
    return true;
  }

  bool consume(ReaderReturnEntry entry, int ticket) {
    if (!accepts(ticket, entry)) return false;
    _entries.removeLast();
    _version++;
    return true;
  }

  void explicit(
    ReaderReturnPoint origin,
    ReaderReturnPoint destination,
    int ticket,
  ) {
    if (ticket == _version && !origin.sameLocation(destination)) clear();
  }

  void invalidateTickets() => _version++;

  void clear() {
    _entries.clear();
    _version++;
  }

  /// System-closing a document discards only its internal/consumed route layers.
  void closeScope(
    Object scope,
    ReaderReturnPoint? parent,
    ReaderReturnEntry? boundary,
  ) {
    final count = _entries.length;
    _entries.removeWhere(
      (e) =>
          identical(e.origin.scope, scope) ||
          identical(e.directoryScope, scope),
    );
    if (boundary != null &&
        identical(top, boundary) &&
        parent != null &&
        top?.origin.sameLocation(parent) == true &&
        identical(top!.origin.scope, parent.scope)) {
      _entries.removeLast();
    }
    if (_entries.length != count) _version++;
  }
}
