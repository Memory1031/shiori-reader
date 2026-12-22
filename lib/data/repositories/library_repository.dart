import 'dart:convert';
import 'user_bookmark_repository.dart';
import '../../domain/catalog_observation.dart';
import 'package:drift/drift.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../local/database/user_database.dart' show UserDatabase;
import '../local/local_guard.dart';
import '../local/record_codec.dart';
import '../local/library_rows.dart';

/// Borrows the single app-owned user database. All writes are transactions.
class LocalLibraryRepository implements LibraryRepository, LibraryBookRemoval {
  LocalLibraryRepository(this.db, {DateTime Function()? now})
    : now = now ?? DateTime.now;
  final UserDatabase db;
  final DateTime Function() now;
  @override
  Stream<NovelKey> get removedBooks => db.removedBooks.map(
    (key) => NovelKey(sourceId: SourceId(key.$1), novelId: key.$2),
  );

  Future<
    Future<Result<LoadResult<Catalog>>> Function(Result<LoadResult<Catalog>>)
  >
  bindCatalog(NovelKey key, CancellationToken cancellation) async {
    final generation = await localRead(
      Operation.catalog,
      cancellation,
      () => db.removalGeneration(key.sourceId.value, key.novelId),
    );
    return (Result<LoadResult<Catalog>> result) => switch (generation) {
      Failure(:final failure) => Future<Result<LoadResult<Catalog>>>.value(
        Failure(failure),
      ),
      Success(:final value) => resolveCatalog(
        key,
        result,
        cancellation: cancellation,
        removalGeneration: value,
      ),
    };
  }

  Future<bool> _owned(NovelKey key) async =>
      (await db
              .customSelect(
                'SELECT 1 FROM bookshelf WHERE $_where UNION ALL SELECT 1 FROM reading_progress WHERE $_where UNION ALL SELECT 1 FROM user_bookmarks WHERE $_where LIMIT 1',
                variables: [..._key(key), ..._key(key), ..._key(key)],
              )
              .get())
          .isNotEmpty;

  ReadingProgress _reconcile(ReadingProgress progress, Catalog? catalog) {
    if (catalog == null || progress.catalogRevision == catalog.revision) {
      return progress;
    }
    final metrics = BookProgressMetrics.online(catalog);
    final ordinal = metrics.ordinal(progress.chapterKey);
    final chapter = catalog.flatChapters
        .where((c) => c.key == progress.chapterKey)
        .firstOrNull;
    return progress.withBookProgress(
      ordinal == null
          ? null
          : metrics.at(progress.chapterKey, progress.position.chapterFraction),
      ordinal: ordinal,
      revision: metrics.revision,
      chapterTitle: chapter == null
          ? null
          : (title: chapter.title, generatedLabel: null),
    );
  }

  Future<LoadResult<Catalog>?> _catalogBasis(NovelKey key) async {
    final row = await db
        .customSelect(
          'SELECT * FROM progress_catalogs WHERE $_where',
          variables: _key(key),
        )
        .getSingleOrNull();
    if (row == null) return null;
    final catalog = RecordCodec.readCatalog(row.read<String>('catalog_json'));
    if (catalog.novelKey != key) {
      throw const FormatException('Catalog identity mismatch');
    }
    return LoadResult(
      value: catalog,
      fetchedAt: DateTime.fromMicrosecondsSinceEpoch(
        row.read<int>('fetched_at'),
        isUtc: true,
      ),
      origin: LoadOrigin.values.byName(row.read<String>('origin')),
    );
  }

