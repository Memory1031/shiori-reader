import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/contracts/import_source.dart';
import '../../domain/contracts/local_book_decoder.dart'
    show LocalBookInputLimits;
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/file_size.dart';
import '../../shared/widgets/shiori_action_panel.dart';
import '../../shared/widgets/shiori_menu.dart';
import '../../shared/widgets/shiori_feedback.dart';
import '../../shared/widgets/shiori_panel.dart';
import '../../shared/widgets/shiori_task_progress_bar.dart';
import '../bookshelf/book_batch_views.dart' show bookPanelContentWidth;
import '../bookshelf/book_confirmation.dart';
import '../reader/reader_feedback.dart';
import 'import_controller.dart';
import 'txt_preview_choices.dart';

String _problemText(AppLocalizations l, ImportProblem p) => switch (p) {
  ImportProblem.encoding => l.importEncodingInvalid,
  ImportProblem.drm => l.importDrm,
  ImportProblem.fixedLayout => l.importFixedLayout,
  ImportProblem.parseLimit => l.importParseLimit,
  ImportProblem.parseStructureLimit => l.importParseStructureLimit,
  ImportProblem.parseTimeout => l.importParseTimeout,
  ImportProblem.tooLarge => l.importTooLarge,
  ImportProblem.batchLimit => l.importBatchLimit,
  ImportProblem.inboxFull => l.importInboxFull,
  ImportProblem.publicationUncertain => l.importPublicationUncertain,
  ImportProblem.multiple => l.importMultiple,
  ImportProblem.busy => l.importBusy,
  ImportProblem.unsupported => l.importUnsupported,
  ImportProblem.invalidContent => l.importInvalid,
  ImportProblem.parserUnavailable => l.importParserUnavailable,
  ImportProblem.storage => l.importStorage,
  ImportProblem.cancelled => l.importCancelled,
  ImportProblem.unreadable => l.importUnreadable,
};

String _duplicateText(AppLocalizations l, ImportDuplicates report) =>
    report.added == 0
    ? l.importAlreadyPending(report.skipped)
    : l.importDuplicatesSkipped(report.added, report.skipped);

String _fileProblem(
  AppLocalizations l,
  ImportProblem issue,
  ImportCandidate file,
) {
  if (issue == ImportProblem.parseLimit) {
    final name = file.name.toLowerCase();
    if (name.endsWith('.txt') && file.size > LocalBookInputLimits.maxTxtBytes) {
      return l.importTxtTooLarge;
    }
    if (name.endsWith('.epub') &&
        file.size > LocalBookInputLimits.maxEpubBytes) {
      return l.importEpubTooLarge;
    }
  }
  return _problemText(l, issue);
}

/// Root overlay preserves the Navigator and the currently open reading route.
class ImportOverlay extends StatefulWidget {
  const ImportOverlay({
    super.key,
    required this.controller,
    required this.navigatorKey,
    required this.child,
    this.onRead,
    this.images,
    this.library,
  });
  final ImportController controller;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  final ValueChanged<NovelKey>? onRead;
  final ImageRepository? images;
  final LibraryRepository? library;
  @override
  State<ImportOverlay> createState() => _ImportOverlayState();
}

