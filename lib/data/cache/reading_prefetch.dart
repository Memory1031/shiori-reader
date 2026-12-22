import 'dart:async';
import 'package:drift/drift.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../local/database/user_database.dart';
import '../network/background_work.dart';
import 'cache_policy.dart';

/// One active article and at most one successor. Only a confirmed reader
/// supplies an automatic destination; downloaded content never advances it.
class LocalReadingPrefetch implements ReadingPrefetch {
  LocalReadingPrefetch({
    required this.users,
    required this.novels,
    required this.images,
    required this.coordinator,
    BackgroundBudget? backgroundBudget,
  }) : budget =
           backgroundBudget ??
           BackgroundBudget(
             maxBytes: coordinator.policy.backgroundBytes,
             maxAttempts: coordinator.policy.backgroundAttempts,
           ) {
    _clears = coordinator.clears.listen((_) => pause());
    _removals = users.removedBooks.listen((key) {
      final current = _content?.key.novelKey;
      final entering = _enteringBook;
      if ((current?.sourceId.value == key.$1 && current?.novelId == key.$2) ||
          (entering?.sourceId.value == key.$1 && entering?.novelId == key.$2)) {
        leave();
      }
    });
  }
  final UserDatabase users;
  final NovelRepository novels;
  final ImageRepository images;
  final CacheCoordinator coordinator;
  final BackgroundBudget budget;
  final _events = StreamController<PrefetchState>.broadcast();
  late final StreamSubscription<void> _clears;
  late final StreamSubscription<(String, String)> _removals;
  PrefetchState _state = const PrefetchState();
  @override
  PrefetchState get state => _state;
  @override
  Stream<PrefetchState> get changes => _events.stream;
  ChapterContent? _content, _next;
  Catalog? _catalog;
  ChapterKey? _successor, _manual;
  PrefetchMode _mode = PrefetchMode.automatic;
  bool _autoReady = false, _noticePending = false, _textFailed = false;
  ChapterKey? get _target => switch (_mode) {
    PrefetchMode.automatic => _successor,
    PrefetchMode.manual => _manual,
    PrefetchMode.disabled => null,
  };
  bool get _waiting =>
      _nextEnabled &&
      _mode == PrefetchMode.automatic &&
      _successor != null &&
      !_autoReady;

  void _retireTarget() {
    _cancel?.cancel();
    _next = null;
    _textFailed = false;
  }

  int _epoch = 0, _block = 0, _failures = 0;
  // Request order is separate so repeated chapter notifications keep work alive.
  int _enterEpoch = 0;
  NovelKey? _enteringBook;
  int? _bookEpoch;
  Future<bool> _bookCurrent() async {
    final key = _content?.key.novelKey;
    return key != null &&
        _bookEpoch ==
            await users.removalGeneration(key.sourceId.value, key.novelId);
  }

  bool _currentEnabled = true,
      _nextEnabled = true,
      _paused = false,
      _active = true,
      _closed = false,
      _loading = false;
  final _attempted = <MediaRef>{};
  final _near = <MediaRef, MediaLease>{};
  CancellationSource? _cancel;
  Future<void>? _running;
  void _emit(PrefetchPhase phase) {
    if (_closed) return;
    _state = PrefetchState(
      phase: phase,
      mode: _mode,
      successor: _successor,
      noticePending: _noticePending,
      target: _target,
      currentEnabled: _currentEnabled,
      nextEnabled: _nextEnabled,
      failures: _failures,
    );
    _events.add(_state);
  }

  List<Variable> _identity(ChapterKey key) => [
    Variable(key.novelKey.sourceId.value),
    Variable(key.novelKey.novelId),
    Variable(key.chapterId),
  ];
  bool _valid(ChapterKey key) =>
      key != _content?.key &&
      key.novelKey == _content?.key.novelKey &&
      (_catalog?.flatChapters.any((c) => c.key == key) ?? false);

