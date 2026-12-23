import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/shiori_theme.dart';
import '../../domain/models/models.dart';
import '../../shared/widgets/book_list_tile.dart';
import '../bookshelf/desktop_shelf.dart';
import '../bookshelf/shelf_progress.dart';

/// One library plate. The artwork keeps its proportions; dates and repair
/// messages may grow independently at large text sizes.
class LocalBookPlate extends StatelessWidget {
  const LocalBookPlate({
    super.key,
    required this.cover,
    required this.title,
    required this.format,
    required this.caption,
    required this.action,
    this.desktop = false,
    this.progress,
    this.fraction,
    this.issue,
  });
  final Widget cover, action;
  final bool desktop;
  final double? fraction;
  final String title, format, caption;
  final String? progress, issue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BookListTile(
      cover: cover,
      title: title,
      artworkWidth: desktop
          ? DesktopBookRow.coverWidth
          : BookListTile.coverWidth,
      centerDetails: true,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: ShioriSpace.tight,
        children: [
          Wrap(
            spacing: ShioriSpace.small,
            runSpacing: ShioriSpace.tight,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ShelfFormatTag(label: format),
              Text(caption, style: theme.textTheme.bodySmall),
            ],
          ),
          if (progress != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 208),
              child: ShelfProgress(label: progress, value: fraction),
            ),
          if (issue != null)
            Text(
              issue!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
        ],
      ),
      trailing: SizedBox(
        width: kMinInteractiveDimension,
        child: Center(child: action),
      ),
    );
  }
}

/// A bookplate for files without cover art. Its initial and print stay
/// attached to the title, rather than changing when the library is filtered.
class FileBookplate extends StatelessWidget {
  const FileBookplate({super.key, required this.title});
  final String title;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final seed = title.runes.fold<int>(
      0,
      (sum, c) => (sum * 31 + c) & 0x7fffffff,
    );
    final family = AppAccent.values[seed % AppAccent.values.length];
    final accent = accentMarkColor(family, theme.brightness);
    final solid = seed.isEven;
    final Color base, ink;
    if (theme.brightness == Brightness.light) {
      base = solid ? accent : accentFillColor(family, theme.brightness);
      ink = solid ? theme.onAccentMark : accentColor(family, theme.brightness);
    } else {
      base = solid
          ? Color.lerp(accent, ShioriPalette.dark.paper, .2)!
          : Color.lerp(ShioriPalette.light.paper, accent, .24)!;
      ink = solid
          ? ShioriPalette.light.paper
          : Color.lerp(accent, ShioriPalette.dark.paper, .55)!;
    }
    final initial = title.trim().characters.firstOrNull;
    return ExcludeSemantics(
      child: ColoredBox(
        color: base,
        child: CustomPaint(
          painter: _Print(ink, seed % 3),
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: FractionallySizedBox(
              widthFactor: .52,
              heightFactor: .38,
              child: LayoutBuilder(
                builder: (context, bounds) {
                  // Keep the initial legible on small shelf thumbnails.
                  final scale = math.min(1.0, bounds.maxWidth / 64);
                  return Padding(
                    padding:
                        const EdgeInsetsDirectional.only(
                          start: 14,
                          top: 10,
                          end: 8,
                          bottom: 8,
                        ) *
                        scale,
                    child: initial == null
                        ? null
                        : FittedBox(
                            alignment: AlignmentDirectional.centerStart,
                            fit: BoxFit.contain,
                            child: Text(
                              initial,
                              style: TextStyle(
                                color: ink,
                                height: 1,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Print extends CustomPainter {
  const _Print(this.ink, this.motif);
  final Color ink;
  final int motif;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()
      ..color = ink.withValues(alpha: .57)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    if (motif == 0) {
      // An engraved fan.
      final origin = Offset(w * .78, h * 1.07);
      for (var i = 0; i < 24; i++) {
        final a = math.pi * (1.03 + i / 28);
        canvas.drawLine(
          origin,
          origin + Offset(math.cos(a), math.sin(a)) * w * 1.01,
          paint,
        );
      }
      canvas.drawCircle(
        Offset(w * .74, h * .53),
        w * .11,
        Paint()..color = ink.withValues(alpha: .84),
      );
    } else if (motif == 1) {
      // Tidal contours.
      for (var i = 0; i < 11; i++) {
        final y = h * .54 + i * h * .049;
        canvas.drawPath(
          Path()
            ..moveTo(-w * .12, y)
            ..cubicTo(
              w * .28,
              y - h * .25,
              w * .52,
              y + h * .20,
              w * 1.12,
              y - h * .06,
            ),
          paint,
        );
      }
    } else {
      // An offset arch, like a window cut through the jacket.
      for (var i = 0; i < 10; i++) {
        final radius = w * (.18 + .064 * i);
        final rect = Rect.fromCircle(
          center: Offset(w * .72, h * .87),
          radius: radius,
        );
        canvas.drawPath(
          Path()
            ..moveTo(rect.left, h)
            ..lineTo(rect.left, rect.center.dy)
            ..arcTo(rect, math.pi, math.pi, false)
            ..lineTo(rect.right, h),
          paint,
        );
      }
    }
    canvas.drawLine(
      Offset(5, 0),
      Offset(5, h),
      Paint()..color = ink.withValues(alpha: .22),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Print old) => old.ink != ink || old.motif != motif;
}
