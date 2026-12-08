import 'package:html/dom.dart' as dom;

/// Optional observer; parsing does not retain a diagnostic log.
abstract interface class NativeCssTrace {
  int get capacity;
  bool get collecting;
  set truncated(bool value);
  String? get currentStylesheet;
  set currentStylesheet(String? path);
  void record(
    String kind,
    String path, {
    String? location,
    String? stylesheet,
    int? ruleIndex,
    int? declarationIndex,
    String? property,
    String? value,
    required String reason,
    Map<String, Object?> data = const {},
  });
}

/// Structural locator, never a fabricated source span or an author class/id.
String epubTraceLocation(dom.Element? node) {
  final parts = <String>[];
  for (var e = node; e != null && parts.length < 128; e = e.parent) {
    final siblings = e.parent?.children
        .where((n) => n.localName == e!.localName)
        .toList();
    parts.add(
      '${e.localName ?? "element"}[${siblings == null ? 1 : siblings.indexOf(e) + 1}]',
    );
  }
  return parts.reversed.join('/');
}
