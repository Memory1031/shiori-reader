import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/capabilities.dart';
import '../../shared/widgets/app_scaffold.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../../shared/widgets/reading_catalog_row.dart';
import '../../shared/widgets/controller_scope.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/catalog_browsing.dart';
import 'catalog_controller.dart';

Future<ChapterKey?> openCatalog(
  BuildContext context, {
  required NovelKey novel,
  required NovelRepository repository,
  ChapterKey? current,
}) {
  Widget builder(BuildContext context) =>
      CatalogScreen(novel: novel, repository: repository, current: current);
  const settings = RouteSettings(name: '/catalog');
  return Navigator.of(context).push<ChapterKey>(
    platformPageRoute(context, builder: builder, settings: settings),
  );
}

class CatalogScreen extends StatelessWidget {
  const CatalogScreen({
    super.key,
    required this.novel,
    required this.repository,
    this.current,
  });
  final NovelKey novel;
  final NovelRepository repository;
  final ChapterKey? current;
  @override
  Widget build(BuildContext context) => ControllerScope<CatalogController>(
    key: ValueKey((novel, repository)),
    create: () => CatalogController(repository: repository, novel: novel),
    builder: (context, controller) => AppScaffold(
      title: AppLocalizations.of(context).catalogTitle,
      actions: [
        IconButton(
          onPressed: controller.canLoad ? controller.refreshCatalog : null,
          tooltip: AppLocalizations.of(context).detailRefresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: controller.loaded == null
          ? controller.loading
                ? const LoadingView()
                : controller.failure != null
                ? FailureView(
                    failure: controller.failure!,
                    onRetry: controller.load,
                  )
                : TextButton(
                    onPressed: controller.load,
                    child: Text(AppLocalizations.of(context).retryAction),
                  )
          : Column(
              children: [
                if (controller.loading) const LinearProgressIndicator(),
                if (controller.loaded!.isStale)
                  Text(AppLocalizations.of(context).catalogStale),
                if (controller.failure != null)
                  Flexible(
                    child: FailureView(
                      failure: controller.failure!,
                      onRetry: controller.refreshCatalog,
                      retryAvailable: controller.canLoad,
                    ),
                  ),
                Expanded(
                  flex: 3,
                  child: CatalogView(
                    catalog: controller.loaded!.value,
                    current: current,
                    onSelect: (key) => Navigator.of(context).pop(key),
                  ),
                ),
              ],
            ),
    ),
  );
}

/// Only visible rows build widgets. Lightweight row identities preserve source order.
class CatalogView extends StatefulWidget {
  const CatalogView({
    super.key,
    required this.catalog,
    required this.onSelect,
    this.current,
    this.browsing,
    this.inReader = false,
    this.chapterBuilder,
    this.cachedChapters,
  });
  final Catalog catalog;
  final CatalogBrowsingState? browsing;
  final bool inReader;
  final Set<ChapterKey>? cachedChapters;

  /// Optional choice rows reuse the volume folds and lazy viewport without
  /// applying the navigation list's optimistic selection.
  /// The next chapter is null at the end of a volume.
  final Widget Function(Chapter chapter, Chapter? next, VoidCallback select)?
  chapterBuilder;
  final ChapterKey? current;
  final ValueChanged<ChapterKey> onSelect;
  @override
  State<CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends State<CatalogView>
    with CatalogViewport<CatalogView> {
  final _collapsed = <String>{};
  ChapterKey? _selected;
  bool _endAnchor = false;
  bool _locating = false;
  Object? _origin;
  Object _identity(Object row) =>
      row is Volume ? row.groupId : (row as Chapter).key;

  @override
  void didUpdateWidget(CatalogView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.catalog.novelKey != widget.catalog.novelKey) {
      _collapsed.clear();
      _selected = null;
    }
    _collapsed.removeWhere(
      (id) => !widget.catalog.volumes.any((v) => v.groupId == id),
    );
    if (_selected != null &&
        !widget.catalog.flatChapters.any((c) => c.key == _selected)) {
      _selected = null;
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _build);

  Widget _build(BuildContext context, BoxConstraints bounds) {
    final browsing = widget.browsing;
    final changed = configureCatalog(context, bounds.biggest, browsing, (
      widget.catalog.revision,
      widget.current,
    ));
    if (ownedBrowsing case final state?) {
      _collapsed
        ..clear()
        ..addAll(state.collapsed);
    }
    final strings = AppLocalizations.of(context);
    if (widget.catalog.flatChapters.isEmpty) {
      return EmptyView(message: strings.catalogEmpty);
    }
    final rows = <Object>[];
    Volume? foldedCurrent;
    for (final volume in widget.catalog.volumes) {
      if (!volume.isSynthetic) rows.add(volume);
      if (volume.isSynthetic || !_collapsed.contains(volume.groupId)) {
        rows.addAll(volume.chapters);
      } else if (widget.inReader &&
          widget.current != null &&
          volume.chapters.any((chapter) => chapter.key == widget.current)) {
        foldedCurrent = volume;
      }
    }
    Widget buildRow(BuildContext context, int index) {
      final row = rows[index];
      if (row is Volume) {
        final collapsed = _collapsed.contains(row.groupId);
        final afterVolume = index > 0 && rows[index - 1] is Volume;
        return Padding(
          padding: EdgeInsets.only(
            top: index == 0
                ? 0
                : afterVolume
                ? ShioriSpace.small
                : widget.chapterBuilder != null
                ? ShioriSpace.medium * 2
                : ShioriSpace.item,
            bottom: collapsed ? 0 : ShioriSpace.small - BookListItem.gap,
          ),
          child: Material(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: .05),
            borderRadius: BorderRadius.circular(ShioriShape.control),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: ShioriSpace.medium,
              ),
              minTileHeight: widget.inReader ? kMinInteractiveDimension : 44,
              dense: !widget.inReader,
              leading: Container(
                width: 3,
                height: 18,
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: .5),
                  borderRadius: BorderRadius.circular(ShioriShape.indicator),
                ),
              ),
              minLeadingWidth: 3,
              horizontalTitleGap: 10,
              titleTextStyle: Theme.of(context).textTheme.titleSmall,
              key: ValueKey(('volume', row.groupId)),
              title: Text(row.title ?? strings.catalogUnnamedVolume),
              trailing: Icon(
                _collapsed.contains(row.groupId)
                    ? Icons.expand_more
                    : Icons.expand_less,
              ),
              onTap: () => setState(() {
                if (!_collapsed.add(row.groupId)) {
                  _collapsed.remove(row.groupId);
                }
                if (ownedBrowsing case final state?) {
                  // Folded rows change the index space before the next layout.
                  state.position = null;
                  state.collapsed
                    ..clear()
                    ..addAll(_collapsed);
                  rememberCatalog();
                }
              }),
            ),
          ),
        );
      }
      final chapter = row as Chapter;
      final nextRow = index + 1 < rows.length ? rows[index + 1] : null;
      if (widget.chapterBuilder case final build?) {
        return build(
          chapter,
          nextRow is Chapter ? nextRow : null,
          () => widget.onSelect(chapter.key),
        );
      }
      final activeKey = _selected ?? widget.current;
      final selected = chapter.key == activeKey;
      void select() {
        setState(() => _selected = chapter.key);
        widget.onSelect(chapter.key);
      }

