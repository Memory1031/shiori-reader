import '../models/models.dart';
import 'result.dart';

enum PrefetchMode { automatic, manual, disabled }

enum PrefetchPhase { idle, waiting, running, paused, budget, partial, complete }

class PrefetchState {
  const PrefetchState({
    this.phase = PrefetchPhase.idle,
    this.mode = PrefetchMode.automatic,
    this.successor,
    this.noticePending = false,
    this.target,
    this.currentEnabled = true,
    this.nextEnabled = true,
    this.failures = 0,
  });
  final PrefetchPhase phase;
  final PrefetchMode mode;

  /// The reader's forward destination, independent of a manual override.
  final ChapterKey? successor;
  final ChapterKey? target;
  final bool noticePending;
  final bool currentEnabled, nextEnabled;
  final int failures;
}

abstract interface class ReadingPrefetch {
  PrefetchState get state;
  Stream<PrefetchState> get changes;

  /// Only the reader decides adjacency and when a confirmed page is stable.
  Future<void> enter(
    ChapterContent content,
    Catalog? catalog, {
    ChapterKey? successor,
    bool autoReady = false,
  });
  void position(int blockIndex);

  /// A null choice suppresses prefetch for this article only.
  Future<Result<void>> select(ChapterKey? target);
  Future<Result<void>> useAutomatic();
  Future<void> acknowledgeNotice();
  Future<Result<void>> configure({required bool current, required bool next});
  void pause();
  void resume();
  void leave();
  void active(bool value);
}
