/// Installs the reader's layout zoom in an inert, already loaded document.
/// Measure at the author's scale and only fit horizontal overflow. Keeping
/// the unscaled body width avoids rewrapping text as the page is scaled.
String epubWidthFitScript(double manualZoom) =>
    '''
(() => {
  const body = document.body;
  const root = document.documentElement;
  const svg = body.classList.contains('shiori-svg-page');
  const style = document.createElement('style');
  document.head.append(style);
  let manual = $manualZoom, fit = 1, bodyWidth = 0, correction = '';

  const apply = () => {
    const scale = fit * manual;
    style.textContent = fit === 1 && manual === 1 ? '' :
      'html>body{zoom:' + scale + '!important;width:' + bodyWidth +
      'px!important;' + correction +
      (svg ? 'overflow:visible!important;' : '') + '}';
  };

  const measure = () => {
    const x = window.scrollX, y = window.scrollY;
    style.textContent = '';
    bodyWidth = body.offsetWidth || root.clientWidth;
    // SVG has its own viewport fit. Do not alter its default hotspot geometry.
    const width = root.clientWidth;
    correction = '';
    let left = 0, right = width;
    if (!svg && width > 0) {
      right = root.scrollWidth;
      // scrollWidth alone misses the part of a centered absolute page that
      // starts left of the viewport. Count painted boxes, not empty wrappers.
      for (const e of body.querySelectorAll('*')) {
        const box = e.getBoundingClientRect();
        if (!box.width || !box.height || box.left + x >= 0) continue;
        const css = getComputedStyle(e);
        if (css.visibility !== 'visible' || Number(css.opacity) === 0) continue;
        if (e.matches('img,hr') || css.backgroundImage !== 'none' ||
            (css.backgroundColor !== 'transparent' &&
             !css.backgroundColor.endsWith(', 0)')) ||
            [...e.childNodes].some(n => n.nodeType === 3 && n.data.trim())) {
          left = Math.min(left, box.left + x);
          right = Math.max(right, box.right + x);
        }
      }
      if (left < -1) {
        const position = getComputedStyle(body).position;
        const offset = parseFloat(getComputedStyle(body).left) || 0;
        correction = (position === 'static' ? 'position:relative!important;' : '') +
          'left:' + (offset - left) + 'px!important;';
      } else {
        left = 0;
      }
    }
    fit = width > 0 && right - left > width ? width / (right - left) : 1;
    apply();
    if (x || y) window.scrollTo(x, y);
  };

  // Only the host calls this. Keep the point under the pointer when scaling.
  window.__shioriEpubZoom = (next, x, y) => {
    const ratio = next / manual;
    const left = (window.scrollX + x) * ratio - x;
    const top = (window.scrollY + y) * ratio - y;
    manual = next;
    apply();
    window.scrollTo(left, top);
  };

  measure();
  window.addEventListener('resize', measure);
  if (document.fonts.status !== 'loaded') document.fonts.ready.then(measure);
})()
''';
