import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/app/app.dart';
import 'package:shiori/app/appearance_panel.dart';
import 'package:shiori/dev/fixtures.dart';
import 'package:shiori/features/home/reading_home.dart';

void main() {
  for (final (locale, size) in [
    ('en', const Size(320, 640)),
    ('zh', const Size(640, 320)),
  ]) {
    testWidgets('home and appearance accessible $locale $size at 2x', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      try {
        final env = FixtureEnvironment();
        await tester.pumpWidget(
          ShioriApp(
            locale: Locale(locale),
            overlayBuilder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child,
            ),
            homeBuilder: (context, controller) => ReadingHome(
              repository: env.novels,
              library: env.library,
              sources: [env.source.descriptor],
              onAppearance: () => showAppAppearance(context, controller),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(NavigationBar), findsOneWidget);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await tester.tap(
          find.widgetWithText(
            NavigationDestination,
            locale == 'zh' ? '设置' : 'Settings',
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(locale == 'zh' ? '应用外观' : 'App appearance'));
        await tester.pumpAndSettle();
        for (final label
            in locale == 'zh'
                ? ['青绿', '蓝灰', '暖棕', '淡粉', '深色', '浅色']
                : [
                    'Soft teal',
                    'Blue grey',
                    'Warm brown',
                    'Soft pink',
                    'Dark',
                    'Light',
                  ]) {
          final option = find.widgetWithText(TextButton, label).last;
          await tester.ensureVisible(option);
          await tester.pumpAndSettle();
          expect(tester.getSize(option).height, greaterThanOrEqualTo(48));
          // Accent and theme are independent inputs. Other swatches use
          // the same selection path, covered by appearance_test.dart.
          if (label == 'Warm brown' ||
              label == '暖棕' ||
              label == 'Dark' ||
              label == '深色') {
            await tester.tap(option);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: label);
            expect(
              tester.getSemantics(option),
              containsSemantics(isSelected: true),
            );
          }
        }
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        // Scrolled-off options have clipped semantics bounds; their actual
        // target sizes are checked individually while brought into view.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await tester.runAsync(env.close);
      } finally {
        semantics.dispose();
      }
    });
  }
}
