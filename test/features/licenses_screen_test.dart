import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/theme/shiori_theme.dart';
import 'package:shiori/features/updates/licenses_screen.dart';
import 'package:shiori/l10n/generated/app_localizations.dart';

class _CustomLicenseEntry extends LicenseEntry {
  const _CustomLicenseEntry(this.packages, this.paragraphs);

  @override
  final Iterable<String> packages;

  @override
  final Iterable<LicenseParagraph> paragraphs;
}

Stream<LicenseEntry> _fixtureLicenses() => Stream.fromIterable([
  const _CustomLicenseEntry(
    ['zeta'],
    [
      LicenseParagraph('Centered Title', LicenseParagraph.centeredIndent),
      LicenseParagraph('Zeta body text.', 0),
      LicenseParagraph('Indented clause.', 2),
    ],
  ),
  const LicenseEntryWithLineBreaks(['alpha', 'Beta'], 'Shared MIT text.'),
  const LicenseEntryWithLineBreaks(['alpha'], 'Second alpha license.'),
]);

void main() {
  Widget app(
    Widget child, {
    Locale locale = const Locale('en'),
    Brightness brightness = Brightness.light,
  }) => MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    theme: shioriTheme(brightness),
    home: child,
  );

  testWidgets('mobile lists sorted packages, filters, and opens detail', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      app(
        const LicensesScreen(
          applicationVersion: 'v1.4.5',
          licenses: _fixtureLicenses,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l = AppLocalizations.of(tester.element(find.byType(LicensesScreen)));
    expect(find.text('v1.4.5'), findsOneWidget);
    expect(find.text(l.licensesPackageCount(3)), findsOneWidget);

    // Case-insensitive alphabetical order: alpha, Beta, zeta.
    final alphaY = tester.getTopLeft(find.text('alpha')).dy;
    final betaY = tester.getTopLeft(find.text('Beta')).dy;
    final zetaY = tester.getTopLeft(find.text('zeta')).dy;
    expect(alphaY, lessThan(betaY));
    expect(betaY, lessThan(zetaY));

    // Search filters case-insensitively and clear restores full list.
    await tester.enterText(find.byKey(const ValueKey('licenses-search')), 'ZE');
    await tester.pumpAndSettle();
    expect(find.text('zeta'), findsOneWidget);
    expect(find.text('alpha'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('licenses-search')),
      'no-such-pkg',
    );
    await tester.pumpAndSettle();
    expect(find.text(l.licensesEmpty), findsOneWidget);

    await tester.tap(find.byTooltip(l.readerSearchClear));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsOneWidget);

    // Tapping a package opens its detail route with all aggregated entries.
    await tester.tap(find.text('alpha'));
    await tester.pumpAndSettle();
    expect(find.text('Shared MIT text.'), findsOneWidget);
    expect(find.text('Second alpha license.'), findsOneWidget);
    expect(find.text(l.licensesSection(1, 2)), findsOneWidget);
    expect(find.text(l.licensesSection(2, 2)), findsOneWidget);

    // Navigating back returns to the package list.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(LicensesScreen), findsOneWidget);

    // Centered and indented paragraphs render cleanly in detail view.
    await tester.tap(find.text('zeta'));
    await tester.pumpAndSettle();
    expect(find.text('Centered Title'), findsOneWidget);
    expect(find.text('Indented clause.'), findsOneWidget);
  });

  testWidgets('desktop splits list and detail and preserves state on resize', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      app(
        const LicensesScreen(
          applicationVersion: 'v1.4.5',
          licenses: _fixtureLicenses,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // First package is shown automatically in the detail pane.
    expect(find.text('Shared MIT text.'), findsOneWidget);
    expect(find.text('Second alpha license.'), findsOneWidget);

    // Selecting another package switches the right-hand pane in place.
    await tester.tap(find.text('zeta'));
    await tester.pumpAndSettle();
    expect(find.text('Zeta body text.'), findsOneWidget);
    expect(find.text('Second alpha license.'), findsNothing);

    // Search query and selection survive crossing the 840px breakpoint.
    await tester.enterText(
      find.byKey(const ValueKey('licenses-search')),
      'zeta',
    );
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey(('license-package', 'zeta'))),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey(('license-package', 'alpha'))),
      findsNothing,
    );

    tester.view.physicalSize = const Size(1100, 720);
    await tester.pumpAndSettle();
    expect(find.text('Zeta body text.'), findsOneWidget);
  });

  testWidgets('stream failure displays retryable failure view', (tester) async {
    var attempts = 0;
    Stream<LicenseEntry> flaky() {
      attempts++;
      if (attempts == 1) {
        return Stream<LicenseEntry>.error(StateError('boom'));
      }
      return _fixtureLicenses();
    }

    await tester.pumpWidget(
      app(LicensesScreen(applicationVersion: 'v1.4.5', licenses: flaky)),
    );
    await tester.pumpAndSettle();

    final l = AppLocalizations.of(tester.element(find.byType(LicensesScreen)));
    expect(find.text(l.retryAction), findsOneWidget);
    await tester.tap(find.text(l.retryAction));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsOneWidget);
  });
}
