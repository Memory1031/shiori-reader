import 'native_rich_styles.dart';
import 'native_css_trace.dart';
import 'package:html/dom.dart' as dom;

/// Shared screen-sheet media policy for native prose and inert authored
/// pages: a qualifier applies only when it is empty or an exact `all` /
/// `screen` match per comma-separated part. Viewport-dependent conditions
/// are deliberately not guessed — unknown means "does not apply on screen".
/// One predicate decides `<link media>`, `@import` qualifiers and `@media`
/// selectors so the three call sites cannot drift apart.
bool screenMediaApplies(String input) {
  final media = input.trim().toLowerCase();
  if (media.isEmpty) return true;
  return media
      .split(',')
      .map((part) => part.trim())
      .any((part) => part == 'all' || part == 'screen');
}

/// A bounded rule walker, not a general CSS engine. Unknown conditional groups
/// are ignored rather than accidentally applying print/width-specific rules.
Iterable<(String, String)> epubScreenRules(
  String input, [
  int depth = 0,
  NativeCssTrace? trace,
  String path = '',
  bool fontFaces = false,
]) sync* {
  if (depth > 8) {
    trace?.record(
      'css.syntax',
      path,
      stylesheet: trace.currentStylesheet,
      reason: 'rule_depth_limit',
    );
    return;
  }
  final css = input.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
  var start = 0, nesting = 0, open = -1;
  String? quote;
  for (var i = 0; i < css.length; i++) {
    final c = css[i];
    if (quote != null) {
      if (c == r'\') {
        i++;
      } else if (c == quote) {
        quote = null;
      }
      continue;
    }
    if (c == '"' || c == "'") {
      quote = c;
      continue;
    }
    if (c == ';' && nesting == 0) {
      start = i + 1;
      continue;
    }
    if (c == '{') {
      if (nesting++ == 0) open = i;
    }
    if (c == '}' && nesting > 0 && --nesting == 0) {
      final selector = css.substring(start, open).trim();
      final declarations = css.substring(open + 1, i);
      if (selector.toLowerCase().startsWith('@media')) {
        if (screenMediaApplies(selector.substring('@media'.length))) {
          yield* epubScreenRules(
            declarations,
            depth + 1,
            trace,
            path,
            fontFaces,
          );
        } else {
          trace?.record(
            'css.syntax',
            path,
            stylesheet: trace.currentStylesheet,
            reason: selector.substring('@media'.length).trim() == 'print'
                ? 'print_not_applied'
                : 'media_unknown',
          );
        }
      } else if (fontFaces && selector.toLowerCase() == '@font-face') {
        yield ('@font-face', declarations);
      } else if (!selector.startsWith('@') && selector.isNotEmpty) {
        yield (selector, declarations);
      } else if (selector.startsWith('@')) {
        trace?.record(
          'css.syntax',
          path,
          stylesheet: trace.currentStylesheet,
          reason: 'conditional_or_at_rule_unknown',
        );
      }
      start = i + 1;
    }
  }
  if (nesting != 0 || quote != null) {
    trace?.record(
      'css.syntax',
      path,
      stylesheet: trace.currentStylesheet,
      reason: 'incomplete_rule',
    );
  }
}

