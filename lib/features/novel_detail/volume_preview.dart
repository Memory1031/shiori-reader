import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../domain/local_chapter_progress.dart';
import '../../shared/local_navigation_title.dart';
import '../../domain/contracts/local_book_decoder.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../../shared/widgets/controller_scope.dart';
import '../../shared/widgets/state_views.dart';
import 'catalog_controller.dart';

/// The book's whole catalog as slivers, scrolled with the rest of the
/// details and built lazily. Source group and chapter identities are
/// preserved, including full-volume posts.
///
/// Lay it out [BookListItem.inset] wider than the section on each side:
/// row tints reach past the section edge while row text and everything
/// else stays on it.
class VolumePreview extends StatelessWidget {
  const VolumePreview({
    super.key,
    required this.novel,
    required this.repository,
    this.progress,
    this.onChapter,
    this.onTarget,
  });
  final NovelKey novel;
  final NovelRepository repository;
  final ReadingProgress? progress;
  final ValueChanged<ChapterKey>? onChapter;
  final ValueChanged<LocalNavigationEntry>? onTarget;

  @override
  Widget build(BuildContext context) => ControllerScope<CatalogController>(
    key: ValueKey((novel, repository)),
    create: () => CatalogController(
      repository: repository,
      novel: novel,
      initialMode: ReadMode.cacheOnly,
      fetchMissingOnInit: novel.sourceId != LocalBookIdentity.sourceId,
    ),
    builder: (context, controller) {
      final l = AppLocalizations.of(context);
      final catalog = controller.loaded?.value;
      final online = novel.sourceId != LocalBookIdentity.sourceId;
      final localNavigation =
          novel.sourceId == LocalBookIdentity.sourceId &&
              repository is LocalNavigationRepository
          ? repository as LocalNavigationRepository
          : null;
      if (localNavigation != null) {
        return _LocalNavigationPreview(
          novel: novel,
          repository: localNavigation,
          updateGeneration: controller.updateGeneration,
          progress: progress,
          onTarget: onTarget,
          onChapter: onChapter,
        );
      }
      final chapters = catalog?.volumes.fold<int>(
        0,
        (count, volume) => count + volume.chapters.length,
      );
      return SliverMainAxisGroup(
        slivers: [
          _boxed(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CatalogHeader(
                  count: chapters == null
                      ? null
                      : l.detailChapterCount(chapters),
                  online: online ? controller : null,
                ),
                if (controller.loading) const LinearProgressIndicator(),
                if (controller.failure case final failure?
                    when online || failure.context != FailureContext.cacheMiss)
                  Text(
                    failureMessage(l, failure),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          if (catalog == null && !online)
            _boxed(
              TextButton.icon(
                onPressed: controller.canLoad ? controller.load : null,
                icon: const Icon(Icons.auto_stories_outlined),
                label: Text(l.volumesLoad),
              ),
            )
          else if (catalog == null &&
              !controller.loading &&
              controller.failure != null &&
              controller.failure!.retryPolicy != RetryPolicy.never)
            _boxed(
              RetryAction(
                failure: controller.failure!,
                available: controller.canLoad,
                onRetry: controller.load,
                textOnly: true,
              ),
            )
          else if (catalog == null)
            const SliverToBoxAdapter(child: SizedBox.shrink())
          else if (catalog.flatChapters.isEmpty)
            _boxed(EmptyView(message: l.catalogEmpty))
          else
            _rows(catalog),
        ],
      );
    },
  );

  /// Every volume heading and chapter row, built as they scroll into view.
  Widget _rows(Catalog catalog) {
    final items = <Object>[
      for (final volume in catalog.volumes)
        if (volume.chapters.isNotEmpty) ...[
          if (!volume.isSynthetic) volume,
          ...volume.chapters,
        ],
    ];
    return SliverList.builder(
      itemCount: items.length,
      itemBuilder: (context, i) => switch (items[i]) {
        final Volume volume => _VolumeHeading(
          title:
              volume.title ?? AppLocalizations.of(context).catalogUnnamedVolume,
          first: i == 0,
        ),
        final chapter as Chapter => _PreviewRow(
          key: ValueKey(('preview-chapter', chapter.key)),
          title: chapter.title,
          current: chapter.key == progress?.chapterKey,
          showDivider:
              i + 1 < items.length &&
              items[i + 1] is Chapter &&
              (items[i + 1] as Chapter).key != progress?.chapterKey,
          onTap: onChapter == null ? null : () => onChapter!(chapter.key),
        ),
      },
    );
  }
}

/// [child] as a sliver on the section, inside the rows' bleed.
Widget _boxed(Widget child) => SliverToBoxAdapter(
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: BookListItem.inset),
    child: child,
  ),
);

