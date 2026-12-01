// Opt-in presentation transport and offline capability experiment.
// No World/profile state is read, no service worker is installed, and no cache
// or browser storage is changed. The ordinary file validators keep authority.
const VIEWS = new Set(['standard', 'focus', 'exhibition']);
const SCALES = new Set(['fit', 'integer']);
const LINK_KEYS = ['web_ux', 'ux_link', 'ux_view', 'ux_scale'];
const MAX_LINK_LENGTH = 2048;

function checkedSettings(settings) {
  if (!settings || !VIEWS.has(settings.view) || !SCALES.has(settings.scale))
    throw new Error('Choose an available presentation mode and canvas scale first.');
  return {view: settings.view, scale: settings.scale};
}

export function parseViewLink(search) {
  // Unrelated application parameters retain their existing owner. Only our
  // four short keys are considered; ambiguous/partial versions apply nothing.
  if (typeof search !== 'string' || search.length > 8192)
    return {ok: false, settings: null, error: 'This presentation link is too long.'};
  const query = new URLSearchParams(search);
  if (!query.has('ux_link') && !query.has('ux_view') && !query.has('ux_scale'))
    return {ok: true, settings: null, error: null};
  if (LINK_KEYS.some(key => query.getAll(key).length !== 1) ||
      query.get('web_ux') !== '1' || query.get('ux_link') !== '1' ||
      !VIEWS.has(query.get('ux_view')) || !SCALES.has(query.get('ux_scale')))
    return {ok: false, settings: null,
      error: 'This presentation link has unknown or incomplete settings. Choose the view and scale here.'};
  return {ok: true, settings: {view: query.get('ux_view'), scale: query.get('ux_scale')}, error: null};
}

export function buildViewLink(href, settings) {
  const value = checkedSettings(settings);
  const url = new URL(href);
  if (!['https:', 'http:'].includes(url.protocol))
    throw new Error('Open CyberSand through its preview server or an HTTPS host before making a link.');
  // Rebuild from an empty query: profile names, file names, probes, credentials,
  // world parameters and the fragment are not presentation state.
  url.username = '';
  url.password = '';
  url.search = '';
  url.hash = '';
  url.searchParams.set('web_ux', '1');
  url.searchParams.set('ux_link', '1');
  url.searchParams.set('ux_view', value.view);
  url.searchParams.set('ux_scale', value.scale);
  const result = url.href;
  if (result.length > MAX_LINK_LENGTH)
    throw new Error('This address is too long for a presentation link. Download view settings instead.');
  return result;
}

export function presentationDocument(settings) {
  return {schema: 'cybersand-web-view-v1', ...checkedSettings(settings)};
}

export function localAddress(hostname) {
  return hostname === 'localhost' || hostname.endsWith('.localhost') ||
    /^127(?:\.\d{1,3}){3}$/.test(hostname) || hostname === '[::1]' || hostname === '::1';
}