  @override
  Future<void> enter(
    ChapterContent content,
    Catalog? catalog, {
    ChapterKey? successor,
    bool autoReady = false,
  }) async {
    if (_closed) return;
    if (_content?.key != content.key ||
        _content?.contentRevision != content.contentRevision) {
      _cancel?.cancel();
      _block = 0;
      _releaseFar(all: true);
    }
    final requestEpoch = ++_enterEpoch;
    _enteringBook = content.key.novelKey;
    final int bookGeneration;
    try {
      bookGeneration = await users.removalGeneration(
        content.key.novelKey.sourceId.value,
        content.key.novelKey.novelId,
      );
    } catch (_) {
      if (!_closed && requestEpoch == _enterEpoch) {
        _enteringBook = null;
        _failures++;
        _emit(PrefetchPhase.partial);
      }
      return;
    }
    if (_closed || requestEpoch != _enterEpoch) return;
    _enteringBook = null;
    final same =
        _bookEpoch == bookGeneration &&
        _content?.key == content.key &&
        _content?.contentRevision == content.contentRevision;
    final oldTarget = _target;
    _catalog = catalog;
    _content = content;
    _successor = successor != null && _valid(successor) ? successor : null;
    _autoReady = autoReady;
    if (same) {
      if (_manual != null && catalog != null && !_valid(_manual!)) {
        await useAutomatic();
        return;
      }
      if (_target != oldTarget) _retireTarget();
      _start();
      return;
    }
    _retireTarget();
    final epoch = ++_epoch;
    _bookEpoch = bookGeneration;
    _mode = PrefetchMode.automatic;
    _manual = null;
    _loading = true;
    try {
      final settings = await users
          .customSelect('SELECT * FROM prefetch_settings WHERE id=1')
          .getSingleOrNull();
      final choice = await users
          .customSelect(
            'SELECT target_id FROM prefetch_choices WHERE source_id=? AND novel_id=? AND chapter_id=?',
            variables: _identity(content.key),
          )
          .getSingleOrNull();
      if (_closed || epoch != _epoch) return;
      final bookCurrent = await _bookCurrent();
      if (_closed || epoch != _epoch) return;
      if (!bookCurrent) {
        leave();
        return;
      }
      _currentEnabled = settings?.read<int>('current_enabled') != 0;
      _nextEnabled = settings?.read<int>('next_enabled') != 0;
      _noticePending = settings?.read<int>('auto_notice_pending') == 1;
      if (choice != null) {
        final id = choice.readNullable<String>('target_id');
        if (id == null) {
          _mode = PrefetchMode.disabled;
        } else {
          final key = ChapterKey(novelKey: content.key.novelKey, chapterId: id);
          if (_catalog == null || _valid(key)) {
            _mode = PrefetchMode.manual;
            _manual = key;
          } else {
            await useAutomatic();
          }
        }
      }
    } catch (_) {
      if (!_closed && epoch == _epoch) {
        // Never start automatic traffic with unread preferences.
        _currentEnabled = _nextEnabled = false;
        _failures++;
      }
    } finally {
      if (epoch == _epoch) {
        _loading = false;
        _start();
      }
    }
  }

  @override
  void position(int blockIndex) {
    _block = blockIndex;
    _releaseFar();
  }

  Set<MediaRef> _nearby() =>
      _content == null ? {} : _ordered(_content!, _block).nearby.toSet();
  void _releaseFar({bool all = false}) {
    final keep = all ? <MediaRef>{} : _nearby();
    for (final key in _near.keys.toList()) {
      if (!keep.contains(key)) unawaited(_near.remove(key)!.close());
    }
  }

  @override
  Future<Result<void>> select(ChapterKey? target) => _choose(
    target == null ? PrefetchMode.disabled : PrefetchMode.manual,
    target,
  );

  @override
  Future<Result<void>> useAutomatic() => _choose(PrefetchMode.automatic, null);