class _ImportOverlayState extends State<ImportOverlay>
    with WidgetsBindingObserver {
  _ImportRoute? _route;
  bool _scheduled = false;

  final _readers = <ReaderFeedbackState>{};
  ShioriFeedbackObserver? _observer;
  FeedbackTicket? _notice;
  int _recent = 0;
  Timer? _copyDelay;
  bool _showCopy = false;
  bool _showingCopy = false;

  void _clearNotice() {
    _notice?.dismiss();
    _notice = null;
    _recent = 0;
    _showingCopy = false;
  }

  void _deliver(NavigatorState navigator, ImportController c) {
    final observer = ShioriFeedbackHost.observerOf(navigator.context);
    if (_observer != observer) {
      _observer?.removeListener(_changed);
      _observer = observer;
      observer?.addListener(_changed);
    }
    if (!c.receivingExternal || c.panelOpen) {
      _copyDelay?.cancel();
      _copyDelay = null;
      _showCopy = false;
      if (_showingCopy) _clearNotice();
    }
    if (c.panelOpen) {
      _clearNotice();
      return;
    }
    if (c.maintenanceBlocked ||
        _observer?.blocked == true ||
        (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) !=
            AppLifecycleState.resumed) {
      return;
    }
    final reader = _readers.where((r) => r.foreground).firstOrNull;
    if (c.receivingExternal) {
      // Most shares publish immediately. Keep Stop available for larger files
      // without flashing a progress message for every small file.
      _copyDelay ??= Timer(const Duration(milliseconds: 450), () {
        _showCopy = true;
        _changed();
      });
      if (!_showCopy || _showingCopy) return;
      _showingCopy = true;
    } else if (c.busy || !c.hasDelivery) {
      if (!c.busy && c.pendingCount == 0 && _recent > 0) _clearNotice();
      return;
    }
    final strings = AppLocalizations.of(context);
    final (arrivals, problem, duplicates) = c.receivingExternal
        ? (const <ImportCandidate>[], null, null)
        : c.takeDelivery();
    if (reader == null && arrivals.isNotEmpty && problem == null) {
      _clearNotice();
      c.open(duplicates: duplicates);
      return;
    }
    if (_notice?.active != true) _recent = 0;
    _notice?.dismiss();
    final ticket = _notice = FeedbackTicket(
      untilDismissed: c.receivingExternal,
    );
    final total = c.pendingCount;
    _recent += arrivals.length;
    final String message;
    String? action;
    VoidCallback? onAction;
    if (c.receivingExternal) {
      message = strings.importReceiving;
      action = strings.importStopReceiving;
      onAction = () {
        if (c.receivingExternal) unawaited(c.cancel());
      };
    } else {
      if (problem != null) {
        message = switch (problem) {
          ImportProblem.busy when total > 0 => strings.importDeliveryBusy(
            total,
          ),
          ImportProblem.unreadable => strings.importReceiveUnreadable,
          ImportProblem.unsupported => strings.importReceiveUnsupported,
          ImportProblem.publicationUncertain => strings.importReceiveUncertain,
          ImportProblem.inboxFull => strings.importReceiveFull,
          _ => _problemText(strings, problem),
        };
      } else if (duplicates != null) {
        message = _duplicateText(strings, duplicates);
      } else if (_recent < total) {
        message = strings.importReceivedTotal(_recent, total);
      } else if (_recent == 1) {
        final name = arrivals.single.name.replaceFirst(_bookExtension, '');
        final letters = name.characters;
        message = strings.importReceivedOne(
          letters.length > 24 ? '${letters.take(23)}…' : name,
        );
      } else {
        message = strings.importReceivedCount(_recent);
      }
      if (total > 0 || problem == ImportProblem.publicationUncertain) {
        action = strings.importReview;
        onAction = () {
          if (mounted &&
              !c.busy &&
              (c.pendingCount > 0 ||
                  problem == ImportProblem.publicationUncertain)) {
            c.open();
          }
        };
      }
    }
    final kind = problem == null || problem == ImportProblem.busy
        ? ShioriFeedbackKind.info
        : ShioriFeedbackKind.error;
    if (reader != null) {
      reader.show(
        message: message,
        kind: kind,
        actionLabel: action,
        onAction: onAction,
        ticket: ticket,
      );
    } else {
      ShioriFeedback.show(
        navigator.context,
        message: message,
        kind: kind,
        actionLabel: action,
        onAction: onAction,
        ticket: ticket,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(ImportOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _copyDelay?.cancel();
      _copyDelay = null;
      _showCopy = false;
      _clearNotice();
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  void _changed() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final navigator = widget.navigatorKey.currentState;
      final c = widget.controller;
      if (navigator != null) _deliver(navigator, c);
      if (_route != null &&
          (!c.interactionOpen ||
              c.maintenanceBlocked ||
              _route!.imports != c ||
              _route!.navigator != navigator)) {
        final old = _route!;
        _route = null;
        if (old.isActive && old.navigator?.mounted == true) {
          old.navigator!.removeRoute(old);
        }
      }
      if (c.interactionOpen && !c.maintenanceBlocked && navigator != null) {
        if (_route == null) {
          final route = _route = _ImportRoute(
            imports: c,
            onRead: widget.onRead,
            images: widget.images,
            library: widget.library,
            barrierLabel: MaterialLocalizations.of(
              context,
            ).modalBarrierDismissLabel,
          );
          unawaited(
            navigator.push(route).whenComplete(() {
              if (mounted && identical(_route, route)) {
                _route = null;
                c.dismiss();
              }
            }),
          );
        } else {
          _route!.changedInternalState();
        }
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _changed();
      unawaited(widget.controller.refresh());
    }
  }

  @override
  void dispose() {
    _observer?.removeListener(_changed);
    _copyDelay?.cancel();
    widget.controller.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    final route = _route;
    _route = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route?.navigator?.mounted == true && route!.isActive) {
        route.navigator!.removeRoute(route);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _changed();
    return ReaderFeedbackScope(readers: _readers, child: widget.child);
  }
}

class _ImportRoute extends PopupRoute<void> {
  _ImportRoute({
    required this.imports,
    required this.barrierLabel,
    this.onRead,
    this.images,
    this.library,
  }) : super(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);
  final ImportController imports;
  final ValueChanged<NovelKey>? onRead;
  final ImageRepository? images;
  final LibraryRepository? library;
  final panelKey = GlobalKey<_ImportPanelState>();
  @override
  final String barrierLabel;
  @override
  bool get barrierDismissible => !imports.busy;
  @override
  Color get barrierColor => Colors.black54;
  @override
  Duration get transitionDuration => Duration.zero;
  @override
  RoutePopDisposition get popDisposition =>
      imports.busy || panelKey.currentState?._discardIds != null
      ? RoutePopDisposition.doNotPop
      : super.popDisposition;
  @override
  Widget buildModalBarrier() => ModalBarrier(
    key: const ValueKey('import-dismiss-barrier'),
    color: barrierColor,
    dismissible: barrierDismissible,
    onDismiss: () => panelKey.currentState?._dismiss(),
    semanticsLabel: barrierLabel,
  );
  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _ImportPanel(
    key: panelKey,
    controller: imports,
    onRead: onRead,
    images: images,
    library: library,
  );
}

class _ImportPanel extends StatefulWidget {
  const _ImportPanel({
    super.key,
    required this.controller,
    this.onRead,
    this.images,
    this.library,
  });
  final ImportController controller;
  final ValueChanged<NovelKey>? onRead;
  final ImageRepository? images;
  final LibraryRepository? library;
  @override
  State<_ImportPanel> createState() => _ImportPanelState();
}

enum _ImportMenuAction { retry, discard }

class _ImportPanelState extends State<_ImportPanel>
    with SingleTickerProviderStateMixin {
  Set<String>? _discardIds;
  int _discardCount = 0;
  bool _stopping = false;
  final _discardFocus = FocusNode();
  late final AnimationController _slide;

  @override
  void initState() {
    super.initState();
    _slide = BottomSheet.createAnimationController(this)..value = 1;
  }

  ImportController get c => widget.controller;
  AppLocalizations get l => AppLocalizations.of(context);

  void _keepFiles() {
    setState(() => _discardIds = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _discardFocus.context != null &&
          _discardFocus.canRequestFocus) {
        _discardFocus.requestFocus();
      }
    });
  }

  void _dismiss() {
    if (_discardIds != null) {
      _keepFiles();
    } else {
      c.dismiss();
    }
  }

  Future<void> _stop() async {
    if (_stopping) return;
    final imports = c;
    final navigator = Navigator.of(context);
    final receiving = c.phase == ImportPhase.receiving;
    setState(() => _stopping = true);
    try {
      await imports.cancel();
      // The import route closes on stop. Deliver feedback on the surviving
      // navigator, not the dismissed sheet. A late success keeps its result.
      if (!navigator.mounted || imports.phase != ImportPhase.idle) return;
      final strings = AppLocalizations.of(navigator.context);
      final remaining = imports.pendingCount;
      final message = receiving
          ? strings.importReceiveStopped
          : imports.succeededCount == 0
          ? strings.importStoppedSaved
          : [
              if (imports.createdCount > 0)
                strings.importStopAdded(imports.createdCount),
              if (imports.existingCount > 0)
                strings.importBatchExisting(imports.existingCount),
              if (remaining > 0) strings.importStopRemaining(remaining),
            ].join(' · ');
      ShioriFeedback.show(
        navigator.context,
        message: message,
        actionLabel: remaining > 0 ? strings.importReview : null,
        onAction: remaining > 0
            ? () {
                if (imports.pendingCount > 0 && !imports.busy) imports.open();
              }
            : null,
      );
    } finally {
      if (mounted) setState(() => _stopping = false);
    }
  }

  ShioriPanelAction get _stopAction => ShioriPanelAction(
    _stopping
        ? l.importStopping
        : c.phase == ImportPhase.receiving
        ? l.importStopReceiving
        : l.importStop,
    _stopping ? null : _stop,
  );

  // Retrying an unchanged, unsupported file cannot resolve the problem.
  // Keep the action available without presenting it as the next step.
  bool get _needsReplacement =>
      c.failedCount > 0 &&
      c.items.every(
        (item) =>
            item.phase == ImportItemPhase.succeeded ||
            item.phase == ImportItemPhase.failed &&
                switch (item.problem) {
                  ImportProblem.drm ||
                  ImportProblem.fixedLayout ||
                  ImportProblem.unsupported => true,
                  _ => false,
                },
      );

  Future<void> _more(BuildContext button) async {
    final overlay = Overlay.of(button).context.findRenderObject()! as RenderBox;
    final box = button.findRenderObject()! as RenderBox;
    final anchor = box.localToGlobal(
      box.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );
    final action = await showMenu<_ImportMenuAction>(
      context: button,
      position: RelativeRect.fromRect(
        anchor & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        if (c.panelOpen && _needsReplacement) ...[
          ShioriMenuItem(
            value: _ImportMenuAction.retry,
            icon: Icons.refresh,
            label: c.items.length == 1 ? l.importRetry : l.importRetryFailed,
          ),
          const PopupMenuDivider(),
        ],
        ShioriMenuItem(
          value: _ImportMenuAction.discard,
          icon: Icons.delete_outline,
          label: c.succeededCount > 0
              ? l.importDiscardRemaining
              : l.importDiscardFiles,
          destructive: true,
        ),
      ],
    );
    if (!mounted || action == null || c.busy || c.items.isEmpty) return;
    if (action == _ImportMenuAction.retry) {
      if (_needsReplacement) await c.submit();
      return;
    }
    // New files can still arrive during confirmation. Freeze the same scope
    // for the count and for the controller's cleanup.
    setState(() {
      _discardIds = c.items.map((item) => item.candidate.id).toSet();
      _discardCount = c.items.length - c.succeededCount;
    });
  }

  Widget _discardConfirmation() {
    final title = l.importDiscardTitle(_discardCount);
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      namesRoute: true,
      label: title,
      child: _panel(title, Text(l.importDiscardMessage), [
        ShioriPanelAction(l.importKeepFiles, _keepFiles, autofocus: true),
        ShioriPanelAction(
          l.importDiscardFiles,
          c.busy || _stopping
              ? null
              : () {
                  final ids = _discardIds!;
                  setState(() => _discardIds = null);
                  unawaited(c.discard(receiptIds: ids));
                },
          primary: true,
          destructive: true,
        ),
      ]),
    );
  }

  Widget _errorText(ImportProblem problem, {ImportCandidate? file}) => Text(
    c.removalFailed
        ? l.importRemovalFailed
        : problem == ImportProblem.busy && c.pendingCount > 0
        ? l.importDeliveryBusy(c.pendingCount)
        : file == null
        ? _problemText(l, problem)
        : _fileProblem(l, problem, file),
    key: const ValueKey('import-error'),
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.error,
    ),
  );

  @override
  void dispose() {
    _slide.dispose();
    _discardFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final content = _view();
      return PopScope<void>(
        canPop: !c.busy && _discardIds == null,
        onPopInvokedWithResult: (_, _) => _dismiss(),
        child: FocusScope(
          key: ValueKey(_discardIds != null),
          autofocus: true,
          onKeyEvent: (_, event) {
            if (event.logicalKey != LogicalKeyboardKey.escape) {
              return KeyEventResult.ignored;
            }
            if (event is KeyDownEvent) _dismiss();
            return KeyEventResult.handled;
          },
          child: ShioriPanelScope.isSheet(context) ? _sheet(content) : content,
        ),
      );
    },
  );

  // The import route must stay in place when work starts or a confirmation
  // replaces the list. A drag can dismiss the current step, never a running job.
  Widget _sheet(Widget content) => SafeArea(
    bottom: false,
    child: Align(
      alignment: Alignment.bottomCenter,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(_slide),
        child: BottomSheet(
          animationController: _slide,
          enableDrag: !c.busy,
          showDragHandle: !c.busy,
          constraints: BoxConstraints(
            maxWidth: ShioriLayout.panel,
            maxHeight:
                MediaQuery.sizeOf(context).height *
                ShioriSheetSize.fitUpToTall.heightFactor!,
          ),
          onClosing: () {
            if (c.busy || _discardIds != null) _slide.forward();
            _dismiss();
          },
          builder: (context) => SafeArea(
            top: false,
            minimum: EdgeInsets.only(top: c.busy ? ShioriSpace.page : 0),
            child: content,
          ),
        ),
      ),
    ),
  );

  // In a short landscape window the title and action bar can consume
  // nearly the full viewport at accessibility text sizes.
  bool get _short {
    final media = MediaQuery.of(context);
    return media.size.height - media.viewPadding.vertical <
        media.textScaler.scale(340);
  }

  Widget _panel(
    String title,
    Widget body,
    List<ShioriPanelAction> actions, {
    bool canDiscard = false,
    bool list = false,
  }) => ShioriActionPanel(
    title: title,
    trailing: canDiscard && !c.busy
        ? Builder(
            builder: (button) => IconButton(
              key: const ValueKey('import-more'),
              tooltip: l.moreActions,
              focusNode: _discardFocus,
              onPressed: () => _more(button),
              icon: const Icon(Icons.more_horiz),
            ),
          )
        : null,
    scroll: _short
        ? ShioriPanelScroll.withTitle
        : list
        ? ShioriPanelScroll.selfScrolling
        : ShioriPanelScroll.body,
    content: SizedBox(width: bookPanelContentWidth, child: body),
    actionNotice: canDiscard && !c.busy && c.removedCount > 0
        ? SizedBox(width: bookPanelContentWidth, child: _undoRow())
        : null,
    actions: actions,
  );

  Widget _view() {
    if (c.discarding) {
      return _panel(
        l.importDiscarding,
        ShioriTaskProgressBar(semanticsLabel: l.importDiscarding),
        const [],
      );
    }
    if (_discardIds != null) return _discardConfirmation();
    if (c.choosingEncoding) {
      return _panel(
        l.localTextPreview,
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (c.importingItem case final current?) ...[
              Text(
                current.candidate.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: ShioriSpace.medium),
            ],
            TxtPreviewChoices(
              preview: c.encodingPreview!,
              onChoice: c.confirmEncoding,
            ),
          ],
        ),
        [_stopAction],
      );
    }
    if (c.phase == ImportPhase.receiving) {
      return _panel(
        l.importReceiving,
        ShioriTaskProgressBar(semanticsLabel: l.importReceiving),
        [_stopAction],
      );
    }
    if (c.items.isEmpty) {
      return _panel(
        l.importTitle,
        c.problem == null ? Text(l.importHint) : _errorText(c.problem!),
        [
          ShioriPanelAction(l.importCancel, c.dismiss),
          ShioriPanelAction(l.importChoose, c.pick, primary: true),
        ],
      );
    }
    return c.items.length == 1 ? _single(c.items.single) : _batch();
  }

  Widget _duplicateNote(ImportDuplicates report) => Padding(
    padding: const EdgeInsets.only(top: ShioriSpace.small),
    child: Text(
      _duplicateText(l, report),
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );

  Widget _single(ImportItemState item) {
    final done = item.phase == ImportItemPhase.succeeded && !c.busy;
    final existing = item.disposition == LocalBookImportDisposition.existing;
    final failed = item.phase == ImportItemPhase.failed;
    final summary = done ? item.result!.content.detail.summary : null;
    final String title;
    if (c.busy) {
      title = l.importProcessing;
    } else if (done) {
      title = existing
          ? l.importAlreadyExists
          : (c.addToShelf ? l.importAddedToShelf : l.importSuccess);
    } else {
      title = failed ? l.importFailedTitle : l.importTitle;
    }
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BookActionPreview(
          title: summary?.title ?? _name(item),
          subtitle: [
            if (summary != null && summary.authors.isNotEmpty)
              summary.authors.join(', '),
            _metadata(item),
          ].join(' · '),
          cover: summary?.cover,
          images: widget.images,
        ),
        if (c.busy) ...[
          const SizedBox(height: ShioriSpace.item),
          _progress(item),
        ] else if (c.problem case final problem?) ...[
          const SizedBox(height: ShioriSpace.item),
          _errorText(problem, file: item.candidate),
        ] else if (!done && c.addToShelf) ...[
          const SizedBox(height: ShioriSpace.item),
          Text(l.importShelfHint),
        ],
        if (c.duplicates case final report? when !c.busy)
          _duplicateNote(report),
      ],
    );
    if (summary != null) {
      Widget result(bool resume) => _panel(title, content, [
        ShioriPanelAction(
          l.importDone,
          c.finish,
          primary: widget.onRead == null,
        ),
        if (widget.onRead case final read?)
          ShioriPanelAction(
            resume ? l.detailContinue : l.localReadNow,
            () => read(summary.key),
            primary: true,
          ),
      ]);
      if (existing && widget.library != null && widget.onRead != null) {
        return _ExistingBook(
          key: ObjectKey(item),
          library: widget.library!,
          novel: summary.key,
          builder: result,
        );
      }
      return result(false);
    }
    return _panel(title, content, [
      if (c.busy)
        _stopAction
      else if (_needsReplacement)
        ShioriPanelAction(l.importHandleLater, c.dismiss, primary: true)
      else ...[
        ShioriPanelAction(l.importLater, c.dismiss),
        ShioriPanelAction(
          failed ? l.importRetry : l.importStart,
          c.submit,
          primary: true,
        ),
      ],
    ], canDiscard: true);
  }

  Widget _undoRow() {
    final theme = Theme.of(context);
    final label = c.removedName == null
        ? l.importRemovedFiles(c.removedCount)
        : l.importRemovedFile(c.removedName!);
    return Padding(
      padding: const EdgeInsets.only(top: ShioriSpace.small),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                label,
                maxLines: _short ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('import-undo'),
            onPressed: c.undoRemoval,
            child: Text(l.readerUndo),
          ),
        ],
      ),
    );
  }

  Widget _progress(ImportItemState? current) {
    final reading = c.workStage == ImportWorkStage.reading;
    final label = reading ? l.importFileReading : l.importBookProcessing;
    final size = current?.candidate.size ?? 0;
    final value = reading && size > 0
        ? (c.copiedBytes / size).clamp(0.0, 1.0)
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
            ),
            if (value != null)
              Text(
                '${(value * 100).floor()}%',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        const SizedBox(height: ShioriSpace.small),
        ShioriTaskProgressBar(value: value, semanticsLabel: label),
      ],
    );
  }

  Widget _batch() {
    final total = c.items.length, failed = c.failedCount;
    final pending = total - c.succeededCount - failed;
    final importing = c.phase == ImportPhase.importing;
    final current = c.importingItem;
    final allDone = c.succeededCount == total;
    final ran = c.succeededCount > 0 || failed > 0;
    final stopped =
        c.batchProblem == ImportProblem.storage ||
        c.batchProblem == ImportProblem.parserUnavailable ||
        pending > 0;
    final String title;
    if (importing) {
      title = current == null
          ? l.importBookProcessing
          : l.importBatchProgress(c.items.indexOf(current) + 1, total);
    } else if (allDone) {
      title = l.importBatchComplete;
    } else if (!ran) {
      title = l.importBooksTitle;
    } else if (stopped) {
      title = l.importBatchStopped;
    } else {
      title = c.succeededCount > 0 ? l.importPartial : l.importFailedTitle;
    }
    final report = c.duplicates;
    final summary = !ran
        ? [
            if (report != null && report.added == total)
              _duplicateText(l, report)
            else
              l.importBatchReady(total),
            if (c.items.every((e) => e.candidate.size > 0))
              formatFileSize(
                c.items.fold<int>(0, (sum, e) => sum + e.candidate.size),
              ),
          ].join(' · ')
        : c.existingCount == total
        ? l.importBatchAllExisting(total)
        : [
            if (c.createdCount > 0) l.importBatchCreated(c.createdCount),
            if (c.existingCount > 0) l.importBatchExisting(c.existingCount),
            if (failed > 0) l.importBatchFailed(failed),
            if (pending > 0) l.importBatchRemaining(pending),
          ].join(' · ');
    final showResults = ran && !importing && !allDone;
    Widget row(ImportItemState item) => _ImportItemTile(
      item: item,
      images: widget.images,
      showWaiting: showResults,
      onRemove:
          !c.busy &&
              c.pendingCount > 1 &&
              item.phase != ImportItemPhase.succeeded
          ? () => c.removePending(item)
          : null,
    );
    final children = <Widget>[
      if (!importing)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              summary,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (report != null && (ran || report.added != total))
              _duplicateNote(report),
          ],
        ),
      if (c.batchProblem case final problem?)
        Padding(
          padding: const EdgeInsets.only(top: ShioriSpace.small),
          child: _errorText(problem),
        ),
      if (showResults) ...[
        for (final item in c.items.where(
          (e) => e.phase == ImportItemPhase.failed,
        ))
          row(item),
        for (final item in c.items.where(
          (e) => e.phase == ImportItemPhase.ready,
        ))
          row(item),
        for (final group in LocalBookImportDisposition.values)
          if (c.items.any((e) => e.disposition == group))
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(
                group == LocalBookImportDisposition.created
                    ? l.importBatchCreated(c.createdCount)
                    : l.importBatchExisting(c.existingCount),
              ),
              children: [
                for (final item in c.items.where((e) => e.disposition == group))
                  row(item),
              ],
            ),
      ] else
        for (final item in c.items) row(item),
    ];
    Widget separator(int index) => !importing && index == 0
        ? const SizedBox(height: ShioriSpace.small)
        : const Divider(height: 1, indent: 44);
    return _panel(
      title,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (importing) ...[
            if (current == null)
              ShioriTaskProgressBar(semanticsLabel: l.importBookProcessing)
            else
              _progress(current),
            const SizedBox(height: ShioriSpace.medium),
          ],
          if (_short)
            for (final (index, child) in children.indexed) ...[
              if (index > 0) separator(index - 1),
              child,
            ]
          else
            Flexible(
              child: ListView.separated(
                key: ValueKey((importing, showResults, allDone)),
                primary: false,
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: children.length,
                separatorBuilder: (_, index) => separator(index),
                itemBuilder: (_, index) => children[index],
              ),
            ),
        ],
      ),
      [
        if (importing)
          _stopAction
        else if (allDone)
          ShioriPanelAction(l.importDone, c.finish, primary: true)
        else if (_needsReplacement)
          ShioriPanelAction(l.importHandleLater, c.dismiss, primary: true)
        else ...[
          ShioriPanelAction(l.importLater, c.dismiss),
          ShioriPanelAction(
            !ran
                ? l.importImportAll
                : pending > 0
                ? l.importResume
                : l.importRetryFailed,
            c.submit,
            primary: true,
          ),
        ],
      ],
      canDiscard: !allDone,
      list: true,
    );
  }
}

