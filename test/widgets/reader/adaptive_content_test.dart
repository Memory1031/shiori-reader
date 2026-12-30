import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/data/local/epub/epub_parser.dart';
import 'package:shiori/data/repositories/local_reading_repository.dart';
import 'package:shiori/dev/fixture_png.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/reader/book_reader_screen.dart';
import 'package:shiori/features/reader/reader_ruby.dart';
import 'package:shiori/features/reader/reader_screen.dart';
import 'package:shiori/features/reader/viewport/paged_reader_viewport.dart';

import '../../data/local/epub_table_test.dart' show tableHtml;
import '../../data/local/local_reading_test.dart' show ForbiddenOnline;
import '../../data/local/support/epub_fixtures.dart';
import 'desktop_reading_test.dart' show expectSourceVisible;
import 'image_sizing_test.dart' show app, Images, frames;
import 'local_reading_test.dart' show MemoryBooks;
import 'restore_test.dart' show anchor;
import 'settings_test.dart' show Store;
import 'txt_layout_test.dart' show txt;

const _outer = Size(390, 844);
const _inner = Size(900, 660);
const _hinge = ui.DisplayFeature(
  bounds: Rect.fromLTWH(400, 0, 40, 660),
  type: ui.DisplayFeatureType.hinge,
  state: ui.DisplayFeatureState.postureHalfOpened,
);

Future<void> _unfold(WidgetTester tester) async {
  for (final size in [const Size(710, 678), const Size(800, 720), _inner]) {
    tester.view.physicalSize = size;
    await tester.pump(const Duration(milliseconds: 16));
  }
  tester.view.displayFeatures = [_hinge];
  await tester.pumpAndSettle();
}

Future<void> _fold(WidgetTester tester) async {
  tester.view.resetDisplayFeatures();
  tester.view.physicalSize = _outer;
  await tester.pumpAndSettle();
}

