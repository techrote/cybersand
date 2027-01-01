// Browser presentation and transport only. The native World and Godot viewport
// remain owned by the application. Exported helpers also support focused tests.
const FILTER_KEY = 'cybersand.browser.pixel-filter.v1';
const FILTERS = new Set(['crisp', 'smooth']);

export function pixelFilter(search, stored) {
  const requested = new URLSearchParams(search).get('pixel_filter');
  return FILTERS.has(requested) ? requested : FILTERS.has(stored) ? stored : 'crisp';
}

export function profileSummary(state) {
  const profile = state?.persistent_areas;
  if (!profile || (!profile.session_id && !profile.ready && !profile.busy)) {
    return {status: 'session', heading: 'No persistent profile open',
      detail: 'Download an authored start to keep your design. An authored start is separate from an evolved native checkpoint.'};
  }
  const generation = Number.isSafeInteger(profile.durable_generation) && profile.durable_generation >= 0
    ? profile.durable_generation : null;
  const saved = generation === null ? '' : `Last acknowledged generation: ${generation}. `;
  if (profile.publication_uncertain || profile.resident_storage_recovery_required) {
    return {status: 'uncertain', heading: 'Save acknowledgement uncertain', durable_generation: generation,
      detail: saved + 'Keep this session open and use the Persistent areas recovery controls before reloading.'};
  }
  if (profile.quarantined || profile.owner_cleanup_required) {
    return {status: 'refused', heading: 'Persistent profile needs recovery', durable_generation: generation,
      detail: saved + 'Read the refusal in Persistent areas. The last acknowledged checkpoint and current unsaved state are distinct.'};
  }
  if (profile.busy) {
    return {status: 'busy', heading: 'Persistent operation in progress', durable_generation: generation,
      detail: saved + 'Wait for the application acknowledgement before closing or reloading.'};
  }
  const dirty = profile.resident_clock_dirty || Object.values(profile.areas || {}).some(area => area?.dirty);
  if (dirty) {
    return {status: 'dirty', heading: 'Unsaved persistent changes', durable_generation: generation,
      detail: saved + 'Use Save & download checkpoint in Persistent areas for an acknowledged save and portable backup.'};
  }
  if (profile.ready && generation !== null) {
    return {status: 'acknowledged', heading: `Acknowledged profile generation ${generation}`,
      durable_generation: generation,
      detail: 'The latest application observation reports no unsaved changes. Browser eviction protection is separate; keep a checkpoint download.'};
  }
  return {status: 'unavailable', heading: 'Persistent profile is not ready', durable_generation: generation,
    detail: saved + 'Use the application status and recovery controls; this panel cannot acknowledge a save.'};
}

export function storageSummary(capabilities, isolated = false) {
  if (isolated) return {status: 'isolated', can_request: false,
    heading: 'Isolated session — persistent profiles disabled',
    detail: 'This Goblin entry uses transient memory. Download its results before closing.'};
  if (!capabilities) return {status: 'starting', can_request: false,
    heading: 'Waiting for browser storage capabilities',
    detail: 'No save or storage acknowledgement is implied by startup.'};
  if (!capabilities.secure_context || !capabilities.indexed_db || !capabilities.web_locks) {
    return {status: 'unavailable', can_request: false,
      heading: 'Persistent profiles unavailable in this context',
      detail: 'They require HTTPS or localhost, IndexedDB and Web Locks. Authored-file downloads remain separate.'};
  }
  if (capabilities.storage?.error || capabilities.storage?.available === false) {
    return {status: 'unavailable', can_request: false,
      heading: 'Browser storage could not be queried',
      detail: 'Storage access may be blocked. Keep downloaded backups and read any application refusal.'};
  }
  if (capabilities.storage?.persisted) return {status: 'protected', can_request: false,
    heading: 'Eviction protection granted',
    detail: 'This does not save a World or prevent manual site-data removal. Application transaction acknowledgement still determines whether a profile is saved.'};
  return {status: 'evictable', can_request: true, heading: 'Browser data may be evicted',
    detail: 'You can ask the browser for eviction protection. The browser decides; portable downloads remain your backup.'};
}

