import 'package:flutter/material.dart';
import '../../app/theme/shiori_theme.dart';
import 'dart:async';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/source_image.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../local_books/local_book_plate.dart';
import '../bookshelf/book_confirmation.dart';
import '../../shared/widgets/shiori_feedback.dart';
import '../../shared/capabilities.dart';
import '../../shared/widgets/desktop_content_frame.dart';
import 'desktop_cache.dart';
import '../../shared/widgets/shiori_menu.dart';
import '../../shared/widgets/shiori_panel.dart';
import '../../shared/widgets/shiori_action_panel.dart';
import '../../shared/widgets/state_views.dart';

class CacheScreen extends StatefulWidget {
  const CacheScreen({
    super.key,
    required this.cache,
    this.onRead,
    this.openingChapter,
    this.novel,
    this.summaryOf,
    this.currentChapterOf,
    this.images,
  });
  final CacheManagement cache;

  /// Already available shelf or progress snapshot; never fetch book details.
  final NovelSummary? Function(NovelKey key)? summaryOf;
  final ChapterKey? Function(NovelKey key)? currentChapterOf;
  final ImageRepository? images;
  final ValueChanged<ChapterKey>? onRead;
  final ChapterKey? openingChapter;
  final NovelKey? novel;
  @override
  State<CacheScreen> createState() => _CacheScreenState();
}

