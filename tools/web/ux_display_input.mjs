// Opt-in browser presentation/input experiments. The ordinary Godot controls,
// coordinate conversion and native simulation remain the only application path.
const VIEWS = new Set(['standard', 'focus', 'exhibition']);
const SCALES = new Set(['fit', 'integer', 'readable']);
const TOUCHES = new Set(['off', 'paint', 'pan']);
const mounted = new WeakMap();

/** Uniform scale in physical display pixels; the backing buffer never changes. */
export function canvasLayout(width, height, availableWidth, availableHeight, dpr = 1, mode = 'fit', top = 0, left = 0) {
  if (![width, height, availableWidth, availableHeight, dpr].every(n => Number.isFinite(n) && n > 0)
      || ![top, left].every(n => Number.isFinite(n) && n >= 0) || !SCALES.has(mode)) return null;
  const fit = Math.min(availableWidth * dpr / width, availableHeight * dpr / height);
  const integer = mode === 'integer' && fit >= 1;
  // Readable uses CSS pixels deliberately: browser zoom must be able to enlarge
  // controls instead of a new fractional fit cancelling the user's zoom.
  const scale = mode === 'readable' ? dpr : integer ? Math.floor(fit + 1e-9) : fit;
  const cssWidth = width * scale / dpr;
  const cssHeight = height * scale / dpr;
  // Align the canvas origin to device pixels as well as its extent. This
  // avoids a half-pixel offset even when a window has odd CSS dimensions.
  const x = Math.floor((left + Math.max(0, (availableWidth - cssWidth) / 2)) * dpr) / dpr;
  const y = Math.floor((top + Math.max(0, (availableHeight - cssHeight) / 2)) * dpr) / dpr;
  return {width: cssWidth, height: cssHeight, left: x, top: y,
    device_scale: scale, integer: Math.abs(scale - Math.round(scale)) < 1e-7,
    requested: mode, fallback: mode === 'integer' && !integer,
    css_scale: scale / dpr, scrollable: cssWidth > availableWidth || cssHeight > availableHeight,
    backing_width: width, backing_height: height, device_pixel_ratio: dpr};
}

const rectangle = value => {
  const left = value?.left ?? value?.x, top = value?.top ?? value?.y;
  const width = value?.width, height = value?.height;
  if (![left, top, width, height].every(Number.isFinite) || width <= 0 || height <= 0) return null;
  return {left, top, width, height, right: left + width, bottom: top + height};
};

/** Visible intersection; captured pointers must not paint through a clip edge. */
export function intersectRectangles(first, second) {
  const a = rectangle(first), b = rectangle(second);
  if (!a || !b) return null;
  const left = Math.max(a.left, b.left), top = Math.max(a.top, b.top);
  const right = Math.min(a.right, b.right), bottom = Math.min(a.bottom, b.bottom);
  return right > left && bottom > top
    ? {left, top, right, bottom, width: right - left, height: bottom - top} : null;
}

/** Keep a current touch anchor in backing coordinates, never stale screen pixels. */
export function clientToBackingPoint(point, bounds, width, height) {
  const rect = rectangle(bounds);
  if (!rect || ![point?.x, point?.y, width, height].every(Number.isFinite) || width <= 0 || height <= 0) return null;
  const x = (point.x - rect.left) * width / rect.width;
  const y = (point.y - rect.top) * height / rect.height;
  return x >= 0 && x < width && y >= 0 && y < height ? {x, y} : null;
}

export function backingToClientPoint(point, bounds, width, height) {
  const rect = rectangle(bounds);
  if (!rect || ![point?.x, point?.y, width, height].every(Number.isFinite) || width <= 0 || height <= 0 ||
      point.x < 0 || point.x >= width || point.y < 0 || point.y >= height) return null;
  return {x: rect.left + point.x * rect.width / width, y: rect.top + point.y * rect.height / height};
}

/** Browser commands keep their default action; authoring copy/save/undo stay. */
export function isBrowserShortcut(event) {
  const key = String(event.key || '').toLowerCase();
  if (key === 'f5' || key === 'f6' || key === 'f11' || key === 'f12') return true;
  if (event.altKey && ['arrowleft', 'arrowright', 'home'].includes(key)) return true;
  return !!(event.ctrlKey || event.metaKey) &&
    (['l', 'r', 'w', 't', 'n', 'f', 'tab', '+', '-', '=', '0'].includes(key)
      || /^[1-9]$/.test(key) || (!!event.shiftKey && ['b', 'i', 'j'].includes(key)));
}