  /// Both candidate catalogs and eligible cache/network misses use the same
  /// durable basis. Cancellation and non-fallback failures remain authoritative.
  Future<Result<LoadResult<Catalog>>> resolveCatalog(
    NovelKey key,
    Result<LoadResult<Catalog>> result, {
    CancellationToken? cancellation,
    int? removalGeneration,
  }) async {
    final token = cancellation ?? CancellationSource().token;
    if (token.isCancelled) {
      return Failure(AppFailure.cancelled(Operation.catalog));
    }
    if (result case Success(:final value)) {
      if (value.value.novelKey != key) {
        return Failure(
          AppFailure(
            kind: FailureKind.parse,
            operation: Operation.catalog,
            context: FailureContext.invalidContent,
          ),
        );
      }
      return reconcileCatalog(
        value,
        cancellation: token,
        removalGeneration: removalGeneration,
      );
    }
    final failure = (result as Failure<LoadResult<Catalog>>).failure;
    final cacheMiss =
        failure.kind == FailureKind.cache &&
        failure.context == FailureContext.cacheMiss;
    if (!cacheMiss &&
        !{
          FailureKind.network,
          FailureKind.timeout,
          FailureKind.sourceUnavailable,
        }.contains(failure.kind)) {
      return result;
    }
    final basis = await localRead(Operation.catalog, token, () async {
      if (removalGeneration != null &&
          await db.removalGeneration(key.sourceId.value, key.novelId) !=
              removalGeneration) {
        throw const LocalCancelled();
      }
      return _catalogBasis(key);
    });
    return switch (basis) {
      Failure(:final failure) => Failure(failure),
      Success(value: null) => result,
      Success(:final value) => Success(
        LoadResult(
          value: value!.value,
          origin: LoadOrigin.local,
          fetchedAt: value.fetchedAt,
          isStale: true,
          // Missing disposable storage is not itself a failed remote refresh.
          refreshFailure: cacheMiss ? null : failure,
        ),
      ),
    };
  }

  /// The accepted basis and its derived progress commit or roll back together.
  /// It survives cache-write failure and restart; a failed observation is retryable.
  Future<Result<LoadResult<Catalog>>> reconcileCatalog(
    LoadResult<Catalog> observation, {
    CancellationToken? cancellation,
    int? removalGeneration,
  }) => localWrite(
    db,
    Operation.progressWrite,
    cancellation ?? CancellationSource().token,
    () async {
      final key = observation.value.novelKey;
      if (removalGeneration != null &&
          await db.removalGeneration(key.sourceId.value, key.novelId) !=
              removalGeneration) {
        throw const LocalCancelled();
      }
      if (!await _owned(key)) return observation;
      return await _acceptCatalog(observation) ?? observation;
    },
  );

  /// Null means the observation is readable but not a durable progress basis.
  Future<LoadResult<Catalog>?> _acceptCatalog(
    LoadResult<Catalog> observation,
  ) async {
    final catalog = observation.value;
    final current = await _catalogBasis(catalog.novelKey);
    if (!acceptsCatalogObservation(observation, current)) {
      // This is a local read of the accepted basis, not a fresh remote fetch.
      // Preserve refresh diagnostics without returning the rejected catalog.
      return LoadResult(
        value: current!.value,
        origin: LoadOrigin.local,
        fetchedAt: current.fetchedAt,
        isStale: observation.isStale,
        refreshFailure: observation.refreshFailure,
      );
    }
    final row = await db
        .customSelect(
          'SELECT * FROM reading_progress WHERE $_where',
          variables: _key(catalog.novelKey),
        )
        .getSingleOrNull();
    final before = row == null ? null : _progress(row);
    // Pre-migration snapshots have no fetch time. A conflicting cache cannot
    // establish a newer basis; wait for a remote observation or matching cache.
    if (current == null &&
        observation.origin != LoadOrigin.remote &&
        before?.bookProgress != null &&
        before!.catalogRevision != catalog.revision) {
      // The old snapshot has no catalog payload; keep reading cache content
      // while progress writes wait for a trustworthy basis.
      return null;
    }
    await db.customUpdate(
      'INSERT INTO progress_catalogs(source_id,novel_id,catalog_json,fetched_at,origin) VALUES(?,?,?,?,?) '
      'ON CONFLICT(source_id,novel_id) DO UPDATE SET catalog_json=excluded.catalog_json,fetched_at=excluded.fetched_at,origin=excluded.origin',
      variables: [
        ..._key(catalog.novelKey),
        Variable(RecordCodec.catalog(catalog)),
        Variable(observation.fetchedAt.microsecondsSinceEpoch),
        Variable(observation.origin.name),
      ],
      updates: {db.progressCatalogs},
    );
    if (before != null) {
      final after = _reconcile(before, catalog);
      if (before != after) await writeProgressRow(db, after, now());
    }
    return observation;
  }