  Future<Result<void>> _choose(PrefetchMode mode, ChapterKey? target) async {
    final content = _content;
    if (content == null || target != null && !_valid(target)) {
      return Failure(
        AppFailure(
          kind: FailureKind.unsupported,
          operation: Operation.libraryWrite,
        ),
      );
    }
    final epoch = _epoch;
    try {
      await users.transaction(() async {
        if (_closed || epoch != _epoch || !(await _bookCurrent())) {
          throw StateError('Retired prefetch');
        }
        final identity = [
          Variable(content.key.novelKey.sourceId.value),
          Variable(content.key.novelKey.novelId),
        ];
        if (mode == PrefetchMode.automatic) {
          await users.customUpdate(
            'DELETE FROM prefetch_choices WHERE source_id=? AND novel_id=? AND chapter_id=?',
            variables: _identity(content.key),
            updates: {users.prefetchChoices},
          );
        } else {
          await users.customUpdate(
            'INSERT INTO prefetch_choices(source_id,novel_id,chapter_id,target_id) '
            'SELECT ?,?,?,? WHERE EXISTS(SELECT 1 FROM bookshelf WHERE source_id=? AND novel_id=?) '
            'OR EXISTS(SELECT 1 FROM reading_progress WHERE source_id=? AND novel_id=?) '
            'ON CONFLICT(source_id,novel_id,chapter_id) DO UPDATE SET target_id=excluded.target_id',
            variables: [
              ..._identity(content.key),
              Variable<String>(target?.chapterId),
              ...identity,
              ...identity,
            ],
            updates: {users.prefetchChoices},
          );
        }
        if (!(await _bookCurrent()) || epoch != _epoch || _closed) {
          throw StateError('Retired prefetch');
        }
      });
      if (epoch == _epoch && !_closed) {
        final previous = _target;
        _mode = mode;
        _manual = target;
        if (_target != previous) {
          _retireTarget();
        } else if (mode == PrefetchMode.automatic) {
          // Stop a manual image tail without re-fetching the same text.
          _cancel?.cancel();
        }
        _start();
        if (_running != null) _emit(_state.phase);
      }
      return const Success(null);
    } catch (_) {
      return Failure(
        AppFailure(
          kind: FailureKind.database,
          operation: Operation.libraryWrite,
        ),
      );
    }
  }

  @override
  Future<void> acknowledgeNotice() async {
    if (!_noticePending || _closed) return;
    _noticePending = false;
    _emit(_state.phase);
    try {
      await users.customStatement(
        'UPDATE prefetch_settings SET auto_notice_pending=0 WHERE id=1',
      );
    } catch (_) {
      // A failed acknowledgement can show the notice on the next launch.
    }
  }

  @override
  Future<Result<void>> configure({
    required bool current,
    required bool next,
  }) async {
    try {
      await users.customStatement(
        'INSERT INTO prefetch_settings(id,current_enabled,next_enabled) VALUES(1,?,?) ON CONFLICT(id) DO UPDATE SET current_enabled=excluded.current_enabled,next_enabled=excluded.next_enabled',
        [current ? 1 : 0, next ? 1 : 0],
      );
      _currentEnabled = current;
      _nextEnabled = next;
      _cancel?.cancel();
      _start();
      return const Success(null);
    } catch (_) {
      return Failure(
        AppFailure(
          kind: FailureKind.database,
          operation: Operation.libraryWrite,
        ),
      );
    }
  }

  @override
  void pause() {
    _paused = true;
    _cancel?.cancel();
    _releaseFar(all: true);
    _emit(PrefetchPhase.paused);
  }

  @override
  void resume() {
    budget.reset();
    _attempted.clear();
    _textFailed = false;
    _failures = 0;
    _paused = false;
    _start();
  }

  @override
  void active(bool value) {
    _active = value;
    if (!value) {
      _cancel?.cancel();
      _releaseFar(all: true);
      _emit(PrefetchPhase.paused);
    } else {
      _start();
    }
  }

  @override
  void leave() {
    _enterEpoch++;
    _enteringBook = null;
    _epoch++;
    _content = null;
    _retireTarget();
    _manual = _successor = null;
    _mode = PrefetchMode.automatic;
    _releaseFar(all: true);
    _emit(PrefetchPhase.idle);
  }

  void _start() {
    if (_closed || _loading || _enteringBook != null || _content == null) {
      return;
    }
    if (_paused || !_active) {
      _emit(PrefetchPhase.paused);
      return;
    }
    if (_running != null) return;
    final cancel = _cancel = CancellationSource();
    final epoch = _epoch;
    final release = coordinator.pin(_content!.key.novelKey);
    _running = _run(cancel, epoch).whenComplete(() {
      release();
      _running = null;
      if (cancel.token.isCancelled && !_closed && !_paused && _active) _start();
    });
  }

