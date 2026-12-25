import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:shiori/data/html/native_css.dart';
import 'package:shiori/data/local/epub/epub_trace.dart';

class _RecordingDocument extends dom.Document {
  final queries = <String>[];

  @override
  List<dom.Element> querySelectorAll(String selector) {
    queries.add(selector);
    return super.querySelectorAll(selector);
  }
}

void main() {
  test(
    'unmatched tag classes still occupy slots and retain source positions',
    () {
      final doc = dom.Document.html('<p class="used">text</p>');
      final trace = EpubTraceCollector();
      final styles = epubTextStyles(
        doc,
        [
          List.generate(999, (i) => 'p.missing$i{color:red}').join(),
          'p.used{color:green}p.used{color:blue}',
        ],
        path: 'chapter.xhtml',
        stylesheetPaths: ['utility.css', 'book.css'],
        trace: trace,
      );
      expect(styles[doc.querySelector('p')]?['color'], 'green');
      final events = trace.events;
      expect(
        events
            .where((e) => e['kind'] == 'css.selector')
            .map(
              (e) =>
                  (e['document'], e['stylesheet'], e['ruleIndex'], e['reason']),
            ),
        List.generate(
          999,
          (i) => ('chapter.xhtml', 'utility.css', i, 'unmatched'),
        ),
      );
      expect(
        events.singleWhere(
          (e) => e['reason'] == 'rule_count_limit',
        )['stylesheet'],
        'book.css',
      );
    },
  );

  test('only literal missing tag classes bypass the selector engine', () {
    final doc = _RecordingDocument()
      ..append(
        dom.Document.html(
          '<p class="used other" data-key=".missing">text</p>',
        ).documentElement!,
      );
    const delegated = [
      'p.used',
      'div.used',
      'p:not(.missing)',
      'p[data-key=".missing"]',
      r'p.escaped\:missing',
      'p.used.other',
      'body p.missing',
    ];
    final styles = epubTextStyles(doc, [
      'p.missing, p.used{font-weight:bold}'
          'p.Used{color:red}'
          'p:not(.missing){font-style:italic}'
          'p[data-key=".missing"]{color:blue}'
          r'p.escaped\:missing, div.used, body p.missing{color:red}'
          'p.used.other{text-align:center}',
    ]);
    expect(doc.queries, isNot(contains('p.missing')));
    expect(doc.queries, isNot(contains('p.Used')));
    expect(doc.queries, containsAll(delegated));
    final style = styles[doc.querySelector('p')];
    expect(style, containsPair('font-weight', 'bold'));
    expect(style, containsPair('font-style', 'italic'));
    expect(style, containsPair('color', 'blue'));
  });
}
