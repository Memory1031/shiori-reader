import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../domain/errors/app_failure.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/capabilities.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../../shared/widgets/desktop_content_frame.dart';
import '../../shared/widgets/shiori_logo.dart';
import '../../shared/widgets/state_views.dart';

/// Opens the themed open-source licenses screen on the current navigator.
Future<void> openLicensesScreen(
  BuildContext context, {
  required String applicationVersion,
  Stream<LicenseEntry> Function()? licenses,
}) => Navigator.of(context).push<void>(
  platformPageRoute(
    context,
    settings: const RouteSettings(name: '/licenses'),
    builder: (_) => LicensesScreen(
      applicationVersion: applicationVersion,
      licenses: licenses,
    ),
  ),
);

/// Shiori-styled open-source license browser backed by [LicenseRegistry].
class LicensesScreen extends StatefulWidget {
  const LicensesScreen({
    super.key,
    required this.applicationVersion,
    this.licenses,
  });

  final String applicationVersion;

  /// Test seam for deterministic license streams; defaults to [LicenseRegistry].
  final Stream<LicenseEntry> Function()? licenses;

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _listScroll = ScrollController();
  final _detailScroll = ScrollController();

  List<_PackageLicenses> _packages = const [];
  bool _loading = true;
  bool _failed = false;
  String? _selectedName;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onQueryChanged);
    unawaited(_load());
  }

  @override
  void dispose() {
    _loadGeneration++;
    _search
      ..removeListener(_onQueryChanged)
      ..dispose();
    _searchFocus.dispose();
    _listScroll.dispose();
    _detailScroll.dispose();
    super.dispose();
  }

  void _onQueryChanged() => setState(() {});

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final grouped = <String, List<List<LicenseParagraph>>>{};
      final stream = (widget.licenses ?? () => LicenseRegistry.licenses)();
      await for (final entry in stream) {
        if (!mounted || generation != _loadGeneration) return;
        final paragraphs = entry.paragraphs.toList(growable: false);
        for (final package in entry.packages) {
          grouped.putIfAbsent(package, () => []).add(paragraphs);
        }
      }
      if (!mounted || generation != _loadGeneration) return;
      final packages =
          [
            for (final item in grouped.entries)
              _PackageLicenses(
                name: item.key,
                entries: List.unmodifiable(item.value),
              ),
          ]..sort((a, b) {
            final lower = a.name.toLowerCase().compareTo(b.name.toLowerCase());
            return lower != 0 ? lower : a.name.compareTo(b.name);
          });
      setState(() {
        _packages = List.unmodifiable(packages);
        _selectedName ??= packages.isEmpty ? null : packages.first.name;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  List<_PackageLicenses> get _filtered {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return _packages;
    return _packages
        .where((p) => p.name.toLowerCase().contains(query))
        .toList(growable: false);
  }

  void _selectOnDesktop(_PackageLicenses package) {
    if (_selectedName == package.name) return;
    setState(() => _selectedName = package.name);
    if (_detailScroll.hasClients) {
      _detailScroll.jumpTo(0);
    }
  }

  void _openDetailOnMobile(BuildContext context, _PackageLicenses package) {
    setState(() => _selectedName = package.name);
    Navigator.of(context).push<void>(
      platformPageRoute(
        context,
        builder: (_) => _LicenseDetailScreen(package: package),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final desktop = DesktopLayoutScope.useDesktopPage(context);

    Widget body;
    if (_loading) {
      body = const LoadingView();
    } else if (_failed) {
      body = FailureView(
        failure: AppFailure(
          kind: FailureKind.parse,
          operation: Operation.chapter,
          retryPolicy: RetryPolicy.manual,
        ),
        onRetry: _load,
      );
    } else {
      body = desktop ? _buildDesktop(context) : _buildMobile(context);
    }

    return Scaffold(
      appBar: desktop ? null : AppBar(title: Text(l.updateLicenses)),
      body: SafeArea(
        child: Column(
          children: [
            if (desktop)
              DesktopPageChrome(
                child: DesktopPageToolbar(
                  title: l.updateLicenses,
                  leading:
                      ModalRoute.of(context)?.impliesAppBarDismissal == true
                      ? const BackButton()
                      : null,
                ),
              ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  Widget _buildSummary(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ShioriSpace.item,
        vertical: ShioriSpace.medium,
      ),
      decoration: BoxDecoration(
        color: summarySurfaceColor(colors),
        borderRadius: BorderRadius.circular(ShioriShape.control),
      ),
      child: Row(
        children: [
          const ShioriMark(),
          const SizedBox(width: ShioriSpace.medium),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(l.appTitle, style: theme.textTheme.titleSmall),
                    if (widget.applicationVersion.isNotEmpty) ...[
                      const SizedBox(width: ShioriSpace.small),
                      Flexible(
                        child: Text(
                          widget.applicationVersion,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: ShioriSpace.tight / 2),
                Text(
                  l.licensesPackageCount(_packages.length),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hasQuery = _search.text.isNotEmpty;
    return TextField(
      key: const ValueKey('licenses-search'),
      controller: _search,
      focusNode: _searchFocus,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: l.licensesSearchHint,
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: hasQuery
            ? IconButton(
                tooltip: l.readerSearchClear,
                onPressed: () {
                  _search.clear();
                  _searchFocus.requestFocus();
                },
                icon: const Icon(Icons.close, size: 18),
              )
            : null,
      ),
    );
  }

  Widget _buildPackageList(
    BuildContext context, {
    required List<_PackageLicenses> items,
    required bool desktop,
    String? activeName,
  }) {
    final l = AppLocalizations.of(context);
    if (items.isEmpty) {
      return EmptyView(message: l.licensesEmpty);
    }
    return Scrollbar(
      controller: _listScroll,
      child: ListView.builder(
        controller: _listScroll,
        padding: EdgeInsets.fromLTRB(
          desktop ? 0 : ShioriSpace.small,
          ShioriSpace.tight,
          desktop ? ShioriSpace.item : ShioriSpace.small,
          ShioriSpace.section,
        ),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          final selected = desktop && item.name == activeName;
          return _PackageRow(
            package: item,
            selected: selected,
            showChevron: !desktop,
            showDivider: index < items.length - 1,
            onTap: () => desktop
                ? _selectOnDesktop(item)
                : _openDetailOnMobile(context, item),
          );
        },
      ),
    );
  }

  Widget _buildMobile(BuildContext context) {
    final items = _filtered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ShioriSpace.page,
            ShioriSpace.small,
            ShioriSpace.page,
            ShioriSpace.medium,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSummary(context),
              const SizedBox(height: ShioriSpace.medium),
              _buildSearchField(context),
            ],
          ),
        ),
        Expanded(
          child: _buildPackageList(context, items: items, desktop: false),
        ),
      ],
    );
  }

  Widget _buildDesktop(BuildContext context) {
    final items = _filtered;
    final colors = Theme.of(context).colorScheme;
    final active = items.isEmpty
        ? null
        : items.firstWhere(
            (p) => p.name == _selectedName,
            orElse: () => items.first,
          );

    return DesktopContentFrame(
      maxWidth: ShioriLayout.detail,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 300,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: ShioriSpace.item),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSummary(context),
                      const SizedBox(height: ShioriSpace.medium),
                      _buildSearchField(context),
                    ],
                  ),
                ),
                const SizedBox(height: ShioriSpace.small),
                Expanded(
                  child: _buildPackageList(
                    context,
                    items: items,
                    desktop: true,
                    activeName: active?.name,
                  ),
                ),
              ],
            ),
          ),
          VerticalDivider(
            width: 1,
            thickness: 1,
            color: colors.outlineVariant.withValues(alpha: .45),
          ),
          Expanded(
            child: active == null
                ? EmptyView(message: AppLocalizations.of(context).licensesEmpty)
                : SelectionArea(
                    child: Scrollbar(
                      controller: _detailScroll,
                      child: SingleChildScrollView(
                        controller: _detailScroll,
                        padding: const EdgeInsets.fromLTRB(
                          ShioriSpace.section,
                          0,
                          ShioriSpace.item,
                          ShioriSpace.section,
                        ),
                        child: _LicenseDetailContent(
                          package: active,
                          showHeader: true,
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PackageLicenses {
  const _PackageLicenses({required this.name, required this.entries});

  final String name;
  final List<List<LicenseParagraph>> entries;
}

class _PackageRow extends StatelessWidget {
  const _PackageRow({
    required this.package,
    required this.selected,
    required this.showChevron,
    required this.showDivider,
    required this.onTap,
  });

  final _PackageLicenses package;
  final bool selected;
  final bool showChevron;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return BookListItem(
      key: ValueKey(('license-package', package.name)),
      minHeight: 56,
      selected: selected,
      showDivider: showDivider,
      onTap: onTap,
      child: Builder(
        builder: (context) {
          final highlighted = BookListItem.activeOf(context) && !selected;
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      package.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: highlighted ? colors.primary : null,
                      ),
                    ),
                    const SizedBox(height: ShioriSpace.tight / 2),
                    Text(
                      l.licensesEntryCount(package.entries.length),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (showChevron) ...[
                const SizedBox(width: ShioriSpace.small),
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _LicenseDetailScreen extends StatelessWidget {
  const _LicenseDetailScreen({required this.package});

  final _PackageLicenses package;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(package.name)),
      body: SafeArea(
        child: SelectionArea(
          child: Scrollbar(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                ShioriSpace.page,
                ShioriSpace.small,
                ShioriSpace.page,
                ShioriSpace.section,
              ),
              child: _LicenseDetailContent(package: package, showHeader: false),
            ),
          ),
        ),
      ),
    );
  }
}

class _LicenseDetailContent extends StatelessWidget {
  const _LicenseDetailContent({
    required this.package,
    required this.showHeader,
  });

  final _PackageLicenses package;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final total = package.entries.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader) ...[
          Text(package.name, style: theme.textTheme.titleLarge),
          const SizedBox(height: ShioriSpace.tight),
          Text(
            l.licensesEntryCount(total),
            style: theme.textTheme.bodySmall?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: ShioriSpace.item),
        ],
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(height: ShioriSpace.item),
          if (total > 1) ...[
            Text(
              l.licensesSection(i + 1, total),
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: ShioriSpace.small),
          ],
          Container(
            padding: const EdgeInsets.all(ShioriSpace.page),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: .55),
              borderRadius: BorderRadius.circular(ShioriShape.control),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var p = 0; p < package.entries[i].length; p++) ...[
                  if (p > 0) const SizedBox(height: ShioriSpace.medium),
                  _ParagraphView(paragraph: package.entries[i][p]),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ParagraphView extends StatelessWidget {
  const _ParagraphView({required this.paragraph});

  final LicenseParagraph paragraph;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (paragraph.indent == LicenseParagraph.centeredIndent) {
      return Text(
        paragraph.text,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
          height: 1.6,
        ),
      );
    }
    return Padding(
      padding: EdgeInsetsDirectional.only(start: paragraph.indent * 16.0),
      child: Text(
        paragraph.text,
        style: theme.textTheme.bodyMedium?.copyWith(height: 1.65),
      ),
    );
  }
}
