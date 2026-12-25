import 'dart:async';
import 'dart:math' as math;

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app/theme/shiori_theme.dart';

/// Reader chrome geometry derived from text scale, so running headers and
/// toolbars grow with accessibility sizes instead of clipping. Content
/// gutters reserve only the running header / footer; toolbars overlay the
/// page, which keeps pagination stable while they show and hide.
@immutable
class ReaderChromeMetrics {
  const ReaderChromeMetrics._({
    required this.header,
    required this.footer,
    required this.topBar,
    required this.bottomBar,
  });

  factory ReaderChromeMetrics.of(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final line = math.max(18.0, scaler.scale(12) * 1.5);
    return ReaderChromeMetrics._(
      header: line + edge + inner,
      footer: line + edge + inner,
      topBar: math.max(56, scaler.scale(15) * 1.5 + 32),
      bottomBar: math.max(64, scaler.scale(14) * 1.5 + 40),
    );
  }

  /// Gutters reserved above and below the page for the running header and
  /// the status footer.
  final double header, footer;

  /// Space between a running line and the screen edge, which the hidden
  /// system bars no longer pad, and between the line and the page.
  static const edge = 18.0, inner = 8.0;

  /// Quiet opacity applied to passive running chrome so prose stays primary.
  static const mutedAlpha = .78;

  /// Heights of the top and bottom toolbars.
  final double topBar, bottomBar;
}

/// Hides the status and navigation bars and keeps the screen awake while
/// any reader is open on touch platforms. Reference-counted so a nested
/// link reader does not restore either under the outer reader. Bars stay
/// hidden while toolbars toggle, so safe-area insets, and therefore
/// pagination, never change mid-session; [ReaderStatusRow] shows the time
/// and battery in their place.
abstract final class ReaderSystemUi {
  static int _depth = 0;

  /// Holds the screen on; replaced in tests, where no plugin is registered.
  @visibleForTesting
  static Future<void> Function(bool enable) keepAwake = _platformKeepAwake;

  static Future<void> _platformKeepAwake(bool enable) =>
      WakelockPlus.toggle(enable: enable);

  static void _setReaderCutout(bool enabled) {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    const channel = OptionalMethodChannel('dev.shiori.reader/app');
    unawaited(channel.invokeMethod<void>('setReaderCutout', enabled));
  }

  static void enter() {
    if (_depth++ == 0) {
      _setReaderCutout(true);
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
      _keepAwake(true);
    }
  }

  static void exit() {
    if (_depth == 0) return;
    if (--_depth == 0) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
      _setReaderCutout(false);
      _keepAwake(false);
    }
  }

  /// A device that refuses the wake lock only dims as usual.
  static void _keepAwake(bool enable) {
    unawaited(
      keepAwake(enable).catchError((Object error) {
        debugPrint('Reader keep-awake unavailable: $error');
      }),
    );
  }
}

/// Clock and battery for immersive reading. Battery is omitted when the
/// device reports none or the platform cannot read it.
class ReaderStatusRow extends StatefulWidget {
  const ReaderStatusRow({super.key, required this.progress, this.battery});

  /// Right-aligned reading progress, e.g. the current chapter percentage.
  final Widget progress;

  /// Injected for tests; defaults to the platform battery.
  final Battery? battery;

  @override
  State<ReaderStatusRow> createState() => _ReaderStatusRowState();
}

class _ReaderStatusRowState extends State<ReaderStatusRow> {
  late final Battery _battery = widget.battery ?? Battery();
  Timer? _tick;
  DateTime _now = DateTime.now();
  int? _level;
  BatteryState _state = BatteryState.unknown;

  @override
  void initState() {
    super.initState();
    _scheduleTick();
    unawaited(_readBattery());
  }