class _CatalogHeader extends StatelessWidget {
  const _CatalogHeader({this.count, this.online});

  final String? count;
  final CatalogController? online;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fetched = online?.loaded?.fetchedAt;
    final time = fetched == null
        ? null
        : strings.catalogLastFetched(
            DateFormat.yMd(
              Localizations.localeOf(context).toString(),
            ).add_Hm().format(fetched.toLocal()),
          );
    return LayoutBuilder(
      builder: (context, bounds) {
        final showTime =
            time != null &&
            bounds.maxWidth >= MediaQuery.textScalerOf(context).scale(500);
        final total = count == null
            ? null
            : Text(count!, style: theme.textTheme.bodySmall);
        return Padding(
          padding: const EdgeInsets.only(bottom: ShioriSpace.small),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  alignment: showTime
                      ? WrapAlignment.start
                      : WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ShioriSpace.medium,
                  children: [
                    Text(
                      strings.catalogTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                    if (total != null)
                      if (!showTime && time != null)
                        Tooltip(message: time, child: total)
                      else
                        total,
                  ],
                ),
              ),
              if (showTime) Text(time, style: theme.textTheme.bodySmall),
              if (online case final controller?)
                IconButton(
                  key: const ValueKey('detail-catalog-refresh'),
                  tooltip: strings.catalogRefresh,
                  onPressed: controller.canLoad
                      ? controller.refreshCatalog
                      : null,
                  icon: const Icon(Icons.refresh_rounded, size: 21),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _VolumeHeading extends StatelessWidget {
  const _VolumeHeading({required this.title, required this.first});

  final String title;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        BookListItem.inset,
        first ? ShioriSpace.tight : ShioriSpace.item,
        BookListItem.inset,
        ShioriSpace.small,
      ),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            Container(
              width: 3,
              height: 18,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(ShioriShape.indicator),
              ),
            ),
            const SizedBox(width: ShioriSpace.medium),
            Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
          ],
        ),
      ),
    );
  }
}

typedef _Navigation = ({
  List<LocalNavigationEntry> entries,
  LocalChapterProgressIndex? index,
});

/// EPUB navigation labels may differ from the spine document titles. Lists
/// the same entries as the full local contents screen, including fragments.
class _LocalNavigationPreview extends StatefulWidget {
  const _LocalNavigationPreview({
    required this.novel,
    required this.repository,
    required this.updateGeneration,
    required this.progress,
    this.onTarget,
    this.onChapter,
  });
  final NovelKey novel;
  final LocalNavigationRepository repository;
  final int updateGeneration;
  final ReadingProgress? progress;
  final ValueChanged<LocalNavigationEntry>? onTarget;
  final ValueChanged<ChapterKey>? onChapter;

  @override
  State<_LocalNavigationPreview> createState() =>
      _LocalNavigationPreviewState();
}

class _LocalNavigationPreviewState extends State<_LocalNavigationPreview> {
  CancellationSource _request = CancellationSource();
  late Future<Result<_Navigation>> _result = _load();

  Future<Result<_Navigation>> _load() async {
    final token = _request.token;
    final repository = widget.repository;
    final novel = widget.novel;
    try {
      // Use one snapshot for both row identity and EPUB fragment ownership.
      if (widget.progress != null &&
          repository is LocalLogicalChapterRepository) {
        final result = await (repository as LocalLogicalChapterRepository)
            .loadLogicalChapters(novel, cancellation: token);
        if (token.isCancelled) {
          return Failure(AppFailure.cancelled(Operation.catalog));
        }
        if (result case Success(
          value: final index?,
        ) when index.navigation.isNotEmpty) {
          return Success((entries: index.navigation, index: index));
        }
      }
      final navigation = await repository.loadNavigation(
        novel,
        cancellation: token,
      );
      return navigation.map((entries) => (entries: entries, index: null));
    } catch (_) {
      return Failure(
        AppFailure(
          kind: FailureKind.sourceUnavailable,
          operation: Operation.catalog,
          retryPolicy: RetryPolicy.manual,
        ),
      );
    }
  }

