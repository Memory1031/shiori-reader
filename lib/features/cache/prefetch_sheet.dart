import 'package:flutter/material.dart';
import '../../app/theme/shiori_theme.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../../shared/widgets/reading_catalog_row.dart';
import '../../shared/widgets/shiori_panel.dart';
import '../novel_detail/catalog_view.dart';
import '../../shared/widgets/shiori_feedback.dart';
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
  bool _saving = false;
  bool _choosing = false;
  ReadingPrefetch get engine => widget.cache.prefetch!;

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
      if (selection && result is Success<void>) _choosing = false;
    });
    if (result is Failure<void>) {
      ShioriFeedback.show(
        context,
        message: AppLocalizations.of(context).prefetchSaveFailed,
        kind: ShioriFeedbackKind.error,
      );
    }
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
        state.target != null ||
        volumes.any((v) => v.chapters.any((c) => c.key != widget.current));
    final title = !available
        ? l.prefetchNoOptions
        : state.target == null
        ? l.prefetchPick
        : target?.title ?? l.prefetchUnavailable;
    final muted = !state.nextEnabled || !available;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l.prefetchChoose, style: theme.textTheme.titleSmall),
            ),
            if (!state.nextEnabled)
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  heightFactor: 1,
                  child: Text(
                    l.prefetchNextOff,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: ShioriSpace.small),
        Material(
          color: theme.colorScheme.onSurface.withValues(alpha: .045),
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
    final detail = !next
        ? l.prefetchImages
        : state.currentEnabled
        ? l.prefetchBoth
        : l.prefetchTarget;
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
          color: summarySurfaceColor(theme.colorScheme),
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
    Widget choice(Chapter? chapter, VoidCallback select) {
      final current = chapter?.key == widget.current;
      final chosen = chapter?.key == state.target;
      return BookListItem(
        key: chapter == null
            ? const ValueKey('prefetch-none')
            : ValueKey(chapter.key),
        minHeight: kMinInteractiveDimension,
        selected: chosen,
        showDivider: false,
        backgroundColor: Colors.transparent,
        onTap: current || _saving
            ? null
            : chosen
            ? _back
            : select,
        child: Row(
          children: [
            if (chapter != null) ...[
              ExcludeSemantics(
                child: readingCatalogNumber(
                  context,
                  ordinal: chapter.ordinal + 1,
                  selected: current,
                  active: chosen,
                ),
              ),
              const SizedBox(width: ShioriSpace.medium),
            ],
            Expanded(
              child: Text(
                chapter?.title ?? l.prefetchNoTarget,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: current
                      ? theme.colorScheme.onSurfaceVariant
                      : chosen
                      ? theme.colorScheme.primary
                      : null,
                ),
              ),
            ),
            if (current || chosen) const SizedBox(width: ShioriSpace.small),
            if (current)
              Text(l.prefetchReading, style: theme.textTheme.bodySmall)
            else if (chosen)
              Icon(
                Icons.check_rounded,
                size: 20,
                color: theme.colorScheme.primary,
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ShioriSpace.medium),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          choice(null, () => _select(null)),
          const SizedBox(height: ShioriSpace.small),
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
      ),
    );
  }
}
