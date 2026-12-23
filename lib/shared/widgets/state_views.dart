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
  const EmptyView({
    super.key,
    required this.message,
    this.hint,
    this.illustration = const EmptyBooks(),
  });
  final Widget illustration;
  final String? hint;
  final String message;

  @override
  Widget build(BuildContext context) => _StateLayout(
    children: [
      illustration,
      Text(
        message,
        textAlign: TextAlign.center,
        style: hint == null
            ? Theme.of(context).textTheme.bodyMedium
            : Theme.of(context).textTheme.titleMedium,
      ),
      if (hint case final detail?)
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Text(
            detail,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
    ],
  );
}

/// Actions are capabilities supplied by the owner, never inferred services.
/// The owner/transport must also enforce retry budgets and cooldown deadlines.
class FailureView extends StatelessWidget {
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
  Widget build(BuildContext context) {
    if (failure.isCancellation) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    return _StateLayout(
      children: [
        ?heading,
        Semantics(
          liveRegion: true,
          child: Text(
            message ?? failureMessage(strings, failure),
            textAlign: TextAlign.center,
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            if (onRetry != null && failure.retryPolicy != RetryPolicy.never)
              RetryAction(
                failure: failure,
                onRetry: onRetry!,
                available: retryAvailable,
                now: now,
              ),
            if (onReadCache != null)
              OutlinedButton(
                onPressed: onReadCache,
                child: Text(strings.readCacheAction),
              ),
            ?secondaryAction,
            if (onBack != null)
              TextButton(onPressed: onBack, child: Text(strings.backAction)),
          ],
        ),
      ],
    );
  }
}

/// A known deadline changes the label and eligibility, never initiates a request.
class RetryAction extends StatefulWidget {
  const RetryAction({
    super.key,
    required this.failure,
    required this.onRetry,
    this.available = true,
    this.textOnly = false,
    this.now,
  });

  final AppFailure failure;
  final VoidCallback onRetry;
  final bool available;
  final bool textOnly;
  final DateTime Function()? now;

  @override
  State<RetryAction> createState() => _RetryActionState();
}

class _RetryActionState extends State<RetryAction> {
  Timer? _cooldown;
  int _seconds = 0;
  int _initialSeconds = 0;

  @override
  void initState() {
    super.initState();
    _scheduleCooldown();
  }

  @override
  void didUpdateWidget(RetryAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.failure != oldWidget.failure) _initialSeconds = 0;
    _scheduleCooldown();
  }

  void _scheduleCooldown() {
    _cooldown?.cancel();
    _cooldown = null;
    _seconds = 0;
    final remaining = widget.failure.retryNotBefore?.difference(
      widget.now?.call() ?? DateTime.now(),
    );
    if (widget.failure.kind == FailureKind.rateLimited &&
        widget.failure.retryPolicy != RetryPolicy.never &&
        remaining != null &&
        remaining > Duration.zero) {
      // Recompute from the deadline, including after the app was suspended.
      const second = Duration.microsecondsPerSecond;
      final micros = remaining.inMicroseconds;
      _seconds = (micros + second - 1) ~/ second;
      if (_seconds > _initialSeconds) _initialSeconds = _seconds;
      _cooldown = Timer(Duration(microseconds: (micros - 1) % second + 1), () {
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
    final strings = AppLocalizations.of(context);
    final failure = widget.failure;
    // A missing deadline does not grant an immediate retry.
    final ready =
        failure.kind != FailureKind.rateLimited ||
        (failure.retryNotBefore != null && _seconds == 0);
    final action =
        widget.available && ready && failure.retryPolicy != RetryPolicy.never
        ? widget.onRetry
        : null;
    final label = Text(
      _seconds > 0 ? strings.retryCountdown(_seconds) : strings.retryAction,
      style: _seconds > 0
          ? TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)
          : null,
      textAlign: TextAlign.center,
    );
    // Reserve the original label's space when the countdown shrinks.
    final child = _initialSeconds == _seconds
        ? label
        : Stack(
            alignment: Alignment.center,
            children: [
              Visibility(
                visible: false,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: Text(strings.retryCountdown(_initialSeconds)),
              ),
              label,
            ],
          );
    return widget.textOnly
        ? TextButton(onPressed: action, child: child)
        : FilledButton(onPressed: action, child: child);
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
