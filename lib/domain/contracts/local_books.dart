import 'dart:typed_data';
import '../content_identity.dart';
import '../models/models.dart';
import 'cancellation.dart';
import 'result.dart';
import 'local_book_decoder.dart';
import 'local_content_links.dart';
import '../local_chapter_progress.dart';

enum LocalBookFormat { txt, epub }

/// Reserved namespace. IDs never contain an external path or a display title.
abstract final class LocalBookIdentity {
  static final sourceId = SourceId('local');
  static NovelKey book(String sha256) {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sha256)) {
      throw ArgumentError('Invalid file digest');
    }
    return NovelKey(sourceId: sourceId, novelId: sha256);
  }

  /// TXT: original section start code-point offset; EPUB: normalized spine href.
  /// Parser versions must preserve this policy, never use rendered pages.
  static ChapterKey epubOccurrence(NovelKey book, String path, int occurrence) {
    if (occurrence < 0) throw ArgumentError('Negative occurrence');
    return occurrence == 0
        ? chapter(book, 'epub:$path')
        : ChapterKey(
            novelKey: book,
            chapterId: ContentIdentity.digest('local-epub-occurrence', [
              path,
              occurrence,
            ]),
          );
  }

  static ChapterKey chapter(NovelKey book, String locator) => ChapterKey(
    novelKey: book,
    chapterId: ContentIdentity.digest('local-chapter', [locator]),
  );
}

final class LocalBookContent {
  LocalBookContent({
    required this.detail,
    required this.catalog,
    required Iterable<ChapterContent> chapters,
    Iterable<LocalNavigationEntry> navigation = const [],
    this.txtEncoding,
    Iterable<ChapterContent> auxiliaryChapters = const [],
    Iterable<LocalContentLink> links = const [],
    Iterable<ChapterKey>? readingOrder,
  }) : chapters = List.unmodifiable(chapters),
       navigation = List.unmodifiable(navigation),
       auxiliaryChapters = List.unmodifiable(auxiliaryChapters),
       links = List.unmodifiable(links),
       readingOrder = readingOrder == null
           ? null
           : List.unmodifiable(readingOrder);

  /// Lookup includes auxiliary documents; continuous reading never adds them.
  late final Map<ChapterKey, ChapterContent> chaptersByKey = Map.unmodifiable({
    for (final c in chapters) c.key: c,
    for (final c in auxiliaryChapters) c.key: c,
  });
  late final List<ChapterKey> effectiveReadingOrder =
      readingOrder ?? List.unmodifiable(catalog.flatChapters.map((c) => c.key));
  late final BookProgressMetrics progressMetrics = _buildMetrics();
  BookProgressMetrics _buildMetrics() {
    final metrics = BookProgressMetrics(
      revision: catalog.revision,
      order: effectiveReadingOrder,
      weights: effectiveReadingOrder.map(
        (key) => chaptersByKey[key]?.blocks.length ?? 0,
      ),
    );
    if (auxiliaryChapters.any((c) => metrics.ordinal(c.key) != null)) {
      throw ArgumentError('Invalid book weights');
    }
    return metrics;
  }

  late final _linksBySource = _groupLinks();
  Map<ChapterKey, List<LocalContentLink>> _groupLinks() {
    final groups = <ChapterKey, List<LocalContentLink>>{};
    for (final link in links) {
      (groups[link.source] ??= []).add(link);
    }
    return groups;
  }

  List<LocalContentLink> linksFrom(ChapterKey source) =>
      List.of(_linksBySource[source] ?? const []);

  final List<ChapterContent> auxiliaryChapters;
  final List<LocalContentLink> links;
  final List<ChapterKey>? readingOrder;
  final TxtEncoding? txtEncoding;
  final NovelDetail detail;
  final Catalog catalog;
  final List<ChapterContent> chapters;
  final List<LocalNavigationEntry> navigation;
}

final class LocalBookRecord {
  const LocalBookRecord({
    required this.content,
    required this.format,
    required this.importedAt,
  });
  final LocalBookContent content;
  final LocalBookFormat format;
  final DateTime importedAt;
}

enum LocalBookImportDisposition { created, existing }

/// Outcome of this import attempt, separate from the persisted book record.
final class LocalBookImportResult {
  const LocalBookImportResult({required this.book, required this.disposition});
  final LocalBookRecord book;
  final LocalBookImportDisposition disposition;
}

