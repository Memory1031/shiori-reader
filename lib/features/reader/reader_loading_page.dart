import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/state_views.dart';

/// Keep the loading geometry independent of system bars and reader toolbars.
class ReaderLoadingPage extends StatelessWidget {
  const ReaderLoadingPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    body: Stack(
      fit: StackFit.expand,
      children: [
        LoadingView(message: AppLocalizations.of(context).readerOpening),
        if (Navigator.of(context).canPop())
          const Positioned(
            top: 0,
            left: 0,
            child: SafeArea(child: BackButton()),
          ),
      ],
    ),
  );
}

class ReaderFailureHeading extends StatelessWidget {
  const ReaderFailureHeading(this.title, {super.key, this.offline = false});

  final String title;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          offline ? Icons.cloud_off_outlined : Icons.menu_book_outlined,
          color: theme.colorScheme.primary,
          size: 36,
        ),
        const SizedBox(height: ShioriSpace.page),
        Text(
          title,
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// The page stays mounted and lays out beneath the paper until restoration ends.
class ReaderOpeningTransition extends StatelessWidget {
  const ReaderOpeningTransition({
    super.key,
    required this.ready,
    required this.child,
  });

  final ValueListenable<bool> ready;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: ready,
    child: child,
    builder: (context, ready, child) => Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: !ready,
          child: ExcludeFocus(
            excluding: !ready,
            child: ExcludeSemantics(excluding: !ready, child: child!),
          ),
        ),
        IgnorePointer(
          ignoring: ready,
          child: ExcludeSemantics(
            excluding: ready,
            child: AnimatedOpacity(
              opacity: ready ? 0 : 1,
              duration: ShioriMotion.of(context, ShioriMotion.feedback),
              curve: Curves.easeOut,
              child: ready
                  ? ColoredBox(color: Theme.of(context).scaffoldBackgroundColor)
                  : const ReaderLoadingPage(),
            ),
          ),
        ),
      ],
    ),
  );
}