  // Wake on the next minute boundary rather than polling.
  void _scheduleTick() {
    final now = DateTime.now();
    final next = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
    ).add(const Duration(minutes: 1));
    _tick = Timer(next.difference(now), () {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      unawaited(_readBattery());
      _scheduleTick();
    });
  }

  // Polled with the clock: the state stream is an EventChannel whose
  // missing-plugin errors cannot be caught, and a minute is fresh enough.
  Future<void> _readBattery() async {
    try {
      final level = await _battery.batteryLevel;
      final state = await _battery.batteryState;
      if (mounted && (level != _level || state != _state)) {
        setState(() {
          _level = level;
          _state = state;
        });
      }
    } on Object {
      // No battery or no platform implementation: keep the clock only.
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  TextStyle _style(BuildContext context) {
    final theme = Theme.of(context);
    return (theme.textTheme.labelSmall ?? const TextStyle()).copyWith(
      color: theme.colorScheme.onSurfaceVariant.withValues(
        alpha: ReaderChromeMetrics.mutedAlpha,
      ),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = _style(context);
    final color = style.color!;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(_now),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final level = _level;
    // Desktop emulators and PCs without a battery commonly report 0 or less.
    final showBattery =
        level != null && level > 0 && _state != BatteryState.unknown;
    final charging =
        _state == BatteryState.charging || _state == BatteryState.full;
    final size = MediaQuery.textScalerOf(context).scale(style.fontSize ?? 12);
    // A forced strut gives every label the same line box whatever fallback
    // font a run uses. CJK fallback (e.g. "下午") otherwise shifts where
    // digits are drawn relative to the reported baseline, so the glyph is
    // centred against a Latin-only label box instead of sharing its line.
    final strut = StrutStyle.fromTextStyle(
      style,
      height: 1,
      forceStrutHeight: true,
    );
    Text label(String text) =>
        Text(text, style: style, strutStyle: strut, maxLines: 1);
    return DefaultTextStyle.merge(
      style: style,
      child: Row(
        children: [
          label(time),
          if (showBattery) ...[
            const SizedBox(width: 10),
            ExcludeSemantics(
              child: CustomPaint(
                // Digit height is about 0.72em in common UI faces.
                size: Size(size * 1.6, size * .72),
                painter: _BatteryGlyph(
                  level: level / 100,
                  charging: charging,
                  color: color,
                  low: theme.colorScheme.error,
                ),
              ),
            ),
            const SizedBox(width: ShioriSpace.tight),
            label('$level%'),
          ],
          const SizedBox(width: ShioriSpace.medium),
          // Clock and battery keep their size; progress ellipsizes on narrow
          // pages.
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: widget.progress,
            ),
          ),
        ],
      ),
    );
  }
}

class _BatteryGlyph extends CustomPainter {
  _BatteryGlyph({
    required this.level,
    required this.charging,
    required this.color,
    required this.low,
  });
  final double level;
  final bool charging;
  final Color color, low;

  @override
  void paint(Canvas canvas, Size size) {
    // Own layer so the charging bolt can knock out of the level fill.
    canvas.saveLayer(Offset.zero & size, Paint());
    final cap = size.width * .08;
    final body = Rect.fromLTWH(0, 0, size.width - cap, size.height);
    final stroke = math.max(1.0, size.height * .1);
    final outline = Paint()
      ..color = color.withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        body.deflate(stroke / 2),
        Radius.circular(size.height * .22),
      ),
      outline,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(body.right, size.height * .3, cap, size.height * .4),
        Radius.circular(cap / 2),
      ),
      Paint()..color = color.withValues(alpha: .7),
    );
    final inner = body.deflate(stroke * 2);
    final fill = !charging && level <= .2 ? low : color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          inner.left,
          inner.top,
          inner.width * level.clamp(0.0, 1.0),
          inner.height,
        ),
        Radius.circular(size.height * .1),
      ),
      Paint()..color = fill,
    );
    if (charging) {
      final c = body.center;
      final h = size.height * .8, w = h * .55;
      final bolt = Path()
        ..moveTo(c.dx + w * .15, c.dy - h / 2)
        ..lineTo(c.dx - w / 2, c.dy + h * .08)
        ..lineTo(c.dx - w * .02, c.dy + h * .08)
        ..lineTo(c.dx - w * .15, c.dy + h / 2)
        ..lineTo(c.dx + w / 2, c.dy - h * .08)
        ..lineTo(c.dx + w * .02, c.dy - h * .08)
        ..close();
      canvas.drawPath(
        bolt,
        Paint()
          ..color = color
          ..blendMode = BlendMode.xor,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BatteryGlyph old) =>
      old.level != level ||
      old.charging != charging ||
      old.color != color ||
      old.low != low;
}

/// Toolbar surface over the page: a slight ink tint of the paper, a hairline
/// on the page-facing [edge] and a soft shadow, so overlaid text reads as
/// passing beneath the bar rather than being cut off.
class ReaderToolbarSurface extends StatelessWidget {
  const ReaderToolbarSurface({
    super.key,
    required this.edge,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  /// [VerticalDirection.down] for a top bar whose page edge is below it.
  final VerticalDirection edge;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final dark = theme.brightness == Brightness.dark;
    final hairline = BorderSide(
      color: theme.colorScheme.outlineVariant.withValues(
        alpha: dark ? .55 : .45,
      ),
      width: .75,
    );
    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            ink.withValues(alpha: dark ? .065 : .025),
            theme.scaffoldBackgroundColor,
          ),
          border: edge == VerticalDirection.down
              ? Border(bottom: hairline)
              : Border(top: hairline),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .22 : .055),
              blurRadius: 10,
              offset: Offset(0, edge == VerticalDirection.down ? 3 : -3),
            ),
          ],
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