/// Bounded native prose styles: alignment, indentation, whitespace and visibility.
/// Reader preferences own body size, line height and paragraph spacing.
Map<dom.Element, Map<String, String>> epubTextStyles(
  dom.Document doc,
  Iterable<String> sheets, {
  NativeCssTrace? trace,
  String path = '',
  Iterable<String>? stylesheetPaths,
  bool allowImageDeclarations = true,
  Map<dom.Element, Map<String, String>>? deferredIntegerImageHints,
  String? Function(String base, String href)? resolveAsset,
}) {
  final values = <dom.Element, Map<String, String>>{};
  final important = <dom.Element, Set<String>>{};
  final rules = <(String, String, int)>[];
  final sources = trace == null && resolveAsset == null
      ? null
      : <(String?, int)>[];
  final sheetPaths = stylesheetPaths?.iterator;
  // Utility sheets can define thousands of classes absent from this page.
  // Only bare, unescaped classes are filtered before the rule limit.
  final classes = {
    for (final e in doc.querySelectorAll('[class]')) ...e.classes,
  };
  final bareClass = RegExp(r'^\.([a-zA-Z_][a-zA-Z0-9_-]*)$');
  var trackedOrigins = 0;
  final origins = trace == null
      ? null
      : <dom.Element, Map<String, Map<String, Object?>>>{};
  for (final sheet in sheets) {
    final sheetPath = sheetPaths?.moveNext() == true
        ? sheetPaths!.current
        : trace?.currentStylesheet;
    if (trace != null) trace.currentStylesheet = sheetPath;
    var sourceRule = 0;
    for (final (selectors, declarations) in epubScreenRules(
      sheet,
      0,
      trace,
      path,
    )) {
      if (trace != null) {
        var d = 0;
        for (final declaration in declarations.split(';')) {
          final colon = declaration.indexOf(':');
          if (colon > 0) {
            trace.record(
              'css.source',
              path,
              stylesheet: trace.currentStylesheet,
              ruleIndex: sourceRule,
              declarationIndex: d,
              property: declaration.substring(0, colon).trim().toLowerCase(),
              value: declaration.substring(colon + 1).trim(),
              reason: 'loaded_declaration_inventory',
            );
          }
          d++;
          if (!trace.collecting) break;
        }
      }
      for (final part in selectors.split(',')) {
        final selector = part.trim();
        final className = bareClass.firstMatch(selector)?.group(1);
        if (className != null && !classes.contains(className)) continue;
        if (selector.contains('@') || rules.length >= 1000) {
          trace?.record(
            'css.syntax',
            path,
            stylesheet: trace.currentStylesheet,
            reason: 'rule_count_limit',
          );
          continue;
        }
        final score =
            '#'.allMatches(selector).length * 100 +
            RegExp(r'[.:\[]').allMatches(selector).length * 10 +
            RegExp(r'(?:^|\s)[a-zA-Z]').allMatches(part).length;
        rules.add((selector, declarations, score));
        sources?.add((sheetPath, sourceRule));
      }
      sourceRule++;
    }
  }
  // Stable specificity order; retain source order for ties.
  final order = [for (var i = 0; i < rules.length; i++) i]
    ..sort((a, b) {
      final c = rules[a].$3.compareTo(rules[b].$3);
      return c == 0 ? a.compareTo(b) : c;
    });
  void apply(
    dom.Element element,
    String declarations,
    int ruleIndex,
    String? sheet,
  ) {
    var declarationIndex = -1;
    for (final declaration in declarations.split(';')) {
      declarationIndex++;
      var input = declaration;
      if (!allowImageDeclarations &&
          declaration.trimLeft().toLowerCase().startsWith('background')) {
        input = declaration.replaceAll(_singleUrl, 'none');
      }
      final parts = input.split(':');
      if (parts.length != 2) {
        if (parts.length > 2) {
          trace?.record(
            'css.syntax',
            path,
            stylesheet: sheet,
            ruleIndex: ruleIndex,
            declarationIndex: declarationIndex,
            reason: 'declaration_syntax_unknown',
          );
        }
        continue;
      }
      final name = parts[0].trim().toLowerCase();
      if ({
        'color',
        'font-size',
        'font-weight',
        'font-style',
        'font-family',
        'background',
        'background-image',
        'background-repeat',
        'background-position',
        'background-size',
        'background-attachment',
        'background-origin',
        'background-clip',
        'max-width',
        'min-width',
        'min-height',
        'max-height',
        'line-height',
        'overflow',
        'overflow-x',
        'overflow-y',
        'transform',
        'box-shadow',
        'padding',
        'padding-left',
        'padding-right',
        'padding-top',
        'padding-bottom',
        'border-collapse',
        'border-right',
        'border-left',
        'border-top',
        'border-bottom',
        'border-left-width',
        'border-left-color',
        'border-left-style',
        'border-top-width',
        'border-top-color',
        'border-top-style',
        'border-bottom-width',
        'border-bottom-color',
        'border-bottom-style',
        'border-right-width',
        'border-right-color',
        'border-right-style',
        'vertical-align',
        'margin',
        'margin-left',
        'margin-right',
        'margin-top',
        'margin-bottom',
        'border-radius',
        'border',
        'border-width',
        'border-color',
        'border-style',
        'background-color',
        'position',
        'float',
        'clear',
        'direction',
        'unicode-bidi',
        'writing-mode',
        'height',
        'width',
        'break-before',
        'break-after',
        'page-break-before',
        'page-break-after',
        'text-align',
        'text-indent',
        'display',
        'white-space',
        'visibility',
      }.contains(name)) {
        final raw = parts[1].trim();
        final priority = RegExp(
          r'!\s*important\s*$',
          caseSensitive: false,
        ).hasMatch(raw);
        final originalValue = raw
            .replaceFirst(
              RegExp(r'\s*!\s*important\s*$', caseSensitive: false),
              '',
            )
            .trim();
        final value = name == 'background' || name == 'background-image'
            ? originalValue
            : originalValue.toLowerCase();
        if (name == 'white-space' &&
            !{
              'normal',
              'nowrap',
              'pre',
              'pre-wrap',
              'pre-line',
              'inherit',
              'initial',
              'unset',
            }.contains(value)) {
          trace?.record(
            'css.decision',
            path,
            location: epubTraceLocation(element),
            stylesheet: sheet,
            ruleIndex: ruleIndex,
            declarationIndex: declarationIndex,
            property: name,
            value: value,
            reason: 'rejected_value',
          );
          continue;
        }
        if (name == 'visibility' &&
            !{
              'visible',
              'hidden',
              'collapse',
              'inherit',
              'initial',
              'unset',
            }.contains(value)) {
          trace?.record(
            'css.decision',
            path,
            location: epubTraceLocation(element),
            stylesheet: sheet,
            ruleIndex: ruleIndex,
            declarationIndex: declarationIndex,
            property: name,
            value: value,
            reason: 'rejected_value',
          );
          continue;
        }

        final properties = _expandNativeDeclaration(name, value);
        if (properties == null) {
          trace?.record(
            'css.decision',
            path,
            location: epubTraceLocation(element),
            stylesheet: sheet,
            ruleIndex: ruleIndex,
            declarationIndex: declarationIndex,
            property: name,
            value: value,
            reason: 'rejected_value',
          );
          continue;
        }
        if (resolveAsset != null &&
            properties['background-image'] != null &&
            properties['background-image'] != 'none') {
          final href = epubCssUrl(properties['background-image']!);
          final resolved = href == null
              ? null
              : resolveAsset((sheet ?? path).split('#').first, href);
          properties['background-image'] = resolved ?? 'none';
        }
        final priorities = important[element] ??= {};
        for (final property in properties.entries) {
          if (!priority && priorities.contains(property.key)) {
            trace?.record(
              'css.decision',
              path,
              location: epubTraceLocation(element),
              stylesheet: sheet,
              ruleIndex: ruleIndex,
              declarationIndex: declarationIndex,
              property: name,
              value: value,
              reason: 'overridden_important',
            );
            continue;
          }
          if (origins != null && trace!.collecting) {
            if (++trackedOrigins > trace.capacity) {
              trace.truncated = true;
            } else {
              final previous = origins[element]?[property.key];
              if (previous != null) {
                trace.record(
                  'css.decision',
                  path,
                  location: epubTraceLocation(element),
                  stylesheet: previous['sheet'] as String?,
                  ruleIndex: previous['rule'] as int,
                  declarationIndex: previous['declaration'] as int,
                  property: property.key,
                  value: previous['value'] as String,
                  reason: 'overridden',
                );
              }
              (origins[element] ??= {})[property.key] = {
                'sheet': sheet,
                'rule': ruleIndex,
                'declaration': declarationIndex,
                'value': property.value,
              };
            }
          }
          if (priority) priorities.add(property.key);
          (values[element] ??= {})[property.key] = property.value;
        }
      } else {
        trace?.record(
          'css.decision',
          path,
          location: epubTraceLocation(element),
          stylesheet: sheet,
          ruleIndex: ruleIndex,
          declarationIndex: declarationIndex,
          property: name,
          value: parts[1].trim(),
          reason: 'property_not_in_native_subset',
        );
      }
    }
  }

  // A literal tag.class still counts toward the limit. If the class is
  // absent, skip only the DOM lookup and keep the normal unmatched trace.
  final tagClass = RegExp(
    r'^[a-zA-Z][a-zA-Z0-9-]*\.([a-zA-Z_][a-zA-Z0-9_-]*)$',
  );
  for (final i in order) {
    try {
      final selector = rules[i].$1;
      final className = tagClass.firstMatch(selector)?.group(1);
      // html 0.15 counts raw nodes for nth-child. Resolve the two terminal
      // cell positions against element siblings, independent of source whitespace.
      final nth = RegExp(r':nth-child\(\s*([12])\s*\)$').firstMatch(selector);
      final selected = className != null && !classes.contains(className)
          ? const <dom.Element>[]
          : doc.querySelectorAll(
              nth == null ? selector : selector.substring(0, nth.start),
            );
      if (selected.isEmpty) {
        trace?.record(
          'css.selector',
          path,
          stylesheet: sources?[i].$1,
          ruleIndex: sources?[i].$2 ?? i,
          reason: 'unmatched',
        );
      }
      for (final element in selected) {
        if (nth != null &&
            element.parent?.children.indexOf(element) !=
                int.parse(nth[1]!) - 1) {
          continue;
        }
        apply(element, rules[i].$2, sources?[i].$2 ?? i, sources?[i].$1);
      }
    } on FormatException {
      trace?.record(
        'css.selector',
        path,
        stylesheet: sources?[i].$1,
        ruleIndex: sources?[i].$2 ?? i,
        reason: 'unknown',
      );
      /* Unsupported selectors remain native defaults. */
    } on UnimplementedError {
      trace?.record(
        'css.selector',
        path,
        stylesheet: sources?[i].$1,
        ruleIndex: sources?[i].$2 ?? i,
        reason: 'unknown',
      );
      /* html's selector engine does not implement every CSS pseudo-class. */
    }
  }
  for (final e in doc.querySelectorAll('[style]')) {
    apply(e, e.attributes['style']!, -1, path);
  }
  if (origins != null) {
    for (final e in origins.entries) {
      for (final p in e.value.entries) {
        trace!.record(
          'css.cascade',
          path,
          location: epubTraceLocation(e.key),
          stylesheet: p.value['sheet'] as String?,
          ruleIndex: p.value['rule'] as int,
          declarationIndex: p.value['declaration'] as int,
          property: p.key,
          value: p.value['value'] as String,
          reason: 'winner',
        );
        if (!trace.collecting) break;
      }
      if (!trace!.collecting) break;
    }
  }
  // HTML dimensions are presentation hints. CSS, including auto, overrides
  // them; neither source changes the raster's intrinsic dimensions.
  for (final image in doc.querySelectorAll('img')) {
    for (final name in ['width', 'height']) {
      final value = image.attributes[name]?.trim();
      if (value == null ||
          values[image]?.containsKey(name) == true ||
          !RegExp(r'^\d+(?:\.\d+)?%?$').hasMatch(value) ||
          epubLayoutLength(value) == null) {
        continue;
      }
      // Online integers also describe intrinsic size. Defer their use as
      // presentation hints until the block's authored layout is known.
      final target =
          deferredIntegerImageHints != null && int.tryParse(value) != null
          ? deferredIntegerImageHints
          : values;
      (target[image] ??= {})[name] = value;
    }
  }
  return values;
}

