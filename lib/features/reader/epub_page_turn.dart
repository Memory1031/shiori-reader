/// Measure and move in one host call. Reaching the edge consumes this turn;
/// only a subsequent turn that starts there may leave the document.
String epubPageTurnScript(bool forward) => _scrollScript(forward, toEnd: false);

/// Initial position for a backward chapter turn, even several screens from EOF.
final epubStartAtEndScript = _scrollScript(true, toEnd: true);

String _scrollScript(bool forward, {required bool toEnd}) =>
    '''
(() => {
  const root = document.scrollingElement;
  const view = window.visualViewport;
  const viewportHeight = view ? view.height : window.innerHeight;
  if (!root || !(viewportHeight > 0)) return 'pending';

  // Only delegate when the document itself fits. Select by total scroll
  // range, not remaining distance, so the target is the same at either edge.
  const visible = e => {
    const r = e.getBoundingClientRect();
    const x = view ? view.offsetLeft : 0, y = view ? view.offsetTop : 0;
    let left = Math.max(r.left, x), right = Math.min(r.right, x + (view ? view.width : innerWidth));
    let top = Math.max(r.top, y), bottom = Math.min(r.bottom, y + viewportHeight);
    for (let p = e; p && right > left && bottom > top; p = p.parentElement) {
      const s = getComputedStyle(p);
      if (Number(s.opacity) === 0 || s.contentVisibility === 'hidden') return false;
      if (p === e) continue;
      const b = p.getBoundingClientRect();
      if (s.overflowX !== 'visible') { left = Math.max(left, b.left); right = Math.min(right, b.right); }
      if (s.overflowY !== 'visible') { top = Math.max(top, b.top); bottom = Math.min(bottom, b.bottom); }
    }
    return right > left && bottom > top;
  };
  let box = null;
  if (root.scrollHeight <= viewportHeight + 1) {
    for (const e of document.getElementsByTagName('*')) {
      if (e === root || !e.clientHeight || e.scrollHeight <= e.clientHeight + 1) continue;
      const s = getComputedStyle(e);
      if (s.visibility !== 'visible' || !['auto','scroll'].includes(s.overflowY) || !visible(e)) continue;
      if (box) { box = null; break; } // Multiple visible panes: don't guess.
      box = e;
    }
  }

  const height = box ? box.clientHeight : viewportHeight;
  const top = box ? box.scrollTop : (view ? view.pageTop : window.scrollY);
  const remaining = ${forward ? '(box || root).scrollHeight - height - top' : 'top'};
  if (remaining <= 1) return 'boundary';
  const step = ${toEnd ? 'remaining' : 'Math.min(remaining, height * 0.9)'};
  const target = top + ${forward ? 'step' : '-step'};
  (box || window).scrollBy({top: target - top, behavior: 'instant'});
  // Native pinch can pan the visual viewport beyond the layout viewport's
  // scroll limit. scrollIntoView moves both; keep the marker outside the
  // width-fitted body so its CSS zoom does not scale our coordinates.
  if (!box && view && view.scale > 1 && Math.abs(view.pageTop - target) > 1) {
    const mark = document.createElement('span');
    mark.style.cssText = 'all:initial!important;position:absolute!important;width:1px!important;height:1px!important;pointer-events:none!important;';
    mark.style.setProperty('top', target + 'px', 'important');
    mark.style.setProperty('left', view.pageLeft + 'px', 'important');
    document.documentElement.append(mark);
    try {
      mark.scrollIntoView({block:'start', inline:'nearest', behavior:'instant'});
    } finally {
      mark.remove();
    }
  }
  return 'within';
})()
''';
