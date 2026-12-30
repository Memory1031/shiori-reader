import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// In-memory browsing only. The view owns its controller; this stores a list
/// visible row and relative pixels under matching data and layout contracts.
class CatalogBrowsingState {
  Object? _data, _layout;
  int _attachment = 0, revision = 0;
  bool _active = true;
  ({int center, double offset})? position;
  final collapsed = <String>{};

  int attach() => ++_attachment;
  bool owns(int attachment) => _active && attachment == _attachment;

  bool configure(int attachment, Object data, Object layout) {
    if (!owns(attachment)) return false;
    final changed = _data != data || _layout != layout;
    if (_data != data) collapsed.clear();
    if (changed) {
      _data = data;
      _layout = layout;
      position = null;
      revision++;
    }
    return changed;
  }

  void remember(int attachment, int version, int center, double offset) {
    if (owns(attachment) && revision == version && offset.isFinite) {
      position = (center: center, offset: offset);
    }
  }

  void invalidate() {
    _active = false;
    _attachment++;
    position = null;
    collapsed.clear();
  }
}

Object catalogBrowsingLayout(BuildContext context, Size size) => (
  size,
  MediaQuery.textScalerOf(context),
  Theme.of(context).textTheme,
  Theme.of(context).visualDensity,
  Theme.of(context).listTileTheme,
  MediaQuery.paddingOf(context),
  Localizations.localeOf(context),
  Directionality.of(context),
);

/// Inspect only laid-out children. Reopening at this row never measures the
/// unseen prefix, even if browsing moved far from the reading chapter.
({int center, double offset})? captureCatalogBrowsing(
  ScrollPosition position, {
  required int center,
  required RenderObject? before,
  required RenderObject? after,
  bool endAnchor = false,
  bool? restoreEndAnchor,
}) {
  (int, double)? visible;
  void inspect(RenderObject? sliver, bool reverse) {
    if (sliver is RenderSliverPadding) sliver = sliver.child;
    if (sliver is! RenderSliverMultiBoxAdaptor) return;
    for (
      var child = sliver.firstChild;
      child != null;
      child = sliver.childAfter(child)
    ) {
      final index =
          (child.parentData! as SliverMultiBoxAdaptorParentData).index!;
      final top =
          RenderAbstractViewport.of(child).getOffsetToReveal(child, 0).offset -
          position.pixels +
          (endAnchor && center > 0 ? position.viewportDimension : 0);
      if (top + child.size.height <= 0 || top >= position.viewportDimension) {
        continue;
      }
      if (visible == null || top < visible!.$2) {
        visible = (reverse ? center - index - 1 : center + index, top);
      }
    }
  }

  inspect(before, true);
  inspect(after, false);
  final row = visible;
  return row == null
      ? null
      : (
          center: row.$1,
          offset:
              ((restoreEndAnchor ?? endAnchor) && row.$1 > 0
                  ? position.viewportDimension
                  : 0) -
              row.$2,
        );
}

/// Sent to the reader header only when the current row leaves or re-enters
/// the viewport. A hidden (folded) chapter can also offer a locate action.
class CatalogLocationNotification extends Notification {
  const CatalogLocationNotification(this.locate);
  final VoidCallback? locate;
}