final _bookExtension = RegExp(r'\.(txt|epub)$', caseSensitive: false);

String _name(ImportItemState item) {
  final name = item.candidate.name;
  final stem = name.replaceFirst(_bookExtension, '');
  return stem.trim().isEmpty ? name : stem;
}

String _metadata(ImportItemState item) {
  final file = item.candidate;
  final ext = _bookExtension.firstMatch(file.name)?.group(1);
  final limit = switch (ext?.toLowerCase()) {
    'txt' => LocalBookInputLimits.maxTxtBytes,
    'epub' => LocalBookInputLimits.maxEpubBytes,
    _ => null,
  };
  final size = formatFileSize(file.size);
  // Rounding must not make a rejected file look exactly within the limit.
  final roundedOver =
      limit != null && file.size > limit && size == formatFileSize(limit);
  return [
    if (ext != null) ext.toUpperCase(),
    if (file.size > 0) roundedOver ? '>$size' : size,
  ].join(' · ');
}

class _ImportItemTile extends StatelessWidget {
  const _ImportItemTile({
    required this.item,
    required this.images,
    required this.showWaiting,
    required this.onRemove,
  });
  final VoidCallback? onRemove;
  final ImportItemState item;
  final ImageRepository? images;
  final bool showWaiting;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final summary = item.result?.content.detail.summary;
    final status = switch (item.phase) {
      ImportItemPhase.succeeded =>
        item.disposition == LocalBookImportDisposition.existing
            ? l.importItemExisting
            : l.importItemImported,
      ImportItemPhase.importing => l.importItemImporting,
      ImportItemPhase.failed => _fileProblem(
        l,
        item.problem ?? ImportProblem.unreadable,
        item.candidate,
      ),
      ImportItemPhase.ready => showWaiting ? l.importWaiting : _metadata(item),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ShioriSpace.medium),
      child: Row(
        children: [
          Expanded(
            child: BookActionPreview(
              compact: true,
              title: summary?.title ?? _name(item),
              cover: summary?.cover,
              images: images,
              subtitle: status,
            ),
          ),
          if (onRemove != null)
            IconButton(
              key: ValueKey(('import-remove', item.candidate.id)),
              tooltip: l.importRemoveFile(item.candidate.name),
              icon: const Icon(Icons.close, size: 18),
              color: colors.onSurfaceVariant,
              onPressed: onRemove,
            )
          else if (item.phase != ImportItemPhase.ready) ...[
            const SizedBox(width: ShioriSpace.small),
            Icon(
              switch (item.phase) {
                ImportItemPhase.failed => Icons.error_outline,
                ImportItemPhase.importing => Icons.menu_book_rounded,
                _ => Icons.check_circle_outline,
              },
              size: 18,
              color: item.phase == ImportItemPhase.failed
                  ? colors.error
                  : colors.primary,
            ),
          ],
        ],
      ),
    );
  }
}

class _ExistingBook extends StatefulWidget {
  const _ExistingBook({
    super.key,
    required this.library,
    required this.novel,
    required this.builder,
  });
  final LibraryRepository library;
  final NovelKey novel;
  final Widget Function(bool resume) builder;
  @override
  State<_ExistingBook> createState() => _ExistingBookState();
}

class _ExistingBookState extends State<_ExistingBook> {
  final _request = CancellationSource();
  late final _progress = widget.library.getProgress(
    widget.novel,
    cancellation: _request.token,
  );
  @override
  void dispose() {
    _request.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Result<ReadingProgress?>>(
    future: _progress,
    builder: (_, snapshot) => widget.builder(switch (snapshot.data) {
      Success(value: ReadingProgress()) => true,
      _ => false,
    }),
  );
}
