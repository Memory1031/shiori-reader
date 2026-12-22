import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/capabilities.dart';
import 'reader_commands.dart';
import 'reader_panel.dart';
import 'reader_search_controller.dart';

class ReaderSearchPanel extends StatefulWidget {
  const ReaderSearchPanel({
    super.key,
    required this.controller,
    required this.onClose,
    required this.accepts,
    required this.closeForNavigation,
    required this.headingFor,
  });
  final ReaderSearchController controller;
  final VoidCallback onClose;
  final bool Function() accepts;
  final Future<void> Function() closeForNavigation;
  final Future<ReaderSearchHeading> Function(LocalSearchHit, CancellationToken)
  headingFor;
  @override
  State<ReaderSearchPanel> createState() => _ReaderSearchPanelState();
}

class _ReaderSearchPanelState extends State<ReaderSearchPanel> {
  late final _input = TextEditingController(text: widget.controller.draft);
  final _focus = FocusNode(debugLabel: 'reader-search-input');
  final _scope = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
    directionalTraversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  final _scroll = ScrollController(keepScrollOffset: false);
  final _viewport = GlobalKey();
  final _rows = <int, GlobalKey>{};
  final _placeholders = <int>{};
  Key _center = UniqueKey(), _listIdentity = UniqueKey();
  (double, TextScaler, TextStyle?)? _metrics;
  int _baseIndex = 0, _lastVisible = 0;
  bool _restoring = false;
  final _headings = <(ChapterKey, int), Future<ReaderSearchHeading>>{};
  final _headingRequest = CancellationSource();
  int _generation = -1, _fill = 0;
  bool _positioned = false;
  double _previousHeight = 0;
  late final bool _hasResultsOnOpen;
  ReaderSearchController get state => widget.controller;
  @override
  void initState() {
    super.initState();
    _hasResultsOnOpen = state.loadedCount > 0;
    _generation = state.generation;
    state.addListener(_changed);
    state.focusRequest.addListener(_refocus);
    _scroll.addListener(_scrolled);
  }

  void _refocus() {
    if (mounted) _focus.requestFocus();
  }

  void _changed() {
    if (!mounted) return;
    if (_generation != state.generation) {
      _generation = state.generation;
      _fill = 0;
      _positioned = false;
      _headings.clear();
      _previousHeight = _viewport.currentContext?.size?.height ?? 0;
    } else {
      final first = _saveAnchor()?.$1;
      // Only replacing visible placeholders can change existing row heights.
      if (first != null &&
          _rows.keys.any(
            (index) =>
                index >= first &&
                index <= _lastVisible &&
                _placeholders.contains(index) != (state.hitAt(index) == null),
          )) {
        _positioned = false;
      }
    }
    setState(() {});
    _queueVisible();
  }

