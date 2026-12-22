import 'package:flutter/material.dart';
import '../../app/theme/shiori_theme.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../../shared/widgets/reading_catalog_row.dart';
import '../../shared/widgets/shiori_panel.dart';
import '../novel_detail/catalog_view.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';

Future<bool?> showPrefetchSheet(
  BuildContext context, {
  required CacheManagement cache,
  required Catalog? catalog,
  required ChapterKey current,
}) => showShioriPanel<bool>(
  context,
  size: ShioriSheetSize.fitUpToTall,
  builder: (context) => PrefetchPanel(
    cache: cache,
    catalog: catalog,
    current: current,
    onManage: () => Navigator.of(context).pop(true),
    onClose: ShioriPanelScope.isSheet(context)
        ? null
        : () => Navigator.of(context).pop(),
  ),
);

/// Prefetch settings and progress for the book being read, following the
/// engine's live state. Placement agnostic: a sheet on phones, a side panel
/// over the reader on desktop. Closing it leaves running downloads alone.
class PrefetchPanel extends StatefulWidget {
  const PrefetchPanel({
    super.key,
    required this.cache,
    required this.catalog,
    required this.current,
    this.onClose,
    this.onManage,
  });
  final CacheManagement cache;
  final Catalog? catalog;
  final ChapterKey current;

  /// Ends the header with a close control, for a side panel without a drag
  /// handle.
  final VoidCallback? onClose;

  /// Requests management from the host after this panel closes.
  final VoidCallback? onManage;
  @override
  State<PrefetchPanel> createState() => _PrefetchPanelState();
}

class _PrefetchPanelState extends State<PrefetchPanel> {
  bool _saving = false, _saveFailed = false;
  bool _choosing = false;
  ReadingPrefetch get engine => widget.cache.prefetch!;

  // Let the reader's paper show through both cards, including warm paper.
  Color _cardColor(ThemeData theme) =>
      theme.colorScheme.onSurface.withValues(alpha: .045);