export function displaySummary(canvasWidth, canvasHeight, cssWidth, cssHeight, dpr = 1) {
  const ratioX = canvasWidth > 0 && cssWidth > 0 ? cssWidth * dpr / canvasWidth : null;
  const ratioY = canvasHeight > 0 && cssHeight > 0 ? cssHeight * dpr / canvasHeight : null;
  const integer = ratioX !== null && ratioY !== null && ratioX >= 1 && ratioY >= 1 &&
    Math.abs(ratioX - Math.round(ratioX)) < .01 && Math.abs(ratioY - Math.round(ratioY)) < .01;
  return {canvas_pixels: [canvasWidth, canvasHeight], css_pixels: [cssWidth, cssHeight],
    device_pixel_ratio: dpr, device_pixels_per_canvas_pixel: [ratioX, ratioY],
    integer_device_scale: integer,
    scope: 'Browser scaling of the final canvas; native world-cell zoom and Godot UI scaling are separate.'};
}

export function browserDetails(identity, state, environment) {
  // Whitelist a small report. Do not copy the full observer: private file names,
  // profile paths, imported designs, transcripts and session IDs stay in the app.
  const number = value => Number.isFinite(value) ? value : null;
  const profile = profileSummary(state);
  return {schema: 'cybersand-web-browser-details-v1', collected_at: environment.collected_at,
    identity: {schema: identity.schema, profile: identity.profile,
      source_commit: identity.source_commit, source_tree: identity.source_tree,
      source_dirty: identity.source_dirty, source_identity_kind: identity.source_identity_kind,
      application_inputs_sha256: identity.application_inputs_sha256,
      native_sha256: identity.native_sha256, godot: identity.godot},
    browser: {user_agent: environment.user_agent, origin: environment.origin,
      secure_context: !!environment.secure_context, cross_origin_isolated: !!environment.cross_origin_isolated,
      reported_logical_threads: number(environment.reported_logical_threads),
      fullscreen: !!environment.fullscreen, pixel_filter: environment.pixel_filter,
      visibility: environment.visibility, isolated_session: !!environment.isolated_session},
    display: environment.display,
    runtime: runtimeSummary(state, environment.startup),
    storage: {status: storageSummary(state?.capabilities, environment.isolated_session).status,
      persistent_profile_status: profile.status,
      acknowledged_generation: profile.durable_generation ?? null,
      usage_bytes: number(state?.capabilities?.storage?.usage),
      quota_bytes: number(state?.capabilities?.storage?.quota)},
    last_application_observation: state ? {
      uptime_ms: number(state.uptime_ms), process_callbacks: number(state.process_frames),
      reported_fps: number(state.fps),
      extent: Array.isArray(state.extent) && state.extent.length === 2 ? state.extent.map(number) : null,
      paused: typeof state.main_paused === 'boolean' ? state.main_paused : null,
    } : null,
    observation_scope: 'Browser/display context and the latest application observation, which may lag while busy. This is not an Engine Lab timing capture, native checkpoint or proof of owner performance.'};
}

export function runtimeSummary(state, startup) {
  const number = n => Number.isSafeInteger(n) && n >= 0 ? n : null;
  const queue = startup?.frame_queue;
  return { native_workers:number(state?.native?.native_workers),
    wasm_capacity_bytes:number(startup?.wasm_linear_capacity_bytes),
    running_pthreads:number(startup?.pthread_metadata?.running),
    idle_pthreads:number(startup?.pthread_metadata?.unused),
    gpu_queue:['stock','bounded'].includes(queue?.mode) ? queue.mode : null,
    deferred_frames:number(queue?.deferred), submitted_frames:number(queue?.submitted),
    userfs:['pending','exclusive','transient'].includes(startup?.userfs) ? startup.userfs : null };
}

function element(parent, selector) { return parent.querySelector(selector); }

