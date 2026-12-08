import 'package:html/dom.dart' as dom;
import '../../html/native_css.dart';
import 'epub_trace.dart';
export '../../html/native_css.dart';

/// Document stylesheets in cascade order with `@import` chains expanded.
/// Publisher toolchains routinely park the real rules behind an import-only
/// root sheet (STERAePub++-style `stylesheet.css`), so callers always see
/// the effective cascade: imports are followed depth-first and yielded
/// before the importing sheet's own remainder, matching CSS source order.
///
/// The walk stays bounded like every other CSS pass here — depth- and
/// count-capped, with a total character budget. Repeats inside one branch
/// are treated as cycles, while sibling occurrences stay legitimate cascade;
/// sheet content is cached per path, occurrences are not.
Iterable<(String, String)> epubDocumentStylesheets(
  dom.Document document,
  String path,
  String? Function(String, String) resolve,
  String Function(String) readText, {
  EpubTraceCollector? trace,
}) sync* {
  final context = _ImportContext(resolve, readText, trace, path);
  var inlineIndex = 0;
  for (final node in document.querySelectorAll('style, link')) {
    if (!screenMediaApplies(node.attributes['media'] ?? '')) {
      trace?.record(
        'css.sheet',
        path,
        location: epubTraceLocation(node),
        reason: (node.attributes['media'] ?? '').trim() == 'print'
            ? 'print_not_applied'
            : 'media_unknown',
      );
      continue;
    }
    if (node.attributes.containsKey('disabled')) {
      trace?.record(
        'css.sheet',
        path,
        location: epubTraceLocation(node),
        reason: 'disabled',
      );
      continue;
    }
    if (node.localName == 'style') {
      // Inline sheets share the document path; identity carries a per-node
      // suffix so cycle bookkeeping can never swallow the second sheet.
      yield* context.expand(
        '$path#style${inlineIndex++}',
        path,
        node.text,
        {},
        0,
      );
    } else {
      final rel = (node.attributes['rel'] ?? '').toLowerCase().split(
        RegExp(r'\s+'),
      );
      if (!rel.contains('stylesheet') || rel.contains('alternate')) {
        if (rel.contains('alternate')) {
          trace?.record(
            'css.sheet',
            path,
            location: epubTraceLocation(node),
            reason: 'alternate',
          );
        }
        continue;
      }
      final href = node.attributes['href'];
      if (href == null || href.trim().isEmpty) continue;
      final resolved = resolve(path, href);
      if (resolved == null) {
        trace?.record(
          'css.sheet',
          path,
          location: epubTraceLocation(node),
          reason: 'unusable_reference',
        );
        continue;
      }
      yield* context.expand(resolved, resolved, context.read(resolved), {}, 0);
    }
  }
}

final _cssCommentPattern = RegExp(r'/\*[\s\S]*?\*/');

/// Budgeted `@import` expansion for one document.
class _ImportContext {
  _ImportContext(this._resolve, this._readText, this.trace, this.path);
  final EpubTraceCollector? trace;
  final String path;

  static const _maxDepth = 8;
  static const _maxImports = 64;
  static const _maxTotalChars = 8 * 1024 * 1024;

  final String? Function(String, String) _resolve;
  final String Function(String) _readText;
  final Map<String, String> _readCache = {};
  var _imports = 0;
  var _totalChars = 0;

  String read(String path) =>
      _readCache.putIfAbsent(path, () => _readText(path));

