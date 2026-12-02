// WEB-UX-EXPERIMENTS-001: opt-in browser presentation, never a simulation owner.
export const LAB_SCHEMA = 'cybersand-web-ux-lab-v1';
export const STARTUP_NOTICE_DELAY_MS = 30000;
const STARTUP_NOTICE = 'CyberSand has not reported that it is ready. Check its startup message, or open Web tools → About for runtime details.';

export function launchSummary(identity, state, bootstrap = {}, startupDelayed = false) {
  const profile = identity?.profile === 'threaded' ? 'Threaded' : 'Compatibility';
  if (bootstrap.refusal) return {kind: 'refused', profile, heading: 'This version could not start',
    detail: bootstrap.refusal};
  if (!state) return {kind: 'loading', profile,
    heading: startupDelayed ? 'Waiting for CyberSand' : 'Loading CyberSand',
    detail: startupDelayed
      ? 'Check the application’s startup message below. Open About for runtime details if needed. No profile save has been acknowledged.'
      : 'The application shows its loading progress below. Your browser profile has not acknowledged a save.'};
  if (state.capabilities?.native_available === false) return {kind: 'refused', profile,
    heading: 'The simulation is unavailable',
    detail: 'Re-extract the complete matching evaluator and use its launcher. Open Browser tools for runtime details.'};
  const ready = state.capabilities?.native_available === true;
  if (ready && state.scene === 'res://feature_launcher.tscn') return {kind: 'ready', profile,
    heading: 'Choose a feature',
    detail: 'Choose a specimen, or open Development workbench. Click the loaded simulation for keyboard control.'};
  if (ready && state.persistent_areas) return {kind: 'ready', profile,
    heading: 'Persistent areas',
    detail: 'Check Files for the profile’s current save or recovery state. Click the canvas for keyboard control. Use Save & Menu when leaving this session.'};
  if (ready && state.workbench?.ready === true) return {kind: 'ready', profile,
    heading: 'Workbench is ready',
    detail: 'Click the canvas to use the current tool. P pauses; F2 returns to the launcher. Use Download start for a portable authored start.'};
  return {kind: ready ? 'ready' : 'starting', profile,
    heading: ready ? 'CyberSand is ready' : startupDelayed ? 'Waiting for simulation readiness' : 'Starting the simulation',
    detail: ready
      ? 'Click the simulation for keyboard control. P pauses; F2 returns to the launcher.'
      : startupDelayed
        ? 'The application has not reported readiness. Check its startup message and open About for runtime details if needed. Loading does not imply that a profile is saved.'
        : 'Waiting for the application to report its capabilities. Loading does not imply that a profile is saved.'};
}

export function storageBadge(state) {
  const capabilities = state?.capabilities;
  if (!capabilities) return 'Storage: checking';
  if (!capabilities.secure_context || !capabilities.indexed_db || !capabilities.web_locks)
    return 'Storage: downloads available';
  if (capabilities.storage?.available === false || capabilities.storage?.error)
    return 'Storage: unavailable';
  return capabilities.storage?.persisted ? 'Storage: protected' : 'Storage: keep backups';
}

export function profileStorageBadge(state, recoveryCode) {
  // Files owns recovery detection. A protected storage capability alone never
  // acknowledges a profile save or covers ordinary unsaved authoring controls.
  switch (recoveryCode) {
    case 'unsaved': return 'Profile: unsaved changes';
    case 'acknowledged': return 'Profile: save acknowledged';
    case 'busy': return 'Profile: operation running';
    case 'locked': return 'Profile: open in another tab';
    case 'incompatible': return 'Profile: incompatible';
    case 'uncertain': return 'Profile: save unconfirmed';
    case 'recovery': return 'Profile: review recovery';
    default: return storageBadge(state);
  }
}

function setText(node, value) {
  if (node.textContent !== value) node.textContent = value;
}

