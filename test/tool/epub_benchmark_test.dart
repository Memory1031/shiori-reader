import 'dart:convert';

import 'package:test/test.dart';

import '../../tool/reader_benchmark/epub.dart' show epubModel;
import '../../tool/reader_benchmark/epub_samples.dart';
import '../../tool/reader_benchmark/snapshot.dart';

void main() {
  final books = epubSamples();

  test(
    'EPUB snapshot catches text, inline range and destination drift',
    () async {
      final before = await epubModel(books['inline']!);
      final chapter = before['chapters'][0];
      expect(chapter['pageBreakBefore'], [4]);
      expect(chapter['blocks'][1]['inlineStacks'], hasLength(1));
      expect(
        chapter['blocks'][1]['inlineStyles'].single['superscript'],
        isTrue,
      );
      final links = before['links'] as List;
      expect(
        links.singleWhere((e) => e['footnoteText'] != null)['footnoteText'],
        '第一行\n第二行',
      );
      final cross = links.indexWhere((e) => e['label'] == '跨章');
      expect(links[cross]['target'], before['chapters'][1]['key']);

      void detect(String field, void Function(Map<String, dynamic>) change) {
        final after = jsonDecode(jsonEncode(before)) as Map<String, dynamic>;
        change(after);
        expect(
          () => requireEqual(before, after, 'inline'),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'changed field',
              startsWith('inline.$field:'),
            ),
          ),
        );
      }

      detect(
        'chapters[0].blocks[0].text',
        (m) => m['chapters'][0]['blocks'][0]['text'] = '异文',
      );
      detect(
        'chapters[0].blocks[1].inlineRuby[0].start',
        (m) => m['chapters'][0]['blocks'][1]['inlineRuby'][0]['start']++,
      );
      detect(
        'links[$cross].targetOffset',
        (m) => m['links'][cross]['targetOffset']++,
      );
    },
  );

  test('EPUB fixtures retain distinct failure and fallback outcomes', () async {
    expect(await epubModel(books['fixed-text']!), {'rejected': 'fixedLayout'});
    expect(await epubModel(books['too-deep']!), {'rejected': 'tooLarge'});
    final styles = await epubModel(books['styles']!);
    expect(styles['diagnostics'], contains('missingImage'));
    expect(
      (styles['trace'] as List).where((e) => e['reason'] == 'import_cycle'),
      hasLength(2),
    );
    for (final chapter in styles['chapters']) {
      final style = chapter['blocks'].first['inlineStyles'].single;
      expect(style['fonts'], isNotEmpty);
      expect(style['color'], 0xffff0000);
    }
    final hotspot = await epubModel(books['hotspot']!);
    expect(hotspot['presentations'], hasLength(1));
    expect(hotspot['links'].single['region'], isNotNull);
    expect(hotspot['chapters'][0]['blocks'].first['type'], 'image');
  });
}
