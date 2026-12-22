import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/contracts/local_book_decoder.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/capabilities.dart';
import '../../shared/local_navigation_title.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../../shared/widgets/reading_catalog_row.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/catalog_browsing.dart';

Future<LocalNavigationEntry?> openLocalCatalog(
  BuildContext context, {
  required NovelKey novel,
  required LocalNavigationRepository repository,
  ChapterKey? current,
}) {
  Widget builder(BuildContext context) => LocalCatalogScreen(
    novel: novel,
    repository: repository,
    current: current,
  );
  const settings = RouteSettings(name: '/local-catalog');
  return Navigator.of(context).push<LocalNavigationEntry>(
    platformPageRoute(context, builder: builder, settings: settings),
  );
}

class LocalCatalogScreen extends StatefulWidget {
  const LocalCatalogScreen({
    super.key,
    required this.novel,
    required this.repository,
    this.current,
  });
  final NovelKey novel;
  final LocalNavigationRepository repository;
  final ChapterKey? current;
  @override
  State<LocalCatalogScreen> createState() => _LocalCatalogScreenState();
}

class _LocalCatalogScreenState extends State<LocalCatalogScreen> {
  final _request = CancellationSource();
  late Future<Result<List<LocalNavigationEntry>>> _result = _load();
  Future<Result<List<LocalNavigationEntry>>> _load() => widget.repository
      .loadNavigation(widget.novel, cancellation: _request.token);
  @override
  void dispose() {
    _request.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).localBookContents)),
    body: SafeArea(
      child: FutureBuilder(
        future: _result,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const LoadingView();
          final result = snapshot.data!;
          if (result case Failure(:final failure)) {
            return FailureView(
              failure: failure,
              onRetry: () => setState(() => _result = _load()),
            );
          }
          return LocalNavigationView(
            entries: (result as Success<List<LocalNavigationEntry>>).value,
            current: widget.current,
            onSelect: (target) => Navigator.pop(context, target),
          );
        },
      ),
    ),
  );
}

class LocalNavigationView extends StatefulWidget {
  const LocalNavigationView({
    super.key,
    required this.entries,
    required this.onSelect,
    this.current,
    this.readingOrder = const [],
    this.selectedEntry,
    this.browsing,
    this.inReader = false,
  });
  final List<LocalNavigationEntry> entries;
  final ValueChanged<LocalNavigationEntry> onSelect;
  final ChapterKey? current;
  final List<ChapterKey> readingOrder;
  final LocalNavigationEntry? selectedEntry;
  final CatalogBrowsingState? browsing;
  final bool inReader;
  @override
  State<LocalNavigationView> createState() => _LocalNavigationViewState();
}

