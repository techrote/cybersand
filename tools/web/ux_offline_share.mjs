// Opt-in presentation transport and offline capability experiment.
// No World/profile state is read, no service worker is installed, and no cache
// or browser storage is changed. The ordinary file validators keep authority.
const VIEWS = new Set(['standard', 'focus', 'exhibition']);
const SCALES = new Set(['fit', 'integer', 'readable']);
const LINK_KEYS = ['web_ux', 'ux_link', 'ux_view', 'ux_scale'];
const MAX_LINK_LENGTH = 2048;
export const MAX_VIEW_DOCUMENT_BYTES = 4096;
const VIEW_DOCUMENT_SCHEMA = 'cybersand-web-view-v1';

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
  return {schema: VIEW_DOCUMENT_SCHEMA, ...checkedSettings(settings)};
}

export function parsePresentationDocument(text) {
  const refuse = (reason, error) => ({ok: false, settings: null, reason, error});
  if (typeof text !== 'string' || !text.length)
    return refuse('empty', 'Choose a view-settings file downloaded from CyberSand.');
  if (text.length > MAX_VIEW_DOCUMENT_BYTES || new TextEncoder().encode(text).byteLength > MAX_VIEW_DOCUMENT_BYTES)
    return refuse('too-large', 'View settings must fit in 4 KB. Use Files for designs and checkpoints.');
  // An optional UTF-8 BOM is text encoding, not a presentation setting.
  const source = text.charCodeAt(0) === 0xfeff ? text.slice(1) : text;
  let value;
  try { value = JSON.parse(source); }
  catch { return refuse('invalid-json', 'This is not valid view-settings JSON. Download the settings again.'); }
  if (!value || Array.isArray(value) || typeof value !== 'object' ||
      Object.keys(value).length !== 3 ||
      Object.keys(value).some(key => !['schema', 'view', 'scale'].includes(key)))
    return refuse('fields', 'A view-settings file must contain only schema, view and scale. Nothing was applied.');

  // JSON.parse alone silently accepts duplicate keys. This format is a flat
  // object of strings, so walk its already syntax-checked string pairs once.
  // Decode each key before comparing: "view" and "v\\u0069ew" are duplicates.
  let cursor = 0;
  const whitespace = () => { while (/[\t\n\r ]/.test(source[cursor] || '\0')) cursor++; };
  const string = () => {
    whitespace();
    if (source[cursor] !== '"') throw new Error('Expected a string');
    const start = cursor++;
    while (cursor < source.length) {
      if (source[cursor] === '\\') { cursor += 2; continue; }
      if (source[cursor++] === '"') return JSON.parse(source.slice(start, cursor));
    }
    throw new Error('Unterminated string');
  };
  const keys = new Set();
  try {
    whitespace();
    if (source[cursor++] !== '{') throw new Error('Expected an object');
    while (true) {
      const key = string();
      if (keys.has(key))
        return refuse('duplicate-field', 'The view-settings file repeats a field. Remove the duplicate or download it again.');
      keys.add(key);
      whitespace();
      if (source[cursor++] !== ':') throw new Error('Expected a field value');
      string();
      whitespace();
      const separator = source[cursor++];
      if (separator === '}') break;
      if (separator !== ',') throw new Error('Expected the next field');
    }
    whitespace();
    if (cursor !== source.length) throw new Error('Unexpected trailing content');
  } catch {
    return refuse('fields', 'View settings must be one small document with text fields for schema, view and scale.');
  }
  if (value.schema !== VIEW_DOCUMENT_SCHEMA)
    return refuse('schema', 'This is a different or newer settings format. Open it with its matching CyberSand version.');
  if (!VIEWS.has(value.view) || !SCALES.has(value.scale))
    return refuse('settings', 'This file requests an unavailable view or scale. Choose supported display settings here.');
  return {ok: true, settings: {view: value.view, scale: value.scale}, reason: null, error: null};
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
    <h3 id="cybersand-ux-share-title">Share or load a view</h3>
    <p>View links and settings files carry the browser view and scale only. Share an authored file separately to send a design.</p>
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
    <div class="cybersand-ux-actions">
      <button id="cybersand-ux-view-load" type="button">Load view settings</button>
      <button id="cybersand-ux-view-cancel" type="button" hidden>Cancel view import</button>
      <input id="cybersand-ux-view-file" type="file" accept=".cyview.json,application/json" hidden>
    </div>
    <p id="cybersand-ux-view-import-status" role="status" aria-live="polite"></p>
    <div id="cybersand-ux-view-preview" hidden>
      <p id="cybersand-ux-view-values"></p>
      <p>Apply these presentation settings to this tab. Your design, save profile and touch mode stay as they are.</p>
      <button id="cybersand-ux-view-apply" type="button">Apply view settings</button>
    </div>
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
  let importGeneration = 0;
  let importReader = null;
  let importState = {status: 'idle', settings: null, bytes: 0, reason: null};
  let linkApplication = 'none';
  const importStatus = (state, message) => {
    if (destroyed) return;
    importState = state;
    find('#cybersand-ux-view-import-status').textContent = message;
    const preview = ['ready', 'apply-refused'].includes(state.status) && state.settings;
    find('#cybersand-ux-view-preview').hidden = !preview;
    find('#cybersand-ux-view-cancel').hidden = !['choosing', 'reading', 'ready', 'apply-refused'].includes(state.status);
    if (preview) {
      const views = {standard: 'Workbench', focus: 'Simulation focus', exhibition: 'Exhibition'};
      const scales = {fit: 'Fit to viewport', integer: 'Integer pixels', readable: 'Readable size with scrolling'};
      find('#cybersand-ux-view-values').textContent = `${views[state.settings.view]} · ${scales[state.settings.scale]}`;
    }
  };
  const detachReader = reader => {
    if (reader) reader.onload = reader.onerror = reader.onabort = null;
  };
  const invalidateImport = () => {
    importGeneration++;
    const reader = importReader;
    importReader = null;
    detachReader(reader);
    if (reader?.readyState === 1) reader.abort();
    find('#cybersand-ux-view-file').value = '';
  };
  const applyPresentation = settings => {
    if (typeof applySettings !== 'function')
      return {ok: false, error: 'The display controls are unavailable. Open this file in the complete browser shell.'};
    try {
      const result = applySettings({...settings});
      if (result === false || result?.ok === false)
        return {ok: false, error: typeof result?.error === 'string' ? result.error : 'The display controls refused these settings.'};
      const actual = checkedSettings(getSettings());
      if (actual.view !== settings.view || actual.scale !== settings.scale)
        return {ok: false, error: 'The display controls did not apply both settings. Use those controls or choose another view file.'};
      return {ok: true};
    } catch {
      return {ok: false, error: 'These view settings could not be applied. Use the display controls or choose another view file.'};
    }
  };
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
  const canReadSettings = typeof win.FileReader === 'function' &&
    typeof win.TextDecoder === 'function' && typeof win.TextEncoder === 'function' && typeof applySettings === 'function';
  find('#cybersand-ux-view-load').disabled = !canReadSettings;
  find('#cybersand-ux-view-file').disabled = !canReadSettings;
  if (!canReadSettings)
    importStatus({status: 'unavailable', settings: null, bytes: 0, reason: 'capability'},
      'View-settings import needs browser file reading and the display controls. View links and downloads remain available.');
  on(find('#cybersand-ux-view-load'), 'click', () => {
    if (!canReadSettings || destroyed) return;
    invalidateImport();
    importStatus({status: 'choosing', settings: null, bytes: 0, reason: null},
      'Choose one CyberSand view-settings JSON file, up to 4 KB.');
    find('#cybersand-ux-view-file').click();
  });
  const cancelImport = () => {
    invalidateImport();
    importStatus({status: 'cancelled', settings: null, bytes: 0, reason: null},
      'View import cancelled. No settings were applied.');
  };
  on(find('#cybersand-ux-view-cancel'), 'click', cancelImport);
  on(find('#cybersand-ux-view-file'), 'cancel', cancelImport);
  on(find('#cybersand-ux-view-file'), 'change', () => {
    if (!canReadSettings || destroyed) return;
    const files = [...(find('#cybersand-ux-view-file').files || [])];
    invalidateImport();
    if (files.length !== 1) {
      importStatus({status: 'invalid', settings: null, bytes: 0, reason: 'file-count'},
        'Choose exactly one view-settings file. Nothing was applied.');
      return;
    }
    const file = files[0];
    if (!Number.isSafeInteger(file.size) || file.size < 1 || file.size > MAX_VIEW_DOCUMENT_BYTES) {
      importStatus({status: 'invalid', settings: null, bytes: 0, reason: 'size'},
        'View settings must be a nonempty file up to 4 KB. Use Files for designs and checkpoints.');
      return;
    }
    const generation = importGeneration;
    const active = () => !destroyed && generation === importGeneration;
    const reader = new win.FileReader();
    importReader = reader;
    importStatus({status: 'reading', settings: null, bytes: file.size, reason: null}, 'Reading view settings…');
    const failRead = () => {
      if (!active()) return;
      detachReader(reader); importReader = null;
      importStatus({status: 'invalid', settings: null, bytes: file.size, reason: 'read'},
        'The view-settings file could not be read. Choose it again or download another copy.');
    };
    reader.onerror = failRead;
    reader.onabort = failRead;
    reader.onload = () => {
      if (!active()) return;
      detachReader(reader); importReader = null;
      let text;
      try {
        if (!(reader.result instanceof win.ArrayBuffer) || reader.result.byteLength !== file.size)
          throw new Error('Incomplete file');
        text = new win.TextDecoder('utf-8', {fatal: true}).decode(reader.result);
      } catch {
        importStatus({status: 'invalid', settings: null, bytes: file.size, reason: 'utf8'},
          'This file is not readable UTF-8 view settings. Download the settings again.');
        return;
      }
      const parsed = parsePresentationDocument(text);
      if (!parsed.ok) {
        importStatus({status: 'invalid', settings: null, bytes: file.size, reason: parsed.reason}, parsed.error);
        return;
      }
      importStatus({status: 'ready', settings: {...parsed.settings}, bytes: file.size, reason: null},
        'View settings are ready to review. Nothing has been applied.');
    };
    try { reader.readAsArrayBuffer(file); }
    catch { failRead(); }
  });
  on(find('#cybersand-ux-view-apply'), 'click', () => {
    if (destroyed || !['ready', 'apply-refused'].includes(importState.status) || !importState.settings) return;
    const applied = applyPresentation(importState.settings);
    if (!applied.ok) {
      importStatus({...importState, status: 'apply-refused', reason: 'capability'}, applied.error);
      return;
    }
    importStatus({...importState, status: 'applied', reason: null},
      'View settings applied to this tab. No design or save profile was loaded.');
  });
  const parsed = parseViewLink(win.location.search);
  if (!parsed.ok) status(parsed.error);
  else if (parsed.settings) {
    const applied = applyPresentation(parsed.settings);
    linkApplication = applied.ok ? 'applied' : 'refused';
    status(applied.ok ? 'Presentation link applied. No design, save profile or touch mode was loaded.' : applied.error);
  }
  on(win, 'online', refresh);
  on(win, 'offline', refresh);
  try { on(win.navigator.serviceWorker, 'controllerchange', refresh); } catch { /* Reported as unknown above. */ }
  refresh();
  return {
    snapshot: () => ({schema: 'cybersand-web-offline-share-lab-v1',
      offline: {...lastOffline}, install_offered: false, service_worker_registered: false,
      shared_fields: ['view', 'scale'], prepared_settings: preparedSettings && {...preparedSettings},
      link_application: linkApplication,
      document_import: {...importState, settings: importState.settings && {...importState.settings}}}),
    destroy: () => {
      destroyed = true;
      invalidateImport();
      importState = {status: 'destroyed', settings: null, bytes: 0, reason: null};
      for (const remove of listeners) remove();
      for (const timer of timers) win.clearTimeout(timer);
      for (const url of objectURLs) win.URL.revokeObjectURL(url);
      timers.clear(); objectURLs.clear(); section.remove();
    },
  };
}
