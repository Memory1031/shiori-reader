import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../domain/contracts/import_source.dart';
import '../../domain/contracts/local_book_decoder.dart';
import '../../domain/contracts/contracts.dart';

/// Batch-level phase driving the overlay; per-file state lives in [items].
enum ImportPhase { idle, receiving, ready, importing, succeeded, failed }

/// Phase of one staged file inside the import batch.
enum ImportItemPhase { ready, importing, succeeded, failed }

/// Presentation only; completed input still needs parsing and publication.
enum ImportWorkStage { reading, processing }

/// One durable receipt and its progress. Ids stay opaque and stable across
/// app restarts; a failed item keeps its receipt for a later retry.
class ImportItemState {
  ImportItemState({
    required this.candidate,
    this.phase = ImportItemPhase.ready,
    this.problem,
  });
  ImportCandidate candidate;
  ImportItemPhase phase;
  ImportProblem? problem;
  LocalBookRecord? result;
  LocalBookImportDisposition? disposition;
}

enum _BatchResult { done, fatal, cancelled }

/// Owns the whole pending batch. Items are imported strictly serially; a
/// per-file failure marks only that item while storage / parserUnavailable
/// stop the run. Cancel keeps committed successes and pending receipts.
class ImportController extends ChangeNotifier {
  ImportController({
    required this.source,
    required this.store,
    Map<LocalBookFormat, LocalBookParser> parsers = const {},
    this.decoder,
    Map<LocalBookFormat, int> inputLimits = const {},
    this.addToShelf = false,
  }) : parsers = Map.unmodifiable(parsers),
       inputLimits = Map.unmodifiable(inputLimits);
  static const maxBytes = 128 * 1024 * 1024;
  final ImportSource source;
  final LocalBookStore store;
  final Map<LocalBookFormat, LocalBookParser> parsers;
  final LocalBookDecoder? decoder;
  final Map<LocalBookFormat, int> inputLimits;
  final bool addToShelf;

  // Keep receipts in inbox order until cleanup succeeds. A refresh must
  // neither resurrect a removed row nor append it again after undo.
  final _items = <ImportItemState>[];
  final _removed = <ImportItemState>{};
  Timer? _undoTimer;
  static const undoWindow = Duration(seconds: 5);
  List<ImportItemState> get items => _removed.isEmpty
      ? _items
      : _items.where((item) => !_removed.contains(item)).toList();
  int get pendingCount => items.length - succeededCount;
  int get removedCount => _removed.length;
  String? get removedName =>
      _removed.length == 1 ? _removed.single.candidate.name : null;
  bool _removalFailed = false;
  bool get removalFailed => _removalFailed;
  ImportPhase phase = ImportPhase.idle;
  TxtEncodingPreview? encodingPreview;
  int copiedBytes = 0;
  ImportWorkStage? workStage;
  bool panelOpen = false, _closed = false, _refreshing = false;
  ImportProblem? _problem;
  ImportProblem? _deferredSourceProblem;
  StreamSubscription<ImportSourceEvent>? _subscription;
  CancellationSource? _cancellation;
  Future<void>? _operation;
  bool _externalCopy = false;
  bool _discarding = false;
  bool _running = false, _needsRefresh = false;
  bool _maintenanceBlocked = false;
  bool get maintenanceBlocked => _maintenanceBlocked;

  /// A page-owned maintenance batch owns the foreground interaction. OS
  /// receipts may still stage, but remain pending until its result is closed.
  void setMaintenanceBlocked(bool blocked) {
    if (_closed || _maintenanceBlocked == blocked) return;
    _maintenanceBlocked = blocked;
    _refreshEpoch++;
    _emit();
    if (!blocked) unawaited(refresh());
  }

  int _refreshEpoch = 0;
  bool get discarding => _discarding;
  Completer<TxtEncoding>? _encodingChoice;
  bool get busy =>
      _discarding ||
      _running ||
      phase == ImportPhase.receiving ||
      phase == ImportPhase.importing;