  ({Iterable<MediaRef> nearby, Iterable<MediaRef> rest}) _ordered(
    ChapterContent content,
    int block,
  ) {
    final before = <MediaRef>[], after = <MediaRef>[];
    for (var i = 0; i < content.blocks.length; i++) {
      final item = content.blocks[i];
      (i < block ? before : after).addAll(item.mediaRefs);
    }
    return (
      nearby: after.take(4).followedBy(before.reversed.take(1)),
      rest: after.skip(4).followedBy(before.reversed.skip(1)),
    );
  }

  bool _stopFailure(AppFailure failure) => {
    FailureKind.rateLimited,
    FailureKind.accessRestricted,
    FailureKind.session,
  }.contains(failure.kind);
  Future<void> _run(CancellationSource cancel, int epoch) async {
    try {
      _emit(PrefetchPhase.running);
      while (!cancel.token.isCancelled && epoch == _epoch && !_closed) {
        if (budget.exhausted || _attempted.length >= 4096) {
          _emit(PrefetchPhase.budget);
          return;
        }
        final refs = _currentEnabled ? _ordered(_content!, _block) : null;
        MediaRef? pending(Iterable<MediaRef> items) =>
            items.where((r) => !_attempted.contains(r)).firstOrNull;
        // Prioritize nearby illustrations, then the text a forward turn needs.
        MediaRef? ref = refs == null ? null : pending(refs.nearby);
        final target = _nextEnabled && !_waiting ? _target : null;
        if (ref == null &&
            target != null &&
            _next == null &&
            !_textFailed &&
            _valid(target)) {
          final result = await BackgroundWork(budget).run(
            () => novels.loadChapter(
              target,
              mode: ReadMode.cacheFirst,
              cancellation: cancel.token,
            ),
          );
          if (cancel.token.isCancelled || epoch != _epoch) return;
          if (result case Success(:final value)) {
            _next = value.value;
          } else if (result case Failure(:final failure)) {
            _textFailed = true;
            _failures++;
            if (_stopFailure(failure)) {
              pause();
              return;
            }
          }
          continue;
        }
        if (refs != null) ref ??= pending(refs.rest);
        if (ref == null && target != null && _next?.key == target) {
          final illustrations = _next!.blocks.expand(
            (block) => block.mediaRefs,
          );
          ref = pending(
            _mode == PrefetchMode.automatic
                ? illustrations.take(4)
                : illustrations,
          );
        }
        if (ref == null) {
          _emit(
            _waiting
                ? PrefetchPhase.waiting
                : _failures > 0
                ? PrefetchPhase.partial
                : PrefetchPhase.complete,
          );
          return;
        }
        final result = await BackgroundWork(budget).run(
          () => images.load(
            ref!,
            mode: ReadMode.cacheFirst,
            cancellation: cancel.token,
          ),
        );
        if (cancel.token.isCancelled || epoch != _epoch) {
          if (result case Success(:final value)) await value.value.close();
          return;
        }
        _attempted.add(ref);
        if (result case Success(:final value)) {
          if (value.value.persistence != MediaPersistence.persistedLocal) {
            _failures++;
            await value.value.close();
            pause();
            return;
          }
          if (_nearby().contains(ref)) {
            await _near.remove(ref)?.close();
            _near[ref] = value.value;
          } else {
            await value.value.close();
          }
        } else if (result case Failure(:final failure)) {
          if (cancel.token.isCancelled) return;
          _failures++;
          if (_stopFailure(failure)) {
            pause();
            return;
          }
        }
      }
    } catch (_) {
      if (cancel.token.isCancelled || epoch != _epoch) return;
      _failures++;
      _emit(PrefetchPhase.partial);
    }
  }

  Future<void> close() async {
    _closed = true;
    _enterEpoch++;
    _enteringBook = null;
    _cancel?.cancel();
    await _running;
    _releaseFar(all: true);
    await _clears.cancel();
    await _removals.cancel();
    await _events.close();
  }
}
