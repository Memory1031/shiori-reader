import 'dart:async';

import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import 'novel_load_controller.dart';

/// One opaque novel identity per scope. Repository and update stream are borrowed.
class DetailController extends NovelLoadController<NovelDetail> {
  DetailController({
    required super.repository,
    required super.novel,
    super.now,
  });

  @override
  Operation get operation => Operation.novelDetail;
  @override
  NovelKey keyOf(NovelDetail value) => value.summary.key;
  @override
  Stream<Result<LoadResult<NovelDetail>>> get observations =>
      repository.detailUpdates(novel);
  @override
  Future<Result<LoadResult<NovelDetail>>> fetch(
    ReadMode mode,
    CancellationToken token,
  ) => repository.loadDetail(novel, mode: mode, cancellation: token);

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  Future<void> load({ReadMode mode = ReadMode.cacheFirst}) =>
      loadSnapshot(mode);

  Future<void> refreshDetail() => load(mode: ReadMode.refresh);
}