void main() {
  for (final longLine in [true, false]) {
    testWidgets(
      'deep TXT ${longLine ? "100k paragraph" : "short lines with gaps"} retains visible source across folds',
      (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = _outer;
        addTearDown(tester.view.reset);
        final content = txt(
          longLine
              ? '海风吹过渡船的甲板。' * 10000
              : List.generate(1200, (i) => '码头第$i盏灯。').join('\n\n\n\n'),
        );
        final index = longLine
            ? 0
            : content.blocks.indexWhere(
                (b) => b is ParagraphBlock && b.text.contains('第1100盏灯'),
              );
        final block = content.blocks[index] as ParagraphBlock;
        final cp = longLine ? 93333 : 3;
        final target = anchor(content, index, cp / block.text.runes.length);
        final controller = PagedReaderController();
        await tester.pumpWidget(
          app(
            ReaderContentView(
              content: content,
              initialPosition: target,
              viewportController: controller,
              settings: Store()
                ..value = ReaderSettings(
                  controlsHintSeen: true,
                  txtBlankLines: longLine
                      ? TxtBlankLineMode.merge
                      : TxtBlankLineMode.preserve,
                ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        void check(int columns) {
          expect(controller.capture(), target);
          expect(controller.usedFallback, isFalse);
          expect(controller.inspectDisplayedPage()!.columns, columns);
          final box = expectSourceVisible(tester, block, cp);
          if (columns == 2) expect(box.overlaps(_hinge.bounds), isFalse);
        }

        check(1);
        final original = controller.inspectDisplayedPage()!.page;
        await _unfold(tester);
        check(2);
        await _fold(tester);
        check(1);
        final restored = controller.inspectDisplayedPage()!.page;
        expect(
          (
            restored.start.unit,
            restored.start.offset,
            restored.end.unit,
            restored.end.offset,
          ),
          (
            original.start.unit,
            original.start.offset,
            original.end.unit,
            original.end.offset,
          ),
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'reflow keeps EPUB ruby, inline art, table cells and real note/link taps together',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _outer;
      addTearDown(tester.view.reset);
      final files = epubFiles();
      files['OPS/text/a.xhtml'] = utf8.encode(
        '''<html xmlns:epub="http://www.idpf.org/2007/ops"><body>
      <p>船边的<a href="#end"><ruby>航标<rt>こうひょう</rt></ruby></a><img style="height:1em" src="../images/%E6%98%9F%20%E7%A9%BA.png"/>亮了。</p>
      <p>灯质<a epub:type="noteref" href="#note">1</a>。</p>
      <aside epub:type="footnote" id="note"><p>七秒一闪。</p></aside>
      ${tableHtml('<tr><td>甲</td><td>渡船</td></tr><tr><td>乙</td><td>灯塔</td></tr>')}
      <p>${'夜航的船慢慢靠岸。' * 300}</p><p id="end">航标所在的位置。</p>
    </body></html>''',
      );
      final content = EpubParser(
        zipFiles(files),
        LocalBookIdentity.book('a' * 64),
        'mix.epub',
      ).parse().content;
      expect(
        content.chapters.first.blocks.whereType<ParagraphBlock>().where(
          (b) => b.tableRow != null,
        ),
        hasLength(2),
      );
      final books = MemoryBooks(
        LocalBookRecord(
          content: content,
          format: LocalBookFormat.epub,
          importedAt: DateTime.utc(2026),
        ),
      );
      final images = Images(fixturePng(40, 40, 3));
      await tester.pumpWidget(
        app(
          BookReaderScreen(
            chapter: content.chapters.first.key,
            repository: LocalReadingRepository(
              local: books,
              online: ForbiddenOnline(),
            ),
            images: images,
            settings: Store()..value = ReaderSettings(controlsHintSeen: true),
          ),
        ),
      );
      await frames(tester);
      await tester.pumpAndSettle();
      ReaderContentView reader() => tester
          .widgetList<ReaderContentView>(find.byType(ReaderContentView))
          .singleWhere((v) => v.appearanceActive == true);
      final controller = reader().viewportController!;
      final origin = controller.capture();
      Rect textBox(String text) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find
              .byWidgetPredicate(
                (w) =>
                    w is RichText &&
                    w.text
                        .toPlainText(includeSemanticsLabels: false)
                        .contains(text),
              )
              .first,
        );
        final start = paragraph.text
            .toPlainText(includeSemanticsLabels: false)
            .indexOf(text);
        return paragraph
            .getBoxesForSelection(
              TextSelection(
                baseOffset: start,
                extentOffset: start + text.length,
              ),
            )
            .first
            .toRect()
            .shift(paragraph.localToGlobal(Offset.zero));
      }

      void check(double edge) {
        final ruby = tester.getRect(find.byType(ReaderRuby));
        final image = tester.getRect(find.byType(RawImage));
        expect(ruby.right, lessThanOrEqualTo(image.left + .01));
        expect(image.right, lessThanOrEqualTo(edge));
        final left = textBox('甲'), right = textBox('渡船');
        expect(left.right, lessThan(right.left));
        expect(right.right, lessThanOrEqualTo(edge));
        expect(right.bottom, lessThanOrEqualTo(textBox('灯塔').top));
        expect(controller.capture(), origin);
      }

      check(390);
      await _unfold(tester);
      expect(controller.inspectDisplayedPage()!.columns, 2);
      check(400);
      await tester.tapAt(textBox('⁽¹⁾').center);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SelectableText>(find.byType(SelectableText)).data,
        '七秒一闪。',
      );
      expect(
        tester.getRect(find.byType(SelectableText)).left,
        greaterThanOrEqualTo(440),
      );
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.byType(ReaderRuby)));
      await tester.pumpAndSettle();
      expect(
        controller.capture()!.blockKey,
        content.chapters.first.blocks.last.blockKey,
      );
      await _fold(tester);
      expect(textBox('航标所在的位置').top, greaterThan(0));
      reader().actions.previousLocation!();
      await tester.pumpAndSettle();
      await frames(tester);
      check(390);
      expect(reader().actions.previousLocation, isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(images.closed, images.loads);
    },
  );
}
