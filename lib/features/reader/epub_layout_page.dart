import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'epub_webview_host.dart';
import 'epub_page_inspection.dart';
import 'epub_page_turn.dart';
import 'epub_width_fit.dart';
import 'reader_tap_zones.dart';
import 'svg_paper_art.dart';
import '../../shared/capabilities.dart';
import '../../domain/contracts/local_content_links.dart';
import '../../shared/epub_link_address.dart';
import '../../shared/epub_presentation_policy.dart';

const _macMouseTapHandler = 'shioriEpubMouseTap';
// AppKit delivers clicks inside the embedded NSView to WebKit, not Flutter.
const _macMouseTapScript =
    '''
(() => {
  let down;
  document.addEventListener('mousedown', e => {
    down = e.isTrusted && e.button === 0 && !e.ctrlKey ? e : null;
  }, true);
  document.addEventListener('click', e => {
    const start = down;
    down = null;
    if (!start || !e.isTrusted || e.button !== 0 || e.detail === 0 ||
        e.ctrlKey || e.timeStamp - start.timeStamp >= 350 ||
        Math.hypot(e.screenX - start.screenX, e.screenY - start.screenY) >= 8 ||
        e.target.closest('a[href^="$epubLinkPrefix"]')) return;
    window.flutter_inappwebview.callHandler('$_macMouseTapHandler',
      document.title, e.clientX / innerWidth, e.clientY / innerHeight);
  }, true);
})();
''';

/// The exact themed document loaded by the static native host.
String epubLayoutDocument(
  String html,
  Color paper,
  Color foreground,
  Brightness brightness,
  bool pointerFirst,
) {
  final background = paper.toARGB32().toRadixString(16).substring(2);
  final ink = foreground.toARGB32().toRadixString(16).substring(2);
  // Mouse drags turn pages; keep them from selecting or dragging content.
  final interactionStyle = pointerFirst
      ? 'html,body,body *{-webkit-user-select:none!important;user-select:none!important;-webkit-user-drag:none!important;}'
      : '';
  final svgTextStyle =
      brightness == Brightness.dark && html.contains('class="shiori-svg-page"')
      ? 'body.shiori-svg-page>svg text:not([fill]){fill:#$ink;}'
      : '';
  // The first anonymous layer stays below authored layers and unlayered rules.
  // Engines without cascade layers ignore this optional width protection.
  final document = html.replaceFirst(
    '<head>',
    '<head><meta http-equiv="Content-Security-Policy" content="script-src \'none\'; connect-src \'none\'; base-uri \'none\'; form-action \'none\'"><style>@layer{:where(body:not(.shiori-svg-page) p){max-width:100%;}}</style>',
  );
  // Full-height author wrappers already consume the viewport.
  final padding = epubPresentationRequiresFit(html) ? '0' : '8px';
  return document.replaceFirst('</head>', '''<style>
html,body{background:#$background!important;color:#$ink;margin:0!important;}
html,body{scrollbar-width:none;}
::-webkit-scrollbar{display:none;}
body{font-size:clamp(12px,5.7vw,20px);padding:$padding!important;box-sizing:border-box;display:flow-root;overflow-wrap:break-word;}
img{max-width:100%;height:auto;}
$svgTextStyle
$interactionStyle
</style></head>''');
}

/// A short authored page, not the renderer for normal long-form reading.
class EpubLayoutPage extends StatefulWidget {
  const EpubLayoutPage({
    super.key,
    required this.html,
    required this.onCenterTap,
    this.chromeVisible,
    this.onPrevious,
    this.onNext,
    required this.onReady,
    this.onFailed,
    this.startAtEnd = false,
    this.maxDocumentWidth,
    this.onRequestFocus,
    this.links = const [],
    this.onLink,
    this.prepareArtwork = themedSvgPaperArtwork,
    this.onInspection,
  });
  final Future<String> Function(String html, Color ink) prepareArtwork;

  /// Explicit developer measurement only; ordinary reading never invokes it.
  final ValueChanged<EpubPageInspection>? onInspection;
  final List<LocalContentLink> links;
  final ValueChanged<LocalContentLink>? onLink;
  final String html;
  final VoidCallback onCenterTap, onReady;
  final bool startAtEnd;
  final double? maxDocumentWidth;
  final VoidCallback? onRequestFocus;

  /// While true, taps dismiss the reader chrome instead of turning pages.
  final ValueListenable<bool>? chromeVisible;
  final VoidCallback? onPrevious, onNext, onFailed;
  @override
  State<EpubLayoutPage> createState() => EpubLayoutPageState();
}