export function offlineStatus(environment, profile = null) {
  if (environment.launchBlocked) return {status: 'launch-refused',
    heading: 'Launch refused: browser cache identity is unknown',
    detail: 'The launch check found an existing cache worker or could not check cache ownership. Open the intact evaluator on a clean local origin or ask the host for a version URL outside that worker’s scope. Export existing work before changing origins; profiles stay at their original origin.',
    install: 'Install is not offered. No cache worker or site data has been removed.'};
  if (environment.protocol === 'file:') return {status: 'file-unavailable',
    heading: 'Open the local preview launcher',
    detail: 'A downloaded HTML file alone cannot start this application. Extract the complete evaluator and use its bundled preview launcher.',
    install: 'Install is not offered. This experiment creates no offline browser cache.'};
  if (environment.controller === 'present') return {status: 'controller-unverified',
    heading: 'A browser cache worker controls this page',
    detail: 'This experiment cannot establish which application files that worker serves. Use the intact evaluator on a clean local origin, or ask the host for a fresh version URL outside that worker’s scope. Export work before changing origins; profiles belong to their original origin.',
    install: 'Install is refused here: runtime/cache identity has not been established. No worker or site data has been removed.'};
  if (environment.controller === 'unknown') return {status: 'controller-unknown',
    heading: 'Browser cache control could not be checked',
    detail: 'Use the complete evaluator with its bundled local preview. This panel cannot verify an offline copy or promise reload recovery.',
    install: 'Install is not offered while cache identity is unknown.'};
  if (profile === 'threaded' && (!environment.secure || !environment.isolated))
    return {status: 'threaded-unavailable', heading: 'Threaded hosting needs isolation',
      detail: 'Use the bundled preview launcher or configure HTTPS with cross-origin isolation headers. A compatibility evaluator is a separate supported choice.',
      install: 'Install cannot supply missing hosting headers in this experiment.'};
  if (localAddress(environment.hostname || '')) return {status: 'local-preview',
    heading: 'Local preview · keep its server running',
    detail: 'Use the bundled launcher to verify the complete evaluator before serving it. Its local files can be used without an Internet connection; the local server must stay open. This panel does not independently verify those files.',
    install: 'Install is not offered. Keep the evaluator ZIP with any native checkpoint that requires its runtime.'};
  return {status: environment.online === false ? 'offline-unavailable' : 'online-only',
    heading: environment.online === false ? 'No verified offline copy' : 'Online static page',
    detail: environment.online === false
      ? 'The browser reports no connection. Work already in memory may continue, but reload has no verified offline fallback. Download available work before leaving.'
      : 'This experiment installs no offline cache. Keep the complete evaluator for local use; a page that opened once is not a durable offline package.',
    install: 'Install is not offered until a complete, version-bound offline cache can be qualified.'};
}

function environment(win) {
  let controller = 'none';
  try { controller = win.navigator.serviceWorker?.controller ? 'present' : 'none'; }
  catch { controller = 'unknown'; }
  return {protocol: win.location.protocol, hostname: win.location.hostname,
    secure: !!win.isSecureContext, isolated: !!win.crossOriginIsolated,
    online: win.navigator.onLine, controller, launchBlocked: !!win.CyberSandUXBootstrap?.refusal};
}

