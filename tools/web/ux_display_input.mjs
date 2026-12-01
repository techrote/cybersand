// Opt-in browser presentation/input experiments. The ordinary Godot controls,
// coordinate conversion and native simulation remain the only application path.
const VIEWS = new Set(['standard', 'focus', 'exhibition']);
const SCALES = new Set(['fit', 'integer']);
const TOUCHES = new Set(['off', 'paint', 'pan']);
const mounted = new WeakMap();

/** Uniform scale in physical display pixels; the backing buffer never changes. */
export function canvasLayout(width, height, availableWidth, availableHeight, dpr = 1, mode = 'fit', top = 0) {
  if (![width, height, availableWidth, availableHeight, dpr].every(n => Number.isFinite(n) && n > 0)
      || !Number.isFinite(top) || top < 0 || !SCALES.has(mode)) return null;
  const fit = Math.min(availableWidth * dpr / width, availableHeight * dpr / height);
  const integer = mode === 'integer' && fit >= 1;
  const scale = integer ? Math.floor(fit + 1e-9) : fit;
  const cssWidth = width * scale / dpr;
  const cssHeight = height * scale / dpr;
  // Align the canvas origin to device pixels as well as its extent. This
  // avoids a half-pixel offset even when a window has odd CSS dimensions.
  const left = Math.floor((availableWidth - cssWidth) * dpr / 2) / dpr;
  const y = Math.floor((top + (availableHeight - cssHeight) / 2) * dpr) / dpr;
  return {width: cssWidth, height: cssHeight, left, top: y,
    device_scale: scale, integer: Math.abs(scale - Math.round(scale)) < 1e-7,
    requested: mode, fallback: mode === 'integer' && !integer,
    backing_width: width, backing_height: height, device_pixel_ratio: dpr};
}

/** Browser commands keep their default action; authoring copy/save/undo stay. */
export function isBrowserShortcut(event) {
  const key = String(event.key || '').toLowerCase();
  if (key === 'f5' || key === 'f11' || key === 'f12') return true;
  if (event.altKey && ['arrowleft', 'arrowright', 'home'].includes(key)) return true;
  return !!(event.ctrlKey || event.metaKey) &&
    (['l', 'r', 'w', 't', 'n', 'f', 'tab', '+', '-', '=', '0'].includes(key)
      || /^[1-9]$/.test(key) || (!!event.shiftKey && ['b', 'i', 'j'].includes(key)));
}