/// Valid only during the awaited parser callback. No paths or platform handles.
abstract interface class LocalImportSession {
  NovelKey get key;
  Stream<List<int>> openOriginal();
  Future<MediaRef> writeMedia(Stream<List<int>> bytes);
}

typedef LocalBookParser =
    Future<LocalBookContent> Function(LocalImportSession session);

/// Own one store per app lifetime; close before closing the user database.
/// Import publishes atomically after parsing. Existing files win on duplicates.
/// A committed success remains authoritative after cancellation.
abstract interface class LocalBookStore {
  Future<Result<LocalBookImportResult>> importBook({
    required Stream<List<int>> bytes,
    required LocalBookFormat format,
    required LocalBookParser parse,
    bool addToShelf = false,
    required CancellationToken cancellation,
  });
  Future<Result<LocalBookRecord?>> read(
    NovelKey key, {
    required CancellationToken cancellation,
  });
  Future<Result<Uint8List>> readMedia(
    MediaRef ref, {
    required CancellationToken cancellation,
  });
  Future<void> close();
}

final class LocalBookInfo {
  const LocalBookInfo({
    required this.key,
    required this.title,
    required this.format,
    required this.importedAt,
    this.autoReparseIssue,
  });
  final LocalAutoReparseIssue? autoReparseIssue;
  final NovelKey key;
  final String title;
  final LocalBookFormat format;
  final DateTime importedAt;
}

final class LocalBookDeletion {
  const LocalBookDeletion({this.cleanupPending = false});
  final bool cleanupPending;
}

/// Separate from removing a shelf entry: deleting also removes owned files and
/// progress, and invalidates outstanding progress sessions atomically.
abstract interface class LocalBookManagement {
  Stream<Result<List<LocalBookInfo>>> watchBooks();
  Future<Result<LocalBookDeletion>> deleteBook(
    NovelKey key, {
    required CancellationToken cancellation,
  });
}

abstract interface class LocalNavigationRepository {
  Future<Result<List<LocalNavigationEntry>>> loadNavigation(
    NovelKey key, {
    required CancellationToken cancellation,
  });
}

/// Optional offline rendition alongside immutable semantic chapter content.
/// HTML is inert, self-contained and bounded by the data layer; never a URL.
abstract interface class LocalPagePresentationRepository {
  Future<Result<String?>> loadPagePresentation(
    ChapterKey chapter, {
    required CancellationToken cancellation,
  });
}

/// Emitted before manual maintenance; consumers must retire old reading controllers.
abstract interface class LocalBookInvalidation {
  Stream<NovelKey> get invalidations;
  Stream<NovelKey> get changes;
}

final class LocalReparseResult {
  const LocalReparseResult({
    required this.approximate,
    this.cleanupPending = false,
  });
  final bool approximate;
  final bool cleanupPending;
}

abstract interface class LocalBookReparse implements LocalBookInvalidation {
  /// TXT reuses its saved encoding unless overridden or [reviewText] is set.
  Future<Result<LocalReparseResult>> reparseBook(
    NovelKey key, {
    required ChooseTxtEncoding chooseEncoding,
    TxtEncoding? encoding,
    bool reviewText = false,
    required CancellationToken cancellation,
  });
}

/// Reader-only metadata; shelf/home never request complete local content.
abstract interface class LocalBookProgressRepository {
  Future<Result<BookProgressMetrics>> loadProgressMetrics(
    NovelKey key, {
    required CancellationToken cancellation,
  });
}

/// Optional Reader-only snapshot, derived from the already imported manifest.
/// Null means TXT; an EPUB index may have no reliable logical sections.
abstract interface class LocalLogicalChapterRepository {
  Future<Result<LocalChapterProgressIndex?>> loadLogicalChapters(
    NovelKey key, {
    required CancellationToken cancellation,
  });
}

/// Passive management-page reasons; successful upgrades have no marker.
enum LocalAutoReparseIssue {
  approximatePosition,
  ambiguousEncoding,
  originalCorrupt,
  lowStorage,
  storageWrite,
  interrupted,
  timeout,
  other,
}

/// Acquired before the first published read; held through final progress flush.
abstract interface class LocalBookUse {
  Future<void> release({bool? progressSaved});
}

abstract interface class LocalBookUsage {
  Future<LocalBookUse?> acquireBookUse(
    NovelKey key, {
    required CancellationToken cancellation,
  });
}