  /// The item the single-file view (overlay) currently presents: the first
  /// item that has not committed, else the last finished item.
  ImportItemState? get focus {
    for (final item in items) {
      if (item.phase != ImportItemPhase.succeeded) return item;
    }
    return items.isEmpty ? null : items.last;
  }

  /// The item being imported right now, if any; drives progress display. The
  /// focus item is NOT used because it can point at an earlier failure.
  ImportItemState? get importingItem {
    for (final item in items) {
      if (item.phase == ImportItemPhase.importing) return item;
    }
    return null;
  }

  int get succeededCount =>
      items.where((item) => item.phase == ImportItemPhase.succeeded).length;
  int get createdCount => _dispositionCount(LocalBookImportDisposition.created);
  int get existingCount =>
      _dispositionCount(LocalBookImportDisposition.existing);
  int _dispositionCount(LocalBookImportDisposition disposition) => items
      .where(
        (item) =>
            item.phase == ImportItemPhase.succeeded &&
            item.disposition == disposition,
      )
      .length;
  int get failedCount =>
      items.where((item) => item.phase == ImportItemPhase.failed).length;

  ImportCandidate? get candidate =>
      focus?.phase == ImportItemPhase.succeeded ? null : focus?.candidate;
  LocalBookRecord? get result =>
      focus?.phase == ImportItemPhase.succeeded ? focus?.result : null;
  ImportProblem? get problem {
    final view = focus;
    if (view == null || view.phase == ImportItemPhase.succeeded) {
      return _problem;
    }
    // A batch-level problem (source event or fatal stop) explains why the run
    // ended and outranks the focused item's own error.
    return _problem ?? view.problem;
  }

  ImportProblem? get batchProblem => _problem;
  bool get interactionOpen => panelOpen;
  bool get receivingExternal => _externalCopy;

  // Delivery is consumed by the overlay, not by a scan or a route rebuild.
  // A successful item whose ack failed must not announce itself a second time.
  final _seen = <String>{};
  final _arrivals = <ImportCandidate>[];
  ImportProblem? _intakeError;
  ImportDuplicates? _duplicates;
  ImportDuplicates? get duplicates => _duplicates;

  // Wait for an in-flight inbox scan before reporting a rejection: the
  // recovery action and pending count depend on its result.
  bool get hasDelivery => _intakeError != null || _duplicates != null
      ? !_refreshing
      : _arrivals.isNotEmpty;
  (List<ImportCandidate>, ImportProblem?, ImportDuplicates?) takeDelivery() {
    final result = (
      List<ImportCandidate>.of(_arrivals),
      _intakeError,
      _duplicates,
    );
    _duplicates = null;
    _arrivals.clear();
    _intakeError = null;
    return result;
  }

  void _receiveProblem(ImportProblem issue) {
    if (issue == ImportProblem.cancelled) return;
    _problem = issue;
    if (!panelOpen) _intakeError = issue;
    if (!busy && pendingCount == 0) phase = ImportPhase.failed;
    if (!_refreshing || panelOpen) _emit();
  }

  bool get choosingEncoding => encodingPreview != null;

  void _emit() {
    if (!_closed) notifyListeners();
  }

  void open({ImportDuplicates? duplicates}) {
    if (_closed || _maintenanceBlocked) return;
    // A rejected delivery does not describe the files already in the inbox.
    if (!panelOpen &&
        pendingCount > 0 &&
        _problem != null &&
        !_isFatal(_problem!)) {
      _problem = null;
    }
    _arrivals.clear();
    _intakeError = null;
    _duplicates = duplicates;
    panelOpen = true;
    _emit();
    unawaited(refresh());
  }

  /// Hides the panel without consuming pending receipts or cancelling work.
  void dismiss() {
    if (_closed || busy) return;
    panelOpen = false;
    _duplicates = null;
    _emit();
  }

