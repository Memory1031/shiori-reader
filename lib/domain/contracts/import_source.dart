import 'dart:async';

/// An explicit delivery during this launch, not a property of the book.
/// Untagged receipts are recovered silently, never treated as an open request.
enum ImportDelivery { open, share, desktop, shareExtension }

/// Staged OS input. IDs are opaque; paths and temporary URI grants stay in data.
final class ImportCandidate {
  const ImportCandidate({
    required this.id,
    required this.name,
    required this.size,
    this.error,
    this.delivery,
  });
  final String id;
  final String name;
  final int size;
  final ImportProblem? error;
  final ImportDelivery? delivery;
}

enum ImportProblem {
  unreadable,
  tooLarge,
  batchLimit,
  inboxFull,
  publicationUncertain,
  unsupported,
  multiple,
  busy,
  invalidContent,
  parserUnavailable,
  encoding,
  drm,
  fixedLayout,
  parseLimit,
  parseStructureLimit,
  parseTimeout,
  storage,
  cancelled,
}

final class ImportSourceException implements Exception {
  const ImportSourceException(this.problem);
  final ImportProblem problem;
}

/// Only populated on a successful mobile receive that skipped pending copies.
typedef ImportDuplicates = ({int added, int skipped});

final class ImportSourceEvent {
  const ImportSourceEvent({
    this.copiedBytes,
    this.problem,
    this.completed = false,
    this.duplicates,
  });
  final ImportProblem? problem;
  final bool completed;
  final ImportDuplicates? duplicates;
  final int? copiedBytes;
}

/// Staged copies are durable before pending() exposes them. pending returns
/// the ordered receipts still awaiting confirmation; a single staged file is a
/// batch of one. acknowledge is idempotent and must only remove the named
/// receipt, never a newer arrival or another pending receipt.
abstract interface class ImportSource {
  Stream<ImportSourceEvent> get changes;
  Future<void> pick();
  Future<List<ImportCandidate>> pending();
  Stream<List<int>> read(ImportCandidate candidate);
  Future<void> acknowledge(String id);
  Future<void> cancelCopy();
  Future<void> close();
}
