import 'dart:async';

import '../../domain/contracts/contracts.dart';
import '../../domain/catalog_observation.dart';
import '../../domain/models/models.dart';
import 'novel_load_controller.dart';

/// One opaque novel identity per scope. Repository and update stream are borrowed.
class CatalogController extends NovelLoadController<Catalog> {
  CatalogController({
    required super.repository,
    required super.novel,
    this.initialMode = ReadMode.cacheFirst,
    this.fetchMissingOnInit = false,
    super.now,
  });
  final ReadMode initialMode;
  final bool fetchMissingOnInit;

  @override
  Operation get operation => Operation.catalog;
  @override
  NovelKey keyOf(Catalog value) => value.novelKey;
  @override
  Stream<Result<LoadResult<Catalog>>> get observations =>
      repository.catalogUpdates(novel);
  @override
  Future<Result<LoadResult<Catalog>>> fetch(
    ReadMode mode,
    CancellationToken token,
  ) => repository.loadCatalog(novel, mode: mode, cancellation: token);

  @override
  bool get canRetryCacheMiss => true;
  // Fetch time, not callback arrival, orders catalog observations.
  @override
  bool get considerLateSuccess => true;
  @override
  bool accepts(LoadResult<Catalog> value) =>
      acceptsCatalogObservation(value, loaded);

  @override
  void onInit() {
    super.onInit();
    unawaited(load(mode: initialMode, fetchMissing: fetchMissingOnInit));
  }

  Future<void> load({
    ReadMode mode = ReadMode.cacheFirst,
    bool fetchMissing = false,
  }) => loadSnapshot(mode, onCacheMiss: fetchMissing ? load : null);

  Future<void> refreshCatalog() => load(mode: ReadMode.refresh);
}