  /// Yield [text] — identity [identity], relative base [base] — with its
  /// leading `@import` block expanded. The active set is per branch: the
  /// same sheet may legitimately be imported twice in sibling branches,
  /// while a repeat inside one branch is a cycle. Every sheet counts its
  /// raw characters against [_maxTotalChars] before stripping comments,
  /// rejecting sheets that do not fit, so the budget bounds
  /// the CSS volume this expansion processes, not just future imports.
  Iterable<(String, String)> expand(
    String identity,
    String base,
    String text,
    Set<String> active,
    int depth,
  ) sync* {
    if (depth > _maxDepth || active.contains(identity)) {
      trace?.record(
        'css.sheet',
        path,
        stylesheet: identity,
        reason: depth > _maxDepth ? 'import_depth_limit' : 'import_cycle',
      );
      return;
    }
    if (_totalChars + text.length > _maxTotalChars) {
      trace?.record(
        'css.sheet',
        path,
        stylesheet: identity,
        reason: 'sheet_budget',
      );
      return;
    }
    _totalChars += text.length;
    final css = text.replaceAll(_cssCommentPattern, '');
    var index = 0;
    if (css.startsWith('\uFEFF')) index = 1;
    while (_imports < _maxImports &&
        _totalChars < _maxTotalChars &&
        index < css.length) {
      while (index < css.length && _isCssWhitespace(css, index)) {
        index++;
      }
      if (index >= css.length) break;
      // CSS keeps imports ahead of every other rule: the first non-import
      // statement ends the legal prelude, and later lookalikes — quoted
      // strings, nested blocks — are content, never followed.
      if (_atKeyword(css, index, 'charset')) {
        final semi = css.indexOf(';', index);
        if (semi < 0) break;
        index = semi + 1;
        continue;
      }
      if (!_atKeyword(css, index, 'import')) break;
      final statement = _parseImportStatement(css, index);
      if (statement == null) break;
      index = statement.end;
      if (!screenMediaApplies(statement.media)) {
        trace?.record(
          'css.sheet',
          path,
          stylesheet: identity,
          reason: statement.media.trim() == 'print'
              ? 'import_print'
              : 'import_media_unknown',
        );
        continue;
      }
      final resolved = _resolve(base, statement.href);
      if (resolved == null) {
        trace?.record(
          'css.sheet',
          path,
          stylesheet: identity,
          reason: 'import_unusable_reference',
        );
        continue;
      }
      _imports++;
      yield* expand(resolved, resolved, read(resolved), {
        ...active,
        identity,
      }, depth + 1);
    }
    if (_imports >= _maxImports) {
      trace?.record(
        'css.sheet',
        path,
        stylesheet: identity,
        reason: 'import_count_limit',
      );
    }
    trace?.record(
      'css.sheet',
      path,
      stylesheet: identity,
      reason: 'loaded',
      data: {'characters': css.length},
    );
    trace?.currentStylesheet = identity;
    yield (base, css.substring(index));
  }
}

bool _isCssWhitespace(String css, int index) {
  const codes = {0x20, 0x09, 0x0A, 0x0D, 0x0C};
  return codes.contains(css.codeUnitAt(index));
}

/// At-keywords start with `@`: `@import`, `@charset`. A plain match must
/// never accept an at-keyword position, and vice versa, so `url` uses
/// [_identifier] while the prelude scanner uses [_atKeyword].
bool _atKeyword(String css, int index, String keyword) {
  if (index >= css.length || css[index] != '@') return false;
  return _identifier(css, index + 1, keyword);
}

bool _identifier(String css, int index, String keyword) {
  final end = index + keyword.length;
  if (end > css.length) return false;
  if (css.substring(index, end).toLowerCase() != keyword) return false;
  if (end == css.length) return true;
  final c = css.codeUnitAt(end);
  return !((c >= 0x30 && c <= 0x39) ||
      (c >= 0x41 && c <= 0x5A) ||
      (c >= 0x61 && c <= 0x7A) ||
      c == 0x2D ||
      c == 0x5F ||
      c == 0x5C ||
      c >= 0x80);
}

({String href, String media, int end})? _parseImportStatement(
  String css,
  int start,
) {
  var i = _skipCssWhitespace(css, start + 1 + 'import'.length);
  String href;
  if (_identifier(css, i, 'url')) {
    i = _skipCssWhitespace(css, i + 'url'.length);
    if (i >= css.length || css[i] != '(') return null;
    i = _skipCssWhitespace(css, ++i);
    final quote = i < css.length && (css[i] == '"' || css[i] == "'")
        ? css[i]
        : null;
    if (quote != null) i++;
    final begin = i;
    while (i < css.length && (quote != null || css[i] != ')')) {
      if (quote != null) {
        if (css[i] == quote) break;
      } else if (_isCssWhitespace(css, i)) {
        break;
      }
      i++;
    }
    href = css.substring(begin, i);
    if (quote != null) {
      if (i >= css.length || css[i] != quote) return null;
      i++;
    }
    i = _skipCssWhitespace(css, i);
    if (i >= css.length || css[i] != ')') return null;
    i++;
  } else if (i < css.length && (css[i] == '"' || css[i] == "'")) {
    final quote = css[i];
    final begin = ++i;
    while (i < css.length && css[i] != quote) {
      i++;
    }
    if (i >= css.length) return null;
    href = css.substring(begin, i);
    i++;
  } else {
    return null;
  }
  i = _skipCssWhitespace(css, i);
  final semi = css.indexOf(';', i);
  if (semi < 0) return null;
  return (href: href, media: css.substring(i, semi), end: semi + 1);
}

int _skipCssWhitespace(String css, int index) {
  while (index < css.length && _isCssWhitespace(css, index)) {
    index++;
  }
  return index;
}