  void removePending(ImportItemState item) {
    if (_closed ||
        busy ||
        _maintenanceBlocked ||
        !panelOpen ||
        pendingCount < 2 ||
        item.phase == ImportItemPhase.succeeded ||
        !items.contains(item)) {
      return;
    }
    _duplicates = null;
    _removed.add(item);
    if (removalFailed) _problem = null;
    _removalFailed = false;
    _undoTimer?.cancel();
    _undoTimer = Timer(undoWindow, _expireRemovals);
    _syncPhase();
    _emit();
  }

  void undoRemoval() {
    if (_closed || busy || _maintenanceBlocked || _removed.isEmpty) return;
    _undoTimer?.cancel();
    _removed.clear();
    _syncPhase();
    _emit();
  }

  void _expireRemovals() {
    if (_closed || _removed.isEmpty) return;
    // An independent receive or local maintenance owns the current operation.
    // Its next refresh will finish the deferred cleanup.
    if (busy || _maintenanceBlocked) return;
    unawaited(_release(_removed.toList(), keepPanel: true));
  }

  /// Explicitly releases this batch's remaining inbox copies, never stored books.
  Future<void> discard({Set<String>? receiptIds}) async {
    if (_closed || busy || _maintenanceBlocked) return;
    final snapshot = _items
        .where(
          (item) =>
              _removed.contains(item) ||
              receiptIds == null ||
              receiptIds.contains(item.candidate.id),
        )
        .toList();
    await _release(snapshot, keepPanel: false);
  }

  Future<void> _release(
    List<ImportItemState> snapshot, {
    required bool keepPanel,
  }) async {
    _undoTimer?.cancel();
    _discarding = true;
    _refreshEpoch++;
    if (!keepPanel) {
      _problem = null;
      _duplicates = null;
    }
    _emit();
    final operation = _operation = _discard(snapshot, keepPanel: keepPanel);
    await operation;
    if (identical(_operation, operation)) _operation = null;
  }

  Future<bool> _acknowledge(List<ImportItemState> snapshot) async {
    try {
      for (final item in snapshot) {
        await source.acknowledge(item.candidate.id);
        _items.remove(item);
      }
      _removalFailed = false;
      return true;
    } catch (_) {
      // Only the unacknowledged rows return, in their original order.
      _removalFailed = _removed.isNotEmpty;
      _problem = ImportProblem.storage;
      phase = ImportPhase.failed;
      panelOpen = true;
      return false;
    } finally {
      _removed.clear();
    }
  }

  Future<void> _discard(
    List<ImportItemState> snapshot, {
    required bool keepPanel,
  }) async {
    if (await _acknowledge(snapshot)) {
      if (!keepPanel) {
        copiedBytes = 0;
        encodingPreview = null;
        panelOpen = false;
      }
      _syncPhase();
    }
    _discarding = false;
    _emit();
    await refresh();
  }

  void confirmEncoding(TxtEncoding value) {
    if (encodingPreview?.samples.containsKey(value) != true) return;
    _encodingChoice?.complete(value);
    _encodingChoice = null;
    encodingPreview = null;
    _emit();
  }

  Future<TxtEncoding> _chooseEncoding(TxtEncodingPreview preview) async {
    if (_closed || _cancellation?.token.isCancelled == true) {
      throw const ImportSourceException(ImportProblem.cancelled);
    }
    encodingPreview = preview;
    final choice = _encodingChoice = Completer<TxtEncoding>();
    _emit();
    try {
      return await choice.future;
    } finally {
      encodingPreview = null;
      _encodingChoice = null;
    }
  }