/// View-owned viewport. Each catalog chooses its own initial target, while
/// attachment, lazy rows and post-layout browsing capture follow one lifecycle.
mixin CatalogViewport<T extends StatefulWidget> on State<T> {
  CatalogBrowsingState? _session;
  Size? _viewportSize;
  int _attachment = -1;
  ScrollController? _scroll;
  ScrollController? get catalogScroll => _scroll;
  ScrollController? _pending;
  var _before = GlobalKey(), _after = GlobalKey();
  int _center = 0;
  bool _endAnchor = false;
  bool positioning = false;
  final _trackedRow = GlobalKey();
  VoidCallback? _locate;
  bool _checkingVisibility = false;
  bool _offscreen = false;

  void _checkLocation() {
    if (_checkingVisibility || (_locate == null && !_offscreen)) return;
    _checkingVisibility = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkingVisibility = false;
      if (!mounted || positioning || _scroll?.hasClients != true) return;
      final row = _trackedRow.currentContext?.findRenderObject();
      var visible = false;
      if (row is RenderBox && row.attached && row.hasSize) {
        final viewport = RenderAbstractViewport.of(row);
        final top = row.localToGlobal(Offset.zero, ancestor: viewport).dy;
        visible =
            top < _scroll!.position.viewportDimension &&
            top + row.size.height > 0;
      }
      final offscreen = _locate != null && !visible;
      if (offscreen == _offscreen) return;
      _offscreen = offscreen;
      CatalogLocationNotification(
        offscreen ? _locateCurrent : null,
      ).dispatch(context);
    });
  }

  void _locateCurrent() {
    if (!mounted ||
        ModalRoute.of(context)?.isCurrent == false ||
        _locate == null) {
      return;
    }
    // Reuse the lazy initial positioning path; never scroll through the prefix.
    setState(() {
      ownedBrowsing?.position = null;
      _locate!();
      clearCatalogScroll();
    });
  }

  CatalogBrowsingState? get ownedBrowsing =>
      _session?.owns(_attachment) == true ? _session : null;
  RenderObject? get precedingRows => _before.currentContext?.findRenderObject();
  RenderObject? get followingRows => _after.currentContext?.findRenderObject();

  bool configureCatalog(
    BuildContext context,
    Size size,
    CatalogBrowsingState? session,
    Object data,
  ) {
    final previousSize = _viewportSize;
    _viewportSize = size;
    final replaced = _session != session;
    if (replaced) {
      _session = session;
      _attachment = -1;
    }
    if (session == null) return replaced;
    if (ModalRoute.of(context)?.isCurrent != false && _attachment < 0) {
      _attachment = session.attach();
    }
    // Resizing an open panel invalidates pixel offsets, not the chapter
    // being browsed. Retain only its row, never an old controller or extent.
    final row = !replaced && previousSize != size && session._data == data
        ? ownedBrowsing?.position?.center
        : null;
    final changed = session.configure(
      _attachment,
      data,
      catalogBrowsingLayout(context, size),
    );
    if (changed && row != null) {
      // A nonzero center sliver grows from the viewport's trailing edge.
      session.remember(
        _attachment,
        session.revision,
        row,
        row > 0 ? size.height : 0,
      );
    }
    return changed || replaced;
  }

  void resetRows() {
    _before = GlobalKey();
    _after = GlobalKey();
  }

  void clearCatalogScroll() {
    _scroll?.dispose();
    _scroll = null;
  }

  void useCatalogScroll(ScrollController scroll, {VoidCallback? onBrowse}) {
    clearCatalogScroll();
    _scroll = scroll;
    resetRows();
    scroll.addListener(() {
      if (positioning) return;
      _checkLocation();
      onBrowse?.call();
      rememberCatalog();
    });
  }

  void rememberCatalog() {
    final session = ownedBrowsing, scroll = _scroll;
    if (session == null || scroll == null || _pending == scroll) return;
    final attachment = _attachment, version = session.revision;
    _pending = scroll;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pending != scroll) return;
      _pending = null;
      if (!mounted || positioning || _scroll != scroll || !scroll.hasClients) {
        return;
      }
      final row = captureCatalogBrowsing(
        scroll.position,
        center: _center,
        before: precedingRows,
        after: followingRows,
        endAnchor: _endAnchor,
        restoreEndAnchor: true,
      );
      if (row != null) {
        session.remember(attachment, version, row.center, row.offset);
      }
    });
  }

  Widget catalogViewport({
    required Key key,
    required int center,
    required bool endAnchor,
    required int count,
    required IndexedWidgetBuilder row,
    EdgeInsets? padding,
    int? currentIndex,
    VoidCallback? onLocate,
  }) {
    _locate = onLocate;
    _checkLocation();
    Widget item(BuildContext context, int index) {
      final child = row(context, index);
      return index == currentIndex
          ? KeyedSubtree(key: _trackedRow, child: child)
          : child;
    }

    _center = center;
    _endAnchor = endAnchor;
    final after = SliverList(
      key: padding == null ? _after : null,
      delegate: SliverChildBuilderDelegate(
        (context, i) => item(context, center + i),
        childCount: count - center,
        semanticIndexOffset: center,
      ),
    );
    return CustomScrollView(
      key: key,
      controller: _scroll,
      center: _after,
      anchor: endAnchor ? 1 : 0,
      semanticChildCount: count,
      slivers: [
        if (center > 0)
          SliverList(
            key: _before,
            delegate: SliverChildBuilderDelegate(
              (context, i) => item(context, center - i - 1),
              childCount: center,
              semanticIndexCallback: (_, i) => center - i - 1,
            ),
          ),
        if (padding == null)
          after
        else
          SliverPadding(key: _after, padding: padding, sliver: after),
      ],
    );
  }

  @override
  void dispose() {
    clearCatalogScroll();
    super.dispose();
  }
}
