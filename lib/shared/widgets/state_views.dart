import 'dart:async';
import 'package:flutter/material.dart';
import '../../app/theme/shiori_theme.dart';

import '../../domain/errors/app_failure.dart';
import '../../l10n/generated/app_localizations.dart';
import 'empty_books.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    final label = message ?? AppLocalizations.of(context).loading;
    return _StateLayout(
      children: [
        SizedBox.square(
          dimension: 28,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            semanticsLabel: label,
          ),
        ),
        Text(label, textAlign: TextAlign.center),
      ],
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => _StateLayout(
    children: [
      const EmptyBooks(),
      Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    ],
  );
}

/// Actions are capabilities supplied by the owner, never inferred services.
/// The owner/transport must also enforce retry budgets and cooldown deadlines.
class FailureView extends StatefulWidget {
  const FailureView({
    super.key,
    required this.failure,
    this.onRetry,
    this.onBack,
    this.onReadCache,
    this.heading,
    this.message,
    this.secondaryAction,
    this.retryAvailable = true,
    this.now,
  });

  final AppFailure failure;
  final VoidCallback? onRetry;
  final VoidCallback? onBack;
  final VoidCallback? onReadCache;
  final Widget? heading;
  final String? message;
  final Widget? secondaryAction;
  final bool retryAvailable;
  final DateTime Function()? now;

  @override
  State<FailureView> createState() => _FailureViewState();
}

class _FailureViewState extends State<FailureView> {
  Timer? _cooldown;

  @override
  void initState() {
    super.initState();
    _scheduleCooldown();
  }

  @override
  void didUpdateWidget(FailureView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleCooldown();
  }

  void _scheduleCooldown() {
    _cooldown?.cancel();
    _cooldown = null;
    final remaining = widget.failure.retryNotBefore?.difference(
      widget.now?.call() ?? DateTime.now(),
    );
    if (widget.onRetry != null &&
        widget.failure.kind == FailureKind.rateLimited &&
        widget.failure.retryPolicy != RetryPolicy.never &&
        remaining != null &&
        remaining > Duration.zero) {
      _cooldown = Timer(remaining, () {
        if (!mounted) return;
        _scheduleCooldown();
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _cooldown?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.failure.isCancellation) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);

    final deadline = widget.failure.retryNotBefore;
    // Unknown cooldown has no safe immediate retry. Data policy must resolve it.
    final cooledDown =
        widget.failure.kind != FailureKind.rateLimited ||
        (deadline != null &&
            !(widget.now?.call() ?? DateTime.now()).isBefore(deadline));
    final mayRetry = widget.failure.retryPolicy != RetryPolicy.never;
    return _StateLayout(
      children: [
        ?widget.heading,
        Semantics(
          liveRegion: true,
          child: Text(
            widget.message ?? failureMessage(strings, widget.failure),
            textAlign: TextAlign.center,
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            if (mayRetry && widget.onRetry != null)
              FilledButton(
                onPressed: widget.retryAvailable && cooledDown
                    ? widget.onRetry
                    : null,
                child: Text(strings.retryAction),
              ),
            if (widget.onReadCache != null)
              OutlinedButton(
                onPressed: widget.onReadCache,
                child: Text(strings.readCacheAction),
              ),
            ?widget.secondaryAction,
            if (widget.onBack != null)
              TextButton(
                onPressed: widget.onBack,
                child: Text(strings.backAction),
              ),
          ],
        ),
      ],
    );
  }
}

String failureMessage(AppLocalizations strings, AppFailure failure) {
  if (failure.context == FailureContext.cacheMiss) {
    return strings.cacheMissMessage;
  }
  if (failure.context == FailureContext.textEncoding) {
    return strings.localTextDecodeFailure;
  }
  if (failure.context == FailureContext.textStructureLimit) {
    return strings.importParseStructureLimit;
  }
  if (failure.context == FailureContext.localParseTimeout) {
    return strings.localParseTimeout;
  }
  if (failure.context == FailureContext.invalidContent &&
      failure.operation == Operation.libraryWrite) {
    return strings.importInvalid;
  }
  return switch (failure.kind) {
    FailureKind.network ||
    FailureKind.timeout => strings.connectionFailureMessage,
    FailureKind.sourceUnavailable => strings.sourceUnavailableMessage,
    FailureKind.session => strings.sessionFailureMessage,
    FailureKind.accessRestricted => strings.accessRestrictedMessage,
    FailureKind.parse => strings.parseFailureMessage,
    FailureKind.notFound => strings.notFoundMessage,
    FailureKind.rateLimited => strings.rateLimitedMessage,
    FailureKind.database => strings.databaseFailureMessage,
    FailureKind.cache => strings.cacheFailureMessage,
    FailureKind.unsupported =>
      failure.context == FailureContext.unrecognizedSourceResponse
          ? strings.unrecognizedSourceResponseMessage
          : strings.unsupportedMessage,
    FailureKind.tooLarge => strings.tooLargeMessage,
    FailureKind.cancelled => '',
  };
}

class _StateLayout extends StatelessWidget {
  const _StateLayout({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < children.length; index++) ...[
            if (index > 0) const SizedBox(height: ShioriSpace.item),
            children[index],
          ],
        ],
      ),
    ),
  );
}