class _LocalNavigationViewState extends State<LocalNavigationView>
    with CatalogViewport<LocalNavigationView> {
  final _currentRow = GlobalKey();
  (ChapterKey?, int, Size, TextScaler, Object?, int?)? _positionTarget;
  int _anchor = 0;
  @override
  void didUpdateWidget(LocalNavigationView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.entries, widget.entries)) _positionTarget = null;
  }

  @override
  Widget build(BuildContext context) {
    final rows = <(LocalNavigationEntry, int)>[];
    void flatten(List<LocalNavigationEntry> list, int depth) {
      for (final item in list) {
        rows.add((item, depth));
        flatten(item.children, depth + 1);
      }
    }

    flatten(widget.entries, 0);
    if (rows.isEmpty) {
      return EmptyView(message: AppLocalizations.of(context).catalogEmpty);
    }
    final targets = {for (final (entry, _) in rows) entry.chapterKey};
    final current = widget.current;
    ChapterKey? selectedChapter = current;
    if (current != null && !targets.contains(current)) {
      selectedChapter = null;
      // A title page's TOC target also owns the following body files, up to
      // the next target in the actual spine, independently of TOC row order.
      for (var i = widget.readingOrder.indexOf(current) - 1; i >= 0; i--) {
        if (targets.contains(widget.readingOrder[i])) {
          selectedChapter = widget.readingOrder[i];
          break;
        }
      }
    }
    final match = rows.indexWhere(
      (row) => widget.selectedEntry != null
          ? identical(row.$1, widget.selectedEntry)
          : row.$1.chapterKey == selectedChapter,
    );
    final hasHierarchy = rows.any((r) => r.$2 > 0);
    bool isRowSelected(int i) => widget.selectedEntry != null
        ? i == match
        : rows[i].$1.chapterKey == selectedChapter;

    Widget buildRow(BuildContext context, int index) {
      final (entry, depth) = rows[index];
      final isSelected = isRowSelected(index);
      final nextIsSelected =
          index + 1 < rows.length && isRowSelected(index + 1);
      final isParent = entry.children.isNotEmpty;
      final nextIsTopParent =
          index + 1 < rows.length &&
          rows[index + 1].$2 == 0 &&
          rows[index + 1].$1.children.isNotEmpty;
      final showDivider =
          index < rows.length - 1 && !nextIsTopParent && !nextIsSelected;
      final title = localNavigationTitle(entry, AppLocalizations.of(context));

      BookListItem standardItem() => BookListItem(
        key: ValueKey(('local-toc', index)),
        minHeight: 0,
        selected: isSelected,
        showDivider: showDivider,
        backgroundColor: Colors.transparent,
        onTap: () => widget.onSelect(entry),
        child: Builder(
          builder: (context) {
            final theme = Theme.of(context);
            final colors = theme.colorScheme;
            final highlighted = BookListItem.activeOf(context) && !isSelected;

            Widget leading;
            if (depth == 0) {
              if (hasHierarchy && !isSelected) {
                leading = SizedBox(
                  width: 28,
                  height: 28,
                  child: Center(
                    child: isParent
                        ? Container(
                            width: 3,
                            height: 16,
                            decoration: BoxDecoration(
                              color: colors.primary.withValues(alpha: .55),
                              borderRadius: BorderRadius.circular(
                                ShioriShape.indicator,
                              ),
                            ),
                          )
                        : Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: colors.onSurfaceVariant.withValues(
                                alpha: .45,
                              ),
                              shape: BoxShape.circle,
                            ),
                          ),
                  ),
                );
              } else {
                final ordinalLabel = '${index + 1}'.padLeft(2, '0');
                leading = ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: isSelected
                          ? colors.primary.withValues(alpha: .12)
                          : colors.onSurface.withValues(alpha: .06),
                      borderRadius: BorderRadius.circular(ShioriShape.cover),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ShioriSpace.small - 2,
                        vertical: ShioriSpace.tight,
                      ),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Opacity(
                              opacity: isSelected ? 0 : 1,
                              child: Text(
                                ordinalLabel,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                Icons.bookmark,
                                size: 16,
                                color: colors.primary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }
            } else {
              leading = SizedBox(
                width: 20,
                height: 20,
                child: Center(
                  child: isSelected
                      ? Icon(Icons.bookmark, size: 16, color: colors.primary)
                      : Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: colors.onSurfaceVariant.withValues(
                              alpha: .45,
                            ),
                            shape: BoxShape.circle,
                          ),
                        ),
                ),
              );
            }

            final baseStyle = depth == 0 && isParent
                ? theme.textTheme.titleSmall
                : theme.textTheme.bodyMedium;

            return Padding(
              padding: EdgeInsetsDirectional.only(
                start: depth.clamp(0, 4) * ShioriSpace.item,
              ),
              child: Row(
                children: [
                  ExcludeSemantics(child: leading),
                  SizedBox(
                    width: depth == 0 ? ShioriSpace.medium : ShioriSpace.small,
                  ),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: baseStyle?.copyWith(
                        height: 1.5,
                        color: highlighted ? colors.primary : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: ShioriSpace.small),
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
      final item = widget.inReader
          ? readingCatalogRow(
              key: ValueKey(('local-toc', index)),
              title: title,
              depth: depth,
              parent: isParent,
              showDivider: showDivider && !isParent,
              ordinal: hasHierarchy ? null : index + 1,
              selected: index == match,
              onTap: () => widget.onSelect(entry),
            )
          : standardItem();
      final tile = index > 0 && depth == 0 && isParent
          ? Padding(
              padding: const EdgeInsets.only(top: ShioriSpace.small),
              child: item,
            )
          : item;
      return index == match
          ? KeyedSubtree(key: _currentRow, child: tile)
          : tile;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final browsing = widget.browsing;
        final changed = configureCatalog(
          context,
          constraints.biggest,
          browsing,
          (widget.entries, widget.readingOrder),
        );
        if (changed) _positionTarget = null;
        final target = (
          current,
          match,
          constraints.biggest,
          MediaQuery.textScalerOf(context),
          browsing,
          browsing?.revision,
        );
        if (_positionTarget != target) {
          _positionTarget = target;
          final restored = ownedBrowsing?.position;
          _anchor = restored?.center ?? 0;
          positioning = restored == null && match > 0;
          useCatalogScroll(
            _LocalCatalogScrollController(
              initialScrollOffset: restored?.offset ?? 0,
              keepScrollOffset: browsing == null,
              precedingRows: () => _anchor > 0 ? precedingRows : null,
            ),
          );
          if (positioning) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || _positionTarget != target) return;
              final rowContext = _currentRow.currentContext;
              if (rowContext != null) {
                final row = rowContext.findRenderObject()!;
                final viewport = RenderAbstractViewport.of(row);
                final position = Scrollable.of(rowContext).position;
                final start = viewport.getOffsetToReveal(row, 0).offset;
                final end = viewport.getOffsetToReveal(row, 1).offset;
                // Leave fully visible rows alone; otherwise show surrounding
                // chapters, clamped by the list's natural start/end bounds.
                if (position.pixels > start || position.pixels < end) {
                  position.ensureVisible(row, alignment: 1 / 3);
                }
                positioning = false;
              } else {
                // The target is beyond the lazily built first screen. Anchor
                // directly there without laying out thousands of preceding rows.
                setState(() {
                  _anchor = match;
                  resetRows();
                });
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted || _positionTarget != target) return;
                  final row = _currentRow.currentContext?.findRenderObject();
                  final following = followingRows;
                  if (row is! RenderBox || following is! RenderSliver) return;
                  final height = constraints.maxHeight;
                  if (height <= 0) return;
                  final tail = following.geometry!.scrollExtent;
                  // Near the end, move the target down enough to fill the
                  // viewport. A centered sliver must not create trailing space.
                  final top = math.max(
                    math.max(0.0, (height - row.size.height) / 3),
                    height - tail,
                  );
                  Scrollable.of(
                    _currentRow.currentContext!,
                  ).position.jumpTo(height - top);
                  positioning = false;
                });
              }
            });
          }
        }
        final anchor = _anchor;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: ShioriSpace.medium),
          child: catalogViewport(
            currentIndex: widget.inReader ? match : null,
            onLocate: widget.inReader && match >= 0
                ? () => _positionTarget = null
                : null,
            key: ValueKey((
              target,
              anchor,
              browsing?.revision,
              widget.inReader ? catalogScroll : null,
            )),
            // A positive end offset keeps scrollbar dragging near the last row.
            center: anchor,
            endAnchor: anchor > 0,
            count: rows.length,
            row: buildRow,
          ),
        );
      },
    );
  }
}

/// An end-anchored viewport clamps its minimum offset to zero, leaving a
/// leading gap when the rows before its center are shorter than the viewport.
/// Use their laid-out extent to stop at the first row instead.
class _LocalCatalogScrollController extends ScrollController {
  _LocalCatalogScrollController({
    required super.initialScrollOffset,
    required super.keepScrollOffset,
    required this.precedingRows,
  });

  final RenderObject? Function() precedingRows;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _LocalCatalogScrollPosition(
    physics: physics,
    context: context,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    oldPosition: oldPosition,
    precedingRows: precedingRows,
  );
}

class _LocalCatalogScrollPosition extends ScrollPositionWithSingleContext {
  _LocalCatalogScrollPosition({
    required super.physics,
    required super.context,
    required super.initialPixels,
    required super.keepScrollOffset,
    required super.oldPosition,
    required this.precedingRows,
  });

  final RenderObject? Function() precedingRows;

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final preceding = precedingRows();
    if (preceding is RenderSliver && preceding.geometry != null) {
      minScrollExtent = viewportDimension - preceding.geometry!.scrollExtent;
      maxScrollExtent = math.max(minScrollExtent, maxScrollExtent);
    }
    return super.applyContentDimensions(minScrollExtent, maxScrollExtent);
  }
}
