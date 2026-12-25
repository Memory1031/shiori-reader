// Run through the capture command or directly with flutter test --no-pub.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/dev/fixtures.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/features/reader/viewport/paged_reader_viewport.dart';

void main() {
  testWidgets('deep restore, boundary reuse and width reflow', (tester) async {
    const sentence = '这是对照用的虚构段落，用来观察读者跳转到章节后部时的分页操作。';
    const count = 1000;
    const style = TextStyle(fontFamily: 'Ahem', fontSize: 20, height: 1.7);
    const height = 640.0, spacing = 16.0;
    final chapter = ChapterContent(
      key: fixtureChapterKey(FixtureScenario.shortChapter),
      title: 'Probe',
      blocks: [
        for (var i = 0; i < count; i++)
          ParagraphBlock(
            text: "${i.toString().padLeft(4, '0')}${sentence * 2}",
          ),
      ],
    );
    final controller = PagedReaderController();
    Widget tree(double width) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: MediaQuery.withNoTextScaling(
            child: SizedBox(
              width: width,
              height: height,
              child: PagedReaderViewport(
                content: chapter,
                controller: controller,
                textStyle: style,
                paragraphSpacing: spacing,
                turnStyle: PageTurnStyle.none,
              ),
            ),
          ),
        ),
      ),
    );
    final steps = <String, Object>{};
    final anchors = <String, Object>{};
    Future<void> measure(String name, int block, {double? width}) async {
      final previous = controller.measuredChunks;
      if (width != null) {
        await tester.pumpWidget(tree(width));
      } else {
        controller.restore(
          ReaderPosition(
            contentRevision: chapter.contentRevision,
            blockKey: chapter.blocks[block].blockKey,
            blockIndex: block,
            blockFraction: 0,
            chapterFraction: block / count,
          ),
        );
        await tester.pump();
      }
      var pumps = 1;
      while (controller.isRestoring && pumps < 1000) {
        await tester.pump();
        pumps++;
      }
      expect(controller.isRestoring, isFalse);
      final anchor = controller.capture()!;
      final view = controller.inspectDisplayedPage()!;
      expect(anchor.blockIndex, block);
      expect(anchor.blockKey, chapter.blocks[block].blockKey);
      expect(anchor.blockFraction, 0);
      expect(controller.usedFallback, isFalse);
      expect(
        view.page.fragments.any(
          (f) => view.chunks[f.unit].blockIndex == block && f.start == 0,
        ),
        isTrue,
      );
      anchors[name] = {
        'width': view.width,
        'blockIndex': anchor.blockIndex,
        'blockKey': anchor.blockKey,
        'blockFraction': anchor.blockFraction,
        'chapterFraction': anchor.chapterFraction,
      };
      // The measurement counter belongs to PageLayout, not the seek epoch.
      steps[name] = {
        'pumps': pumps,
        'measurements':
            controller.measuredChunks - (width == null ? previous : 0),
        'cachedPages': controller.cachedPages,
        'generation': controller.layoutGeneration,
      };
    }

    await measure('open', 0, width: 340);
    await measure('seek90', 900);
    await measure('start', 0);
    await measure('repeat90', 900);
    await measure('resize', 900, width: 320);
    final report = {
      'settings': {
        'mode': 'flutter test',
        'font': style.fontFamily,
        'fontSize': style.fontSize,
        'lineHeight': style.height,
        'paragraphSpacing': spacing,
        'scale': 1,
        'height': height,
        'paragraphs': count,
        'revision': chapter.contentRevision,
      },
      'anchors': anchors,
      'work': steps,
    };
    final file = Platform.environment['SHIORI_VIEWPORT_REPORT'];
    if (file == null) {
      debugPrint(jsonEncode(report));
    } else {
      await tester.runAsync(() => File(file).writeAsString(jsonEncode(report)));
    }
  });
}