  Future<void> start() async {
    _subscription = source.changes.listen(
      (event) {
        if (event.completed) _duplicates = event.duplicates;
        if (_running || _discarding || _maintenanceBlocked) {
          // Intake events are independent of the confirmed parsing snapshot.
          _needsRefresh = true;
          _deferredSourceProblem = event.problem ?? _deferredSourceProblem;
          return;
        }
        if (event.problem case final issue?) {
          _receiveProblem(issue);
        } else if (event.copiedBytes case final bytes?) {
          if (!busy) {
            _externalCopy = true;
            phase = ImportPhase.receiving;
          }
          // A picker has no visible panel until a real copy starts.
          if (!_externalCopy) panelOpen = true;
          copiedBytes = bytes;
          _emit();
        } else {
          if (event.completed && _externalCopy) {
            _externalCopy = false;
            _syncPhase();
            if (_problem != null) phase = ImportPhase.failed;
            _emit();
          } else if (event.duplicates != null) {
            _emit();
          }
          unawaited(refresh());
        }
      },
      onError: (Object _) {
        if (_maintenanceBlocked) {
          _needsRefresh = true;
          _deferredSourceProblem = ImportProblem.unreadable;
        } else if (!busy) {
          _receiveProblem(ImportProblem.unreadable);
        }
      },
    );
    await refresh();
  }

  Future<void> refresh() async {
    if (_closed) return;
    _needsRefresh = true;
    if (busy || _refreshing || _maintenanceBlocked) return;
    if (_removed.isNotEmpty && _undoTimer?.isActive == false) {
      _expireRemovals();
      return;
    }
    _needsRefresh = false;
    _refreshing = true;
    final epoch = _refreshEpoch;
    try {
      final pending = await source.pending();
      if (_closed || busy || _maintenanceBlocked || epoch != _refreshEpoch) {
        _needsRefresh = true;
        return;
      }
      if (_mergePending(pending)) _emit();
    } catch (error) {
      if (!_closed && epoch == _refreshEpoch) {
        final issue = error is ImportSourceException
            ? error.problem
            : ImportProblem.unreadable;
        if (_problem != issue) _receiveProblem(issue);
      }
    } finally {
      _refreshing = false;
      if (_intakeError != null || _duplicates != null) _emit();
      if (!busy &&
          !_closed &&
          !_maintenanceBlocked &&
          _deferredSourceProblem != null) {
        final issue = _deferredSourceProblem!;
        _deferredSourceProblem = null;
        if (_problem == null) _receiveProblem(issue);
      }
      if (_needsRefresh && !busy && !_closed && !_maintenanceBlocked) {
        unawaited(refresh());
      }
    }
  }

  bool _mergePending(List<ImportCandidate> pending) {
    var added = false;
    final known = {for (final item in _items) item.candidate.id};
    final pendingIds = pending.map((value) => value.id).toSet();
    _seen.retainAll(pendingIds);
    for (final value in pending) {
      if (known.contains(value.id)) continue;
      if (value.delivery != null &&
          _seen.add(value.id) &&
          !panelOpen &&
          !busy) {
        _arrivals.add(value);
      }
      _items.add(
        ImportItemState(
          candidate: value,
          phase: value.error == null
              ? ImportItemPhase.ready
              : ImportItemPhase.failed,
          problem: value.error,
        ),
      );
      added = true;
    }
    if (added) {
      // Keep only the current interaction, not an unbounded success history.
      // A committed item with a failed ack remains distinct until finish.
      _items.removeWhere(
        (item) =>
            item.phase == ImportItemPhase.succeeded &&
            !pendingIds.contains(item.candidate.id),
      );
      if (!removalFailed) _problem = null;
      _syncPhase();
    }
    return added;
  }

  /// Derives the batch phase from the focus item. Callers never run this in
  /// [ImportPhase.receiving]; the batch run calls it to leave importing.
  void _syncPhase() {
    phase = switch (focus?.phase) {
      ImportItemPhase.failed => ImportPhase.failed,
      ImportItemPhase.succeeded => ImportPhase.succeeded,
      null => ImportPhase.idle,
      _ => ImportPhase.ready,
    };
  }

  /// App entry points resume staged work before asking for new files.
  Future<void> beginImport() async {
    if (_closed || busy || _maintenanceBlocked) return;
    if (pendingCount > 0) {
      open();
    } else {
      await pick();
    }
  }