  Future<void> _save(
    Future<Result<void>> Function() action, {
    bool selection = false,
  }) async {
    if (_saving) return;
    setState(() => _saving = true);
    final result = await action();
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saveFailed = result is Failure<void>;
      if (selection && result is Success<void>) _choosing = false;
    });
  }

  void _back() => setState(() => _choosing = false);
  void _select(ChapterKey? key) =>
      _save(() => engine.select(key), selection: true);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context), theme = Theme.of(context);
    return PopScope<bool>(
      canPop: !_choosing,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _choosing) _back();
      },
      child: AnimatedSize(
        alignment: Alignment.topCenter,
        duration: ShioriMotion.of(context, ShioriMotion.feedback),
        curve: Curves.easeOut,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                _choosing ? ShioriSpace.small : ShioriSpace.page,
                widget.onClose == null ? 0 : ShioriSpace.small,
                ShioriSpace.small,
                ShioriSpace.small,
              ),
              child: Row(
                children: [
                  if (_choosing) BackButton(onPressed: _back),
                  Expanded(
                    child: Text(
                      _choosing ? l.prefetchPick : l.prefetchTitle,
                      style: theme.textTheme.titleLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!_choosing && widget.onManage != null)
                    Flexible(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        heightFactor: 1,
                        child: TextButton.icon(
                          onPressed: widget.onManage,
                          iconAlignment: IconAlignment.end,
                          label: Text(l.cacheTitle, textAlign: TextAlign.end),
                          icon: const Icon(Icons.chevron_right, size: 18),
                        ),
                      ),
                    ),
                  if (widget.onClose case final close?)
                    IconButton(
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonTooltip,
                      onPressed: close,
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
            ),
            if (_saveFailed)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ShioriSpace.page,
                  vertical: ShioriSpace.small,
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    l.prefetchSaveFailed,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              ),
            Flexible(
              child: StreamBuilder<PrefetchState>(
                stream: engine.changes,
                initialData: engine.state,
                builder: (context, snapshot) {
                  final state = snapshot.data!;
                  return _choosing
                      ? _choices(context, state)
                      : _overview(context, state);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _overview(BuildContext context, PrefetchState state) {
    final l = AppLocalizations.of(context), theme = Theme.of(context);
    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(
        ShioriSpace.page,
        0,
        ShioriSpace.page,
        ShioriSpace.page,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _status(context, state),
          const SizedBox(height: ShioriSpace.page),
          Text(l.prefetchSettings, style: theme.textTheme.titleSmall),
          const SizedBox(height: ShioriSpace.tight),
          SwitchListTile.adaptive(
            key: const ValueKey('prefetch-current'),
            contentPadding: EdgeInsets.zero,
            activeTrackColor: theme.colorScheme.primary,
            title: Text(l.prefetchCurrent, style: theme.textTheme.bodyMedium),
            value: state.currentEnabled,
            onChanged: _saving
                ? null
                : (value) => _save(
                    () => engine.configure(
                      current: value,
                      next: state.nextEnabled,
                    ),
                  ),
          ),
          SwitchListTile.adaptive(
            key: const ValueKey('prefetch-next'),
            contentPadding: EdgeInsets.zero,
            activeTrackColor: theme.colorScheme.primary,
            title: Text(l.prefetchNext, style: theme.textTheme.bodyMedium),
            value: state.nextEnabled,
            onChanged: _saving
                ? null
                : (value) => _save(
                    () => engine.configure(
                      current: state.currentEnabled,
                      next: value,
                    ),
                  ),
          ),
          Text(l.prefetchGlobal, style: theme.textTheme.bodySmall),
          Divider(
            height: ShioriSpace.section,
            color: theme.dividerColor,
            thickness: .5,
          ),
          _target(context, state),
        ],
      ),
    );
  }

  Widget _target(BuildContext context, PrefetchState state) {
    final l = AppLocalizations.of(context), theme = Theme.of(context);
    final volumes = widget.catalog?.volumes ?? const <Volume>[];
    final volume = state.target == null
        ? null
        : volumes
              .where((v) => v.chapters.any((c) => c.key == state.target))
              .firstOrNull;
    final target = volume?.chapters.firstWhere((c) => c.key == state.target);
    final available =
        state.mode != PrefetchMode.automatic ||
        volumes.any((v) => v.chapters.any((c) => c.key != widget.current));
    final automatic = state.mode == PrefetchMode.automatic;
    final label = !state.nextEnabled
        ? l.prefetchNextOff
        : switch (state.mode) {
            PrefetchMode.automatic => l.prefetchAutomatic,
            PrefetchMode.manual => l.prefetchManual,
            PrefetchMode.disabled => l.prefetchNone,
          };
    final title =
        target?.title ??
        (state.mode == PrefetchMode.disabled
            ? l.prefetchPick
            : !automatic
            ? l.prefetchUnavailable
            : widget.catalog == null
            ? l.prefetchOrderPending
            : widget.catalog!.flatChapters.lastOrNull?.key == widget.current
            ? l.prefetchNoNext
            : l.prefetchNoOptions);
    final muted = !state.nextEnabled || target == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(l.prefetchChoose, style: theme.textTheme.titleSmall),
            ),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: muted
                      ? theme.colorScheme.onSurfaceVariant
                      : theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: ShioriSpace.small),
        Material(
          color: _cardColor(theme),
          borderRadius: BorderRadius.circular(ShioriShape.control),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            key: const ValueKey('prefetch-target'),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: ShioriSpace.medium,
            ),
            minLeadingWidth: 28,
            horizontalTitleGap: ShioriSpace.medium,
            leading: target != null
                ? readingCatalogNumber(context, ordinal: target.ordinal + 1)
                : available
                ? Icon(
                    Icons.add_rounded,
                    color: muted
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.primary,
                  )
                : null,
            title: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: muted ? theme.colorScheme.onSurfaceVariant : null,
              ),
            ),
            subtitle: volume?.title == null
                ? null
                : Text(
                    volume!.title!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
            trailing: available
                ? const Icon(Icons.chevron_right, size: 18)
                : null,
            onTap: !available || _saving
                ? null
                : () => setState(() => _choosing = true),
          ),
        ),
        if (state.nextEnabled && target != null) ...[
          const SizedBox(height: ShioriSpace.small),
          Text(
            automatic ? l.prefetchAutoHint : l.prefetchManualHint,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }

  Widget _status(BuildContext context, PrefetchState state) {
    final l = AppLocalizations.of(context), theme = Theme.of(context);
    final next = state.nextEnabled && state.target != null;
    final disabled = !state.currentEnabled && !state.nextEnabled;
    final phase = !state.currentEnabled && !next
        ? PrefetchPhase.idle
        : state.phase;
    final (icon, title, action) = switch (phase) {
      PrefetchPhase.waiting => (
        Icons.schedule_rounded,
        l.prefetchWaiting,
        null,
      ),
      PrefetchPhase.running => (
        Icons.downloading_rounded,
        l.prefetchRunning,
        l.prefetchPause,
      ),
      PrefetchPhase.paused => (
        Icons.pause_circle_outline_rounded,
        l.prefetchPaused,
        l.prefetchResume,
      ),
      PrefetchPhase.budget => (
        Icons.hourglass_bottom_rounded,
        l.prefetchBudget,
        l.prefetchMore,
      ),
      PrefetchPhase.partial => (
        Icons.error_outline_rounded,
        state.failures > 0
            ? l.prefetchFailures(state.failures)
            : l.prefetchPartial,
        l.retryAction,
      ),
      PrefetchPhase.complete => (
        Icons.check_circle_outline_rounded,
        l.prefetchComplete,
        null,
      ),
      PrefetchPhase.idle => (
        disabled
            ? Icons.cloud_off_outlined
            : Icons.download_for_offline_outlined,
        disabled ? l.prefetchOff : l.prefetchIdle,
        null,
      ),
    };
    final detail = switch ((next, state.mode, state.currentEnabled)) {
      (false, _, _) => l.prefetchImages,
      (_, PrefetchMode.manual, true) => l.prefetchWithSelected,
      (_, PrefetchMode.manual, false) => l.prefetchSelected,
      (_, _, true) => l.prefetchBoth,
      _ => l.prefetchTarget,
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: EdgeInsets.fromLTRB(
          ShioriSpace.medium,
          ShioriSpace.small,
          action == null ? ShioriSpace.medium : ShioriSpace.tight,
          ShioriSpace.small,
        ),
        decoration: BoxDecoration(
          color: _cardColor(theme),
          borderRadius: BorderRadius.circular(ShioriShape.control),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 24,
              color: phase == PrefetchPhase.partial
                  ? theme.colorScheme.error
                  : theme.colorScheme.primary,
            ),
            const SizedBox(width: ShioriSpace.medium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  if (phase == PrefetchPhase.running)
                    Text(detail, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            if (action != null)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.primary,
                ),
                onPressed: _saving
                    ? null
                    : phase == PrefetchPhase.running
                    ? engine.pause
                    : engine.resume,
                child: Text(action),
              ),
          ],
        ),
      ),
    );
  }

  Widget _choices(BuildContext context, PrefetchState state) {
    final l = AppLocalizations.of(context), theme = Theme.of(context);
    final catalog = widget.catalog;
    final colors = theme.colorScheme;
    Widget modeOption(PrefetchMode mode, String title, VoidCallback select) {
      final chosen = state.mode == mode;
      return Semantics(
        key: ValueKey(
          mode == PrefetchMode.automatic ? 'prefetch-auto' : 'prefetch-none',
        ),
        checked: chosen,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          onTap: _saving
              ? null
              : chosen
              ? _back
              : select,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.all(ShioriSpace.medium),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: chosen ? colors.primary : null,
                      fontWeight: chosen ? FontWeight.w600 : null,
                    ),
                  ),
                ),
                if (chosen) ...[
                  const SizedBox(width: ShioriSpace.small),
                  Icon(Icons.check_rounded, size: 20, color: colors.primary),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final options = Material(
      color: colors.onSurface.withValues(alpha: .05),
      borderRadius: BorderRadius.circular(ShioriShape.control),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          modeOption(
            PrefetchMode.automatic,
            l.prefetchFollow,
            () => _save(engine.useAutomatic, selection: true),
          ),
          Divider(
            height: 1,
            thickness: .5,
            indent: ShioriSpace.medium,
            endIndent: ShioriSpace.medium,
            color: theme.dividerColor,
          ),
          modeOption(
            PrefetchMode.disabled,
            l.prefetchNoTarget,
            () => _select(null),
          ),
        ],
      ),
    );

    Widget choice(Chapter chapter, Chapter? next, VoidCallback select) {
      final current = chapter.key == widget.current;
      final manual = state.mode == PrefetchMode.manual;
      final chosen = manual && chapter.key == state.target;
      final suggested =
          state.mode == PrefetchMode.automatic &&
          chapter.key == state.successor;
      return BookListItem(
        key: ValueKey(chapter.key),
        minHeight: kMinInteractiveDimension,
        selected: chosen,
        showDivider: next != null && !(manual && next.key == state.target),
        backgroundColor: Colors.transparent,
        onTap: current || _saving
            ? null
            : chosen
            ? _back
            : select,
        child: Row(
          children: [
            ExcludeSemantics(
              child: readingCatalogNumber(
                context,
                ordinal: chapter.ordinal + 1,
                selected: current,
                active: chosen,
              ),
            ),
            const SizedBox(width: ShioriSpace.medium),
            Expanded(
              child: Text(
                chapter.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: current
                      ? colors.onSurfaceVariant
                      : chosen
                      ? colors.primary
                      : null,
                ),
              ),
            ),
            if (current || chosen || suggested)
              const SizedBox(width: ShioriSpace.small),
            if (current)
              Text(l.prefetchReading, style: theme.textTheme.bodySmall)
            else if (suggested)
              Text(
                l.prefetchAutoTarget,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.primary,
                ),
              )
            else if (chosen)
              Icon(Icons.check_rounded, size: 20, color: colors.primary),
          ],
        ),
      );
    }

    final manualHeader = Padding(
      padding: const EdgeInsets.fromLTRB(
        ShioriSpace.medium,
        0,
        ShioriSpace.medium,
        ShioriSpace.item,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.prefetchManualPick, style: theme.textTheme.titleMedium),
          const SizedBox(height: ShioriSpace.tight),
          Text(l.prefetchScopeHint, style: theme.textTheme.bodySmall),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ShioriSpace.medium),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final split =
              bounds.maxHeight < 6 * kMinInteractiveDimension &&
              bounds.maxWidth >= ShioriLayout.panel;
          final list = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Even on a very short window keep a chapter row reachable.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: (bounds.maxHeight - kMinInteractiveDimension)
                      .clamp(0, bounds.maxHeight),
                ),
                child: SingleChildScrollView(
                  primary: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!split) ...[
                        options,
                        const SizedBox(height: ShioriSpace.medium * 2),
                      ],
                      manualHeader,
                    ],
                  ),
                ),
              ),
              if (catalog != null && catalog.flatChapters.isNotEmpty)
                Expanded(
                  child: CatalogView(
                    catalog: catalog,
                    current: state.target ?? widget.current,
                    inReader: true,
                    chapterBuilder: choice,
                    onSelect: _select,
                  ),
                ),
            ],
          );
          if (!split) return list;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: bounds.maxWidth * .4,
                child: SingleChildScrollView(primary: false, child: options),
              ),
              const VerticalDivider(width: ShioriSpace.medium * 2),
              Expanded(child: list),
            ],
          );
        },
      ),
    );
  }
}
