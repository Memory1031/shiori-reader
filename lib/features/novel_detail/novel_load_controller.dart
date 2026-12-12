import 'dart:async';

import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../shared/controllers/scoped_controller.dart';

/// One opaque novel identity per scope. Repository and update stream are borrowed.
abstract class NovelLoadController<T> extends ScopedController {
  NovelLoadController({
    required this.repository,
    required this.novel,
    this.now = DateTime.now,
  });

  Operation get operation;
  NovelKey keyOf(T value);
  Stream<Result<LoadResult<T>>> get observations;
  Future<Result<LoadResult<T>>> fetch(ReadMode mode, CancellationToken token);
  bool accepts(LoadResult<T> value) => true;

  // A notification wins over a pending snapshot unless the resource
  // has its own freshness rules or only a failure arrived.
  bool get considerLateSuccess => loaded == null;
  bool get canRetryCacheMiss => false;
  int get updateGeneration => _updates;

  final NovelRepository repository;
  final NovelKey novel;
  LoadResult<T>? loaded;
  AppFailure? failure;
  bool loading = false;
  final DateTime Function() now;
  Timer? _cooldown;
  CancellationSource? _request;
  int _updates = 0;

  bool get canLoad =>
      !isClosed &&
      !loading &&
      (failure == null ||
          canRetryCacheMiss && failure!.context == FailureContext.cacheMiss ||
          failure!.retryPolicy != RetryPolicy.never &&
              (failure!.kind != FailureKind.rateLimited ||
                  failure!.retryNotBefore != null &&
                      !now().isBefore(failure!.retryNotBefore!)));

  void _notify() {
    _cooldown?.cancel();
    _cooldown = null;
    final remaining = failure?.retryNotBefore?.difference(now());
    if (!isClosed &&
        failure?.kind == FailureKind.rateLimited &&
        failure?.retryPolicy != RetryPolicy.never &&
        remaining != null &&
        remaining > Duration.zero) {
      _cooldown = Timer(remaining, () {
        if (!isClosed) _notify();
      });
    }
    update();
  }

  @override
  void onInit() {
    super.onInit();
    listenTo(observations, (result) {
      if (result case Failure(:final failure) when failure.isCancellation) {
        return;
      }
      _updates++;
      _accept(result);
      _notify();
    });
  }

  Future<void> loadSnapshot(
    ReadMode mode, {
    Future<void> Function()? onCacheMiss,
  }) async {
    if (!canLoad) return;
    final request = _request = CancellationSource();
    final updates = _updates;
    loading = true;
    failure = null;
    _notify();
    Result<LoadResult<T>> result;
    try {
      result = await fetch(mode, request.token);
    } catch (_) {
      result = Failure(
        AppFailure(
          kind: FailureKind.sourceUnavailable,
          operation: operation,
          retryPolicy: RetryPolicy.manual,
        ),
      );
    }
    if (isClosed || request.token.isCancelled || _request != request) return;
    _request = null;
    loading = false;
    if (_updates == updates) {
      _accept(result);
    } else if (considerLateSuccess && result is Success<LoadResult<T>>) {
      // A failure notification can precede the initial cached value. Keep both.
      final latestFailure = failure;
      _accept(result);
      failure = latestFailure ?? failure;
    }
    _notify();
    if (result case Failure<LoadResult<T>>(:final failure)
        when onCacheMiss != null &&
            mode == ReadMode.cacheOnly &&
            failure.context == FailureContext.cacheMiss &&
            loaded == null &&
            this.failure?.context == FailureContext.cacheMiss) {
      await onCacheMiss();
    }
  }

  void _accept(Result<LoadResult<T>> result) {
    switch (result) {
      case Success(:final value):
        if (keyOf(value.value) != novel) {
          failure = AppFailure(
            kind: FailureKind.parse,
            operation: operation,
            context: FailureContext.invalidContent,
          );
          return;
        }
        if (accepts(value)) {
          loaded = value;
          failure = value.refreshFailure;
        } else if (value.refreshFailure != null) {
          failure = value.refreshFailure;
        }
      case Failure(:final failure):
        if (!failure.isCancellation) this.failure = failure;
    }
  }

  @override
  void onClose() {
    _cooldown?.cancel();
    _request?.cancel();
    super.onClose();
  }
}