export function mountUXLab({win = window, doc = document, mounts}) {
  if (new URLSearchParams(win.location.search).get('web_ux') !== '1') return null;
  if (win.CyberSandUX?.schema === LAB_SCHEMA) return win.CyberSandUX;
  const identity = win.CyberSandBrowserIdentity;
  const canvas = doc.querySelector('canvas');
  if (!canvas || identity?.schema !== 'cybersand-web-browser-identity-v1') return null;
  const bootstrap = win.CyberSandUXBootstrap || {};
  const root = doc.createElement('aside');
  root.id = 'cybersand-ux-lab';
  root.setAttribute('aria-label', 'CyberSand browser laboratory');
  root.innerHTML = `
    <header id="cybersand-ux-bar">
      <div class="cybersand-ux-brand"><strong>CyberSand <span>Web</span></strong><span class="cybersand-ux-tag">UX LAB</span></div>
      <span id="cybersand-ux-profile" class="cybersand-ux-badge"></span>
      <button id="cybersand-ux-storage" class="cybersand-ux-badge" type="button" title="Open files and profile recovery"></button>
      <nav aria-label="Browser presentation">
        <button id="cybersand-ux-fullscreen" type="button">Fullscreen</button>
        <button id="cybersand-ux-focus" type="button">Focus canvas</button>
        <button id="cybersand-ux-open" type="button" aria-expanded="false" aria-controls="cybersand-ux-panel">Web tools</button>
      </nav>
    </header>
    <div id="cybersand-ux-backdrop" aria-hidden="true" hidden></div>
    <section id="cybersand-ux-panel" aria-labelledby="cybersand-ux-title" hidden>
      <div class="cybersand-ux-panel-heading">
      <div class="cybersand-ux-panel-title"><h1 id="cybersand-ux-title">Web tools</h1><button id="cybersand-ux-close" type="button">Close</button></div>
      <div id="cybersand-ux-tabs" role="tablist" aria-label="Web tools sections">
        <button id="cybersand-ux-tab-display" type="button" role="tab" aria-controls="cybersand-ux-pane-display" aria-selected="true">Display</button>
        <button id="cybersand-ux-tab-files" type="button" role="tab" aria-controls="cybersand-ux-pane-files" aria-selected="false" tabindex="-1">Files</button>
        <button id="cybersand-ux-tab-share" type="button" role="tab" aria-controls="cybersand-ux-pane-share" aria-selected="false" tabindex="-1">Share</button>
        <button id="cybersand-ux-tab-about" type="button" role="tab" aria-controls="cybersand-ux-pane-about" aria-selected="false" tabindex="-1">About</button>
      </div>
      </div>
      <div id="cybersand-ux-pane-display" role="tabpanel" aria-labelledby="cybersand-ux-tab-display">
        <section aria-label="Launch status"><h2 id="cybersand-ux-launch-heading"></h2><p id="cybersand-ux-launch-detail"></p></section>
        <div id="cybersand-ux-display-host"></div>
      </div>
      <div id="cybersand-ux-pane-files" role="tabpanel" aria-labelledby="cybersand-ux-tab-files" hidden><div id="cybersand-ux-files-host"></div></div>
      <div id="cybersand-ux-pane-share" role="tabpanel" aria-labelledby="cybersand-ux-tab-share" hidden><div id="cybersand-ux-share-host"></div></div>
      <div id="cybersand-ux-pane-about" role="tabpanel" aria-labelledby="cybersand-ux-tab-about" hidden>
      <p class="cybersand-ux-muted">Experimental presentation and file controls. CyberSand's full Workbench stays available.</p>
      <details id="cybersand-ux-capabilities"><summary>What the browser can do</summary>
        <dl>
          <dt>Files</dt><dd>Select files and request downloads. The browser decides where downloads are saved.</dd>
          <dt>Web versions</dt><dd>Compatibility works on more static hosts. Threaded needs additional hosting support. Keep the matching evaluator for a native checkpoint; the two versions use separate browser profiles.</dd>
          <dt>Local profiles</dt><dd>Available with supported storage on HTTPS or localhost. Compatibility and Threaded use separate profiles.</dd>
          <dt>Desktop tools</dt><dd>Subprocesses, unrestricted disk access and private model-service credentials require the desktop application.</dd>
          <dt>Long operations</dt><dd>Use the progress and cancellation controls in the active CyberSand tool. A running native step must finish before the browser can respond.</dd>
          <dt>Touch</dt><dd>A bounded laboratory experiment. Cloud emulation does not establish tablet support.</dd>
        </dl>
      </details>
      <details><summary>Experiment identity</summary><p id="cybersand-ux-source"></p><p class="cybersand-ux-muted">Draft/HOLD. Cloud browser results are separate from physical owner acceptance. Browser tools contains the full runtime declarations.</p></details>
      <p><button id="cybersand-ux-diagnostics" type="button">Open runtime diagnostics</button></p>
      </div>
    </section>
    <p id="cybersand-ux-notice" role="status" aria-live="polite"></p>`;
  const originalPosition = doc.createComment('CyberSand canvas position before browser UX');
  canvas.before(originalPosition);
  const viewport = doc.createElement('div');
  viewport.id = 'cybersand-ux-viewport';
  viewport.setAttribute('role', 'region');
  viewport.setAttribute('aria-label', 'CyberSand simulation viewport');
  originalPosition.after(root, viewport);
  viewport.appendChild(canvas);
  doc.documentElement.dataset.cybersandUx = '1';
  const find = selector => root.querySelector(selector);
  const panel = find('#cybersand-ux-panel');
  const open = find('#cybersand-ux-open');
  const bar = find('#cybersand-ux-bar');
  const backdrop = find('#cybersand-ux-backdrop');
  let browserTools = null, originalToolsHidden = false;
  const sections = ['display', 'files', 'share', 'about'];
  const listeners = [];
  const on = (target, name, fn, options) => {
    target.addEventListener(name, fn, options);
    listeners.push(() => target.removeEventListener(name, fn, options));
  };
  let rendered = 0, observations = 0, destroyed = false, lastSignature = '';
  let lastState = win.cybersand || null;
  let display, files, share;
  let activeSection = 'display', layoutMode = 'closed', lastGeometry = '';
  let viewportRect = null, pendingLayout = 0, barObserver = null;
  let startupTimer = 0, startupDelayed = false;
  const notify = text => setText(find('#cybersand-ux-notice'), text);
  const findBrowserTools = () => {
    if (browserTools?.isConnected) return browserTools;
    browserTools = doc.getElementById('cybersand-browser-tools');
    if (browserTools) {
      originalToolsHidden = browserTools.hidden;
      const control = find('#cybersand-ux-diagnostics');
      control.disabled = originalToolsHidden;
      setText(control, originalToolsHidden ? 'Runtime diagnostics unavailable' : 'Open runtime diagnostics');
      browserTools.hidden = !panel.hidden || originalToolsHidden;
    }
    return browserTools;
  };
  const setSection = (section, focus = false) => {
    if (!sections.includes(section)) return false;
    activeSection = section;
    for (const name of sections) {
      const selected = name === section;
      const tab = find('#cybersand-ux-tab-' + name);
      tab.setAttribute('aria-selected', String(selected));
      tab.tabIndex = selected ? 0 : -1;
      find('#cybersand-ux-pane-' + name).hidden = !selected;
    }
    root.dataset.section = section;
    if (focus) find('#cybersand-ux-tab-' + section).focus({preventScroll: true});
    return true;
  };
  const updateViewport = (reason = 'geometry') => {
    if (destroyed) return;
    findBrowserTools();
    const width = win.innerWidth, height = win.innerHeight;
    const top = Math.min(Math.max(0, Math.ceil(bar.getBoundingClientRect().bottom)), Math.max(0, height - 1));
    const mode = panel.hidden ? 'closed' : width >= 1664 && height >= 620 ? 'docked' : 'dialog';
    const right = mode === 'docked' ? 368 : 0;
    const signature = JSON.stringify([width, height, top, right, mode]);
    if (signature === lastGeometry) return;
    lastGeometry = signature;
    layoutMode = mode;
    root.dataset.layout = mode;
    viewport.style.top = top + 'px';
    viewport.style.right = right + 'px';
    panel.style.top = (top + 8) + 'px';
    panel.style.maxHeight = Math.max(1, height - top - 20) + 'px';
    backdrop.style.top = top + 'px';
    backdrop.hidden = mode !== 'dialog';
    viewport.inert = mode === 'dialog';
    if (browserTools) browserTools.hidden = panel.hidden ? originalToolsHidden : true;
    root.setAttribute('role', mode === 'dialog' ? 'dialog' : 'complementary');
    if (mode === 'dialog') {
      root.setAttribute('aria-modal', 'true');
      root.setAttribute('aria-labelledby', 'cybersand-ux-title');
    } else {
      root.removeAttribute('aria-modal');
      root.removeAttribute('aria-labelledby');
    }
    viewportRect = viewport.getBoundingClientRect().toJSON();
    win.dispatchEvent(new win.CustomEvent('cybersand-ux-viewport-change',
      {detail: {reason, rect: viewportRect}}));
    if (mode === 'dialog' && !root.contains(doc.activeElement))
      find('#cybersand-ux-close').focus({preventScroll: true});
  };
  const scheduleLayout = () => {
    if (!pendingLayout && !destroyed) pendingLayout = win.requestAnimationFrame(() => {
      pendingLayout = 0;
      updateViewport('window-geometry');
    });
  };
  const setOpen = (value, focus = false) => {
    panel.hidden = !value;
    open.setAttribute('aria-expanded', String(value));
    if (value) {
      canvas.blur();
      if (browserTools) browserTools.open = false;
    }
    updateViewport(value ? 'tools-open' : 'tools-close');
    if (focus) (value ? find('#cybersand-ux-close') : open).focus({preventScroll: true});
  };
  const focusCanvas = () => {
    setOpen(false);
    if (browserTools) browserTools.open = false;
    canvas.focus({preventScroll: true});
  };
  const focusable = () => [...root.querySelectorAll(
    'button:not([disabled]),select:not([disabled]),input:not([disabled]),textarea:not([disabled]),a[href],summary,[tabindex]:not([tabindex="-1"])')]
    .filter(node => node.tabIndex >= 0 && node.getClientRects().length && !node.closest('[hidden],[inert]'));
  for (const section of sections) on(find('#cybersand-ux-tab-' + section), 'click',
    () => setSection(section, true));
  on(find('#cybersand-ux-tabs'), 'keydown', event => {
    if (event.ctrlKey || event.metaKey || event.altKey || !['ArrowLeft', 'ArrowRight', 'Home', 'End'].includes(event.key)) return;
    if (event.target.getAttribute('role') !== 'tab') return;
    const current = sections.findIndex(name => find('#cybersand-ux-tab-' + name) === event.target);
    const index = event.key === 'Home' ? 0 : event.key === 'End' ? sections.length - 1
      : (current + (event.key === 'ArrowRight' ? 1 : -1) + sections.length) % sections.length;
    event.preventDefault();
    setSection(sections[index], true);
  });
  on(find('#cybersand-ux-storage'), 'click', () => {setSection('files'); setOpen(true, true);});
  on(backdrop, 'click', focusCanvas);
  on(win, 'resize', scheduleLayout);
  on(doc, 'fullscreenchange', scheduleLayout);
  if (win.ResizeObserver) {
    barObserver = new win.ResizeObserver(scheduleLayout);
    barObserver.observe(bar);
  }
  on(doc, 'focusin', event => {
    if (layoutMode === 'dialog' && !root.contains(event.target))
      find('#cybersand-ux-close').focus({preventScroll: true});
  });
  const observe = state => {
    if (destroyed) return;
    findBrowserTools();
    observations++;
    // Retain no observer history. No World, filenames or transcript is copied.
    lastState = state;
    const summary = launchSummary(identity, state, bootstrap, startupDelayed);
    if (summary.kind === 'ready' || summary.kind === 'refused') {
      if (startupTimer) win.clearTimeout(startupTimer);
      startupTimer = 0;
      startupDelayed = false;
      // Retire only this notice; a later download or refusal owns its own copy.
      if (find('#cybersand-ux-notice').textContent === STARTUP_NOTICE) notify('');
    }
    const badge = profileStorageBadge(state, files?.snapshot?.().recovery?.code);
    const signature = JSON.stringify([summary, badge]);
    if (signature === lastSignature) return;
    lastSignature = signature;
    rendered++;
    setText(find('#cybersand-ux-profile'), summary.profile);
    setText(find('#cybersand-ux-storage'), badge);
    setText(find('#cybersand-ux-launch-heading'), summary.heading);
    setText(find('#cybersand-ux-launch-detail'), summary.detail);
    root.dataset.launch = summary.kind;
    if (summary.kind === 'refused') { setSection('display'); setOpen(true); notify(summary.detail); }
  };
  const fullscreen = find('#cybersand-ux-fullscreen');
  const updateFullscreen = () => {
    const available = !!doc.documentElement.requestFullscreen && doc.fullscreenEnabled !== false;
    fullscreen.disabled = !doc.fullscreenElement && !available;
    setText(fullscreen, doc.fullscreenElement ? 'Exit fullscreen' : available ? 'Fullscreen' : 'Fullscreen unavailable');
  };
  on(fullscreen, 'click', async () => {
    canvas.blur();
    try {
      if (doc.fullscreenElement) await doc.exitFullscreen();
      else await doc.documentElement.requestFullscreen();
      notify('');
    } catch { notify('The browser refused fullscreen. Continue in this window or use its fullscreen control.'); }
    updateFullscreen();
  });
  on(doc, 'fullscreenchange', updateFullscreen);
  on(open, 'click', () => setOpen(panel.hidden, true));
  on(find('#cybersand-ux-close'), 'click', () => setOpen(false, true));
  on(find('#cybersand-ux-focus'), 'click', focusCanvas);
  on(root, 'cybersand-ux-open-tools', event => {
    setSection(event.detail?.section || 'files');
    setOpen(true);
  });
  on(root, 'cybersand-ux-focus-viewport', () => setOpen(false));
  const diagnostics = find('#cybersand-ux-diagnostics');
  diagnostics.disabled = !browserTools || originalToolsHidden;
  if (diagnostics.disabled) setText(diagnostics, 'Runtime diagnostics unavailable');
  on(diagnostics, 'click', () => {
    if (!browserTools) return;
    setOpen(false);
    browserTools.open = true;
    browserTools.querySelector('summary')?.focus({preventScroll: true});
  });
  on(root, 'cybersand-ux-download-requested', () =>
    notify('Download requested. Check your browser’s downloads for the completed file.'));
  on(root, 'cybersand-ux-settings-change', event => {
    if (event.detail?.view === 'focus' || event.detail?.view === 'exhibition') setOpen(false, true);
  });
  on(root, 'keydown', event => {
    // Capture only the dialog boundary so child controls may own their keys.
    if (event.key === 'Tab' && layoutMode === 'dialog' && !event.ctrlKey && !event.metaKey && !event.altKey) {
      const controls = focusable();
      const first = controls[0], last = controls.at(-1);
      if (controls.length && ((event.shiftKey && (doc.activeElement === first || !root.contains(doc.activeElement)))
          || (!event.shiftKey && doc.activeElement === last))) {
        event.preventDefault();
        (event.shiftKey ? last : first).focus({preventScroll: true});
      }
    }
  }, true);
  on(root, 'keydown', event => {
    // DOM input belongs to its control; browser shortcuts keep their defaults.
    event.stopPropagation();
    if (event.key === 'Escape' && !doc.fullscreenElement && !panel.hidden) {
      event.preventDefault(); focusCanvas();
    }
  });
  on(root, 'keyup', event => event.stopPropagation());
  setText(find('#cybersand-ux-source'), `Application ${identity.source_commit.slice(0, 12)} · ${identity.profile}${identity.source_dirty ? ' · local source changes' : ''}`);
  const api = Object.freeze({schema: LAB_SCHEMA, observe,
    snapshot: () => ({schema: LAB_SCHEMA, enabled: true,
      application_source: identity.source_commit, profile: identity.profile,
      launch: launchSummary(identity, lastState, bootstrap, startupDelayed).kind,
      startup_delayed: startupDelayed,
      panel_open: !panel.hidden, observations, semantic_renders: rendered,
      ui: {active_section: activeSection, layout_mode: layoutMode, viewport: viewportRect},
      display: display?.snapshot?.() || null, files: files?.snapshot?.() || null,
      sharing: share?.snapshot?.() || null,
      scope: 'Browser UX observations only; no physical, save durability or simulation acceptance claim.'}),
    destroy: () => {
      if (destroyed) return;
      destroyed = true;
      if (pendingLayout) win.cancelAnimationFrame(pendingLayout);
      if (startupTimer) win.clearTimeout(startupTimer);
      startupTimer = 0;
      startupDelayed = false;
      barObserver?.disconnect();
      share?.destroy?.(); files?.destroy?.(); display?.destroy?.();
      for (const remove of listeners) remove();
      viewport.inert = false;
      if (originalPosition.parentNode) originalPosition.replaceWith(canvas);
      viewport.remove();
      if (browserTools) browserTools.hidden = originalToolsHidden;
      root.remove(); delete doc.documentElement.dataset.cybersandUx;
      delete win.CyberSandUX;
    },
  });
  Object.defineProperty(win, 'CyberSandUX', {value: api, writable: false, configurable: true});
  updateViewport('mount');
  try {
    display = mounts.display({win, doc, canvas, viewport, host: find('#cybersand-ux-display-host')});
    files = mounts.files({win, doc, canvas, host: find('#cybersand-ux-files-host')});
    share = mounts.share({win, doc, host: find('#cybersand-ux-share-host'),
      getSettings: () => display.getSettings(), applySettings: value => display.applySettings(value)});
  } catch (error) {
    notify('A browser experiment could not load. Reload without web_ux=1 to use the ordinary application.');
    setOpen(true);
    root.dataset.experimentError = String(error?.name || 'Error');
  }
  observe(lastState);
  if (['loading', 'starting'].includes(root.dataset.launch)) {
    // One informational deadline, not a readiness poll or engine timeout.
    startupTimer = win.setTimeout(() => {
      startupTimer = 0;
      if (destroyed) return;
      startupDelayed = true;
      observe(lastState);
      if (startupDelayed && !find('#cybersand-ux-notice').textContent) notify(STARTUP_NOTICE);
    }, STARTUP_NOTICE_DELAY_MS);
  }
  updateFullscreen();
  on(win, 'pagehide', event => { if (!event.persisted) api.destroy(); });
  return api;
}

async function autoMount() {
  if (new URLSearchParams(window.location.search).get('web_ux') !== '1') return;
  const urls = window.CyberSandUXAssetURLs;
  if (!urls) return;
  try {
    const [display, files, share] = await Promise.all([import(urls.display), import(urls.files), import(urls.share)]);
    mountUXLab({mounts: {display: display.mountDisplayInputLab,
      files: files.mountFilesLab, share: share.mountOfflineShareLab}});
  } catch {
    const failure = document.createElement('p');
    failure.id = 'cybersand-ux-load-error'; failure.setAttribute('role', 'alert');
    failure.textContent = 'Web experiments could not load. Re-extract the complete evaluator, or remove web_ux=1 from the URL to use the ordinary application.';
    document.body.appendChild(failure);
  }
}
if (typeof window !== 'undefined' && typeof document !== 'undefined') {
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', autoMount, {once: true});
  else autoMount();
}