export function installBrowserPanel(win = window, doc = document) {
  if (doc.getElementById('cybersand-browser-tools')) return;
  const canvas = doc.querySelector('canvas');
  const identity = win.CyberSandBrowserIdentity;
  if (!canvas || identity?.schema !== 'cybersand-web-browser-identity-v1') return;
  const isolated = win.CyberSandGoblinBootstrap?.isolated_memfs === true;
  let stored = null;
  try { stored = win.localStorage.getItem(FILTER_KEY); } catch { /* Optional presentation preference only. */ }
  let filter = pixelFilter(win.location.search, stored);
  const controls = doc.createElement('details');
  controls.id = 'cybersand-browser-tools';
  controls.innerHTML = `
    <summary aria-controls="cybersand-browser-panel">Browser tools</summary>
    <section id="cybersand-browser-panel" aria-label="CyberSand browser tools">
      <h2>CyberSand in your browser</h2>
      <p id="cybersand-browser-profile" class="cybersand-browser-muted"></p>
      <div class="cybersand-browser-actions">
        <button id="cybersand-browser-fullscreen" type="button">Enter fullscreen</button>
        <button id="cybersand-browser-resume" type="button">Return focus</button>
      </div>
      <label for="cybersand-browser-filter">Canvas interpolation</label>
      <select id="cybersand-browser-filter">
        <option value="crisp">Crisp pixels</option>
        <option value="smooth">Browser filtering</option>
      </select>
      <p id="cybersand-browser-display" class="cybersand-browser-muted"></p>
      <p id="cybersand-browser-runtime" class="cybersand-browser-muted"></p>
      <h3>Local saves</h3>
      <p id="cybersand-browser-save-heading"></p>
      <p id="cybersand-browser-save-detail" class="cybersand-browser-muted"></p>
      <p id="cybersand-browser-storage-heading"></p>
      <p id="cybersand-browser-storage-detail" class="cybersand-browser-muted"></p>
      <button id="cybersand-browser-protect" type="button" disabled>Ask for eviction protection</button>
      <p id="cybersand-browser-origin" class="cybersand-browser-muted"></p>
      <h3>Application capabilities</h3>
      <p id="cybersand-browser-capabilities" class="cybersand-browser-muted"></p>
      <h3>Files and controls</h3>
      <p>Use the Workbench download/import controls for authored starts. Persistent areas has Save &amp; download checkpoint; restore it from the launcher using the matching evaluator.</p>
      <p>F2 returns to the launcher. Click the canvas to restore keyboard focus. Escape leaves fullscreen through the browser.</p>
      <p>For a fresh session, use F2 and complete the application’s save or exit confirmation, then open the feature again. Complete that exit flow before reloading the browser; a storage-sync request alone is not a saved checkpoint.</p>
      <p class="cybersand-browser-muted">Desktop mouse and keyboard are the target. Touch can activate browser controls; painting and the full tablet workflow remain unqualified.</p>
      <div class="cybersand-browser-actions">
        <button id="cybersand-browser-download" type="button">Download browser details</button>
      </div>
      <details><summary>Runtime identity and hosting</summary>
        <p id="cybersand-browser-source"></p>
        <p id="cybersand-browser-native"></p>
        <p id="cybersand-browser-hosting" class="cybersand-browser-muted"></p>
        <p class="cybersand-browser-muted">No offline cache or service worker is installed. Keep each evaluator intact so its WASM, PCK and identity stay together. Compatibility and threaded profiles use separate native identities.</p>
      </details>
      <p id="cybersand-browser-message" role="status" aria-live="polite"></p>
    </section>`;
  doc.body.appendChild(controls);
  const panel = element(controls, '#cybersand-browser-panel');
  const message = text => { element(panel, '#cybersand-browser-message').textContent = text; };
  element(panel, '#cybersand-browser-profile').textContent =
    `${identity.profile === 'compat' ? 'Compatibility · one native cellular worker' : 'Threaded · native pool profile'}${isolated ? ' · isolated Goblin' : ''}`;
  element(panel, '#cybersand-browser-origin').textContent = `Storage origin: ${win.location.origin}. Use the same browser, hostname and port to reopen it.`;
  const source = element(panel, '#cybersand-browser-source');
  source.append('Application: ');
  const sourceCode = doc.createElement('code');
  sourceCode.textContent = identity.source_commit + (identity.source_dirty === true ? ' + local changes'
    : identity.source_dirty === null ? ' (checkout status unavailable)' : '');
  source.appendChild(sourceCode);
  const native = element(panel, '#cybersand-browser-native');
  native.append('Native WASM SHA-256: ');
  const nativeCode = doc.createElement('code');
  nativeCode.textContent = identity.native_sha256;
  native.appendChild(nativeCode);
  element(panel, '#cybersand-browser-hosting').textContent = identity.profile === 'threaded'
    ? (win.isSecureContext && win.crossOriginIsolated
      ? 'Threaded context: secure and cross-origin isolated.'
      : 'Threaded mode needs HTTPS or localhost plus cross-origin isolation. Use the bundled preview server or the compatibility evaluator.')
    : 'Compatibility does not require cross-origin isolation. Persistent profiles still require HTTPS or localhost and supported browser storage.';

  // No viewport dimensions or pointer coordinates change here. In a 1:1
  // presentation these choices look identical; only resampling is affected.
  const applyFilter = () => {
    canvas.style.imageRendering = filter === 'crisp' ? 'pixelated' : 'auto';
    element(panel, '#cybersand-browser-filter').value = filter;
  };
  applyFilter();
  element(panel, '#cybersand-browser-filter').addEventListener('change', event => {
    filter = FILTERS.has(event.target.value) ? event.target.value : 'crisp';
    applyFilter();
    try { win.localStorage.setItem(FILTER_KEY, filter); } catch { /* Saving a display preference is optional. */ }
    update();
  });

  const getCapabilities = () => {
    try {
      const encoded = win.CyberSandPlatform?.capabilities?.();
      if (typeof encoded === 'string') return {...(win.cybersand?.capabilities || {}), ...JSON.parse(encoded)};
    } catch { /* The startup snapshot below can still explain unavailable storage. */ }
    return win.cybersand?.capabilities ?? null;
  };
  const observedState = () => ({...(win.cybersand || {}), capabilities: getCapabilities()});
  const display = () => {
    const rect = canvas.getBoundingClientRect();
    return displaySummary(canvas.width, canvas.height, rect.width, rect.height, win.devicePixelRatio || 1);
  };
  const details = () => browserDetails(identity, observedState(), {
    collected_at: new Date().toISOString(), user_agent: win.navigator.userAgent,
    origin: win.location.origin, secure_context: win.isSecureContext,
    cross_origin_isolated: win.crossOriginIsolated,
    reported_logical_threads: win.navigator.hardwareConcurrency,
    fullscreen: !!doc.fullscreenElement, pixel_filter: filter,
    visibility: doc.visibilityState, isolated_session: isolated, display: display(),
    startup: win.CyberSandStartup?.snapshot(),
  });
  let protectionBusy = false;
  function update() {
    const state = observedState();
    const live = runtimeSummary(state, win.CyberSandStartup?.snapshot());
    const metrics = [];
    if (live.native_workers !== null) metrics.push(live.native_workers + ' native worker capacity');
    if (live.running_pthreads !== null) metrics.push(live.running_pthreads + ' active pthreads');
    if (live.wasm_capacity_bytes !== null)
      metrics.push(Math.ceil(live.wasm_capacity_bytes/1048576) + ' MiB WASM capacity');
    if (live.gpu_queue) metrics.push(live.gpu_queue === 'bounded' ? 'GPU queue ≤ 2 frames' : 'Stock GL queries');
    element(panel, '#cybersand-browser-runtime').textContent = metrics.join(' · ') || 'Waiting for runtime details.';
    const storage = storageSummary(state.capabilities, isolated);
    const capabilities = state.capabilities || {};
    element(panel, '#cybersand-browser-capabilities').textContent = capabilities.native_available === undefined
      ? 'Waiting for the application to report its native runtime capabilities.'
      : capabilities.native_available === false
        ? 'The current native runtime is unavailable. Read the startup failure before opening a World.'
      : capabilities.rapier_available === false
        ? 'Native materials, Water, painting and authored files · canvas sides up to 2048. Actor and vehicle physics require a qualified Rapier runtime. Mechanical Structures and external executable tools require desktop.'
        : 'Native materials and Water · Rapier2D manual step verified · up to 2,097,152 cells, 2048 per side. External tools need desktop.';
    const profile = isolated ? {heading: 'Transient isolated session', detail: 'No persistent profile is mounted here.'} : profileSummary(state);
    element(panel, '#cybersand-browser-save-heading').textContent = profile.heading;
    element(panel, '#cybersand-browser-save-detail').textContent =
      (capabilities.userfs_persistent === false
        ? 'Local starts in this tab are temporary. Download before closing. ' : '') + profile.detail;
    element(panel, '#cybersand-browser-storage-heading').textContent = storage.heading;
    element(panel, '#cybersand-browser-storage-detail').textContent = storage.detail;
    element(panel, '#cybersand-browser-protect').disabled = protectionBusy || !storage.can_request || !win.CyberSandPlatform?.refreshStorage;
    const fullscreen = element(panel, '#cybersand-browser-fullscreen');
    fullscreen.textContent = doc.fullscreenElement ? 'Leave fullscreen' : 'Enter fullscreen';
    fullscreen.disabled = !doc.fullscreenElement && (!doc.documentElement.requestFullscreen || doc.fullscreenEnabled === false);
    const geometry = display();
    const [width, height] = geometry.canvas_pixels;
    const [cssWidth, cssHeight] = geometry.css_pixels;
    element(panel, '#cybersand-browser-display').textContent =
      `${width} × ${height} canvas · ${Math.round(cssWidth)} × ${Math.round(cssHeight)} CSS pixels · device scale ${geometry.device_pixel_ratio}. ` +
      (geometry.integer_device_scale ? 'Whole device-pixel scaling.' : 'Fractional/downscaled presentation; crisp mode avoids browser smoothing.');
  }
  element(panel, '#cybersand-browser-fullscreen').addEventListener('click', async () => {
    try {
      if (doc.fullscreenElement) await doc.exitFullscreen();
      else await doc.documentElement.requestFullscreen();
      message('');
    } catch (error) { message(`Fullscreen was refused by the browser: ${String(error.message || error)}`); }
    update();
  });
  element(panel, '#cybersand-browser-protect').addEventListener('click', async () => {
    if (protectionBusy || !storageSummary(getCapabilities(), isolated).can_request) return;
    protectionBusy = true;
    update();
    message('Asking the browser for eviction protection…');
    try {
      await win.CyberSandPlatform.refreshStorage(true);
      const protectedStorage = storageSummary(getCapabilities(), isolated);
      message(protectedStorage.status === 'protected'
        ? 'Eviction protection granted. This request did not save the current World.'
        : 'The browser did not grant eviction protection. Keep portable downloads.');
    } catch (error) { message(`Storage protection could not be requested: ${String(error.message || error)}`); }
    protectionBusy = false;
    update();
  });
  element(panel, '#cybersand-browser-download').addEventListener('click', () => {
    const report = details();
    const blob = new Blob([JSON.stringify(report, null, 2) + '\n'], {type: 'application/json'});
    const url = win.URL.createObjectURL(blob);
    const link = doc.createElement('a');
    link.href = url;
    link.download = `cybersand-browser-${identity.profile}-${identity.source_commit.slice(0, 12)}.json`;
    doc.body.appendChild(link);
    link.click();
    link.remove();
    win.setTimeout(() => win.URL.revokeObjectURL(url), 1000);
    message('Browser-details download requested. Check your downloads; this file is not a World backup.');
  });
  const returnFocus = () => {
    controls.open = false;
    canvas.focus({preventScroll: true});
  };
  element(panel, '#cybersand-browser-resume').addEventListener('click', returnFocus);
  // Text/select/button keyboard events belong to this DOM panel, not gameplay.
  controls.addEventListener('keydown', event => {
    event.stopPropagation();
    if (event.key === 'Escape' && !doc.fullscreenElement) {
      event.preventDefault();
      returnFocus();
    }
  });
  controls.addEventListener('keyup', event => event.stopPropagation());
  let refreshTimer = null;
  const schedule = () => {
    if (refreshTimer !== null) { win.clearInterval(refreshTimer); refreshTimer = null; }
    if (controls.open && !doc.hidden) {
      update();
      refreshTimer = win.setInterval(update, 1000);
    }
  };
  controls.addEventListener('toggle', schedule);
  doc.addEventListener('visibilitychange', schedule);
  doc.addEventListener('fullscreenchange', () => { if (controls.open) update(); });
  win.addEventListener('resize', () => { if (controls.open) update(); });
  win.addEventListener('pagehide', () => {
    if (refreshTimer !== null) win.clearInterval(refreshTimer);
    refreshTimer = null;
  });
  Object.defineProperty(win, 'CyberSandBrowser', {
    value: Object.freeze({schema: 'cybersand-web-browser-tools-v1', snapshot: details}),
    configurable: false, writable: false,
  });
  if (!canvas.hasAttribute('aria-label')) canvas.setAttribute('aria-label', 'CyberSand simulation canvas');
  update();
}

if (typeof window !== 'undefined' && typeof document !== 'undefined') {
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', () => installBrowserPanel(), {once: true});
  else installBrowserPanel();
}