  Future<void> pick() async {
    if (busy || pendingCount > 0 || _closed || _maintenanceBlocked) return;
    _refreshEpoch++;
    _items.clear();
    _intakeError = null;
    _duplicates = null;
    phase = ImportPhase.receiving;
    _problem = null;
    copiedBytes = 0;
    _emit();
    final operation = _operation = _pick();
    await operation;
    if (identical(_operation, operation)) _operation = null;
  }

  Future<void> _pick() async {
    try {
      await source.pick();
    } on ImportSourceException catch (e) {
      if (e.problem != ImportProblem.cancelled) _problem = e.problem;
    } catch (_) {
      _problem = ImportProblem.unreadable;
    }
    if (_closed) return;
    // All platforms can return normally for a cancelled selection. Inspect
    // durable receipts before showing a panel, including after a busy picker.
    try {
      final pending = await source.pending();
      if (_closed) return;
      _mergePending(pending);
    } catch (error) {
      _problem ??= error is ImportSourceException
          ? error.problem
          : ImportProblem.unreadable;
    }
    if (_closed) return;
    if (_problem != null) {
      phase = ImportPhase.failed;
    } else {
      _syncPhase();
    }
    panelOpen = pendingCount > 0 || _problem != null;
    _emit();
    if (_needsRefresh) await refresh();
  }

  Future<void> submit() async {
    final view = focus;
    if (busy || _closed || view == null || _maintenanceBlocked) return;
    if (view.phase == ImportItemPhase.succeeded) return;
    _problem = null;
    _duplicates = null;
    _removalFailed = false;
    _undoTimer?.cancel();
    final confirmed = List<ImportItemState>.unmodifiable(items);
    final cancellation = _cancellation = CancellationSource();
    _running = true;
    _refreshEpoch++;
    phase = ImportPhase.importing;
    _emit();
    final operation = _operation = _runBatch(confirmed, cancellation);
    try {
      await operation;
    } finally {
      _running = false;
      _cancellation = null;
      if (identical(_operation, operation)) _operation = null;
      _emit();
      await refresh();
    }
  }

  Future<void> _runBatch(
    List<ImportItemState> confirmed,
    CancellationSource cancellation,
  ) async {
    // The confirmation snapshot excludes removed files. Do not import a
    // different selection if committing those removals fails.
    if (_removed.isNotEmpty && !await _acknowledge(_removed.toList())) return;
    for (final item in confirmed) {
      if (item.phase == ImportItemPhase.succeeded) continue;
      if (cancellation.token.isCancelled) break;
      item.result = null;
      item.disposition = null;
      copiedBytes = 0;
      final reject = _rejectReason(item.candidate);
      if (reject != null) {
        item.problem = reject;
        item.phase = ImportItemPhase.failed;
        if (_isFatal(reject)) {
          _problem = reject;
          phase = ImportPhase.failed;
          _emit();
          return;
        }
        _emit();
        continue;
      }
      final format = _formatOf(item.candidate)!;
      final parser = parsers[format];
      if (parser == null && decoder == null) {
        // No production parser exists for this format at all: later items
        // cannot succeed either, so stop the run instead of spinning.
        item.problem = ImportProblem.parserUnavailable;
        item.phase = ImportItemPhase.failed;
        _problem = ImportProblem.parserUnavailable;
        phase = ImportPhase.failed;
        _emit();
        return;
      }
      item.problem = null;
      item.phase = ImportItemPhase.importing;
      workStage = ImportWorkStage.reading;
      phase = ImportPhase.importing;
      _emit();
      switch (await _importOne(item, format, parser, cancellation)) {
        case _BatchResult.fatal:
          // The stopping reason becomes the batch problem so the view explains
          // why later items never ran. Every fatal path sets item.problem.
          assert(item.problem != null);
          _problem = item.problem;
          phase = ImportPhase.failed;
          _emit();
          return;
        case _BatchResult.cancelled:
          // The interrupted item stays retryable; committed successes and all
          // unacknowledged receipts survive the stop.
          item.phase = ImportItemPhase.ready;
          item.problem = null;
          phase = ImportPhase.idle;
          _emit();
          return;
        case _BatchResult.done:
          break;
      }
    }
    _syncPhase();
    _emit();
  }