/** Parent owns the opt-in shell, bootstrap, shared files and public API. */
export function mountDisplayInputLab({win = window, doc = document, canvas, host}) {
  if (!canvas || !host || new URLSearchParams(win.location.search).get('web_ux') !== '1') return null;
  if (mounted.has(canvas)) return mounted.get(canvas);
  let settings = {view: 'standard', scale: 'fit', touch: 'off'};
  let disposed = false, layout = null, active = null, lastPoint = null, cancelling = false;
  let touchBlocked = false;
  const touchIds = new Set();
  const nativeTouchIds = new Set();
  const forwarded = new WeakSet();
  const listeners = [];
  const metrics = {layout_updates: 0, translated_moves: 0, translated_presses: 0,
    translated_releases: 0, cancellations: 0, browser_shortcuts: 0, wheel_requests: 0};
  let lastCancellation = '';
  const styleProperties = ['position', 'left', 'top', 'width', 'height', 'margin', 'maxWidth', 'maxHeight', 'touchAction'];
  const originalStyles = Object.fromEntries(styleProperties.map(key => [key, canvas.style[key]]));
  const attributes = ['data-cybersand-ux-view', 'data-cybersand-ux-scale'];
  const originalAttributes = attributes.map(name => doc.documentElement.getAttribute(name));
  const bootstrap = win.CyberSandUXDisplayBootstrap;
  const geometryOwned = bootstrap?.schema === 'cybersand-web-ux-display-bootstrap-v1'
    && bootstrap.width === canvas.width && bootstrap.height === canvas.height;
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
    </select>
    <p id="cybersand-ux-display-note"></p>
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
  const note = text => { if (inputNote.textContent !== text) inputNote.textContent = text; };
  const on = (target, type, callback, options) => {
    target.addEventListener(type, callback, options);
    listeners.push(() => target.removeEventListener(type, callback, options));
  };
  const inside = event => {
    const rect = canvas.getBoundingClientRect();
    return event.clientX >= rect.left && event.clientX < rect.right &&
      event.clientY >= rect.top && event.clientY < rect.bottom;
  };
  const releaseCapture = id => {
    try { if (canvas.hasPointerCapture?.(id)) canvas.releasePointerCapture(id); } catch { /* Retired pointer. */ }
  };
  const capture = id => { try { canvas.setPointerCapture?.(id); } catch { /* Blur/release still cancels. */ } };
  function cancel(reason, blur = true) {
    if (cancelling) return;
    cancelling = true;
    const previous = active;
    active = null;
    if (previous) {
      metrics.cancellations++;
      lastCancellation = reason;
      releaseCapture(previous.id);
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
    if (!geometryOwned || canvas.width !== bootstrap.width || canvas.height !== bootstrap.height) {
      selectScale.disabled = true;
      layout = null;
      displayNote.textContent = 'Canvas sizing stays with the application. This export has no fixed-canvas LAB bootstrap.';
      return;
    }
    const insetValue = parseFloat(win.getComputedStyle(doc.documentElement).getPropertyValue('--cybersand-ux-top-inset'));
    const inset = Math.max(0, Math.min(win.innerHeight - 1, Number.isFinite(insetValue) ? insetValue : 48));
    const next = canvasLayout(canvas.width, canvas.height, win.innerWidth, win.innerHeight - inset,
      win.devicePixelRatio || 1, settings.scale, inset);
    if (!next) return;
    layout = next;
    Object.assign(canvas.style, {position: 'fixed', left: `${next.left}px`, top: `${next.top}px`,
      width: `${next.width}px`, height: `${next.height}px`, margin: '0px', maxWidth: 'none', maxHeight: 'none'});
    metrics.layout_updates++;
    const quality = next.fallback ? 'A whole-pixel scale will not fit; using an explicit fit fallback.'
      : next.integer ? `Each canvas pixel occupies ${Math.round(next.device_scale)} × ${Math.round(next.device_scale)} device pixels.`
        : 'Fractional fit; choose Crisp pixels in Browser tools to avoid smoothing.';
    displayNote.textContent = `${canvas.width} × ${canvas.height} backing canvas · ${Math.round(next.width)} × ${Math.round(next.height)} CSS pixels. ${quality} World zoom is separate.`;
  }
  const remember = event => {
    lastPoint = {x: event.clientX, y: event.clientY};
    zoomIn.disabled = zoomOut.disabled = settings.touch === 'off';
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
    if (event.target !== canvas) { if (active) cancel('another control took focus'); return; }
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
  for (const type of ['keydown', 'keyup']) {
    on(win, type, event => {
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
    const event = {clientX: lastPoint.x, clientY: lastPoint.y};
    if (!inside(event)) { note('Touch the world again before zooming; its canvas moved.'); return; }
    canvas.focus({preventScroll: true});
    moveMouse(event, 0);
    canvas.dispatchEvent(new win.WheelEvent('wheel', {bubbles: true, cancelable: true,
      clientX: lastPoint.x, clientY: lastPoint.y, deltaMode: 0, deltaY: direction * 100}));
    metrics.wheel_requests++;
  }
  on(zoomIn, 'click', () => zoom(-1));
  on(zoomOut, 'click', () => zoom(1));
  function applySettings(next = {}) {
    if (disposed) return {ok: false, error: 'Display LAB is closed.'};
    if (!next || typeof next !== 'object' || Array.isArray(next) ||
        Object.keys(next).some(key => !['view', 'scale', 'touch'].includes(key)) ||
        ('view' in next && !VIEWS.has(next.view)) || ('scale' in next && !SCALES.has(next.scale)) ||
        ('touch' in next && !TOUCHES.has(next.touch))) return {ok: false, error: 'Unknown display/input setting.'};
    if (next.scale && !geometryOwned) return {ok: false, error: 'Fixed-canvas LAB bootstrap is unavailable.'};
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
  // The parent panel owns Escape-to-close; other form keys never become game
  // shortcuts. Neither this listener nor the parent cancels browser defaults.
  on(section, 'keydown', event => { if (event.key !== 'Escape') event.stopPropagation(); });
  on(section, 'keyup', event => event.stopPropagation());
  selectTouch.disabled = !win.PointerEvent;
  const api = Object.freeze({
    getSettings: () => ({...settings}), applySettings,
    snapshot: () => ({schema: 'cybersand-web-ux-display-input-v1', settings: {...settings},
      geometry_owned: geometryOwned, layout: layout ? {...layout} : null,
      active_gesture: active ? (active.touch ? settings.touch : 'native-pointer') : null,
      tracked_touches: touchIds.size, native_touches: nativeTouchIds.size, touch_blocked: touchBlocked,
      last_cancellation: lastCancellation, metrics: {...metrics},
      scope: 'Browser CSS/input translation only; no native-state or physical-touch acceptance.'}),
    destroy: () => {
      if (disposed) return;
      cancel('LAB closed');
      disposed = true;
      for (const remove of listeners) remove();
      for (const key of styleProperties) canvas.style[key] = originalStyles[key];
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