  List<Variable> _key(NovelKey key) => [
    Variable(key.sourceId.value),
    Variable(key.novelId),
  ];
  static const _where = 'source_id = ? AND novel_id = ?';
  NovelKey _rowKey(QueryRow row) => NovelKey(
    sourceId: SourceId(row.read<String>('source_id')),
    novelId: row.read<String>('novel_id'),
  );
  (NovelSummary, ChapterTitleSnapshot?) _summary(QueryRow row) {
    final json = RecordCodec.decode(
      'summary',
      row.read<String>('summary_json'),
    );
    final value = RecordCodec.summaryFrom(json);
    if (value.key != _rowKey(row)) {
      throw const FormatException('Record identity mismatch');
    }
    return (value, RecordCodec.chapterTitleFrom(json));
  }

  BookshelfEntry _book(QueryRow row) => BookshelfEntry(
    snapshot: _summary(row).$1,
    addedAt: DateTime.fromMillisecondsSinceEpoch(
      row.read<int>('added_at'),
      isUtc: true,
    ),
  );
  ReadingProgress _progress(QueryRow row) {
    if (row.read<int>('position_version') != 1) {
      throw const FormatException('Unsupported position');
    }
    final (summary, title) = _summary(row);
    return ReadingProgress(
      snapshot: summary,
      chapterTitleSnapshot: title,
      chapterKey: ChapterKey(
        novelKey: _rowKey(row),
        chapterId: row.read<String>('chapter_id'),
      ),
      chapterOrdinalSnapshot: row.read<int>('chapter_ordinal'),
      catalogRevision: row.read<String>('catalog_revision'),
      position: ReaderPosition(
        contentRevision: row.read<String>('content_revision'),
        blockKey: row.read<String>('block_key'),
        blockIndex: row.read<int>('block_index'),
        blockFraction: row.read<double>('block_fraction'),
        chapterFraction: row.read<double>('chapter_fraction'),
        pixelOffset: row.readNullable<double>('pixel_offset'),
        layoutKey: row.readNullable<String>('layout_key'),
      ),
      bookProgress: row.readNullable<String>('book_progress') == null
          ? null
          : BookProgressSnapshot.fromJson(
              jsonDecode(row.read<String>('book_progress'))
                  as Map<String, dynamic>,
            ),
      completed: row.read<int>('completed') == 1,
      lastReadAt: DateTime.fromMillisecondsSinceEpoch(
        row.read<int>('last_read_at'),
        isUtc: true,
      ),
    );
  }