  /// Batch-fatal problems stop the run: later items cannot be trusted to
  /// succeed when the storage layer or every parser is unavailable.
  bool _isFatal(ImportProblem problem) =>
      problem == ImportProblem.storage ||
      problem == ImportProblem.parserUnavailable;

  ImportProblem? _rejectReason(ImportCandidate input) {
    final format = _formatOf(input);
    if (input.error != null) return input.error;
    if (input.size > maxBytes) return ImportProblem.tooLarge;
    if (input.size <= 0) return ImportProblem.invalidContent;
    if (format == null) return ImportProblem.unsupported;
    final limit = inputLimits[format];
    return limit != null && input.size > limit
        ? ImportProblem.parseLimit
        : null;
  }

  LocalBookFormat? _formatOf(ImportCandidate input) =>
      switch (input.name.split('.').last.toLowerCase()) {
        'txt' => LocalBookFormat.txt,
        'epub' => LocalBookFormat.epub,
        _ => null,
      };

  Future<_BatchResult> _importOne(
    ImportItemState item,
    LocalBookFormat format,
    LocalBookParser? parser,
    CancellationSource cancellation,
  ) async {
    final parse = parser ?? _decoderParser(item, format, cancellation);
    try {
      final value = await store.importBook(
        bytes: _validated(item, format, cancellation.token),
        format: format,
        parse: parse,
        addToShelf: addToShelf,
        cancellation: cancellation.token,
      );
      if (value case Success<LocalBookImportResult>(:final value)) {
        item.result = value.book;
        item.disposition = value.disposition;
        item.phase = ImportItemPhase.succeeded;
        // A committed success wins over late cancellation. If ack fails, leave
        // the durable receipt for content-hash deduplication on the next launch.
        try {
          await source.acknowledge(item.candidate.id);
        } catch (_) {}
        _emit();
        return _BatchResult.done;
      } else if (value case Failure<LocalBookImportResult>(:final failure)) {
        // Any failure after a user cancellation is the cancellation itself;
        // store failures may surface as generic kinds there.
        if (failure.isCancellation || cancellation.token.isCancelled) {
          return _BatchResult.cancelled;
        }
        // Deliberately not named `problem`: a local shadowing the focus-based
        // getter read here would silently change fatal classification.
        final issue = item.problem ??= failure.kind == FailureKind.tooLarge
            ? ImportProblem.parseLimit
            : failure.kind == FailureKind.timeout
            ? ImportProblem.parseTimeout
            : failure.kind == FailureKind.parse
            ? ImportProblem.invalidContent
            : ImportProblem.storage;
        item.phase = ImportItemPhase.failed;
        _emit();
        return _isFatal(issue) ? _BatchResult.fatal : _BatchResult.done;
      }
      return _BatchResult.done;
    } on ImportSourceException catch (e) {
      if (cancellation.token.isCancelled ||
          e.problem == ImportProblem.cancelled) {
        return _BatchResult.cancelled;
      }
      item.problem = e.problem;
      item.phase = ImportItemPhase.failed;
      _emit();
      return _isFatal(e.problem) ? _BatchResult.fatal : _BatchResult.done;
    } catch (_) {
      if (cancellation.token.isCancelled) return _BatchResult.cancelled;
      item.problem = ImportProblem.storage;
      item.phase = ImportItemPhase.failed;
      _emit();
      return _BatchResult.fatal;
    } finally {
      workStage = null;
    }
  }