      if (widget.inReader) {
        return readingCatalogRow(
          key: ValueKey(chapter.key),
          title: chapter.title,
          ordinal: chapter.ordinal + 1,
          showDivider: nextRow is Chapter && nextRow.key != activeKey,
          selected: selected,
          unavailable:
              !selected &&
              widget.cachedChapters?.contains(chapter.key) == false,
          onTap: select,
        );
      }
      final isVolumeEnd = nextRow == null || nextRow is Volume;
      final nextSelected = nextRow is Chapter && nextRow.key == activeKey;
      final ordinalLabel = '${chapter.ordinal + 1}'.padLeft(2, '0');
      return Padding(
        padding: EdgeInsets.only(top: index == 0 ? 0 : ShioriSpace.tight / 2),
        child: BookListItem(
          key: ValueKey(chapter.key),
          minHeight: 0,
          selected: selected,
          showDivider: !isVolumeEnd && !nextSelected,
          backgroundColor: Colors.transparent,
          onTap: select,
          child: Builder(
            builder: (context) {
              final theme = Theme.of(context);
              final colors = theme.colorScheme;
              final highlighted = BookListItem.activeOf(context) && !selected;
              return Tooltip(
                message: chapter.title,
                child: Row(
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: selected
                              ? colors.primary.withValues(alpha: .12)
                              : colors.onSurface.withValues(alpha: .06),
                          borderRadius: BorderRadius.circular(
                            ShioriShape.cover,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ShioriSpace.small - 2,
                            vertical: ShioriSpace.tight,
                          ),
                          child: Center(
                            widthFactor: 1,
                            heightFactor: 1,
                            child: selected
                                ? Icon(
                                    Icons.bookmark,
                                    size: 16,
                                    color: colors.primary,
                                  )
                                : Text(
                                    ordinalLabel,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: ShioriSpace.medium),
                    Expanded(
                      child: Text(
                        chapter.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.5,
                          color: highlighted ? colors.primary : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: ShioriSpace.small),
                    Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
    }

    // Open at the current chapter without measuring the unseen prefix; rows
    // before the centre sliver grow upwards and stay lazily built.
    final match = widget.current == null
        ? -1
        : rows.indexWhere((row) => row is Chapter && row.key == widget.current);
    final folded = foldedCurrent;
    var anchor = folded == null
        ? (match < 0 ? 0 : match)
        : rows.indexOf(folded);
    var reset = changed || catalogScroll == null;
    if (!reset && browsing != null) {
      final old = rows.indexWhere((row) => _identity(row) == _origin);
      if (old < 0) {
        reset = true;
        ownedBrowsing?.position = null;
      } else {
        anchor = old;
      }
    }
    if (reset) {
      final restored = ownedBrowsing?.position;
      if (restored != null &&
          restored.center >= 0 &&
          restored.center < rows.length) {
        anchor = restored.center;
      }
      _origin = _identity(rows[anchor]);
      _endAnchor = restored != null && anchor > 0;
      // A choice often follows the current article. Leave room above it for
      // that row and the volume heading, without measuring the entire prefix.
      final contextAbove = widget.chapterBuilder != null
          ? bounds.maxHeight * .6
          : _locating
          ? bounds.maxHeight / 3
          : 0.0;
      useCatalogScroll(
        ScrollController(
          initialScrollOffset:
              restored?.offset ?? (anchor > 0 ? -contextAbove : 0),
          keepScrollOffset: browsing == null,
        ),
      );
      if (widget.chapterBuilder != null && restored == null && anchor > 0) {
        final scroll = catalogScroll!;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _alignChoices(scroll),
        );
      }
      _locating = false;
    }
    final trackCurrent = widget.inReader && widget.chapterBuilder == null;
    return catalogViewport(
      key: ValueKey((
        widget.catalog.novelKey,
        widget.current,
        browsing,
        browsing?.revision,
        browsing == null ? null : _origin,
        widget.inReader ? catalogScroll : null,
      )),
      currentIndex: trackCurrent ? match : null,
      onLocate: !trackCurrent || (match < 0 && folded == null)
          ? null
          : () {
              _locating = true;
              if (folded != null) {
                _collapsed.remove(folded.groupId);
                ownedBrowsing?.collapsed.remove(folded.groupId);
              }
            },
      center: anchor,
      endAnchor: _endAnchor,
      count: rows.length,
      row: buildRow,
      padding: const EdgeInsets.only(bottom: 4),
    );
  }

  // The picker opens around its target. Snap the top to the nearest laid-out
  // row boundary without pushing the target below the viewport.
  void _alignChoices(ScrollController scroll) {
    if (!mounted || scroll != catalogScroll || !scroll.hasClients) return;
    final before = precedingRows, after = followingRows;
    final following = after is RenderSliverPadding ? after.child : after;
    if (before is! RenderSliverMultiBoxAdaptor ||
        following is! RenderSliverMultiBoxAdaptor) {
      return;
    }
    final target = following.firstChild;
    if (target == null) return;
    final position = scroll.position;
    final space = position.viewportDimension - target.size.height;
    var best = 0.0;
    for (
      var row = before.firstChild;
      row != null;
      row = before.childAfter(row)
    ) {
      final offset = RenderAbstractViewport.of(
        row,
      ).getOffsetToReveal(row, 0).offset;
      if (-offset > space) break;
      if ((offset - position.pixels).abs() < (best - position.pixels).abs()) {
        best = offset;
      }
    }
    final aligned = best.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (aligned != position.pixels) scroll.jumpTo(aligned);
  }
}