class EpubLayoutPageState extends State<EpubLayoutPage>
    with WidgetsBindingObserver {
  final _contacts = <int>{};
  ({int id, Offset down, Duration time})? _press;
  int _interactionEpoch = 0;
  (Size, Rect)? _viewport;
  bool _turnPending = false;
  bool _touchScrolling = false;
  double _manualZoom = 1, _panZoomStart = 1;
  bool _pinching = false;
  bool get _svgPage => widget.html.contains('class="shiori-svg-page"');
  String? _loadedDocument;
  String? _reportedDocument;
  int _fitGeneration = 0;
  (String, Size)? _fitRequest, _fitted;
  bool get _ready =>
      !_artworkPending &&
      _document != null &&
      identical(_loadedDocument, _document) &&
      (!epubPresentationRequiresFit(widget.html) ||
          _fitRequest != null && _fitRequest == _fitted);
  String? _preparedHtml;
  String? _preparingSource;
  Color? _preparingInk;
  bool _artworkPending = false;
  int _viewGeneration = 0;
  int _artworkGeneration = 0;
  int _tapRequest = 0;
  InAppWebViewController? _webController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _retireInput();
      _contacts.clear();
    }
  }

  // Coordinates and scroll boundaries belong to one viewport, even when a
  // fold returns to the starting size before the platform query completes.
  void _retireInput() {
    _tapRequest++;
    _interactionEpoch++;
    _press = null;
    _touchScrolling = false;
    _pinching = false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _prepareArtwork(String html, Color ink) {
    if (identical(_preparingSource, html) && _preparingInk == ink) return;
    final sameSource = identical(_preparingSource, html);
    _preparingSource = html;
    _preparingInk = ink;
    final generation = ++_artworkGeneration;
    if (!sameSource) _preparedHtml = null;
    _artworkPending = false;
    if (!html.contains('class="shiori-svg-page"')) {
      _preparedHtml = html;
      return;
    }
    _artworkPending = true;
    unawaited(
      widget.prepareArtwork(html, ink).then((prepared) {
        if (mounted && generation == _artworkGeneration) {
          setState(() {
            _preparedHtml = prepared;
            _artworkPending = false;
          });
        }
      }),
    );
  }

  @override
  void didUpdateWidget(covariant EpubLayoutPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.html, widget.html)) {
      _manualZoom = 1;
      _viewGeneration++;
      _press = null;
      _loadedDocument = null;
      _reportedDocument = null;
      _fitRequest = _fitted = null;
    }
  }

  Rect _regionRect(LocalLinkRegion region, Size size) {
    // Matches the sanitized SVG's xMidYMin meet, including side letterboxing.
    final width = size.width < size.height * region.aspectRatio
        ? size.width
        : size.height * region.aspectRatio;
    final height = width / region.aspectRatio;
    final left = (size.width - width) / 2;
    return Rect.fromLTRB(
      left + region.left * width,
      region.top * height,
      left + region.right * width,
      region.bottom * height,
    );
  }

  LocalContentLink? _linkAt(Offset point, Size size) {
    if (!_ready || widget.onLink == null) return null;
    for (final link in widget.links.reversed) {
      if (link.region case final region?) {
        if (_regionRect(region, size).contains(point)) return link;
      }
    }
    return null;
  }

  /// True only for a confirmed boundary of the still-visible document.
  Future<bool> turnAtBoundary(bool forward) async {
    final controller = _webController;
    final document = _document;
    final epoch = _interactionEpoch;
    if (!_ready ||
        _turnPending ||
        controller == null ||
        ModalRoute.of(context)?.isCurrent == false) {
      return false;
    }
    _turnPending = true;
    try {
      final result = await controller
          .evaluateJavascript(source: epubPageTurnScript(forward))
          .timeout(const Duration(seconds: 2));
      return result == 'boundary' &&
          mounted &&
          _ready &&
          epoch == _interactionEpoch &&
          identical(document, _document) &&
          identical(controller, _webController) &&
          ModalRoute.of(context)?.isCurrent != false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    } on TimeoutException {
      return false;
    } finally {
      _turnPending = false;
    }
  }

  void _pageTap(Offset point, Size size) {
    switch (readerTapZone(
      point.dx,
      size.width,
      chromeVisible: widget.chromeVisible?.value ?? false,
    )) {
      case ReaderTap.previous:
        widget.onPrevious?.call();
      case ReaderTap.next:
        widget.onNext?.call();
      case ReaderTap.center:
        widget.onCenterTap();
    }
  }

  Future<void> _textPageTap(
    Offset point,
    Size size,
    VoidCallback onBlank, {
    required bool readerOwnsPointer,
    bool scaledSvg = false,
  }) async {
    final controller = _webController;
    final document = _document;
    final request = _tapRequest;
    if (!_ready ||
        controller == null ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    try {
      // The browser owns transformed glyphs and scrolled coordinates.
      // On Windows only the reader receives mouse presses, so dispatch the
      // resolved internal link here rather than waiting for native navigation.
      final address = await controller
          .evaluateJavascript(
            source: scaledSvg
                ? '''(function(){
const svg=document.querySelector('body.shiori-svg-page>svg');
const {x,y}=${_viewportPoint(point, size)};
const matrix=svg&&svg.getScreenCTM();
if(!matrix)return null;
const p=new DOMPoint(x,y).matrixTransform(matrix.inverse());
const b=svg.viewBox.baseVal;
return [(p.x-b.x)/b.width,(p.y-b.y)/b.height];
})()'''
                : '''(function(){
const {x,y}=${_viewportPoint(point, size)};
const e=document.elementFromPoint(x,y);
const a=e&&e.closest('a[href^="$epubLinkPrefix"]');
return a?a.getAttribute('href'):null;
})()''',
          )
          .timeout(const Duration(seconds: 2));
      if (!mounted ||
          request != _tapRequest ||
          !_ready ||
          !identical(document, _document) ||
          !identical(controller, _webController) ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      if (address == null) {
        onBlank();
      } else if (scaledSvg && address is List && address.length == 2) {
        final x = address[0], y = address[1];
        final link = x is num && y is num
            ? widget.links.reversed.where((link) {
                final region = link.region;
                return region != null &&
                    x >= region.left &&
                    x <= region.right &&
                    y >= region.top &&
                    y <= region.bottom;
              }).firstOrNull
            : null;
        if (link != null) {
          widget.onLink?.call(link);
        } else {
          onBlank();
        }
      } else if (readerOwnsPointer && address is String) {
        _activateTextLink(epubLinkId(address));
      }
    } catch (_) {
      // A failed or late hit test must not turn a link into a page turn.
    }
  }

  void _activateTextLink(int? id) {
    if (id == null) return;
    final link = widget.links
        .where((link) => link.presentationId == id)
        .firstOrNull;
    if (link != null) widget.onLink?.call(link);
  }

  // Only normalized Flutter coordinates are interpolated. The host queries
  // the real visual viewport, including its current scale and offset.
  String _viewportPoint(Offset point, Size size) =>
      '''(function(){
const v=window.visualViewport;
const x=${point.dx / size.width}*(v?v.width:window.innerWidth)+(v?v.offsetLeft:0);
const y=${point.dy / size.height}*(v?v.height:window.innerHeight)+(v?v.offsetTop:0);
return {x,y};
})()''';

  void _zoom(double value, Offset point) {
    final controller = _webController;
    if (!_ready ||
        controller == null ||
        !value.isFinite ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final scaled = value.clamp(.25, 4.0);
    final next = (scaled - 1).abs() < .001 ? 1.0 : scaled;
    if (next == _manualZoom) return;
    _tapRequest++;
    setState(() => _manualZoom = next);
    unawaited(_applyZoom(controller, next, point));
  }

  Future<void> _applyZoom(
    InAppWebViewController controller,
    double zoom,
    Offset point,
  ) async {
    try {
      await controller.evaluateJavascript(
        source: 'window.__shioriEpubZoom($zoom, ${point.dx}, ${point.dy})',
      );
    } on PlatformException {
      // The same view may be leaving while a pinch event is in flight.
    }
  }

  Future<void> _scrollDocument(Offset point, Size size, Offset delta) async {
    final controller = _webController;
    if (!_ready ||
        controller == null ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    try {
      // Match native wheel routing: scroll the nearest overflow box that can
      // move, then the document. Author scripts remain disabled.
      await controller.evaluateJavascript(
        source:
            '''(function(){
const dx=${delta.dx},dy=${delta.dy};
const {x: pointerX,y: pointerY}=${_viewportPoint(point, size)};
for(let e=document.elementFromPoint(pointerX,pointerY);e&&e!==document.scrollingElement;e=e.parentElement){
  const s=getComputedStyle(e);
  const x=['auto','scroll'].includes(s.overflowX)?dx:0;
  const y=['auto','scroll'].includes(s.overflowY)?dy:0;
  if(!x&&!y)continue;
  const beforeX=e.scrollLeft,beforeY=e.scrollTop;
  e.scrollBy({left:x,top:y,behavior:'instant'});
  if(e.scrollLeft!==beforeX||e.scrollTop!==beforeY)return;
}
window.scrollBy({left:dx,top:dy,behavior:'instant'});
})()''',
      );
    } on PlatformException {
      // A scroll may be in flight when the plugin view is disposed.
    }
  }

  // Inlined documents can reach ~10 MiB. The source string is held by
  // reference and compared with identical(), so no multi-MiB hashing or
  // equality ever runs; the generation keys the webview owner instead of the
  // document itself. identity hashes are avoided on purpose: they are not
  // unique and can be reused after the old string is collected.
  String? _sourceHtml;
  Color? _paper;
  Color? _foreground;
  Brightness? _brightness;
  bool? _pointerFirst;
  String? _document;

  String _documentOf(
    String html,
    Color paper,
    Color foreground,
    Brightness brightness,
    bool pointerFirst,
  ) {
    final cached = _document;
    if (cached != null &&
        identical(_sourceHtml, html) &&
        _paper == paper &&
        _foreground == foreground &&
        _brightness == brightness &&
        _pointerFirst == pointerFirst) {
      return cached;
    }
    final document = epubLayoutDocument(
      html,
      paper,
      foreground,
      brightness,
      pointerFirst,
    );
    _sourceHtml = html;
    _paper = paper;
    _foreground = foreground;
    _brightness = brightness;
    _pointerFirst = pointerFirst;
    _press = null;
    return _document = document;
  }

  void _reportReady() {
    if (!mounted || !_ready || identical(_reportedDocument, _document)) return;
    _reportedDocument = _document;
    widget.onReady();
    if (widget.onInspection != null) unawaited(_inspect(document: _document));
  }

  Future<void> _inspect({required String? document}) async {
    try {
      // Native evaluateJavascript need not await a Promise. Poll the same fixed
      // read-only measurement until fonts settle, without injecting a bridge.
      for (var attempt = 0; attempt < 40; attempt++) {
        final result = await _webController?.evaluateJavascript(
          source: epubPageInspectionSynchronousScript,
        );
        if (!mounted || !identical(document, _document) || !_ready) return;
        final value = result is String
            ? jsonDecode(result)
            : jsonDecode(jsonEncode(result));
        if (value is Map && value.length < 32 && value['fontsReady'] == true) {
          widget.onInspection?.call(
            EpubPageInspection(Map<String, dynamic>.from(value)),
          );
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      throw const FormatException('Host fonts or measurement unavailable');
    } catch (_) {
      if (mounted && identical(document, _document)) {
        widget.onInspection?.call(
          const EpubPageInspection({'error': 'host_measurement_unavailable'}),
        );
      }
    }
  }

  bool _fitsViewport(String document, Size size) {
    if (!epubPresentationRequiresFit(widget.html)) return true;
    final request = (document, size);
    if (identical(_loadedDocument, document) && _fitRequest != request) {
      _fitRequest = request;
      final generation = ++_fitGeneration;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _checkFit(request, generation),
      );
    }
    return _fitted == request;
  }

  Future<void> _checkFit((String, Size) request, int generation) async {
    bool current() =>
        mounted &&
        generation == _fitGeneration &&
        identical(request.$1, _document);
    try {
      final controller = _webController;
      if (controller != null && current()) {
        // Fonts may still be settling after the platform view reports loaded.
        for (var attempt = 0; attempt < 20; attempt++) {
          final result = await controller
              .evaluateJavascript(source: epubSinglePageFitScript)
              .timeout(const Duration(seconds: 2));
          if (!current()) return;
          // Enlargement was chosen by the reader, not by the publisher.
          if (result == 'fits' || _manualZoom != 1) {
            setState(() => _fitted = request);
            _reportReady();
            return;
          }
          if (result != 'pending') break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
          if (!current()) return;
        }
      }
    } catch (_) {
      // If the host cannot verify the geometry, keep native pagination.
    }
    if (current()) widget.onFailed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final readerOwnsPointer = EpubWebViewHost.usesInlineView(context);
    final macMouse = EpubWebViewHost.operatingSystemOf(context) == 'macos';
    _prepareArtwork(widget.html, theme.colorScheme.onSurface);
    if (_preparedHtml == null) {
      return ColoredBox(color: theme.scaffoldBackgroundColor);
    }
    final document = _artworkPending && _document != null
        ? _document!
        : _documentOf(
            _preparedHtml!,
            theme.scaffoldBackgroundColor,
            theme.colorScheme.onSurface,
            theme.brightness,
            ShioriCapabilities.of(context).pointerFirst,
          );
    // Artwork may resolve to the document already loaded by the retained
    // owner. No navigation (and therefore no new load callback) is needed.
    if (_ready && !identical(_reportedDocument, document)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reportReady());
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        final size = bounds.biggest;
        final documentWidth = math.min(
          size.width,
          widget.maxDocumentWidth ?? size.width,
        );
        final documentRect = Rect.fromLTWH(
          (size.width - documentWidth) / 2,
          0,
          documentWidth,
          size.height,
        );
        final viewport = (size, documentRect);
        if (_viewport != viewport) {
          _retireInput();
          _viewport = viewport;
        }
        Offset inDocument(Offset point) => point - documentRect.topLeft;
        void scroll(Offset point, Offset delta) {
          if (documentRect.contains(point)) {
            unawaited(
              _scrollDocument(inDocument(point), documentRect.size, delta),
            );
          }
        }

        final webView = _StaticWebView(
          key: ValueKey(_viewGeneration),
          document: document,
          startAtEnd: widget.startAtEnd,
          widthFit: !_svgPage || readerOwnsPointer,
          manualZoom: () => _manualZoom,
          onController: (controller) {
            if (identical(document, _document)) _webController = controller;
          },
          onMacMouseTap: macMouse
              ? (fraction) {
                  if (!mounted ||
                      !_ready ||
                      !identical(document, _document) ||
                      ModalRoute.of(context)?.isCurrent == false) {
                    return;
                  }
                  final point = Offset(
                    fraction.dx * documentRect.width,
                    fraction.dy * documentRect.height,
                  );
                  if (_linkAt(point, documentRect.size) case final link?) {
                    widget.onLink?.call(link);
                  } else {
                    _pageTap(point + documentRect.topLeft, size);
                  }
                }
              : null,
          onTextLink: (id) {
            if (!mounted ||
                _contacts.isNotEmpty && _press == null ||
                !_ready ||
                !identical(document, _document) ||
                ModalRoute.of(context)?.isCurrent == false) {
              return;
            }
            _tapRequest++;
            _activateTextLink(id);
          },
          onReady: () {
            if (!identical(document, _document)) return;
            setState(() => _loadedDocument = document);
            _reportReady();
          },
          onFailed: () {
            setState(() => _loadedDocument = null);
            widget.onFailed?.call();
          },
        );
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            _tapRequest++;
            // Only a primary press may navigate or turn the page. Pointer-up
            // no longer carries the released mouse button, so decide here.
            // A second contact retires this press. Lifting it cannot arm
            // the remaining finger; only a new first down starts a gesture.
            _contacts.add(e.pointer);
            _press = _contacts.length == 1 && e.buttons == kPrimaryButton
                ? (id: e.pointer, down: e.localPosition, time: e.timeStamp)
                : null;
            _touchScrolling = false;
            if (readerOwnsPointer && _press != null) {
              widget.onRequestFocus?.call();
            }
          },
          onPointerCancel: (e) {
            _contacts.remove(e.pointer);
            if (_press?.id == e.pointer) _press = null;
          },
          onPointerUp: (e) {
            _contacts.remove(e.pointer);
            final press = _press;
            if (press == null || press.id != e.pointer) return;
            _press = null;
            if (_touchScrolling ||
                epubPresentationRequiresFit(widget.html) && !_ready) {
              return;
            }
            final down = press.down;
            final delta = e.localPosition - down;
            if (delta.dx.abs() >= 48 && delta.dx.abs() > delta.dy.abs() * 1.5) {
              (delta.dx < 0 ? widget.onNext : widget.onPrevious)?.call();
            } else if (delta.distance < 8 &&
                e.timeStamp - press.time < const Duration(milliseconds: 350)) {
              if (macMouse &&
                  e.kind == PointerDeviceKind.mouse &&
                  documentRect.contains(down)) {
                return;
              }
              if (readerOwnsPointer && widget.chromeVisible?.value == true) {
                widget.onCenterTap();
                return;
              }
              void onBlank() => _pageTap(down, size);
              if (!documentRect.contains(down)) {
                onBlank();
                return;
              }
              final point = inDocument(down);
              if (readerOwnsPointer && _svgPage && _manualZoom != 1) {
                unawaited(
                  _textPageTap(
                    point,
                    documentRect.size,
                    onBlank,
                    readerOwnsPointer: true,
                    scaledSvg: true,
                  ),
                );
                return;
              }
              // The enclosing Listener receives taps even when the native
              // WebView wins the gesture arena. Dispatch links here so a
              // hotspot in the center cannot turn into a Chrome tap or vanish.
              if (_linkAt(point, documentRect.size) case final link?) {
                widget.onLink?.call(link);
                return;
              }
              if (widget.html.contains('href="$epubLinkPrefix')) {
                unawaited(
                  _textPageTap(
                    point,
                    documentRect.size,
                    onBlank,
                    readerOwnsPointer: readerOwnsPointer,
                  ),
                );
              } else {
                onBlank();
              }
            }
          },
          onPointerSignal: readerOwnsPointer
              ? (e) {
                  if (e is PointerScrollEvent) {
                    final delta = e.scrollDelta;
                    if (HardwareKeyboard.instance.isControlPressed) {
                      if (documentRect.contains(e.localPosition)) {
                        _zoom(
                          _manualZoom * math.pow(1.1, -delta.dy / 120),
                          inDocument(e.localPosition),
                        );
                      }
                    } else {
                      scroll(
                        e.localPosition,
                        HardwareKeyboard.instance.isShiftPressed &&
                                delta.dx == 0
                            ? Offset(delta.dy, 0)
                            : delta,
                      );
                    }
                  }
                }
              : null,
          onPointerPanZoomStart: readerOwnsPointer
              ? (_) {
                  _panZoomStart = _manualZoom;
                  _pinching = false;
                }
              : null,
          onPointerPanZoomUpdate: readerOwnsPointer
              ? (e) {
                  _pinching = _pinching || e.scale != 1;
                  if (_pinching) {
                    if (documentRect.contains(e.localPosition)) {
                      _zoom(
                        _panZoomStart * e.scale,
                        inDocument(e.localPosition),
                      );
                    }
                  } else {
                    scroll(e.localPosition, -e.localPanDelta);
                  }
                }
              : null,
          onPointerMove: readerOwnsPointer
              ? (e) {
                  final press = _press;
                  if (press == null ||
                      press.id != e.pointer ||
                      e.kind != PointerDeviceKind.touch) {
                    return;
                  }
                  final down = press.down;
                  final delta = e.localPosition - down;
                  if (_touchScrolling) {
                    scroll(down, Offset(0, -e.localDelta.dy));
                  } else if (delta.dy.abs() > kTouchSlop &&
                      delta.dy.abs() > delta.dx.abs()) {
                    _touchScrolling = true;
                    scroll(down, Offset(0, -delta.dy));
                  }
                }
              : null,
          child: Center(
            child: SizedBox.fromSize(
              size: documentRect.size,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // The Windows plugin requests focus and forwards mouse-down
                  // to WebView2. Keep the texture, not its pointer/focus owner.
                  if (readerOwnsPointer)
                    ExcludeFocus(child: IgnorePointer(child: webView))
                  else
                    webView,
                  if (!_fitsViewport(document, documentRect.size))
                    ColoredBox(color: theme.scaffoldBackgroundColor),
                  if (_ready &&
                      widget.onLink != null &&
                      (!readerOwnsPointer || _manualZoom == 1))
                    for (final link in widget.links)
                      if (link.region case final region?)
                        Positioned.fromRect(
                          rect: _regionRect(region, documentRect.size),
                          child: Semantics(
                            label: link.label,
                            link: true,
                            onTap: () => widget.onLink?.call(link),
                            child: MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Theme data reloads serially on the source document's owner. Windows uses an
/// inline view; mobile adopts its prepared headless view once.
class _StaticWebView extends StatefulWidget {
  const _StaticWebView({
    super.key,
    required this.document,
    required this.widthFit,
    required this.startAtEnd,
    required this.manualZoom,
    required this.onReady,
    this.onFailed,
    required this.onController,
    required this.onTextLink,
    this.onMacMouseTap,
  });
  final String document;
  final bool widthFit, startAtEnd;
  final double Function() manualZoom;
  final ValueChanged<Offset>? onMacMouseTap;
  final VoidCallback onReady;
  final VoidCallback? onFailed;
  final ValueChanged<InAppWebViewController> onController;
  final ValueChanged<int> onTextLink;
  @override
  State<_StaticWebView> createState() => _StaticWebViewState();
}

class _StaticWebViewState extends State<_StaticWebView> {
  HeadlessInAppWebView? _headless;
  WebViewEnvironment? _environment;
  Timer? _deadline;
  bool _starting = false, _prepared = false, _attached = false;
  bool _loaded = false, _ready = false, _failed = false;
  InAppWebViewController? _controller;
  InAppWebView? _view;
  String? _loadingDocument;
  String? _loadingData, _loadingTitle;
  int _loadGeneration = 0;
  bool _reloading = false, _finishing = false, _finishPending = false;
  Offset? _themeScrollOffset;
  bool _didOpenAtEnd = false;

  @override
  void didUpdateWidget(_StaticWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.document, widget.document)) {
      _ready = false;
      // An in-flight navigation finishes before loading the newest theme.
      // WebView2's about:blank load callbacks carry no document identity.
      if (_loaded && _controller != null) unawaited(_reload());
    }
  }

  Future<void> _reload() async {
    if (!mounted || _failed || _controller == null || _reloading) return;
    _reloading = true;
    _loaded = false;
    _ready = false;
    _deadline?.cancel();
    _deadline = Timer(const Duration(seconds: 15), _fail);
    try {
      // Keep the original position across superseded theme navigations. The
      // Windows plugin does not implement getScrollY/scrollTo; ExecuteScript
      // runs these fixed host commands while authored JavaScript stays disabled.
      if (_themeScrollOffset == null) {
        try {
          if (_environment != null) {
            final position = await _controller!.evaluateJavascript(
              source: '[window.scrollX, window.scrollY]',
            );
            if (position is List &&
                position.length == 2 &&
                position.every((value) => value is num && value.isFinite)) {
              _themeScrollOffset = Offset(
                (position[0] as num).toDouble(),
                (position[1] as num).toDouble(),
              );
            }
          } else {
            final x = await _controller!.getScrollX();
            final y = await _controller!.getScrollY();
            if (x != null && y != null) {
              _themeScrollOffset = Offset(x.toDouble(), y.toDouble());
            }
          }
        } catch (_) {
          // An unavailable position must not prevent the theme from loading.
        }
      }
      if (!mounted || _failed) return;
      final data = _dataFor(widget.document);
      await _controller!.loadData(data: data, baseUrl: WebUri('about:blank'));
    } catch (_) {
      _fail();
    } finally {
      _reloading = false;
      // Some native hosts finish before the loadData method reply arrives.
      // Replay that notification only after the single-flight request ends.
      if (_finishPending && mounted && !_failed) {
        _finishPending = false;
        unawaited(_loadFinished());
      }
    }
  }

  String _dataFor(String document) {
    _loadingDocument = document;
    _loadingTitle = 'shiori-static-${++_loadGeneration}';
    // about:blank callbacks have no document identity. Inert host metadata
    // lets native title/progress reads verify the actual document, without
    // enabling mobile JavaScript or trusting publisher content.
    return _loadingData = document.replaceFirst(
      '<head>',
      '<head><title>$_loadingTitle</title>',
    );
  }

  Future<bool> _documentComplete(InAppWebViewController controller) async {
    if (_environment != null) {
      // The pinned Windows getTitle implementation returns the URL. Keep
      // this bounded host read alongside its fixed scroll commands instead.
      final state = await controller.evaluateJavascript(
        source: '[document.title, document.readyState]',
      );
      return state is List &&
          state.length == 2 &&
          state[0] == _loadingTitle &&
          state[1] == 'complete';
    }
    final title = await controller.getTitle();
    final progress = await controller.getProgress();
    final loading = await controller.isLoading();
    return title == _loadingTitle && progress == 100 && !loading;
  }

  InAppWebViewSettings get _settings => InAppWebViewSettings(
    // WKWebView and Android need this for host evaluation, even on a
    // linkless page. WebView2 can run host scripts with this disabled.
    // The parser and CSP still strip or forbid scripts from the book.
    javaScriptEnabled:
        widget.document.contains('href="$epubLinkPrefix') ||
        epubPresentationRequiresFit(widget.document) ||
        !EpubWebViewHost.usesInlineView(context),
    javaScriptCanOpenWindowsAutomatically: false,
    supportMultipleWindows: true,
    blockNetworkLoads: true,
    allowFileAccess: false,
    allowContentAccess: false,
    allowFileAccessFromFileURLs: false,
    allowUniversalAccessFromFileURLs: false,
    domStorageEnabled: false,
    databaseEnabled: false,
    geolocationEnabled: false,
    disableContextMenu: true,
    transparentBackground: true,
    overScrollMode: OverScrollMode.NEVER,
    disallowOverScroll: true,
    useShouldOverrideUrlLoading: true,
    useOnRenderProcessGone: true,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_starting) {
      _starting = true;
      _deadline = Timer(const Duration(seconds: 15), _fail);
      unawaited(_prepare());
    }
  }

  Future<void> _prepare() async {
    try {
      _environment = await EpubWebViewHost.prepare(context);
      if (!mounted || _failed) return;
      final data = _dataFor(widget.document);
      // A Windows environment creates a new inline native view; the plugin
      // does not adopt the headless document. Wait for the visible view's load.
      if (_environment != null) {
        setState(() => _prepared = true);
        return;
      }
      final headless = _headless = HeadlessInAppWebView(
        webViewEnvironment: _environment,
        initialSettings: _settings,
        initialUserScripts: widget.onMacMouseTap == null
            ? null
            : UnmodifiableListView([
                UserScript(
                  source: _macMouseTapScript,
                  injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                  forMainFrameOnly: true,
                ),
              ]),
        initialData: InAppWebViewInitialData(
          data: data,
          baseUrl: WebUri('about:blank'),
        ),
        shouldOverrideUrlLoading: _navigation,
        onWebViewCreated: (controller) {
          if (mounted && !_failed) _controller = controller;
        },
        onCreateWindow: (_, _) async => false,
        onPermissionRequest: (_, request) async => PermissionResponse(
          resources: request.resources,
          action: PermissionResponseAction.DENY,
        ),
        onLoadStop: (_, _) => _loadFinished(),
        onReceivedError: (_, request, _) => _receivedError(request),
        onRenderProcessGone: (_, _) => _fail(),
        onWebContentProcessDidTerminate: (_) => _fail(),
      );
      // Native creation is awaitable here, unlike an inline platform view's initState.
      await headless.run();
      if (!mounted || _failed) {
        await _disposeHeadless(headless);
        return;
      }
      setState(() => _prepared = true);
    } catch (_) {
      _fail();
    }
  }

  Future<NavigationActionPolicy> _navigation(
    InAppWebViewController _,
    NavigationAction action,
  ) async {
    final id = epubLinkId(action.request.url?.toString());
    if (mounted &&
        _ready &&
        !_failed &&
        action.isForMainFrame &&
        action.hasGesture != false &&
        id != null) {
      widget.onTextLink(id);
    }
    final url = action.request.url?.toString();
    return url == 'about:blank'
        ? NavigationActionPolicy.ALLOW
        : NavigationActionPolicy.CANCEL;
  }

  void _receivedError(WebResourceRequest request) {
    // WebView2 reports the intentionally canceled host-link request as an
    // error. It must not retire the readable static document or its owner.
    if (request.isForMainFrame == true &&
        epubLinkId(request.url.toString()) == null) {
      _fail();
    }
  }

  Future<void> _loadFinished() async {
    if (!mounted || _failed) return;
    if (_reloading || _finishing) {
      _finishPending = true;
      return;
    }
    final controller = _controller;
    if (controller == null) return;
    _finishing = true;
    var reload = false;
    final generation = _loadGeneration;
    try {
      final complete = await _documentComplete(controller);
      if (!mounted || _failed || generation != _loadGeneration) return;
      if (_reloading) {
        _finishPending = true;
        return;
      }
      if (!complete) return;
      if (!identical(_loadingDocument, widget.document)) {
        reload = true;
        return;
      }
      if (widget.widthFit) {
        // Fit before restoring position, so a theme reload cannot clamp the
        // saved scroll offset against the document's unscaled dimensions.
        await controller.evaluateJavascript(
          source: epubWidthFitScript(widget.manualZoom()),
        );
        if (!mounted || _failed) return;
        if (!identical(_loadingDocument, widget.document)) {
          reload = true;
          return;
        }
      }
      final offset = _themeScrollOffset;
      if (offset != null) {
        try {
          if (_environment != null) {
            await controller.evaluateJavascript(
              source: 'window.scrollTo(${offset.dx}, ${offset.dy})',
            );
          } else {
            await controller.scrollTo(
              x: offset.dx.round(),
              y: offset.dy.round(),
            );
          }
        } catch (_) {
          // Keep the readable document if the native view rejects restoration.
        }
        if (!mounted || _failed) return;
        if (!identical(_loadingDocument, widget.document)) {
          reload = true;
          return;
        }
      }
      _themeScrollOffset = null;
      _loaded = true;
      _notifyReady();
    } catch (_) {
      _fail();
    } finally {
      _finishing = false;
      if (mounted && !_failed) {
        if (reload) {
          _finishPending = false;
          unawaited(_reload());
        } else if (_finishPending) {
          _finishPending = false;
          unawaited(_loadFinished());
        }
      }
    }
  }

  void _notifyReady() {
    if (!mounted || _failed || _ready || !_loaded || !_attached) return;
    _ready = true;
    final document = widget.document;
    bool current() =>
        mounted && !_failed && _ready && identical(document, widget.document);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!current()) return;
      // The adopted view now has its reading viewport and the width fit has
      // finished. A theme reload restores its own offset, not the entry edge.
      if (widget.startAtEnd && !_didOpenAtEnd) {
        try {
          for (var attempt = 0; attempt < 20 && current(); attempt++) {
            final result = await _controller!.evaluateJavascript(
              source: epubStartAtEndScript,
            );
            if (!current()) return;
            if (result == 'boundary' || result == 'within') {
              _didOpenAtEnd = true;
              break;
            }
            if (result != 'pending') break;
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
          if (!current()) return;
          if (!_didOpenAtEnd) {
            _fail();
            return;
          }
        } catch (_) {
          if (current()) _fail();
          return;
        }
      }
      _deadline?.cancel();
      widget.onReady();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _fail() {
    if (!mounted || _failed) return;
    _failed = true;
    _deadline?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onFailed?.call();
    });
    setState(() {});
  }

  Future<void> _disposeHeadless(HeadlessInAppWebView? view) async {
    try {
      await view?.dispose();
    } catch (_) {
      // A failed native creation may have no native resource to dispose.
    }
  }

  @override
  void dispose() {
    _deadline?.cancel();
    unawaited(_disposeHeadless(_headless));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_prepared || _failed) return const SizedBox.expand();
    // The plugin creates its platform owner in the Widget constructor, so
    // retaining only a Flutter State/key is insufficient to retain WebView2.
    return _view ??= InAppWebView(
      headlessWebView: _headless,
      webViewEnvironment: _environment,
      initialSettings: _settings,
      initialData: _headless == null
          ? InAppWebViewInitialData(
              data: _loadingData!,
              baseUrl: WebUri('about:blank'),
            )
          : null,
      onWebViewCreated: (controller) {
        _controller = controller;
        widget.onController(controller);
        if (widget.onMacMouseTap != null) {
          controller.addJavaScriptHandler(
            handlerName: _macMouseTapHandler,
            callback: (args) {
              if (!mounted ||
                  !_ready ||
                  _failed ||
                  args.length != 3 ||
                  args[0] != _loadingTitle ||
                  args[1] is! num ||
                  args[2] is! num) {
                return;
              }
              final x = args[1] as num, y = args[2] as num;
              if (x >= 0 && x <= 1 && y >= 0 && y <= 1) {
                widget.onMacMouseTap?.call(Offset(x.toDouble(), y.toDouble()));
              }
            },
          );
        }
        _attached = true;
        if (_loaded && !identical(_loadingDocument, widget.document)) {
          unawaited(_reload());
          return;
        }
        _notifyReady();
      },
      shouldOverrideUrlLoading: _navigation,
      onCreateWindow: (_, _) async => false,
      onPermissionRequest: (_, request) async => PermissionResponse(
        resources: request.resources,
        action: PermissionResponseAction.DENY,
      ),
      onLoadStop: (_, _) => _loadFinished(),
      onReceivedError: (_, request, _) => _receivedError(request),
      onRenderProcessGone: (_, _) => _fail(),
      onWebContentProcessDidTerminate: (_) => _fail(),
      gestureRecognizers: {
        Factory<VerticalDragGestureRecognizer>(
          () => VerticalDragGestureRecognizer(),
        ),
      },
    );
  }
}