  void _queueVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _rows.removeWhere((_, key) => key.currentContext == null);
      _placeholders.removeWhere((index) => !_rows.containsKey(index));
      final first = _saveAnchor()?.$1 ?? _baseIndex;
      if (state.loading || state.paused || state.error != null) return;
      for (var index = first; index <= _lastVisible; index++) {
        if (index < state.loadedCount && state.hitAt(index) == null) {
          unawaited(state.loadAt(index));
          return;
        }
      }
      if (_scroll.position.extentAfter <
              _scroll.position.viewportDimension / 2 &&
          state.canContinue) {
        if (_scroll.position.maxScrollExtent == 0 && _fill++ >= 3) return;
        unawaited(state.loadAt(state.loadedCount));
      }
    });
  }

  (int, double)? _saveAnchor() {
    if (_restoring) return null;
    final viewport = _viewport.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return null;
    (int, double)? anchor;
    _lastVisible = 0;
    for (final entry in _rows.entries) {
      if (entry.key >= state.loadedCount) continue;
      final row = entry.value.currentContext?.findRenderObject();
      if (row is! RenderBox ||
          !row.attached ||
          !row.hasSize ||
          row.size.height == 0) {
        continue;
      }
      final top = row.localToGlobal(Offset.zero, ancestor: viewport).dy;
      if (top >= viewport.size.height || top + row.size.height <= 0) continue;
      if (entry.key > _lastVisible) _lastVisible = entry.key;
      if (anchor == null || entry.key < anchor.$1) {
        anchor = (entry.key, (-top / row.size.height).clamp(0, .999999));
      }
    }
    if (anchor != null) state.scrollPosition = anchor.$1 + anchor.$2;
    return anchor;
  }

  void _scrolled() {
    _queueVisible();
  }

  Widget _results(BuildContext context, BoxConstraints constraints) {
    final metrics = (
      constraints.maxWidth,
      MediaQuery.textScalerOf(context),
      Theme.of(context).textTheme.bodyMedium,
    );
    if (_metrics != metrics) {
      if (_metrics != null) _saveAnchor();
      _metrics = metrics;
      _positioned = false;
    }
    if (!_positioned) {
      _positioned = true;
      _baseIndex = state.scrollPosition.floor().clamp(0, state.loadedCount);
      final fraction = state.scrollPosition - _baseIndex;
      _center = UniqueKey();
      _listIdentity = UniqueKey();
      _rows.clear();
      _placeholders.clear();
      _restoring = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final row = _rows[_baseIndex]?.currentContext?.findRenderObject();
        if (_scroll.hasClients && row is RenderBox && row.hasSize) {
          _scroll.jumpTo(row.size.height * fraction);
        }
        _restoring = false;
        _queueVisible();
      });
    }
    Widget row(int index) {
      if (index < state.loadedCount && state.hitAt(index) == null) {
        _placeholders.add(index);
      } else {
        _placeholders.remove(index);
      }
      return KeyedSubtree(
        key: _rows.putIfAbsent(index, GlobalKey.new),
        child: _result(context, index),
      );
    }

    // Shrink-wrapping viewports cannot have a center. For a nonzero anchor
    // keep both slivers so restoration needs no history of previous heights.
    final fit =
        _baseIndex == 0 &&
        state.loadedCount <= ReaderSearchController.pageSize &&
        ShioriPanelScope.isSheet(context);
    return KeyedSubtree(
      key: _listIdentity,
      child: CustomScrollView(
        key: const ValueKey('reader-search-results'),
        controller: _scroll,
        shrinkWrap: fit,
        center: fit ? null : _center,
        semanticChildCount: state.loadedCount,
        slivers: [
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (_, index) => row(_baseIndex - index - 1),
              childCount: _baseIndex,
              addAutomaticKeepAlives: false,
              semanticIndexCallback: (_, index) => _baseIndex - index - 1,
            ),
          ),
          SliverList(
            key: _center,
            delegate: SliverChildBuilderDelegate(
              (_, index) => row(_baseIndex + index),
              childCount: state.loadedCount - _baseIndex + 1,
              addAutomaticKeepAlives: false,
              semanticIndexCallback: (_, index) =>
                  _baseIndex + index < state.loadedCount
                  ? _baseIndex + index
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    state.removeListener(_changed);
    state.focusRequest.removeListener(_refocus);
    _headingRequest.cancel();
    _focus.dispose();
    _scope.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<ReaderSearchHeading> _heading(LocalSearchHit hit) {
    final key = (hit.chapter, hit.blockIndex);
    if (_headings.length >= 64 && !_headings.containsKey(key)) {
      _headings.remove(_headings.keys.first);
    }
    return _headings.putIfAbsent(
      key,
      () => widget.headingFor(hit, _headingRequest.token),
    );
  }

  void _submit() {
    _fill = 0;
    if (ShioriCapabilities.of(context).touchFirst) _focus.unfocus();
    unawaited(state.submit(_input.text));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context), theme = Theme.of(context);
    final status = state.loading
        ? l.readerSearchLoading
        : state.error == ReaderSearchError.tooLong
        ? l.readerSearchTooLong
        : state.error == ReaderSearchError.invalidQuery
        ? l.readerSearchInvalid
        : state.error == ReaderSearchError.expired
        ? l.readerSearchExpired
        : state.error != null
        ? l.readerSearchFailed
        : state.paused
        ? l.readerSearchPaused
        : state.submitted.isEmpty
        ? null
        : state.totalMatches == 0
        ? l.readerSearchEmpty
        : state.totalMatches != null
        ? l.readerSearchTotal(state.totalMatches!)
        : l.readerSearchFound(state.loadedCount);
    return FocusScope(
      node: _scope,
      autofocus: true,
      child: CallbackShortcuts(
        bindings: {
          readerShortcutFor(
            theme.platform,
            const SingleActivator(LogicalKeyboardKey.keyF, control: true),
          ): _refocus,
        },
        child: Focus(
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.escape) {
              if (!_input.value.composing.isValid ||
                  _input.value.composing.isCollapsed) {
                widget.onClose();
              }
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: LayoutBuilder(
              builder: (context, bounds) {
                // Keep the focused field and results mounted as the keyboard
                // opens. In a shallow, wide viewport they share a single row.
                final compact = bounds.maxHeight < 4 * kMinInteractiveDimension;
                final split = compact && bounds.maxWidth >= ShioriLayout.panel;
                return Flex(
                  mainAxisSize: split ? MainAxisSize.max : MainAxisSize.min,
                  direction: split ? Axis.horizontal : Axis.vertical,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: split ? bounds.maxWidth / 2 : bounds.maxWidth,
                        maxHeight: split
                            ? bounds.maxHeight
                            : (bounds.maxHeight - kMinInteractiveDimension)
                                  .clamp(0, bounds.maxHeight),
                      ),
                      child: SingleChildScrollView(
                        primary: false,
                        child: _controls(context, status, compact: compact),
                      ),
                    ),
                    if (split) const VerticalDivider(width: 1),
                    Flexible(
                      fit: split ? FlexFit.tight : FlexFit.loose,
                      child: ConstrainedBox(
                        key: _viewport,
                        constraints: BoxConstraints(
                          minHeight: state.loading && state.loadedCount == 0
                              ? _previousHeight
                              : 0,
                        ),
                        child: LayoutBuilder(builder: _results),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls(
    BuildContext context,
    String? status, {
    required bool compact,
  }) {
    final l = AppLocalizations.of(context), theme = Theme.of(context);
    final inlineStatus =
        !compact &&
        (state.loading ||
            (state.loadedCount > 0 && !state.paused && state.error == null));
    final draft =
        state.draft.trim() != state.submitted && state.submitted.isNotEmpty;
    final close = IconButton(
      tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
      onPressed: widget.onClose,
      icon: const Icon(Icons.close, size: 21),
    );
    final message = status == null
        ? null
        : Text(
            status,
            key: const ValueKey('reader-search-status'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!compact)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ShioriSpace.page,
              ShioriSpace.small,
              ShioriSpace.small,
              0,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: ShioriSpace.medium,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l.readerSearchBook,
                        style: theme.textTheme.titleLarge,
                      ),
                      if (inlineStatus && message != null) message,
                    ],
                  ),
                ),
                close,
              ],
            ),
          ),
        Padding(
          key: const ValueKey('reader-search-field-row'),
          padding: EdgeInsets.fromLTRB(
            compact ? ShioriSpace.small : ShioriSpace.page,
            compact ? ShioriSpace.tight : ShioriSpace.small,
            compact ? ShioriSpace.small : ShioriSpace.page,
            compact
                ? ShioriSpace.tight
                : status == null
                ? ShioriSpace.page
                : ShioriSpace.medium,
          ),
          child: Row(
            children: [
              if (compact) close,
              Expanded(child: _searchField(context, l)),
            ],
          ),
        ),
        if (message != null && !inlineStatus)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ShioriSpace.page,
              0,
              ShioriSpace.page,
              ShioriSpace.item,
            ),
            child: message,
          ),
        if (draft)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ShioriSpace.page),
            child: Text(
              l.readerSearchDraft(state.submitted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }

  Widget _searchField(BuildContext context, AppLocalizations l) {
    final colors = Theme.of(context).colorScheme;
    return TextField(
      key: const ValueKey('reader-search-input'),
      controller: _input,
      focusNode: _focus,
      autofocus:
          !_hasResultsOnOpen || ShioriCapabilities.of(context).pointerFirst,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _submit(),
      onChanged: state.edit,
      decoration: InputDecoration(
        hintText: l.readerSearchHint,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ShioriShape.control),
          borderSide: BorderSide(color: colors.primary.withValues(alpha: .35)),
        ),
        prefixIcon: IconButton(
          tooltip: l.readerSearchSubmit,
          onPressed: _submit,
          icon: const Icon(Icons.search, size: 22),
        ),
        suffixIcon: _input.text.isEmpty
            ? null
            : IconButton(
                tooltip: l.readerSearchClear,
                icon: const Icon(Icons.cancel, size: 18),
                onPressed: () {
                  _input.clear();
                  unawaited(state.clear());
                  _refocus();
                },
              ),
      ),
    );
  }

  Widget _groupHeader(BuildContext context, int index, LocalSearchHit hit) {
    final previous = index == 0 ? null : state.hitAt(index - 1);
    final current = _heading(hit);
    final before = previous == null ? null : _heading(previous);
    if (identical(current, before)) return const SizedBox.shrink();
    return FutureBuilder<ReaderSearchHeading?>(
      future: before == null
          ? current
          : current.then<ReaderSearchHeading?>(
              (value) => before.then(
                (other) => other.target == value.target ? null : value,
              ),
            ),
      builder: (context, snapshot) {
        final heading = snapshot.data;
        if (heading == null && !snapshot.hasError) {
          return const SizedBox.shrink();
        }
        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: ShioriSpace.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (index != 0)
                Divider(
                  height: ShioriSpace.page,
                  thickness: .5,
                  color: theme.dividerColor,
                ),
              Semantics(
                header: true,
                child: Text(
                  heading?.title ??
                      AppLocalizations.of(context).readerLinkElsewhere,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: ShioriSpace.tight),
            ],
          ),
        );
      },
    );
  }

  Widget _footer(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (state.loading) {
      if (state.loadedCount == 0) return const SizedBox.shrink();
      return const Padding(
        padding: EdgeInsets.all(ShioriSpace.medium),
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (state.error != null || state.canContinue) {
      return Center(
        child: TextButton(
          onPressed: () => state.error != null
              ? unawaited(state.submit(state.submitted))
              : unawaited(state.loadAt(state.loadedCount, resume: true)),
          child: Text(
            state.error != null
                ? l.readerSearchRetry
                : state.paused
                ? l.readerSearchResume
                : l.loadMoreAction,
          ),
        ),
      );
    }
    if (state.loadedCount <= ReaderSearchController.pageSize) {
      return SizedBox(height: state.loadedCount == 0 ? 0 : ShioriSpace.item);
    }
    return Padding(
      padding: const EdgeInsets.all(ShioriSpace.item),
      child: Center(
        child: Text(
          l.readerSearchEnd,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }

  Widget _result(BuildContext context, int index) {
    if (index == state.loadedCount) return _footer(context);
    final hit = state.hitAt(index);
    if (hit == null) {
      return SizedBox(
        height: 72,
        child: Center(
          child: TextButton(
            onPressed: () => unawaited(state.loadAt(index, resume: true)),
            child: Text(AppLocalizations.of(context).readerSearchRebuilding),
          ),
        ),
      );
    }
    final selected = state.selectedIndex == index;
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(ShioriShape.control);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _groupHeader(context, index, hit),
        Semantics(
          key: ValueKey('reader-search-result-$index'),
          selected: selected,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ShioriSpace.small),
            child: Material(
              color: selected
                  ? colors.primary.withValues(alpha: .09)
                  : Colors.transparent,
              borderRadius: radius,
              child: InkWell(
                borderRadius: radius,
                onTap: state.navigating
                    ? null
                    : () => unawaited(
                        state.select(
                          index,
                          accepts: widget.accepts,
                          closePanel: widget.closeForNavigation,
                        ),
                      ),
                child: Stack(
                  alignment: AlignmentDirectional.centerStart,
                  children: [
                    if (selected)
                      Container(
                        width: 3,
                        height: ShioriSpace.page,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(
                            ShioriShape.indicator,
                          ),
                        ),
                      ),
                    Container(
                      alignment: AlignmentDirectional.centerStart,
                      constraints: const BoxConstraints(
                        minHeight: kMinInteractiveDimension,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: ShioriSpace.medium,
                        vertical: ShioriSpace.small,
                      ),
                      child: _snippet(context, hit),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _snippet(BuildContext context, LocalSearchHit hit) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    return Text.rich(
      TextSpan(
        children: [
          if (hit is LocalSearchFootnoteHit)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Container(
                margin: const EdgeInsetsDirectional.only(
                  end: ShioriSpace.small,
                ),
                decoration: BoxDecoration(
                  color: colors.onSurface.withValues(alpha: .07),
                  borderRadius: BorderRadius.circular(ShioriShape.tag),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: ShioriSpace.tight,
                ),
                child: Text(
                  AppLocalizations.of(context).readerSearchFootnote,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
          TextSpan(text: hit.snippet.before.trimLeft()),
          TextSpan(
            text: hit.snippet.match,
            style: TextStyle(
              backgroundColor: colors.primaryContainer,
              color: colors.onPrimaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextSpan(text: hit.snippet.after.trimRight()),
        ],
      ),
      style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
  }
}
