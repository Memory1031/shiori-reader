import 'dart:async';
import 'package:drift/drift.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../local/database/cache_database.dart';
import '../local/database/user_database.dart';
import '../local/novel_record_store.dart';
import '../local/record_codec.dart';
import '../media/persistent_image_repository.dart';
import 'cache_policy.dart';

class LocalCacheManagement
    implements CacheManagement, CacheMaintenanceUpdates, CachedChapterIndex {
  LocalCacheManagement(this.db, this.coordinator, this.images, {this.users});
  final CacheDatabase db;
  final UserDatabase? users;
  final CacheCoordinator coordinator;
  final PersistentImageRepository images;
  @override
  ReadingPrefetch? prefetch;
  static const _tables = ['novel_cache', 'catalog_cache', 'chapter_cache'];
  final _maintenance = StreamController<void>.broadcast();
  Future<void>? _pruning;
  DateTime? _lastPrune;
  bool _closed = false;

  @override
  Stream<void> get maintenanceChanges => _maintenance.stream;

  @override
  void Function() pinChapter(ChapterKey key) {
    final releaseBook = coordinator.pin(key.novelKey);
    final releaseChapter = coordinator.pin(
      NovelRecordStore.recordId('chapter_cache', key.novelKey, key.chapterId),
    );
    return () {
      releaseChapter();
      releaseBook();
    };
  }

  Future<void> pruneBrowsing() async {
    final library = users;
    if (_closed || library == null) return;
    if (_pruning case final running?) return running;
    final now = coordinator.now();
    final previous = _lastPrune;
    if (previous != null &&
        !now.isBefore(previous) &&
        now.difference(previous) < const Duration(days: 1)) {
      return;
    }
    _lastPrune = now;
    final cutoff = now.subtract(coordinator.policy.browsingRetention);
    await (_pruning = _pruneBefore(library, cutoff).whenComplete(() {
      _pruning = null;
    }));
  }

  Future<void> _pruneBefore(UserDatabase library, DateTime cutoff) async {
    final removed = await coordinator.exclusive(() async {
      final candidates = await db
          .customSelect(
            'SELECT source_id, novel_id FROM ('
            '${_tables.map((table) => 'SELECT source_id, novel_id, last_access_at FROM $table').join(' UNION ALL ')}'
            ') WHERE source_id<>? GROUP BY source_id, novel_id '
            'HAVING MAX(last_access_at)<=?',
            variables: [
              Variable(LocalBookIdentity.sourceId.value),
              Variable(cutoff.millisecondsSinceEpoch),
            ],
          )
          .get();
      if (candidates.isEmpty) return false;
      // Keep the ownership snapshot stable until the cache deletion commits.
      return library.transaction(() async {
        final kept =
            (await library
                    .customSelect(
                      'SELECT source_id, novel_id FROM bookshelf '
                      'UNION SELECT source_id, novel_id FROM reading_progress '
                      'UNION SELECT source_id, novel_id FROM user_bookmarks',
                    )
                    .get())
                .map(
                  (row) => (
                    row.read<String>('source_id'),
                    row.read<String>('novel_id'),
                  ),
                )
                .toSet();
        return db.transaction(() async {
          var removed = false;
          for (final row in candidates) {
            final identity = (
              row.read<String>('source_id'),
              row.read<String>('novel_id'),
            );
            if (kept.contains(identity)) continue;
            final key = NovelKey(
              sourceId: SourceId(identity.$1),
              novelId: identity.$2,
            );
            if (coordinator.isPinned(key)) continue;
            await _delete(key);
            removed = true;
          }
          return removed;
        });
      });
    });
    if (removed) {
      if (!_closed) _maintenance.add(null);
      await images.maintain();
    }
  }

  Future<void> close() async {
    _closed = true;
    // The initiating lifecycle call reports maintenance errors.
    await _pruning?.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    await _maintenance.close();
  }

  @override
  Future<Result<Set<ChapterKey>>> cachedChapters(NovelKey novel) async {
    try {
      final rows = await db
          .customSelect(
            'SELECT chapter_id FROM chapter_cache WHERE source_id=? AND novel_id=? AND codec_version=1',
            variables: [
              Variable(novel.sourceId.value),
              Variable(novel.novelId),
            ],
          )
          .get();
      return Success({
        for (final row in rows)
          ChapterKey(
            novelKey: novel,
            chapterId: row.read<String>('chapter_id'),
          ),
      });
    } catch (_) {
      return Failure(
        AppFailure(kind: FailureKind.cache, operation: Operation.libraryRead),
      );
    }
  }

  @override
  Future<Result<CacheOverview>> inspect({NovelKey? novel}) async {
    final generation = coordinator.generation;
    try {
      final filter = novel == null ? '' : ' WHERE source_id=? AND novel_id=?';
      final vars = <Variable>[
        if (novel != null) ...[
          Variable(novel.sourceId.value),
          Variable(novel.novelId),
        ],
      ];
      var textBytes = 0;
      for (final table in _tables) {
        final row = await db
            .customSelect(
              'SELECT COALESCE(SUM(byte_size),0) AS total FROM $table$filter',
              variables: vars,
            )
            .getSingle();
        textBytes += row.read<int>('total');
      }
      // A valid JSON payload can still have an unsupported outer codec.
      final readableFilter =
          '$filter${novel == null ? " WHERE" : " AND"} codec_version=1';
      final chapterRows = await db
          .customSelect(
            'SELECT payload FROM chapter_cache$readableFilter',
            variables: vars,
          )
          .get();
      final chapters = <CachedChapter>[];
      final persisted = <MediaRef, bool>{};
      final books = <NovelKey, String>{};
      final covers = <NovelKey, MediaRef>{};
      final details = await db
          .customSelect(
            'SELECT payload FROM novel_cache$readableFilter',
            variables: vars,
          )
          .get();
      for (final row in details) {
        try {
          final detail = RecordCodec.readDetail(row.read<String>('payload'));
          books[detail.summary.key] = detail.summary.title;
          if (detail.summary.cover case final cover?) {
            covers[detail.summary.key] = cover;
          }
        } catch (_) {
          /* Invalid metadata is not a readable book. */
        }
      }
      for (final row in chapterRows) {
        ChapterContent content;
        try {
          content = RecordCodec.readChapter(row.read<String>('payload'));
        } catch (_) {
          continue;
        }
        final refs = content.blocks.expand((b) => b.mediaRefs).toSet();
        var saved = 0;
        for (final ref in refs) {
          if (!persisted.containsKey(ref)) {
            final result = await images.load(
              ref,
              mode: ReadMode.cacheOnly,
              cancellation: CancellationSource().token,
            );
            persisted[ref] = false;
            if (result case Success(:final value)) {
              try {
                persisted[ref] =
                    value.value.persistence == MediaPersistence.persistedLocal;
              } finally {
                await value.value.close();
              }
            }
          }
          if (persisted[ref]!) saved++;
        }
        chapters.add(
          CachedChapter(
            key: content.key,
            title: content.title,
            imageCount: refs.length,
            savedImages: saved,
          ),
        );
        books.putIfAbsent(content.key.novelKey, () => content.title);
      }
      if (chapters.length > 1) {
        // Skip catalog payloads for books with fewer than two cached chapters.
        final catalogs = await db
            .customSelect(
              'SELECT source_id, novel_id, payload FROM catalog_cache$readableFilter '
              'AND EXISTS (SELECT 1 FROM chapter_cache c '
              'WHERE c.source_id=catalog_cache.source_id '
              'AND c.novel_id=catalog_cache.novel_id AND c.codec_version=1 '
              'LIMIT 1 OFFSET 1)',
              variables: vars,
            )
            .get();
        _orderChapters(chapters, catalogs);
      }
      final imageRows = await db
          .customSelect(
            novel == null
                ? 'SELECT COALESCE(SUM(byte_size),0) AS total FROM image_cache'
                : 'SELECT COALESCE(SUM(byte_size),0) AS total FROM image_cache WHERE cache_key IN (SELECT cache_key FROM image_owners WHERE source_id=? AND novel_id=?)',
            variables: vars,
          )
          .getSingle();
      if (coordinator.generation != generation) {
        return Failure(AppFailure.cancelled(Operation.libraryRead));
      }
      return Success(
        CacheOverview(
          textBytes: textBytes,
          imageBytes: imageRows.read<int>('total'),
          chapters: chapters,
          books: books,
          covers: covers,
        ),
      );
    } catch (_) {
      return Failure(
        AppFailure(kind: FailureKind.cache, operation: Operation.libraryRead),
      );
    }
  }

  // Reorder only each book's original slots. Entries absent from a stale
  // catalog follow known chapters in their original order.
  void _orderChapters(List<CachedChapter> chapters, List<QueryRow> catalogs) {
    final slots = <NovelKey, List<int>>{};
    for (var i = 0; i < chapters.length; i++) {
      (slots[chapters[i].key.novelKey] ??= []).add(i);
    }
    for (final row in catalogs) {
      final Catalog catalog;
      try {
        catalog = RecordCodec.readCatalog(row.read<String>('payload'));
      } catch (_) {
        // A damaged catalog must not hide readable chapters.
        continue;
      }
      final key = catalog.novelKey;
      if (key.sourceId.value != row.read<String>('source_id') ||
          key.novelId != row.read<String>('novel_id')) {
        continue;
      }
      final indices = slots[key];
      if (indices == null || indices.length < 2) continue;
      final remaining = {for (final i in indices) chapters[i].key: chapters[i]};
      var next = 0;
      for (final entry in catalog.flatChapters) {
        final chapter = remaining.remove(entry.key);
        if (chapter != null) chapters[indices[next++]] = chapter;
      }
      for (final chapter in remaining.values) {
        chapters[indices[next++]] = chapter;
      }
    }
  }

  @override
  Future<Result<void>> clear({NovelKey? novel}) async {
    coordinator.invalidate();
    images.network.invalidate();
    try {
      await coordinator.exclusive(() => db.transaction(() => _delete(novel)));
      await images.maintain();
      return const Success(null);
    } catch (_) {
      return Failure(
        AppFailure(kind: FailureKind.cache, operation: Operation.libraryWrite),
      );
    }
  }

  Future<void> _delete(NovelKey? novel) async {
    const byBook = ' WHERE source_id=? AND novel_id=?';
    final filter = novel == null ? '' : byBook;
    final args = <Object?>[if (novel != null) ...novel.identityFields];
    for (final table in _tables) {
      await db.customStatement('DELETE FROM $table$filter', args);
    }
    if (novel == null) {
      await db.customStatement('DELETE FROM image_cache');
    } else {
      await db.customStatement(
        'DELETE FROM image_cache WHERE cache_key IN '
        '(SELECT cache_key FROM image_owners$byBook) '
        'AND NOT EXISTS (SELECT 1 FROM image_owners '
        'WHERE cache_key=image_cache.cache_key AND (source_id,novel_id)<>(?,?))',
        [...args, ...args],
      );
    }
    await db.customStatement('DELETE FROM image_owners$filter', args);
  }
}
