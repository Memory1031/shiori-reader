import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import '../../domain/contracts/local_book_decoder.dart';
import '../../l10n/generated/app_localizations.dart';
import 'detail_sections.dart';
import '../../shared/widgets/desktop_content_frame.dart';
import '../../shared/widgets/controller_scope.dart';
import '../../shared/widgets/shiori_menu.dart';
import '../../shared/widgets/state_views.dart';
import 'desktop_detail.dart';
import 'detail_controller.dart';

import 'volume_preview.dart';

class DetailScreen extends StatelessWidget {
  const DetailScreen({
    super.key,
    required this.novel,
    required this.repository,
    this.images,
    this.onRead,
    this.onShelf,
    this.onChapter,
    this.onTarget,
    this.onShelfSnapshot,
    this.actionFailure,
    this.showPendingActions = true,
    bool continueReading = false,
    this.progress,
    this.isOnShelf = false,
  }) : _continueReading = continueReading;
  final NovelKey novel;
  final NovelRepository repository;
  final ImageRepository? images;
  final ValueChanged<NovelKey>? onRead, onShelf;
  final ValueChanged<ChapterKey>? onChapter;
  final ValueChanged<LocalNavigationEntry>? onTarget;
  final ValueChanged<NovelSummary>? onShelfSnapshot;
  final AppFailure? actionFailure;
  final bool showPendingActions;
  final ReadingProgress? progress;
  final bool _continueReading, isOnShelf;
  bool get continueReading => _continueReading || progress != null;

  @override
  Widget build(BuildContext context) => ControllerScope<DetailController>(
    key: ValueKey((novel, repository)),
    create: () => DetailController(repository: repository, novel: novel),
    builder: (context, controller) {
      final strings = AppLocalizations.of(context);
      final loaded = controller.loaded;
      final canChangeShelf = onShelf != null || onShelfSnapshot != null;
      void changeShelf() {
        if (loaded == null) return;
        if (onShelfSnapshot != null) {
          onShelfSnapshot!(loaded.value.summary);
        } else {
          onShelf?.call(novel);
        }
      }

      final menu = PopupMenuButton<String>(
        key: const ValueKey('detail-more'),
        tooltip: strings.moreActions,
        icon: const Icon(Icons.more_horiz),
        onSelected: (value) {
          if (value == 'refresh') controller.refreshDetail();
          if (value == 'remove') changeShelf();
        },
        itemBuilder: (_) => [
          ShioriMenuItem(
            key: const ValueKey('detail-refresh'),
            value: 'refresh',
            icon: Icons.refresh,
            enabled: controller.canLoad,
            label: strings.detailRefresh,
          ),
          if (isOnShelf && loaded != null) ...[
            const PopupMenuDivider(),
            ShioriMenuItem(
              key: const ValueKey('detail-remove'),
              value: 'remove',
              destructive: true,
              icon: novel.sourceId == LocalBookIdentity.sourceId
                  ? Icons.delete_outline
                  : Icons.bookmark_remove_outlined,
              enabled: canChangeShelf,
              label: novel.sourceId == LocalBookIdentity.sourceId
                  ? strings.localDeleteBook
                  : strings.detailRemoveShelf,
            ),
          ],
        ],
      );
      final desktop = DesktopLayoutScope.useDesktopPage(context);
      if (loaded == null) {
        final placeholder = controller.loading
            ? const LoadingView()
            : controller.failure != null
            ? FailureView(
                failure: controller.failure!,
                onRetry: controller.load,
              )
            : Center(
                child: TextButton(
                  onPressed: controller.load,
                  child: Text(strings.retryAction),
                ),
              );
        return DesktopDetail(menu: menu, placeholder: placeholder);
      }

      final notices = [
        if (controller.loading)
          LinearProgressIndicator(semanticsLabel: strings.loading),
        if (loaded.isStale)
          Padding(
            padding: const EdgeInsets.only(bottom: ShioriSpace.item),
            child: Text(strings.detailStale),
          ),
        if (controller.failure != null)
          FailureView(
            failure: controller.failure!,
            onRetry: controller.refreshDetail,
            retryAvailable: !controller.loading,
          ),
      ];
      Widget read() => FilledButton.icon(
        key: const ValueKey('detail-read'),
        onPressed: onRead == null ? null : () => onRead!(novel),
        icon: const Icon(Icons.auto_stories_outlined, size: 18),
        label: Text(
          continueReading ? strings.detailContinue : strings.detailStart,
          textAlign: TextAlign.center,
        ),
      );
      Widget shelf(BuildContext context) => isOnShelf
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.bookmark_added_outlined,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: ShioriSpace.small),
                  Flexible(
                    child: Text(
                      strings.detailOnShelf,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            )
          : OutlinedButton(
              key: const ValueKey('detail-shelf'),
              onPressed: canChangeShelf ? changeShelf : null,
              child: Text(strings.detailAddShelf, textAlign: TextAlign.center),
            );
      final actionNotes = [
        if (actionFailure != null) FailureView(failure: actionFailure!),
        if (showPendingActions &&
            (onRead == null ||
                (onShelf == null && onShelfSnapshot == null))) ...[
          const SizedBox(height: ShioriSpace.small),
          Text(strings.detailActionsPending),
        ],
      ];
      // A local file without a description has nothing more to fetch, so its
      // synopsis section is left out; an online source says it has none.
      final showSynopsis =
          loaded.value.synopsis.trim().isNotEmpty ||
          novel.sourceId != LocalBookIdentity.sourceId;
      final catalog = VolumePreview(
        novel: novel,
        repository: repository,
        onChapter: onChapter,
        onTarget: onTarget,
        progress: progress,
      );

      final detail = loaded.value;
      return DesktopDetail(
        menu: menu,
        notices: notices,
        cover: DetailCover(book: detail.summary, images: images),
        info: DetailBookInfo(detail: detail, authorLines: desktop ? 2 : null),
        tags: detail.tags.isEmpty ? null : DetailTags(tags: detail.tags),
        location: progress == null
            ? null
            : DetailReadingPosition(progress: progress!),
        read: read(),
        shelf: shelf(context),
        actionNotes: actionNotes,
        synopsis: showSynopsis
            ? DetailSynopsis(
                key: ValueKey(('synopsis', novel)),
                text: detail.synopsis,
                lines: desktop ? 6 : 5,
              )
            : null,
        catalog: catalog,
      );
    },
  );
}