  @override
  Stream<Result<List<BookshelfEntry>>> watchBookshelf() => localWatch(
    db
        .customSelect(
          'SELECT b.* FROM bookshelf b LEFT JOIN reading_progress r ON b.source_id=r.source_id AND b.novel_id=r.novel_id ORDER BY COALESCE(r.last_read_at,b.added_at) DESC,b.source_id,b.novel_id',
          readsFrom: {db.bookshelf, db.readingProgress},
        )
        .watch()
        .map((rows) => List<BookshelfEntry>.unmodifiable(rows.map(_book))),
    Operation.libraryRead,
  );
  @override
  Stream<Result<List<ReadingProgress>>> watchRecentReading() => localWatch(
    db
        .customSelect(
          'SELECT * FROM reading_progress ORDER BY last_read_at DESC,source_id,novel_id',
          readsFrom: {db.readingProgress},
        )
        .watch()
        .map((rows) => List<ReadingProgress>.unmodifiable(rows.map(_progress))),
    Operation.progressRead,
  );
  @override
  Future<Result<BookshelfEntry>> putBookshelf(
    BookshelfEntry entry, {
    required CancellationToken cancellation,
  }) => localWrite(db, Operation.libraryWrite, cancellation, () async {
    if (!await _available(entry.snapshot.key)) {
      throw const FormatException('Deleted local book');
    }
    await writeBookshelfRow(db, entry, now());
    return _book(
      await db
          .customSelect(
            'SELECT * FROM bookshelf WHERE $_where',
            variables: _key(entry.snapshot.key),
          )
          .getSingle(),
    );
  });
  @override
  Future<Result<BookshelfEntry?>> removeFromBookshelf(
    NovelKey key, {
    required CancellationToken cancellation,
  }) => localWrite(db, Operation.libraryWrite, cancellation, () async {
    final row = await db
        .customSelect(
          'SELECT * FROM bookshelf WHERE $_where',
          variables: _key(key),
        )
        .getSingleOrNull();
    final removed = row == null ? null : _book(row);
    await db.customUpdate(
      'DELETE FROM bookshelf WHERE $_where',
      variables: _key(key),
      updates: {db.bookshelf},
    );
    return removed;
  });
  @override
  Future<Result<BookshelfEntry?>> removeOnlineBook(
    NovelKey key, {
    required CancellationToken cancellation,
  }) async {
    if (key.sourceId == LocalBookIdentity.sourceId) {
      return Failure(
        AppFailure(
          kind: FailureKind.unsupported,
          operation: Operation.libraryWrite,
        ),
      );
    }
    final result = await localWrite(
      db,
      Operation.libraryWrite,
      cancellation,
      () async {
        final row = await db
            .customSelect(
              'SELECT * FROM bookshelf WHERE $_where',
              variables: _key(key),
            )
            .getSingleOrNull();
        final removed = row == null ? null : _book(row);
        await LocalUserBookmarkRepository(db).clear(key);
        await db.removeReadingStatistics(key.sourceId.value, key.novelId);
        await _advance(key);
        await db.customUpdate(
          'UPDATE progress_sessions SET removal_generation=removal_generation+1 WHERE $_where',
          variables: _key(key),
          updates: {db.progressSessions},
        );
        for (final table in <TableInfo>[
          db.bookshelf,
          db.readingProgress,
          db.progressCatalogs,
          db.prefetchChoices,
        ]) {
          await db.customUpdate(
            'DELETE FROM ${table.actualTableName} WHERE $_where',
            variables: _key(key),
            updates: {table},
          );
        }
        return removed;
      },
    );
    if (result is Success<BookshelfEntry?>) {
      db.notifyRemoved(key.sourceId.value, key.novelId);
    }
    return result;
  }

  @override
  Future<Result<ReadingProgress?>> getProgress(
    NovelKey key, {
    required CancellationToken cancellation,
  }) => localRead(Operation.progressRead, cancellation, () async {
    final row = await db
        .customSelect(
          'SELECT * FROM reading_progress WHERE $_where',
          variables: _key(key),
        )
        .getSingleOrNull();
    return row == null ? null : _progress(row);
  });
  Future<int> _advance(NovelKey key) async {
    await db.customUpdate(
      'INSERT INTO progress_sessions(source_id,novel_id,generation,sequence) VALUES(?,?,1,-1) ON CONFLICT(source_id,novel_id) DO UPDATE SET generation=generation+1,sequence=-1',
      variables: _key(key),
      updates: {db.progressSessions},
    );
    return (await db
            .customSelect(
              'SELECT generation FROM progress_sessions WHERE $_where',
              variables: _key(key),
            )
            .getSingle())
        .read<int>('generation');
  }