const _borderStyles = {
  'none',
  'hidden',
  'solid',
  'dashed',
  'dotted',
  'double',
  'ridge',
  'groove',
  'inset',
  'outset',
};
const _sides = ['top', 'right', 'bottom', 'left'];
List<String> _four(List<String> t) => [
  t[0],
  t.length > 1 ? t[1] : t[0],
  t.length > 2 ? t[2] : t[0],
  t.length > 3
      ? t[3]
      : t.length > 1
      ? t[1]
      : t[0],
];
bool _borderWidth(String t) =>
    {'thin', 'medium', 'thick'}.contains(t) ||
    RegExp(r'^(0|(?:\d*\.)?\d+(?:px|em))$').hasMatch(t);
bool _borderColor(String t) => t == 'currentcolor' || epubColor(t) != null;

final _singleUrl = RegExp(
  r'''url\(\s*(?:"[^"]*"|'[^']*'|[^\s)]+)\s*\)''',
  caseSensitive: false,
);

Map<String, String>? _expandNativeDeclaration(String name, String value) {
  if (name.startsWith('page-break-')) {
    if (!{
      'auto',
      'always',
      'avoid',
      'left',
      'right',
      'inherit',
      'initial',
      'unset',
    }.contains(value)) {
      return null;
    }
    return {name.substring(5): value == 'always' ? 'page' : value};
  }
  if (name == 'break-before' || name == 'break-after') {
    return {
          'auto',
          'page',
          'left',
          'right',
          'recto',
          'verso',
          'column',
          'region',
          'avoid',
          'avoid-page',
          'avoid-column',
          'avoid-region',
          'inherit',
          'initial',
          'unset',
        }.contains(value)
        ? {name: value}
        : null;
  }
  if (name == 'background') {
    if (value.toLowerCase() == 'none') {
      return {
        'background-image': 'none',
        'background-repeat': 'repeat',
        'background-position': '0% 0%',
        'background-size': 'auto',
        'background-color': 'transparent',
        'background-attachment': 'scroll',
        'background-origin': 'padding-box',
        'background-clip': 'border-box',
      };
    }
    final url = _singleUrl.firstMatch(value);
    if (url == null) return _solidBackgroundDeclaration(value);
    final remainder = value.replaceRange(url.start, url.end, '');
    if (remainder.contains(',') || remainder.contains('/')) return null;
    final rest = remainder.trim().toLowerCase().split(RegExp(r'\s+'));
    if (!rest.contains('no-repeat')) return null;
    final position = rest.where((t) => t != 'no-repeat').join(' ');
    return {
      'background-image': url[0]!,
      'background-repeat': 'no-repeat',
      'background-position': position.isEmpty ? '0% 0%' : position,
      'background-size': 'auto',
      'background-color': 'transparent',
      'background-attachment': 'scroll',
      'background-origin': 'padding-box',
      'background-clip': 'border-box',
    };
  }
  if (name == 'background-image') {
    if (value.toLowerCase() == 'none') return {name: 'none'};
    return epubCssUrl(value) != null ? {name: value} : null;
  }
  final tokens = RegExp(
    r'rgb\([^)]*\)|[^\s]+',
  ).allMatches(value).map((m) => m[0]!).toList();
  if (tokens.isEmpty) return null;
  if (name == 'line-height' &&
      !{'normal', 'inherit', 'unset', 'initial'}.contains(value) &&
      !RegExp(r'^(?:calc|var|min|max|clamp)\(').hasMatch(value) &&
      (!RegExp(r'^(?:\d*\.)?\d+(?:em|px|%)?$').hasMatch(value) ||
          (double.tryParse(value.replaceFirst(RegExp(r'(em|px|%)$'), '')) ??
                  -1) <
              0)) {
    return null;
  }
  if (name == 'font-size' &&
      !{'inherit', 'unset', 'initial'}.contains(value) &&
      epubFontScale(value, 1) == null) {
    return null;
  }
  if (name.startsWith('margin') || name.startsWith('padding')) {
    final shorthand = name == 'margin' || name == 'padding';
    if (tokens.length > (shorthand ? 4 : 1) ||
        tokens.any(
          (t) =>
              !RegExp(
                r'^(auto|initial|inherit|unset|0|[+-]?(?:\d*\.)?\d+(?:px|em|rem|%))$',
              ).hasMatch(t) ||
              name.startsWith('padding') && (t == 'auto' || t.startsWith('-')),
        )) {
      return null;
    }
    if (!shorthand) return {name: value};
    final values = _four(tokens);
    return {
      name: value,
      for (var i = 0; i < 4; i++) '$name-${_sides[i]}': values[i],
    };
  }
  if ({'border-width', 'border-style', 'border-color'}.contains(name)) {
    bool valid(String t) => name == 'border-width'
        ? _borderWidth(t)
        : name == 'border-style'
        ? _borderStyles.contains(t)
        : _borderColor(t);
    if (tokens.length > 4 || tokens.any((t) => !valid(t))) return null;
    final values = _four(tokens), suffix = name.substring(7);
    return {
      name: value,
      for (var i = 0; i < 4; i++) 'border-${_sides[i]}-$suffix': values[i],
    };
  }
  if (name == 'border' || _sides.any((side) => name == 'border-$side')) {
    String? width, style, color;
    for (final token in tokens) {
      if (_borderWidth(token) && width == null) {
        width = token;
      } else if (_borderStyles.contains(token) && style == null) {
        style = token;
      } else if (_borderColor(token) && color == null) {
        color = token;
      } else {
        return null;
      }
    }
    final sides = name == 'border' ? _sides : [name.substring(7)];
    return {
      name: value,
      for (final side in sides) ...{
        'border-$side-width': width ?? 'medium',
        'border-$side-style': style ?? 'none',
        'border-$side-color': color ?? 'currentcolor',
      },
    };
  }
  if (name.startsWith('border-') &&
      name != 'border-collapse' &&
      name != 'border-radius') {
    if (name.endsWith('-width') && !_borderWidth(value) ||
        name.endsWith('-style') && !_borderStyles.contains(value) ||
        name.endsWith('-color') && !_borderColor(value)) {
      return null;
    }
  }
  return {name: value};
}