/** Parent owns the opt-in shell, bootstrap, shared files and public API. */
export function mountDisplayInputLab({win = window, doc = document, canvas, host, viewport = null}) {
  if (!canvas || !host || new URLSearchParams(win.location.search).get('web_ux') !== '1') return null;
  if (mounted.has(canvas)) return mounted.get(canvas);
  let settings = {view: 'standard', scale: 'fit', touch: 'off'};
  let disposed = false, layout = null, active = null, lastPoint = null, cancelling = false, pendingZoom = null;
  let touchBlocked = false;
  const touchIds = new Set();
  const nativeTouchIds = new Set();
  const forwarded = new WeakSet();
  const listeners = [];
  const metrics = {layout_updates: 0, translated_moves: 0, translated_presses: 0,
    translated_releases: 0, cancellations: 0, browser_shortcuts: 0, wheel_requests: 0, viewport_scrolls: 0};
  let lastCancellation = '';
  const styleProperties = ['position', 'left', 'top', 'width', 'height', 'margin', 'maxWidth', 'maxHeight', 'touchAction'];
  const originalStyles = Object.fromEntries(styleProperties.map(key => [key, canvas.style[key]]));
  const scrollViewport = viewport?.contains?.(canvas) ? viewport : null;
  const viewportAttributes = ['tabindex', 'role', 'aria-label', 'aria-describedby'];
  const originalViewportAttributes = scrollViewport
    ? viewportAttributes.map(name => scrollViewport.getAttribute(name)) : [];
  const originalViewportOverflow = scrollViewport?.style.overflow;
  let scrollPosition = {left: scrollViewport?.scrollLeft || 0, top: scrollViewport?.scrollTop || 0};
  const originalViewportScroll = {...scrollPosition};
  const attributes = ['data-cybersand-ux-view', 'data-cybersand-ux-scale'];
  const originalAttributes = attributes.map(name => doc.documentElement.getAttribute(name));
  const bootstrap = win.CyberSandUXDisplayBootstrap;
  const geometryOwned = bootstrap?.schema === 'cybersand-web-ux-display-bootstrap-v1'
    && bootstrap.width === canvas.width && bootstrap.height === canvas.height;
  const ownsGeometry = () => geometryOwned && canvas.width === bootstrap.width && canvas.height === bootstrap.height;
  const section = doc.createElement('section');
  section.id = 'cybersand-ux-display-input';
  section.setAttribute('aria-labelledby', 'cybersand-ux-display-heading');
  section.innerHTML = `
    <h3 id="cybersand-ux-display-heading">Display and input</h3>
    <label for="cybersand-ux-view">Browser presentation</label>
    <select id="cybersand-ux-view">
      <option value="standard">Standard controls</option>
      <option value="focus">Focus · quiet browser controls</option>
      <option value="exhibition">Exhibition · summon controls</option>
    </select>
    <label for="cybersand-ux-scale">Canvas scale</label>
    <select id="cybersand-ux-scale">
      <option value="fit">Fit the window</option>
      <option value="integer">Whole device pixels when they fit</option>
      <option value="readable">Readable size · scroll the full canvas</option>
    </select>
    <p id="cybersand-ux-display-note"></p>
    <div id="cybersand-ux-viewport-actions" hidden>
      <button id="cybersand-ux-move-viewport" type="button">Move viewport</button>
      <button id="cybersand-ux-reset-viewport" type="button">Top-left controls</button>
      <p id="cybersand-ux-viewport-help">Readable keeps one canvas pixel per CSS pixel. Use browser zoom for larger controls. Focus the viewport to scroll with arrow or Page Up / Page Down keys; Enter returns to the application. F6 keeps the browser's focus traversal.</p>
    </div>
    <label for="cybersand-ux-touch">One-finger controls · LAB</label>
    <select id="cybersand-ux-touch">
      <option value="off">Off · existing application input</option>
      <option value="paint">Paint / tap · left mouse</option>
      <option value="pan">Pan · middle mouse</option>
    </select>
    <div class="cybersand-ux-touch-actions">
      <button id="cybersand-ux-zoom-out" type="button" disabled aria-label="Zoom out at last touch">Zoom −</button>
      <button id="cybersand-ux-zoom-in" type="button" disabled aria-label="Zoom in at last touch">Zoom +</button>
    </div>
    <p id="cybersand-ux-touch-note">Touch LAB is off. Desktop remains the primary interface.</p>
    <p id="cybersand-ux-input-note" role="status" aria-live="polite"></p>`;
  host.appendChild(section);
  const selectView = section.querySelector('#cybersand-ux-view');
  const selectScale = section.querySelector('#cybersand-ux-scale');
  const selectTouch = section.querySelector('#cybersand-ux-touch');
  const displayNote = section.querySelector('#cybersand-ux-display-note');
  const touchNote = section.querySelector('#cybersand-ux-touch-note');
  const inputNote = section.querySelector('#cybersand-ux-input-note');
  const zoomIn = section.querySelector('#cybersand-ux-zoom-in');
  const zoomOut = section.querySelector('#cybersand-ux-zoom-out');
  const viewportActions = section.querySelector('#cybersand-ux-viewport-actions');
  const moveViewport = section.querySelector('#cybersand-ux-move-viewport');
  const resetViewport = section.querySelector('#cybersand-ux-reset-viewport');
  const note = text => { if (inputNote.textContent !== text) inputNote.textContent = text; };
  const on = (target, type, callback, options) => {
    target.addEventListener(type, callback, options);
    listeners.push(() => target.removeEventListener(type, callback, options));
  };
  const viewportBounds = () => {
    if (!scrollViewport) return {left: 0, top: 0, width: win.innerWidth, height: win.innerHeight};
    const rect = scrollViewport.getBoundingClientRect();
    return {left: rect.left + scrollViewport.clientLeft, top: rect.top + scrollViewport.clientTop,
      width: scrollViewport.clientWidth, height: scrollViewport.clientHeight};
  };
  const visibleBounds = () => intersectRectangles(canvas.getBoundingClientRect(), viewportBounds());
  const inside = event => {
    const rect = visibleBounds();
    return !!rect && event.clientX >= rect.left && event.clientX < rect.right &&
      event.clientY >= rect.top && event.clientY < rect.bottom;
  };
  const settleViewportScroll = () => {
    if (!scrollViewport) return;
    // An arrow/Page key may still be animating browser scrolling. Stop at the
    // current position before input is handed back to the application.
    scrollViewport.scrollTo({left: scrollViewport.scrollLeft, top: scrollViewport.scrollTop, behavior: 'instant'});
    scrollPosition = {left: scrollViewport.scrollLeft, top: scrollViewport.scrollTop};
  };
  const releaseCapture = id => {
    try { if (canvas.hasPointerCapture?.(id)) canvas.releasePointerCapture(id); } catch { /* Retired pointer. */ }
  };
  const capture = id => { try { canvas.setPointerCapture?.(id); } catch { /* Blur/release still cancels. */ } };
  function finishZoom() {
    const pending = pendingZoom;
    if (!pending) return;
    pendingZoom = null;
    win.cancelAnimationFrame(pending.frame);
    // A real pointer may have entered during the handoff. Its hover belongs
    // to the browser; retire only the temporary notification we introduced.
    if (pending.borrowedHover && !canvas.matches(':hover'))
      canvas.dispatchEvent(new win.MouseEvent('mouseleave', {...pending.point, bubbles: false}));
  }
  function cancel(reason, blur = true) {
    if (cancelling) return;
    cancelling = true;
    const previous = active, zoomWasPending = !!pendingZoom;
    finishZoom();
    active = null;
    if (previous || zoomWasPending) {
      metrics.cancellations++;
      lastCancellation = reason;
      if (previous) releaseCapture(previous.id);
      note(`Gesture cancelled: ${reason}. Start a new gesture to continue.`);
    }
    // #824's CyberWebPlatform handles this real canvas blur: it cancels the
    // scene gesture before emitting cancelled releases for actual held input.
    // A normal mouseup here could accidentally commit a selection or shape.
    if (blur && doc.activeElement === canvas) canvas.blur();
    cancelling = false;
  }
  function updateLayout() {
    if (disposed) return;
    if (!ownsGeometry()) {
      selectScale.disabled = true;
      layout = null;
      displayNote.textContent = 'Canvas sizing stays with the application. This export has no fixed-canvas LAB bootstrap.';
      return;
    }
    selectScale.disabled = false;
    let available;
    if (scrollViewport) {
      scrollViewport.style.overflow = settings.scale === 'readable' ? 'auto' : 'hidden';
      scrollViewport.tabIndex = settings.scale === 'readable' ? 0 : -1;
      if (settings.scale === 'readable') {
        scrollViewport.setAttribute('role', 'region');
        scrollViewport.setAttribute('aria-label', 'CyberSand scroll viewport');
        scrollViewport.setAttribute('aria-describedby', 'cybersand-ux-viewport-help');
      } else {
        viewportAttributes.slice(1).forEach((name, index) => originalViewportAttributes[index + 1] === null
          ? scrollViewport.removeAttribute(name) : scrollViewport.setAttribute(name, originalViewportAttributes[index + 1]));
        scrollViewport.scrollLeft = scrollViewport.scrollTop = 0;
      }
      available = viewportBounds();
    } else {
      const insetValue = parseFloat(win.getComputedStyle(doc.documentElement).getPropertyValue('--cybersand-ux-top-inset'));
      const inset = Math.max(0, Math.min(win.innerHeight - 1, Number.isFinite(insetValue) ? insetValue : 48));
      available = {left: 0, top: inset, width: win.innerWidth, height: win.innerHeight - inset};
    }
    const calculate = bounds => canvasLayout(canvas.width, canvas.height, bounds.width, bounds.height,
      win.devicePixelRatio || 1, settings.scale, bounds.top, bounds.left);
    let next = calculate(available);
    if (!next) return;
    const applyLayout = bounds => Object.assign(canvas.style, {
      position: scrollViewport ? 'absolute' : 'fixed',
      left: `${next.left - (scrollViewport ? bounds.left : 0)}px`,
      top: `${next.top - (scrollViewport ? bounds.top : 0)}px`,
      width: `${next.width}px`, height: `${next.height}px`, margin: '0px', maxWidth: 'none', maxHeight: 'none'});
    applyLayout(available);
    if (scrollViewport) {
      // Scrollbars can consume space after the new extent is assigned. One
      // bounded second measurement centers a fitting axis correctly.
      const settled = viewportBounds();
      if (settled.width !== available.width || settled.height !== available.height) {
        next = calculate(settled);
        if (!next) return;
        applyLayout(settled);
      }
      scrollPosition = {left: scrollViewport.scrollLeft, top: scrollViewport.scrollTop};
    }
    layout = next;
    metrics.layout_updates++;
    const quality = settings.scale === 'readable'
      ? '100% CSS size. Scroll to reach the full application; browser zoom can enlarge its controls.'
      : next.fallback ? 'A whole-pixel scale will not fit; using an explicit fit fallback.'
      : next.integer ? `Each canvas pixel occupies ${Math.round(next.device_scale)} × ${Math.round(next.device_scale)} device pixels.`
        : 'Fractional fit; choose Crisp pixels in Browser tools to avoid smoothing.';
    const description = `${canvas.width} × ${canvas.height} backing canvas · ${Math.round(next.width)} × ${Math.round(next.height)} CSS pixels. ${quality} World zoom is separate.`;
    if (displayNote.textContent !== description) displayNote.textContent = description;
    viewportActions.hidden = settings.scale !== 'readable';
  }
  const remember = event => {
    lastPoint = clientToBackingPoint({x: event.clientX, y: event.clientY}, canvas.getBoundingClientRect(), canvas.width, canvas.height);
    zoomIn.disabled = zoomOut.disabled = settings.touch === 'off' || !lastPoint;
  };
  function moveMouse(event, buttons) {
    const previous = active?.point || {x: event.clientX, y: event.clientY};
    // Pinned Godot 4.7 listens to window.pointermove, not mousemove. The
    // engine performs its own CSS-to-backing coordinate conversion.
    const move = new win.PointerEvent('pointermove', {bubbles: true, cancelable: true,
      pointerType: 'mouse', pointerId: 1, isPrimary: true, pressure: buttons ? 0.5 : 0,
      clientX: event.clientX, clientY: event.clientY, movementX: event.clientX - previous.x,
      movementY: event.clientY - previous.y, buttons, button: -1});
    forwarded.add(move);
    canvas.dispatchEvent(move);
    metrics.translated_moves++;
    if (active) active.point = {x: event.clientX, y: event.clientY};
  }
  function mouseButton(type, event, button) {
    canvas.dispatchEvent(new win.MouseEvent(type, {bubbles: true, cancelable: true,
      clientX: event.clientX, clientY: event.clientY, button,
      buttons: type === 'mousedown' ? (button === 1 ? 4 : 1) : 0}));
    metrics[type === 'mousedown' ? 'translated_presses' : 'translated_releases']++;
  }
  const consume = event => { if (event.cancelable) event.preventDefault(); event.stopImmediatePropagation(); };
  function pointerDown(event) {
    if (forwarded.has(event)) return;
    if (pendingZoom) cancel('another pointer started', false);
    if (event.target !== canvas) { if (active) cancel('another control took focus'); return; }
    // The engine focuses its canvas on mousedown/touchstart. Focus first with
    // preventScroll so that an oversized readable canvas does not jump back
    // when the browser transfers focus from the scrolling region or tools.
    settleViewportScroll();
    canvas.focus({preventScroll: true});
    if (event.pointerType !== 'touch') {
      if (active?.touch) cancel('another pointer started');
      if ([0, 1, 2].includes(event.button)) {
        active = {id: event.pointerId, touch: false};
        capture(event.pointerId);
      }
      return;
    }
    if (settings.touch === 'off') { nativeTouchIds.add(event.pointerId); return; }
    consume(event);
    touchIds.add(event.pointerId);
    if (touchIds.size !== 1 || touchBlocked) {
      touchBlocked = true;
      cancel('more than one finger');
      note('Use one finger for this LAB. Lift all fingers before starting again.');
      return;
    }
    cancel('new touch');
    canvas.focus({preventScroll: true});
    const button = settings.touch === 'pan' ? 1 : 0;
    active = {id: event.pointerId, touch: true, button, point: {x: event.clientX, y: event.clientY}};
    capture(event.pointerId);
    remember(event);
    note('');
    moveMouse(event, 0);
    mouseButton('mousedown', event, button);
  }
  function pointerMove(event) {
    if (forwarded.has(event)) return;
    if (pendingZoom) cancel('pointer moved during zoom', false);
    if (event.pointerType === 'touch' && (settings.touch !== 'off' || touchIds.has(event.pointerId))) {
      consume(event);
      if (!active?.touch || active.id !== event.pointerId) return;
      if (!inside(event)) { cancel('pointer left the canvas'); return; }
      remember(event);
      moveMouse(event, active.button === 1 ? 4 : 1);
      return;
    }
    if (active?.id === event.pointerId && !inside(event)) cancel('pointer left the canvas');
  }
  function pointerEnd(event) {
    if (forwarded.has(event)) return;
    nativeTouchIds.delete(event.pointerId);
    if (event.pointerType === 'touch' && (settings.touch !== 'off' || touchIds.has(event.pointerId))) {
      consume(event);
      touchIds.delete(event.pointerId);
      if (active?.touch && active.id === event.pointerId) {
        if (event.type === 'pointercancel' || !inside(event)) cancel(event.type === 'pointercancel' ? 'browser cancelled the pointer' : 'pointer left the canvas');
        else {
          const ended = active;
          moveMouse(event, ended.button === 1 ? 4 : 1);
          active = null;
          mouseButton('mouseup', event, ended.button);
          releaseCapture(ended.id);
        }
      }
      if (!touchIds.size) touchBlocked = false;
      return;
    }
    if (active?.id !== event.pointerId) return;
    if (event.type === 'pointercancel') cancel('browser cancelled the pointer');
    else { const id = active.id; active = null; releaseCapture(id); }
  }
  const pointerOptions = {capture: true, passive: false};
  on(win, 'pointerdown', pointerDown, pointerOptions);
  on(win, 'pointermove', pointerMove, pointerOptions);
  on(win, 'pointerup', pointerEnd, pointerOptions);
  on(win, 'pointercancel', pointerEnd, pointerOptions);
  on(canvas, 'lostpointercapture', event => { if (active?.id === event.pointerId) cancel('pointer capture ended'); });
  // Only LAB-owned touches suppress Godot's parallel TouchEvent channel.
  for (const type of ['touchstart', 'touchmove', 'touchend', 'touchcancel']) {
    on(canvas, type, event => {
      if (settings.touch !== 'off' || touchIds.size) consume(event);
    }, pointerOptions);
  }
  on(canvas, 'blur', () => cancel('canvas lost focus', false));
  const retirePointers = reason => {
    cancel(reason);
    // A hidden or unfocused page may never receive the outstanding touch end.
    // Never resume an old finger; only a fresh pointerdown can start again.
    touchIds.clear();
    nativeTouchIds.clear();
    touchBlocked = false;
  };
  on(win, 'blur', () => retirePointers('browser lost focus'));
  on(win, 'pagehide', () => retirePointers('page left'));
  on(doc, 'visibilitychange', () => { if (doc.hidden) retirePointers('tab was hidden'); });
  on(doc, 'fullscreenchange', () => { cancel('fullscreen changed'); updateLayout(); });
  on(win, 'resize', () => { cancel('window resized'); updateLayout(); });
  const refreshLayout = (reason = 'browser layout changed') => {
    cancel(reason);
    updateLayout();
  };
  if (scrollViewport) {
    on(win, 'cybersand-ux-viewport-change', () => refreshLayout('browser layout changed'));
    on(scrollViewport, 'scroll', () => {
      const next = {left: scrollViewport.scrollLeft, top: scrollViewport.scrollTop};
      if (next.left === scrollPosition.left && next.top === scrollPosition.top) return;
      scrollPosition = next;
      metrics.viewport_scrolls++;
      cancel('viewport scrolled');
    }, {passive: true});
    on(scrollViewport, 'keydown', event => {
      if (event.target !== scrollViewport || settings.scale !== 'readable') return;
      if (event.key === 'Enter') {
        event.preventDefault();
        settleViewportScroll();
        canvas.focus({preventScroll: true});
        return;
      }
      if (event.altKey || event.ctrlKey || event.metaKey) return;
      const step = 40, page = Math.max(step, Math.floor(scrollViewport.clientHeight * .85));
      const offsets = {ArrowLeft: [-step, 0], ArrowRight: [step, 0],
        ArrowUp: [0, -step], ArrowDown: [0, step], PageUp: [0, -page], PageDown: [0, page],
        Home: [0, -scrollViewport.scrollTop], End: [0, scrollViewport.scrollHeight]};
      const offset = offsets[event.key];
      if (!offset) return;
      // Firefox can continue native animated key scrolling after focus has
      // returned to the canvas. Explicit instant region navigation avoids a
      // delayed scroll cancelling the next application gesture.
      event.preventDefault();
      scrollViewport.scrollBy({left: offset[0], top: offset[1], behavior: 'instant'});
    });
  }
  // Pinch zoom and an on-screen keyboard may change the visible browser area
  // without a layout-viewport resize. Retire held input; do not invent a native
  // zoom or physical-device acceptance claim from these browser notifications.
  if (win.visualViewport) {
    on(win.visualViewport, 'resize', () => cancel('visible browser area changed'));
    on(win.visualViewport, 'scroll', () => cancel('visible browser area moved'));
  }
  for (const type of ['keydown', 'keyup']) {
    on(win, type, event => {
      if (pendingZoom && type === 'keydown') cancel('keyboard input during zoom', false);
      const fullscreenEscape = event.key === 'Escape' && !!doc.fullscreenElement;
      if (event.target !== canvas || (!fullscreenEscape && !isBrowserShortcut(event))) return;
      if (type === 'keydown') { metrics.browser_shortcuts++; cancel('browser shortcut'); }
      // Do not preventDefault: these keys belong to the browser. The engine's
      // keyboard callback otherwise consumes every key's browser default.
      event.stopImmediatePropagation();
    }, true);
  }
  function zoom(direction) {
    if (settings.touch === 'off' || !lastPoint) return;
    cancel('zoom control');
    // A narrow tools dialog makes the viewport inert. Ask its owner to close
    // it before measuring the new canvas rectangle and forwarding any input.
    if (scrollViewport?.inert)
      section.dispatchEvent(new win.CustomEvent('cybersand-ux-focus-viewport', {bubbles: true}));
    settleViewportScroll();
    const client = backingToClientPoint(lastPoint, canvas.getBoundingClientRect(), canvas.width, canvas.height);
    const event = client && {clientX: client.x, clientY: client.y};
    if (!event || !inside(event)) { note('The last touched area is outside the viewport. Scroll back or touch the world again before zooming.'); return; }
    canvas.focus({preventScroll: true});
    if (doc.activeElement !== canvas) { note('Close Web tools and focus the canvas before zooming.'); return; }
    const rect = canvas.getBoundingClientRect();
    const pending = {point: event, borrowedHover: !canvas.matches(':hover'), frame: 0};
    pendingZoom = pending;
    if (pending.borrowedHover)
      canvas.dispatchEvent(new win.MouseEvent('mouseover', {...event, bubbles: true}));
    moveMouse(event, 0);
    // Godot ignores unpressed motion outside its canvas, buffers accepted
    // motion until a frame flush, and reads that cached position for wheel.
    // Yield a complete browser frame before wheel delivery. This is bounded
    // to this button action; ordinary input and lifecycle changes cancel it.
    pending.frame = win.requestAnimationFrame(() => {
      if (pendingZoom !== pending) return;
      pending.frame = win.requestAnimationFrame(() => {
        if (pendingZoom !== pending) return;
        const current = canvas.getBoundingClientRect();
        if (disposed || doc.hidden || doc.activeElement !== canvas || scrollViewport?.inert ||
            !ownsGeometry() || !inside(event) ||
            ['left', 'top', 'width', 'height'].some(key => current[key] !== rect[key])) {
          cancel('zoom target changed', false);
          return;
        }
        try {
          canvas.dispatchEvent(new win.WheelEvent('wheel', {bubbles: true, cancelable: true,
            clientX: client.x, clientY: client.y, deltaMode: 0, deltaY: direction * 100}));
          metrics.wheel_requests++;
        } finally { finishZoom(); }
      });
    });
  }
  on(zoomIn, 'click', () => zoom(-1));
  on(zoomOut, 'click', () => zoom(1));
  function applySettings(next = {}) {
    if (disposed) return {ok: false, error: 'Display LAB is closed.'};
    if (!next || typeof next !== 'object' || Array.isArray(next) ||
        Object.keys(next).some(key => !['view', 'scale', 'touch'].includes(key)) ||
        ('view' in next && !VIEWS.has(next.view)) || ('scale' in next && !SCALES.has(next.scale)) ||
        ('touch' in next && !TOUCHES.has(next.touch))) return {ok: false, error: 'Unknown display/input setting.'};
    if (next.scale && !ownsGeometry()) return {ok: false, error: 'Fixed-canvas LAB bootstrap is unavailable.'};
    if (next.scale === 'readable' && !scrollViewport)
      return {ok: false, error: 'Readable display needs a scroll viewport from the browser shell.'};
    if (next.touch && next.touch !== 'off' && !win.PointerEvent) return {ok: false, error: 'Pointer events are unavailable in this browser.'};
    if (next.touch && next.touch !== 'off' && nativeTouchIds.size)
      return {ok: false, error: 'Lift all fingers from the canvas before enabling touch LAB.'};
    cancel('controls changed');
    if (touchIds.size) touchBlocked = true;
    settings = {...settings, ...next};
    doc.documentElement.setAttribute('data-cybersand-ux-view', settings.view);
    doc.documentElement.setAttribute('data-cybersand-ux-scale', settings.scale);
    canvas.style.touchAction = settings.touch === 'off' ? originalStyles.touchAction : 'none';
    selectView.value = settings.view;
    selectScale.value = settings.scale;
    selectTouch.value = settings.touch;
    zoomIn.disabled = zoomOut.disabled = settings.touch === 'off' || !lastPoint;
    touchNote.textContent = settings.touch === 'off' ? 'Touch LAB is off. Desktop remains the primary interface.'
      : settings.touch === 'pan' ? 'One finger pans like the middle mouse button. Switch to Paint / tap for Workbench controls. Zoom acts at your last canvas touch. Pinch is not enabled.'
        : 'One finger uses the selected Workbench tool or taps a control. Choose Brush or Select in the Workbench. Zoom acts at your last canvas touch. Multiple fingers cancel the gesture.';
    updateLayout();
    section.dispatchEvent(new win.CustomEvent('cybersand-ux-settings-change', {bubbles: true, detail: {...settings}}));
    return {ok: true, settings: {...settings}};
  }
  const change = (key, control) => {
    const result = applySettings({[key]: control.value});
    if (!result.ok) { control.value = settings[key]; note(result.error); }
  };
  on(selectView, 'change', () => change('view', selectView));
  on(selectScale, 'change', () => change('scale', selectScale));
  on(selectTouch, 'change', () => change('touch', selectTouch));
  const focusViewport = () => {
    if (!scrollViewport || settings.scale !== 'readable') return false;
    cancel('viewport navigation');
    // The root closes a narrow modal / removes inert before focus moves out.
    section.dispatchEvent(new win.CustomEvent('cybersand-ux-focus-viewport', {bubbles: true}));
    scrollViewport.focus({preventScroll: true});
    return doc.activeElement === scrollViewport;
  };
  on(moveViewport, 'click', focusViewport);
  on(resetViewport, 'click', () => {
    if (!focusViewport()) return;
    scrollViewport.scrollTo({left: 0, top: 0, behavior: 'instant'});
  });
  // The parent owns Escape-to-close and its modal Tab boundary. Other form
  // keys never become game shortcuts; their browser defaults are retained.
  on(section, 'keydown', event => { if (!['Escape', 'Tab'].includes(event.key)) event.stopPropagation(); });
  on(section, 'keyup', event => event.stopPropagation());
  selectTouch.disabled = !win.PointerEvent;
  selectScale.querySelector('[value="readable"]').disabled = !scrollViewport;
  const api = Object.freeze({
    getSettings: () => ({...settings}), applySettings, refreshLayout, focusViewport,
    snapshot: () => {
      const rect = canvas.getBoundingClientRect(), area = scrollViewport ? viewportBounds() : null;
      return {schema: 'cybersand-web-ux-display-input-v1', settings: {...settings},
        geometry_owned: ownsGeometry(), layout: layout ? {...layout,
          left: rect.left, top: rect.top, width: rect.width, height: rect.height} : null,
        viewport: area ? {...area, scroll_left: scrollViewport.scrollLeft,
          scroll_top: scrollViewport.scrollTop, scroll_width: scrollViewport.scrollWidth,
          scroll_height: scrollViewport.scrollHeight, visible_canvas: intersectRectangles(rect, area)} : null,
        active_gesture: active ? (active.touch ? settings.touch : 'native-pointer') : null,
        pending_zoom: !!pendingZoom,
        tracked_touches: touchIds.size, native_touches: nativeTouchIds.size, touch_blocked: touchBlocked,
        last_cancellation: lastCancellation, metrics: {...metrics},
        scope: 'Browser CSS/input translation only; no native-state or physical-touch acceptance.'};
    },
    destroy: () => {
      if (disposed) return;
      cancel('LAB closed');
      disposed = true;
      for (const remove of listeners) remove();
      for (const key of styleProperties) canvas.style[key] = originalStyles[key];
      if (scrollViewport) {
        scrollViewport.style.overflow = originalViewportOverflow;
        viewportAttributes.forEach((name, index) => originalViewportAttributes[index] === null
          ? scrollViewport.removeAttribute(name) : scrollViewport.setAttribute(name, originalViewportAttributes[index]));
        scrollViewport.scrollTo({left: originalViewportScroll.left, top: originalViewportScroll.top, behavior: 'instant'});
      }
      attributes.forEach((name, index) => originalAttributes[index] === null
        ? doc.documentElement.removeAttribute(name) : doc.documentElement.setAttribute(name, originalAttributes[index]));
      section.remove();
      mounted.delete(canvas);
    },
  });
  mounted.set(canvas, api);
  applySettings();
  return api;
}