class _CacheScreenState extends State<CacheScreen> {
  final _scroll = ScrollController();
  final _viewport = GlobalKey(debugLabel: 'cache-viewport');
  CacheOverview? _overview;
  AppFailure? _failure;
  bool _busy = false;
  bool get _locked => _busy || widget.openingChapter != null;
  bool _maintenanceRefresh = false;
  StreamSubscription<PrefetchState>? _subscription;
  StreamSubscription<void>? _maintenance;
  @override
  void initState() {
    super.initState();
    _load();
    _subscription = widget.cache.prefetch?.changes.listen((state) {
      if (mounted && !_busy && state.phase != PrefetchPhase.running) {
        unawaited(_load());
      }
    });
    if (widget.cache case final CacheMaintenanceUpdates updates) {
      _maintenance = updates.maintenanceChanges.listen((_) {
        _maintenanceRefresh = true;
        _refreshAfterMaintenance();
      });
    }
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    unawaited(_maintenance?.cancel());
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _maintenanceRefresh = false;
    setState(() => _busy = true);
    final result = await widget.cache.inspect(novel: widget.novel);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (result) {
        case Success(:final value):
          _overview = value;
          _failure = null;
        case Failure(:final failure):
          _failure = failure;
      }
    });
    _refreshAfterMaintenance();
  }

  void _refreshAfterMaintenance() {
    if (mounted && _maintenanceRefresh && !_busy) unawaited(_load());
  }

  Future<void> _clear(NovelKey? key) async {
    if (_locked) return;
    final l = AppLocalizations.of(context);
    final overview = _overview;
    if (overview == null) return;
    final chapters = overview.chapters;
    final summary = key == null ? null : widget.summaryOf?.call(key);
    final bookTitle = summary?.title ?? overview.books[key]?.trim();
    final confirmed = await confirmBookAction(
      context,
      title: key == null ? l.cacheClearTitle : l.cacheClearBookTitle,
      preview: key == null
          ? _storagePreview(context, overview)
          : BookActionPreview(
              title: bookTitle?.isNotEmpty == true
                  ? bookTitle!
                  : l.cacheUnnamedBook,
              subtitle: l.cacheClearBookCount(
                chapters.where((c) => c.key.novelKey == key).length,
              ),
              cover: summary?.cover ?? overview.covers[key],
              images: widget.images,
            ),
      message: key == null
          ? l.cacheClearAllExplanation
          : l.cacheClearExplanation,
      confirm: key == null ? l.cacheClearAll : l.cacheClear,
      destructive: key == null,
    );
    if (confirmed != true || !mounted || _locked) return;
    setState(() => _busy = true);
    final result = await widget.cache.clear(novel: key);
    if (!mounted) return;
    if (result case Failure(:final failure)) {
      setState(() {
        _failure = failure;
        _busy = false;
      });
      _refreshAfterMaintenance();
      return;
    }
    ShioriFeedback.show(
      context,
      message: key == null ? l.cacheAllCleared : l.cacheBookCleared,
      kind: ShioriFeedbackKind.success,
    );
    await _load();
  }

  void _showAbout() {
    final l = AppLocalizations.of(context);
    Widget info(BuildContext panel) => ShioriActionPanel(
      title: l.cacheAbout,
      content: Text(l.cacheOfflineHint),
      actions: [
        ShioriPanelAction(
          l.readerGotIt,
          () => Navigator.pop(panel),
          primary: true,
        ),
      ],
    );
    showShioriPanel<void>(context, builder: info, dialogBuilder: info);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final groups = <NovelKey, List<CachedChapter>>{};
    for (final chapter in _overview?.chapters ?? <CachedChapter>[]) {
      groups.putIfAbsent(chapter.key.novelKey, () => []).add(chapter);
    }
    final entries = groups.entries.toList();
    final desktop = DesktopLayoutScope.useDesktopPage(context);
    final pointer = ShioriCapabilities.of(context).pointerFirst;
    final refresh = IconButton(
      key: const ValueKey('cache-refresh'),
      onPressed: _locked ? null : _load,
      tooltip: _failure == null ? l.cacheRefresh : l.retryAction,
      icon: _busy && _overview != null
          ? SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                semanticsLabel: l.loading,
              ),
            )
          : const Icon(Icons.refresh),
    );
    final initial = _overview == null;
    final empty =
        entries.isEmpty &&
        _overview?.textBytes == 0 &&
        _overview?.imageBytes == 0;
    final actions = [
      if (empty)
        IconButton(
          tooltip: l.cacheAbout,
          icon: const Icon(Icons.info_outline),
          onPressed: _showAbout,
        ),
      refresh,
    ];
    Widget content(EdgeInsets padding) {
      if (empty) {
        if (_failure case final failure?) {
          return FailureView(
            failure: failure,
            onRetry: _load,
            retryAvailable: !_busy,
          );
        }
        return EmptyView(
          message: l.offlineEmptyTitle,
          hint: l.offlineEmptyHint,
        );
      }
      return ListView(
        key: _viewport,
        controller: pointer ? _scroll : null,
        padding: padding,
        children: [
          if (initial && _busy)
            const LoadingView()
          else if (initial && _failure != null)
            FailureView(failure: _failure!, onRetry: _load)
          else ...[
            if (_failure != null)
              FailureView(
                failure: _failure!,
                onRetry: _load,
                retryAvailable: !_busy,
              ),
            _storage(context, groups.length),
            const SizedBox(height: ShioriSpace.section),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: ShioriSpace.medium,
              runSpacing: ShioriSpace.tight,
              children: [
                Text(l.cacheBooks, style: theme.textTheme.titleMedium),
                Text(
                  l.cacheCounts(groups.length, _overview?.chapters.length ?? 0),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: ShioriSpace.medium),
            if (groups.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: ShioriSpace.section,
                ),
                child: EmptyView(message: l.cacheEmpty),
              ),
            for (final group in entries)
              // Book identity also survives an inserted refresh failure banner.
              KeyedSubtree(
                key: ValueKey(('cache-book', group.key)),
                child: _book(context, group.key, group.value),
              ),
          ],
        ],
      );
    }

    return Scaffold(
      appBar: desktop
          ? null
          : AppBar(
              title: Text(l.cacheTitle, maxLines: 2),
              toolbarHeight:
                  MediaQuery.textScalerOf(context).scale(20) > 24 &&
                      MediaQuery.sizeOf(context).width < 400
                  ? MediaQuery.textScalerOf(context).scale(52)
                  : null,
              actions: actions,
            ),
      body: desktop
          ? SafeArea(
              top: false,
              child: Column(
                children: [
                  DesktopPageChrome(
                    child: DesktopPageToolbar(
                      title: l.cacheTitle,
                      leading:
                          ModalRoute.of(context)?.impliesAppBarDismissal == true
                          ? const BackButton()
                          : null,
                      actions: actions,
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, bounds) {
                        final geometry = desktopContentGeometry(
                          availableWidth: bounds.maxWidth,
                          gutter: ShioriLayout.gutter(
                            DesktopLayoutScope.widthOf(context),
                          ),
                          maxWidth: 920,
                        );
                        return content(
                          EdgeInsets.fromLTRB(
                            geometry.inset,
                            ShioriSpace.small,
                            geometry.inset,
                            ShioriSpace.section,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            )
          : initial && _busy
          ? const LoadingView()
          : initial && _failure != null
          ? FailureView(failure: _failure!, onRetry: _load)
          : SafeArea(
              top: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: ShioriLayout.list,
                  ),
                  child: content(
                    const EdgeInsets.fromLTRB(
                      ShioriSpace.page,
                      ShioriSpace.small,
                      ShioriSpace.page,
                      ShioriSpace.section,
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  (String, String) _size(int bytes) => bytes < 1024
      ? ('$bytes', 'B')
      : bytes < 1048576
      ? ((bytes / 1024).toStringAsFixed(1), 'KiB')
      : ((bytes / 1048576).toStringAsFixed(1), 'MiB');
  String _sizeLabel(int bytes) {
    final (value, unit) = _size(bytes);
    return '$value $unit';
  }

  Widget _storagePreview(BuildContext context, CacheOverview overview) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final chapters = overview.chapters;
    final readable = chapters.map((c) => c.key.novelKey).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _sizeLabel(overview.textBytes + overview.imageBytes),
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: ShioriSpace.tight),
        Text(
          l.cacheClearAllCount(readable.length, chapters.length),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  /// Total measured cache size and its text/image breakdown.
  Widget _storage(BuildContext context, int books) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final textBytes = _overview?.textBytes ?? 0;
    final imageBytes = _overview?.imageBytes ?? 0;
    final total = textBytes + imageBytes;
    final (value, unit) = _size(total);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final textColor = colors.primary;
    final imageColor = colors.primary.withValues(alpha: .4);
    Widget legend(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: ShioriSpace.tight),
        Flexible(child: Text(label, style: muted)),
      ],
    );
    return DecoratedBox(
      key: const ValueKey('cache-storage'),
      decoration: BoxDecoration(
        color: summarySurfaceColor(colors),
        borderRadius: BorderRadius.circular(ShioriShape.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ShioriSpace.item),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.cacheStored, style: muted),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: value,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text: ' $unit',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  key: const ValueKey('cache-storage-actions'),
                  tooltip: l.moreActions,
                  enabled: !_locked,
                  icon: const Icon(Icons.more_horiz),
                  onSelected: (value) {
                    if (value == 'clear') {
                      _clear(widget.novel);
                    } else {
                      _showAbout();
                    }
                  },
                  itemBuilder: (_) => [
                    ShioriMenuItem(
                      value: 'info',
                      label: l.cacheAbout,
                      icon: Icons.info_outline,
                    ),
                    const PopupMenuDivider(),
                    ShioriMenuItem(
                      key: const ValueKey('cache-clear-all'),
                      value: 'clear',
                      enabled: books > 0 || total > 0,
                      icon: Icons.cleaning_services_outlined,
                      label: widget.novel == null
                          ? l.cacheClearAll
                          : l.cacheClearBook,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: ShioriSpace.medium),
            ClipRRect(
              borderRadius: BorderRadius.circular(ShioriShape.tag),
              child: SizedBox(
                height: 8,
                child: total == 0
                    ? ColoredBox(color: colors.outlineVariant)
                    : Row(
                        // Childless segments take the bar's height only
                        // when stretched.
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (textBytes > 0)
                            Expanded(
                              flex: textBytes,
                              child: ColoredBox(color: textColor),
                            ),
                          if (textBytes > 0 && imageBytes > 0)
                            const SizedBox(width: 2),
                          if (imageBytes > 0)
                            Expanded(
                              flex: imageBytes,
                              child: ColoredBox(color: imageColor),
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: ShioriSpace.small),
            Wrap(
              spacing: ShioriSpace.item,
              runSpacing: ShioriSpace.tight,
              children: [
                legend(textColor, l.cacheTextSize(_sizeLabel(textBytes))),
                legend(imageColor, l.cacheImageSize(_sizeLabel(imageBytes))),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// One cached book: cover, title, chapter and image completeness, and
  /// its chapters to read offline once expanded.
  Widget _book(
    BuildContext context,
    NovelKey key,
    List<CachedChapter> chapters,
  ) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final saved = chapters.fold(0, (sum, chapter) => sum + chapter.savedImages);
    final total = chapters.fold(0, (sum, chapter) => sum + chapter.imageCount);
    final summary = widget.summaryOf?.call(key);
    final storedTitle = _overview?.books[key]?.trim();
    final title =
        summary?.title ??
        (storedTitle != null && storedTitle.isNotEmpty
            ? storedTitle
            : chapters.first.title);
    final current = widget.currentChapterOf?.call(key);
    final media = summary?.cover ?? _overview?.covers[key];
    final fallback = FileBookplate(title: title);
    final cover = SizedBox(
      width: 48,
      height: 48 / ShioriShape.coverRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ShioriShape.cover),
        child: media == null || widget.images == null
            ? fallback
            : SourceImage(
                media: media,
                repository: widget.images!,
                readMode: ReadMode.cacheOnly,
                semanticLabel: l.detailCover,
                placeholder: fallback,
              ),
      ),
    );
    final mobileMenu = PopupMenuButton<String>(
      key: ValueKey(('cache-book-actions', key)),
      enabled: !_locked,
      tooltip: l.moreActions,
      icon: const Icon(Icons.more_horiz, size: 20),
      onSelected: (_) => _clear(key),
      itemBuilder: (_) => [
        ShioriMenuItem(
          value: 'clear',
          label: l.cacheClearBook,
          icon: Icons.cleaning_services_outlined,
        ),
      ],
    );
    return CacheBookMenu(
      desktop: DesktopLayoutScope.useDesktopPage(context),
      enabled: !_locked,
      onClear: () => _clear(key),
      mobileMenu: mobileMenu,
      builder: (menu) => DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: colors.outlineVariant.withValues(alpha: .5),
            ),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: ExpansionTile(
            key: PageStorageKey(key),
            tilePadding: const EdgeInsets.symmetric(
              vertical: ShioriSpace.small,
            ),
            childrenPadding: const EdgeInsetsDirectional.only(
              start: ShioriSpace.page + ShioriSpace.tight,
              bottom: ShioriSpace.small,
            ),
            shape: const Border(),
            collapsedShape: const Border(),
            showTrailingIcon: false,
            title: Row(
              children: [
                cover,
                const SizedBox(width: ShioriSpace.item),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: ShioriSpace.small),
                      Wrap(
                        spacing: ShioriSpace.small,
                        runSpacing: ShioriSpace.tight,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _ChapterCount(chapters.length),
                          Text(
                            _imageStatus(l, saved, total),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: kMinInteractiveDimension,
                  child: Center(child: menu),
                ),
              ],
            ),
            children: [
              for (var i = 0; i < chapters.length; i++)
                _chapter(
                  context,
                  chapters[i],
                  current: chapters[i].key == current,
                  showDivider:
                      i + 1 < chapters.length && chapters[i + 1].key != current,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _imageStatus(AppLocalizations l, int saved, int total) {
    if (total == 0) return l.cacheNoImages;
    if (saved == 0) return l.cacheTextOnly;
    if (saved == total) return l.cacheAllImages;
    return l.cacheChapterStatus(saved, total);
  }

  Widget _chapter(
    BuildContext context,
    CachedChapter chapter, {
    required bool current,
    required bool showDivider,
  }) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final primary = theme.colorScheme.primary;
    return BookListItem(
      key: ValueKey(('cache-chapter', chapter.key)),
      minHeight: kMinInteractiveDimension,
      showDivider: showDivider,
      selected: current ? true : null,
      onTap: _locked || widget.onRead == null
          ? null
          : () => widget.onRead!(chapter.key),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 20,
            child: current
                ? Icon(Icons.menu_book_rounded, size: 18, color: primary)
                : null,
          ),
          const SizedBox(width: ShioriSpace.small),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Builder(
                  builder: (context) => Text(
                    chapter.title,
                    semanticsLabel: current
                        ? l.detailCurrentChapter(chapter.title)
                        : null,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: current || BookListItem.activeOf(context)
                          ? primary
                          : null,
                      fontWeight: current ? FontWeight.w600 : null,
                    ),
                  ),
                ),
                if (chapter.imageCount > 0) ...[
                  const SizedBox(height: ShioriSpace.tight),
                  Text(
                    _imageStatus(l, chapter.savedImages, chapter.imageCount),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          if (widget.openingChapter == chapter.key)
            SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                semanticsLabel: l.loading,
              ),
            ),
        ],
      ),
    );
  }
}

class _ChapterCount extends StatelessWidget {
  const _ChapterCount(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final controller = ExpansibleController.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, child) => AnimatedContainer(
        duration: ShioriMotion.of(context, ShioriMotion.feedback),
        decoration: BoxDecoration(
          color: primary.withValues(alpha: controller.isExpanded ? .15 : .08),
          borderRadius: BorderRadius.circular(ShioriShape.tag),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: child,
      ),
      child: Text(
        AppLocalizations.of(context).cacheChapterCount(count),
        style: theme.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: primary,
        ),
      ),
    );
  }
}
