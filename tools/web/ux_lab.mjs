// WEB-UX-EXPERIMENTS-001: opt-in browser presentation, never a simulation owner.
export const LAB_SCHEMA = 'cybersand-web-ux-lab-v1';

export function launchSummary(identity, state, bootstrap = {}) {
  const profile = identity?.profile === 'threaded' ? 'Threaded' : 'Compatibility';
  if (bootstrap.refusal) return {kind: 'refused', profile, heading: 'This version could not start',
    detail: bootstrap.refusal};
  if (!state) return {kind: 'loading', profile, heading: 'Loading CyberSand',
    detail: 'The application shows its loading progress below. Your browser profile has not acknowledged a save.'};
  if (state.capabilities?.native_available === false) return {kind: 'refused', profile,
    heading: 'The simulation is unavailable',
    detail: 'Re-extract the complete matching evaluator and use its launcher. Open Browser tools for runtime details.'};
  const ready = state.capabilities?.native_available === true;
  return {kind: ready ? 'ready' : 'starting', profile,
    heading: ready ? 'CyberSand is ready' : 'Starting the simulation',
    detail: ready
      ? 'Choose a specimen or Shared Workbench. Click the simulation for keyboard control. P pauses; F2 returns to the launcher.'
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
      <span id="cybersand-ux-storage" class="cybersand-ux-badge"></span>
      <nav aria-label="Browser presentation">
        <button id="cybersand-ux-fullscreen" type="button">Fullscreen</button>
        <button id="cybersand-ux-focus" type="button">Focus canvas</button>
        <button id="cybersand-ux-open" type="button" aria-expanded="false" aria-controls="cybersand-ux-panel">Web tools</button>
      </nav>
    </header>
    <section id="cybersand-ux-panel" aria-label="Web experience experiments" hidden>
      <div class="cybersand-ux-panel-title"><h1>Browser laboratory</h1><button id="cybersand-ux-close" type="button">Close</button></div>
      <p class="cybersand-ux-muted">Experimental presentation and file controls. CyberSand's full Workbench stays available.</p>
      <section aria-label="Launch status"><h2 id="cybersand-ux-launch-heading"></h2><p id="cybersand-ux-launch-detail"></p></section>
      <div id="cybersand-ux-display-host"></div>
      <div id="cybersand-ux-files-host"></div>
      <div id="cybersand-ux-share-host"></div>
      <details id="cybersand-ux-capabilities"><summary>What the browser can do</summary>
        <dl>
          <dt>Files</dt><dd>Select files and request downloads. The browser decides where downloads are saved.</dd>
          <dt>Local profiles</dt><dd>Available with supported storage on HTTPS or localhost. Compatibility and Threaded use separate profiles.</dd>
          <dt>Desktop tools</dt><dd>Subprocesses, unrestricted disk access and private model-service credentials require the desktop application.</dd>
          <dt>Long operations</dt><dd>Use the progress and cancellation controls in the active CyberSand tool. A running native step must finish before the browser can respond.</dd>
          <dt>Touch</dt><dd>A bounded laboratory experiment. Cloud emulation does not establish tablet support.</dd>
        </dl>
      </details>
      <details><summary>Experiment identity</summary><p id="cybersand-ux-source"></p><p class="cybersand-ux-muted">Draft/HOLD. Cloud browser results are separate from physical owner acceptance. Browser tools contains the full runtime declarations.</p></details>
    </section>
    <p id="cybersand-ux-notice" role="status" aria-live="polite"></p>`;
  doc.body.appendChild(root);
  doc.documentElement.dataset.cybersandUx = '1';
  const find = selector => root.querySelector(selector);
  const panel = find('#cybersand-ux-panel');
  const open = find('#cybersand-ux-open');
  const listeners = [];
  const on = (target, name, fn, options) => {
    target.addEventListener(name, fn, options);
    listeners.push(() => target.removeEventListener(name, fn, options));
  };
  let rendered = 0, observations = 0, destroyed = false, lastSignature = '';
  let lastState = win.cybersand || null;
  let display, files, share;
  const notify = text => setText(find('#cybersand-ux-notice'), text);
  const setOpen = (value, focus = false) => {
    panel.hidden = !value;
    open.setAttribute('aria-expanded', String(value));
    if (value) canvas.blur();
    if (focus) (value ? find('#cybersand-ux-close') : open).focus({preventScroll: true});
  };
  const focusCanvas = () => {
    setOpen(false);
    const browserTools = doc.getElementById('cybersand-browser-tools');
    if (browserTools) browserTools.open = false;
    canvas.focus({preventScroll: true});
  };
  const observe = state => {
    if (destroyed) return;
    observations++;
    // Retain no observer history. No World, filenames or transcript is copied.
    lastState = state;
    const summary = launchSummary(identity, state, bootstrap);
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
    if (summary.kind === 'refused') { setOpen(true); notify(summary.detail); }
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
  on(root, 'cybersand-ux-open-tools', () => setOpen(true));
  on(root, 'cybersand-ux-download-requested', () =>
    notify('Download requested. Check your browser’s downloads for the completed file.'));
  on(root, 'cybersand-ux-settings-change', event => {
    if (event.detail?.view === 'focus' || event.detail?.view === 'exhibition') setOpen(false, true);
  });
  on(root, 'keydown', event => {
    // DOM input belongs to its control; preventDefault only for local Escape.
    // Ctrl/Cmd+L/R/T/W and all other browser defaults are never cancelled.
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
      launch: launchSummary(identity, lastState, bootstrap).kind,
      panel_open: !panel.hidden, observations, semantic_renders: rendered,
      display: display?.snapshot?.() || null, files: files?.snapshot?.() || null,
      sharing: share?.snapshot?.() || null,
      scope: 'Browser UX observations only; no physical, save durability or simulation acceptance claim.'}),
    destroy: () => {
      if (destroyed) return;
      destroyed = true;
      share?.destroy?.(); files?.destroy?.(); display?.destroy?.();
      for (const remove of listeners) remove();
      root.remove(); delete doc.documentElement.dataset.cybersandUx;
      delete win.CyberSandUX;
    },
  });
  Object.defineProperty(win, 'CyberSandUX', {value: api, writable: false, configurable: true});
  try {
    display = mounts.display({win, doc, canvas, host: find('#cybersand-ux-display-host')});
    files = mounts.files({win, doc, canvas, host: find('#cybersand-ux-files-host')});
    share = mounts.share({win, doc, host: find('#cybersand-ux-share-host'),
      getSettings: () => display.getSettings(), applySettings: value => display.applySettings(value)});
  } catch (error) {
    notify('A browser experiment could not load. Reload without web_ux=1 to use the ordinary application.');
    setOpen(true);
    root.dataset.experimentError = String(error?.name || 'Error');
  }
  observe(lastState);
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