  LocalBookParser _decoderParser(
    ImportItemState item,
    LocalBookFormat format,
    CancellationSource cancellation,
  ) => (session) async {
    try {
      return await decoder!.decode(
        session,
        format: format,
        filename: item.candidate.name,
        cancellation: cancellation.token,
        chooseEncoding: _chooseEncoding,
      );
    } on LocalParseException catch (error) {
      item.problem = switch (error.problem) {
        LocalParseProblem.invalid => ImportProblem.invalidContent,
        LocalParseProblem.tooLarge => ImportProblem.parseLimit,
        LocalParseProblem.structureLimit => ImportProblem.parseStructureLimit,
        LocalParseProblem.timeout => ImportProblem.parseTimeout,
        LocalParseProblem.encoding => ImportProblem.encoding,
        LocalParseProblem.drm => ImportProblem.drm,
        LocalParseProblem.fixedLayout => ImportProblem.fixedLayout,
      };
      rethrow;
    }
  };

  Stream<List<int>> _validated(
    ImportItemState item,
    LocalBookFormat format,
    CancellationToken token,
  ) async* {
    var first = true;
    final prefix = <int>[];
    await for (final bytes in source.read(item.candidate).handleError((
      Object error,
    ) {
      if (error is ImportSourceException) item.problem = error.problem;
      throw error;
    })) {
      if (token.isCancelled) {
        item.problem = ImportProblem.cancelled;
        throw const ImportSourceException(ImportProblem.cancelled);
      }
      copiedBytes += bytes.length;
      if (copiedBytes > maxBytes) {
        item.problem = ImportProblem.tooLarge;
        throw const ImportSourceException(ImportProblem.tooLarge);
      }
      if (first) {
        prefix.addAll(bytes);
        if (prefix.length < 4) continue;
        _checkPrefix(prefix, format, item);
        first = false;
        _emit();
        yield prefix;
      } else {
        _emit();
        yield bytes;
      }
    }
    if (first) {
      _checkPrefix(prefix, format, item);
      yield prefix;
    }
    // Resuming past the last yield means the consumer accepted every byte.
    if (token.isCancelled) {
      throw const ImportSourceException(ImportProblem.cancelled);
    }
    workStage = ImportWorkStage.processing;
    _emit();
  }

  void _checkPrefix(
    List<int> bytes,
    LocalBookFormat format,
    ImportItemState item,
  ) {
    final zip =
        bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x4b &&
        bytes[2] == 3 &&
        bytes[3] == 4;
    // Full strict decoding owns binary/encoding validation. Rejecting all NUL
    // bytes here would prevent conservative unmarked UTF-16 candidates.
    if (bytes.isEmpty || (format == LocalBookFormat.epub ? !zip : zip)) {
      item.problem = ImportProblem.invalidContent;
      throw const ImportSourceException(ImportProblem.invalidContent);
    }
  }

  Future<void> cancel() async {
    if (_discarding) return;
    _cancellation?.cancel();
    _encodingChoice?.completeError(
      const ImportSourceException(ImportProblem.cancelled),
    );
    _encodingChoice = null;
    encodingPreview = null;
    // A new external receive may now coexist with this confirmed import.
    // Stopping parsing must not cancel that independently owned receive.
    if (!_running) {
      try {
        await source.cancelCopy();
      } catch (_) {}
    }
    await _operation;
    // A late stop must not hide a committed result or a removal failure
    // that restored files outside the user's confirmed selection.
    if (phase == ImportPhase.succeeded || removalFailed) return;
    // Stopping keeps committed successes and leaves every unacknowledged
    // receipt durable; discarding pending files is a separate explicit action.
    phase = ImportPhase.idle;
    _problem = null;
    panelOpen = false;
    _duplicates = null;
    _emit();
  }

  Future<void> finish() async {
    if (busy) return;
    _refreshEpoch++;
    _items.clear();
    copiedBytes = 0;
    _problem = null;
    _syncPhase();
    panelOpen = false;
    _duplicates = null;
    _emit();
    await refresh();
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  Future<void> shutdown() async {
    _undoTimer?.cancel();
    _closed = true;
    _cancellation?.cancel();
    _encodingChoice?.completeError(
      const ImportSourceException(ImportProblem.cancelled),
    );
    _encodingChoice = null;
    encodingPreview = null;
    await _subscription?.cancel();
    await source.close();
    await _operation;
  }
}