export function mountOfflineShareLab({win = window, doc = document, host, getSettings, applySettings}) {
  if (!host || typeof getSettings !== 'function') throw new Error('Offline/share requires the presentation controls.');
  const section = doc.createElement('section');
  section.className = 'cybersand-ux-section cybersand-ux-offline-share';
  section.setAttribute('aria-labelledby', 'cybersand-ux-share-title');
  section.innerHTML = `
    <h3 id="cybersand-ux-share-title">Share a view</h3>
    <p>Links carry the browser view and scale only. Share an authored file separately to send a design.</p>
    <div class="cybersand-ux-actions">
      <button id="cybersand-ux-make-link" type="button">Prepare view link</button>
      <button id="cybersand-ux-view-download" type="button">Download view settings</button>
    </div>
    <div id="cybersand-ux-link-preview" hidden>
      <label for="cybersand-ux-share-link">Review this address before sharing</label>
      <input id="cybersand-ux-share-link" type="text" readonly spellcheck="false" autocomplete="off" aria-describedby="cybersand-ux-link-detail">
      <p id="cybersand-ux-link-detail"></p>
      <button id="cybersand-ux-copy-link" type="button">Copy view link</button>
    </div>
    <p id="cybersand-ux-share-status" role="status" aria-live="polite"></p>
    <details id="cybersand-ux-offline-details">
      <summary>Offline use and installation</summary>
      <p id="cybersand-ux-offline-heading"></p>
      <p id="cybersand-ux-offline-detail"></p>
      <p id="cybersand-ux-install-detail"></p>
    </details>`;
  host.appendChild(section);
  const find = selector => section.querySelector(selector);
  const status = text => { find('#cybersand-ux-share-status').textContent = text; };
  const listeners = [];
  const on = (target, event, callback) => {
    target?.addEventListener(event, callback);
    if (target) listeners.push(() => target.removeEventListener(event, callback));
  };
  const objectURLs = new Set();
  const timers = new Set();
  let destroyed = false;
  let lastOffline;
  let preparedSettings = null;
  const refresh = () => {
    if (destroyed) return;
    lastOffline = offlineStatus(environment(win), win.CyberSandBrowserIdentity?.profile);
    find('#cybersand-ux-offline-heading').textContent = lastOffline.heading;
    find('#cybersand-ux-offline-detail').textContent = lastOffline.detail;
    find('#cybersand-ux-install-detail').textContent = lastOffline.install;
    section.dataset.offlineStatus = lastOffline.status;
    // Cache-control uncertainty deserves an immediately visible explanation.
    if (['launch-refused', 'controller-unverified', 'controller-unknown'].includes(lastOffline.status))
      find('#cybersand-ux-offline-details').open = true;
  };
  on(find('#cybersand-ux-make-link'), 'click', () => {
    try {
      preparedSettings = checkedSettings(getSettings());
      const link = buildViewLink(win.location.href, preparedSettings);
      find('#cybersand-ux-share-link').value = link;
      find('#cybersand-ux-link-preview').hidden = false;
      const locality = localAddress(new URL(link).hostname)
        ? 'This local address opens only on the same computer with its preview server running. '
        : 'The recipient needs access to this host and version path. ';
      find('#cybersand-ux-link-detail').textContent = locality +
        'The host and path are included; review them for private information. Other query options, fragments, account credentials, profiles and world data are omitted.';
      const input = find('#cybersand-ux-share-link');
      input.focus(); input.select();
      status('View link prepared. Nothing has been sent.');
    } catch (error) { status(String(error.message || error)); }
  });
  on(find('#cybersand-ux-copy-link'), 'click', async () => {
    const input = find('#cybersand-ux-share-link');
    if (find('#cybersand-ux-link-preview').hidden || !input.value) return;
    // The explicit preview is the object being copied, even if another control
    // changed after preparation. Never silently replace it at the last moment.
    try {
      if (!win.navigator.clipboard?.writeText) throw new Error('Clipboard access is unavailable.');
      await win.navigator.clipboard.writeText(input.value);
      if (!destroyed) status('View link copied. It contains no design or checkpoint.');
    } catch {
      if (destroyed) return;
      input.focus(); input.select();
      status('Copy was not available. The prepared link is selected; use the browser’s Copy command.');
    }
  });
  on(find('#cybersand-ux-view-download'), 'click', () => {
    try {
      const value = presentationDocument(getSettings());
      const url = win.URL.createObjectURL(new win.Blob([JSON.stringify(value, null, 2) + '\n'], {type: 'application/json'}));
      objectURLs.add(url);
      const link = doc.createElement('a');
      link.href = url; link.download = 'cybersand-view.cyview.json';
      doc.body.appendChild(link); link.click(); link.remove();
      const timer = win.setTimeout(() => {
        win.URL.revokeObjectURL(url); objectURLs.delete(url); timers.delete(timer);
      }, 1000);
      timers.add(timer);
      status('View-settings download requested. Check browser downloads; this small file contains no World or checkpoint.');
    } catch (error) { status(`View settings could not be prepared: ${String(error.message || error)}`); }
  });
  const parsed = parseViewLink(win.location.search);
  if (!parsed.ok) status(parsed.error);
  else if (parsed.settings && typeof applySettings === 'function') {
    applySettings(parsed.settings);
    status('Presentation link applied. No design, save profile or touch mode was loaded.');
  }
  on(win, 'online', refresh);
  on(win, 'offline', refresh);
  try { on(win.navigator.serviceWorker, 'controllerchange', refresh); } catch { /* Reported as unknown above. */ }
  refresh();
  return {
    snapshot: () => ({schema: 'cybersand-web-offline-share-lab-v1',
      offline: {...lastOffline}, install_offered: false, service_worker_registered: false,
      shared_fields: ['view', 'scale'], prepared_settings: preparedSettings && {...preparedSettings}}),
    destroy: () => {
      destroyed = true;
      for (const remove of listeners) remove();
      for (const timer of timers) win.clearTimeout(timer);
      for (const url of objectURLs) win.URL.revokeObjectURL(url);
      timers.clear(); objectURLs.clear(); section.remove();
    },
  };
}