  int _currentRow(
    List<(LocalNavigationEntry, int)> rows,
    LocalChapterProgressIndex? index,
  ) {
    final progress = widget.progress;
    if (progress == null) return -1;
    if (index != null) {
      if (index.metrics.revision != progress.catalogRevision) return -1;
      final entry = index
          .sectionAt(progress.chapterKey, progress.position)
          ?.entry;
      return rows.indexWhere((row) => identical(row.$1, entry));
    }
    // Without a logical index only an unambiguous whole chapter can be marked.
    var match = -1;
    for (final (i, (entry, _)) in rows.indexed) {
      if (entry.chapterKey != progress.chapterKey) continue;
      if (match != -1 || entry.blockKey != null) return -1;
      match = i;
    }
    return match;
  }

  @override
  void didUpdateWidget(covariant _LocalNavigationPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.novel != widget.novel ||
        oldWidget.repository != widget.repository ||
        oldWidget.updateGeneration != widget.updateGeneration ||
        oldWidget.progress == null && widget.progress != null) {
      _request.cancel();
      _request = CancellationSource();
      _result = _load();
    }
  }

  @override
  void dispose() {
    _request.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _result,
    builder: (context, snapshot) {
      final l = AppLocalizations.of(context);
      Widget section(Widget content, {String? count}) => SliverMainAxisGroup(
        slivers: [
          _boxed(_CatalogHeader(count: count)),
          content,
        ],
      );
      if (snapshot.connectionState != ConnectionState.done) {
        return section(_boxed(const LinearProgressIndicator()));
      }
      final result = snapshot.data!;
      if (result case Failure(:final failure)) {
        return section(
          _boxed(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(failureMessage(l, failure)),
                TextButton(
                  onPressed: () {
                    _request.cancel();
                    _request = CancellationSource();
                    setState(() {
                      _result = _load();
                    });
                  },
                  child: Text(l.retryAction),
                ),
              ],
            ),
          ),
        );
      }
      final rows = <(LocalNavigationEntry, int)>[];
      void collect(List<LocalNavigationEntry> entries, int depth) {
        for (final entry in entries) {
          rows.add((entry, depth));
          collect(entry.children, depth + 1);
        }
      }

      final (:entries, :index) = (result as Success<_Navigation>).value;
      collect(entries, 0);
      if (rows.isEmpty) {
        return section(_boxed(EmptyView(message: l.catalogEmpty)));
      }

      final current = _currentRow(rows, index);
      final nested = rows.any((row) => row.$2 > 0);
      return section(
        SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final (entry, depth) = rows[i];
            return _PreviewRow(
              key: ValueKey(('preview-local', i)),
              title: localNavigationTitle(entry, l),
              depth: depth,
              parent: entry.children.isNotEmpty,
              current: i == current,
              showDivider: i + 1 < rows.length && i + 1 != current,
              onTap: widget.onTarget != null
                  ? () => widget.onTarget!(entry)
                  : widget.onChapter == null
                  ? null
                  : () => widget.onChapter!(entry.chapterKey),
            );
          },
        ),
        count: nested
            ? l.detailEntryCount(rows.length)
            : l.detailChapterCount(rows.length),
      );
    },
  );
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({
    super.key,
    required this.title,
    required this.current,
    required this.showDivider,
    this.depth = 0,
    this.parent = false,
    this.onTap,
  });
  final String title;
  final int depth;
  final bool current, showDivider, parent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => BookListItem(
    minHeight: kMinInteractiveDimension,
    selected: current ? true : null,
    showDivider: showDivider,
    onTap: onTap,
    child: Builder(
      builder: (context) {
        final theme = Theme.of(context);
        final style = parent
            ? theme.textTheme.titleSmall
            : theme.textTheme.bodyMedium;
        final active = current || BookListItem.activeOf(context);
        return Padding(
          padding: EdgeInsetsDirectional.only(
            start: depth.clamp(0, 4) * ShioriSpace.item,
          ),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 20,
                child: current
                    ? Icon(
                        Icons.menu_book_rounded,
                        size: 18,
                        color: theme.colorScheme.primary,
                      )
                    : null,
              ),
              const SizedBox(width: ShioriSpace.small),
              Expanded(
                child: Text(
                  title,
                  semanticsLabel: current
                      ? AppLocalizations.of(context).detailCurrentChapter(title)
                      : null,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: style?.copyWith(
                    color: active ? theme.colorScheme.primary : null,
                    fontWeight: current ? FontWeight.w600 : null,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