/// Single-layer, image-free shorthand. Reset every background longhand, just
/// like `background: none`; do not mistake a color token inside a gradient or
/// a multi-layer declaration for the whole background.
Map<String, String>? _solidBackgroundDeclaration(String value) {
  if (value.length > 1024 || value.contains('/')) return null;
  final tokens = RegExp(
    r'rgb\([^)]*\)|[^\s]+',
  ).allMatches(value.toLowerCase()).map((m) => m[0]!).toList();
  if (tokens.isEmpty || tokens.length > 8) return null;
  String? color, repeat, attachment;
  var imageSeen = false, lastPosition = -1;
  final position = <String>[];
  bool length(String t) => RegExp(
    r'^[+-]?(?:\d*\.)?\d+(?:px|em|rem|%)$|^[+-]?0(?:\.0+)?$',
  ).hasMatch(t);
  for (var i = 0; i < tokens.length; i++) {
    final token = tokens[i];
    if (epubColor(token) != null || token == 'transparent') {
      if (color != null) return null;
      color = token;
    } else if (token == 'none') {
      if (imageSeen) return null;
      imageSeen = true;
    } else if ({
      'repeat',
      'no-repeat',
      'repeat-x',
      'repeat-y',
      'space',
      'round',
    }.contains(token)) {
      if (repeat != null) return null;
      repeat = token;
    } else if ({'scroll', 'fixed', 'local'}.contains(token)) {
      if (attachment != null) return null;
      attachment = token;
    } else if ({'left', 'right', 'top', 'bottom', 'center'}.contains(token) ||
        length(token)) {
      if (position.length == 2 ||
          position.isNotEmpty && lastPosition != i - 1) {
        return null;
      }
      position.add(token);
      lastPosition = i;
    } else {
      return null;
    }
  }
  bool horizontal(String t) =>
      {'left', 'right', 'center'}.contains(t) || length(t);
  bool vertical(String t) =>
      {'top', 'bottom', 'center'}.contains(t) || length(t);
  var resolved = '0% 0%';
  if (position.length == 1) {
    final p = position.single;
    resolved = {'top', 'bottom'}.contains(p) ? '50% $p' : '$p 50%';
  } else if (position.length == 2) {
    final a = position[0], b = position[1];
    if (horizontal(a) && vertical(b)) {
      resolved = '$a $b';
    } else if ({'top', 'bottom', 'center'}.contains(a) &&
        {'left', 'right', 'center'}.contains(b)) {
      resolved = '$b $a';
    } else {
      return null;
    }
  }
  return {
    'background-image': 'none',
    'background-repeat': repeat ?? 'repeat',
    'background-position': resolved,
    'background-size': 'auto',
    'background-color': color ?? 'transparent',
    'background-attachment': attachment ?? 'scroll',
    'background-origin': 'padding-box',
    'background-clip': 'border-box',
  };
}

String? epubCssUrl(String value) {
  final match = RegExp(
    r'''^url\(\s*(?:"([^"]*)"|'([^']*)'|([^\s)]+))\s*\)$''',
    caseSensitive: false,
  ).firstMatch(value.trim());
  return match == null ? null : match[1] ?? match[2] ?? match[3];
}