  Future<bool> _available(NovelKey key) async =>
      key.sourceId != LocalBookIdentity.sourceId ||
      (await db
              .customSelect(
                'SELECT 1 FROM local_books WHERE digest=? AND maintenance=0',
                variables: [Variable(key.novelId)],
              )
              .get())
          .isNotEmpty;

  @override
  Future<Result<int>> beginProgressSession(
    NovelKey key, {
    required CancellationToken cancellation,
  }) => localWrite(db, Operation.progressWrite, cancellation, () async {
    if (!await _available(key)) {
      throw const FormatException('Deleted local book');
    }
    return _advance(key);
  });
  @override
  Future<Result<bool>> saveProgress(
    ReadingProgress progress, {
    required ProgressWriteStamp stamp,
    required CancellationToken cancellation,
    LoadResult<Catalog>? catalog,
  }) => localWrite(db, Operation.progressWrite, cancellation, () async {
    final key = progress.novelKey;
    if (!await _available(key)) return false;
    if (key.sourceId == LocalBookIdentity.sourceId) {
      final row = await db
          .customSelect(
            'SELECT active_bundle FROM local_books WHERE digest=?',
            variables: [Variable(key.novelId)],
          )
          .getSingle();
      if (row.readNullable<String>('active_bundle') != null) {
        final match = await db
            .customSelect(
              'SELECT 1 FROM local_chapter_revisions WHERE digest=? AND chapter_id=? AND content_revision=? AND catalog_revision=?',
              variables: [
                Variable(key.novelId),
                Variable(progress.chapterKey.chapterId),
                Variable(progress.position.contentRevision),
                Variable(progress.catalogRevision),
              ],
            )
            .get();
        if (match.isEmpty) return false;
      }
    }
    final session = await db
        .customSelect(
          'SELECT generation,sequence FROM progress_sessions WHERE $_where',
          variables: _key(key),
        )
        .getSingleOrNull();
    if (session == null ||
        session.read<int>('generation') != stamp.generation ||
        stamp.sequence <= session.read<int>('sequence')) {
      return false;
    }
    LoadResult<Catalog>? basis;
    if (key.sourceId != LocalBookIdentity.sourceId) {
      final time = now().millisecondsSinceEpoch;
      await db.customUpdate(
        'INSERT INTO bookshelf(source_id,novel_id,summary_json,added_at,updated_at) VALUES(?,?,?,?,?) ON CONFLICT(source_id,novel_id) DO NOTHING',
        variables: [
          ..._key(key),
          Variable(RecordCodec.summary(progress.snapshot)),
          Variable(time),
          Variable(time),
        ],
        updates: {db.bookshelf},
      );
      if (catalog != null && catalog.value.novelKey != key) {
        throw const FormatException('Catalog identity mismatch');
      }
      basis = catalog == null
          ? await _catalogBasis(key)
          : await _acceptCatalog(catalog);
      if (basis == null) {
        final previous = await db
            .customSelect(
              'SELECT catalog_revision,book_progress FROM reading_progress WHERE $_where',
              variables: _key(key),
            )
            .getSingleOrNull();
        if (previous?.readNullable<String>('book_progress') != null &&
            previous!.read<String>('catalog_revision') !=
                progress.catalogRevision) {
          throw const LocalCatalogBasisUnavailable();
        }
      }
    }
    await writeProgressRow(db, _reconcile(progress, basis?.value), now());
    await db.customUpdate(
      'UPDATE progress_sessions SET sequence=? WHERE $_where',
      variables: [Variable(stamp.sequence), ..._key(key)],
      updates: {db.progressSessions},
    );
    return true;
  });
  @override
  Future<Result<void>> clearHistory(
    NovelKey key, {
    required CancellationToken cancellation,
  }) => localWrite(db, Operation.progressWrite, cancellation, () async {
    await _advance(key);
    await db.customUpdate(
      'DELETE FROM reading_progress WHERE $_where',
      variables: _key(key),
      updates: {db.readingProgress},
    );
  });
}
