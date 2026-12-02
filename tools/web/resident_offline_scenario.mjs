// Qualification only: offline emulation after an application is loaded.
// No cold-start offline, PWA, network-sandbox or OS-disconnection claim.
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {createHash, randomUUID} from 'node:crypto';

const sha256 = bytes => createHash('sha256').update(bytes).digest('hex');
const sourceSha = sha256(readFileSync(new URL(import.meta.url)));
const sameNative = (a, b) => ['generation', 'tick', 'simulation_revision', 'render_revision']
  .every(key => a.native[key] === b.native[key]);
const canonical = value => {
  if (value === null || typeof value === 'string' || typeof value === 'boolean') return JSON.stringify(value);
  if (typeof value === 'number' && Number.isFinite(value)) return JSON.stringify(value);
  if (Array.isArray(value)) return '[' + value.map(canonical).join(',') + ']';
  if (value && typeof value === 'object') return '{' + Object.keys(value).sort()
    .map(key => JSON.stringify(key) + ':' + canonical(value[key])).join(',') + '}';
  throw new Error('Release identity contains a non-JSON value.');
};

export function releaseIdentityDigest(value) {
  if (!value || typeof value !== 'object' || Array.isArray(value) ||
      !/^[0-9a-f]{40}$/.test(value.source_commit || '') || !['compat', 'threaded'].includes(value.profile))
    throw new Error('Resident-session qualification needs an exact declared release identity.');
  return sha256(canonical(value));
}

export function residentPaintPoints(state, canvas) {
  const view = state?.world_view_rect, camera = state?.camera?.size, viewport = state?.viewport;
  if (!Array.isArray(view) || view.length !== 4 || !Array.isArray(camera) || camera.length !== 2 ||
      !Array.isArray(viewport) || viewport.length !== 2 || !canvas ||
      ![...view, ...camera, ...viewport, canvas.x, canvas.y, canvas.width, canvas.height].every(Number.isFinite) ||
      ![view[2], view[3], ...camera, ...viewport, canvas.width, canvas.height].every(value => value > 0))
    throw new Error('Resident-session qualification lacks observed World geometry.');
  const scale = Math.min(view[2] / camera[0], view[3] / camera[1]);
  const width = camera[0] * scale, height = camera[1] * scale;
  const left = view[0] + (view[2] - width) / 2, top = view[1] + (view[3] - height) / 2;
  const point = (x, y) => ({x: canvas.x + (left + width*x)*canvas.width/viewport[0],
    y: canvas.y + (top + height*y)*canvas.height/viewport[1]});
  return {from: point(.28, .25), to: point(.42, .29)};
}

export async function withResidentOffline(context, evidence, operation) {
  evidence.offline_requested = true;
  evidence.offline_entered = false;
  evidence.online_restored = false;
  let operationFailed = false, operationError;
  const errorRecord = error => ({name: error?.name || typeof error, message: String(error?.message ?? error)});
  try {
    await context.setOffline(true);
    evidence.offline_entered = true;
    return await operation();
  } catch (error) {
    operationFailed = true;
    operationError = error;
    evidence.operation_error = errorRecord(error);
    throw error;
  } finally {
    try {
      await context.setOffline(false);
      evidence.online_restored = true;
    } catch (error) {
      evidence.restoration_error = errorRecord(error);
      if (operationFailed) throw new AggregateError([operationError, error],
        'Resident operation and online restoration both failed.');
      throw error;
    }
  }
}

export async function readBrowserReleaseIdentity(page, address, timeout) {
  const response = await page.evaluate(async ({address, timeout}) => {
    const controller = new AbortController(), timer = setTimeout(() => controller.abort(), timeout);
    try {
      const response = await fetch(address, {cache: 'no-store', redirect: 'error',
        mode: 'same-origin', signal: controller.signal});
      return {status: response.status, url: response.url,
        content_type: response.headers.get('Content-Type'), text: await response.text()};
    } finally { clearTimeout(timer); }
  }, {address, timeout});
  if (response.status !== 200 || response.url !== address ||
      !/^application\/json(?:;|$)/i.test(response.content_type || '') ||
      Buffer.byteLength(response.text, 'utf8') > 512*1024)
    throw new Error('Resident-session release identity response is unavailable or unexpected.');
  const value = JSON.parse(response.text);
  return {value, sha256: releaseIdentityDigest(value), response_bytes: Buffer.byteLength(response.text, 'utf8'),
    response_sha256: sha256(response.text)};
}

export async function probeResidentOfflineHttp(page, address, timeout) {
  const expected = new URL(address);
  expected.searchParams.set('resident_offline_probe', randomUUID());
  const url = expected.toString();
  let observed, resolveFailure, timer;
  const failure = new Promise(resolve => { resolveFailure = resolve; });
  const listener = request => {
    if (request.url() !== url) return;
    observed = {request_failed: true, method: request.method(), resource_type: request.resourceType(),
      failure: request.failure()?.errorText || null};
    resolveFailure(observed);
  };
  page.on('requestfailed', listener);
  try {
    const result = await page.evaluate(async ({url, timeout}) => {
      const controller = new AbortController();
      let timedOut = false;
      const timer = setTimeout(() => { timedOut = true; controller.abort(); }, timeout);
      try {
        const response = await fetch(url, {cache: 'no-store', redirect: 'error',
          mode: 'same-origin', signal: controller.signal});
        return {rejected: false, status: response.status, online: navigator.onLine, timed_out: timedOut};
      } catch (error) {
        return {rejected: true, error_name: error?.name || null,
          online: navigator.onLine, timed_out: timedOut};
      } finally { clearTimeout(timer); }
    }, {url, timeout});
    if (result.rejected)
      await Promise.race([failure, new Promise(resolve => { timer = setTimeout(resolve, timeout); })]);
    return {url, ...result, ...(observed || {request_failed: false}),
      scope: 'One unique, no-store same-origin browser fetch during explicit context offline emulation.'};
  } finally { clearTimeout(timer); page.off('requestfailed', listener); }
}

export function isExpectedResidentOfflineConsole(item, report) {
  const probe = report?.resident_offline?.http_probe;
  return !!(probe?.rejected && probe.request_failed && !probe.timed_out &&
    item?.type === 'error' && item.phase === 'resident-offline-http-control' &&
    item.location?.url === probe.url &&
    ['Failed to load resource: net::ERR_INTERNET_DISCONNECTED',
      'NetworkError when attempting to fetch resource.'].includes(item.text));
}

// Runs after the unchanged ordinary Workbench roundtrip. Evaluation reads
// observations or performs explicit HTTP controls; native work uses ordinary
// controls, trusted mouse events and the original application download.
export async function runResidentOfflineScenario({page, report, output, deadline,
  clickControl, setPaused, snapshot, capture, check, setPhase}) {
  if (!output) throw new Error('Resident-session qualification requires original download custody.');
  const limit = (maximum = 30000) => ({timeout: Math.min(deadline(), maximum)});
  const state = () => page.evaluate(() => window.cybersand);
  const observed = frame => page.waitForFunction(previous => window.cybersand.process_frames > previous,
    frame, limit());
  const identityURL = new URL('build-info.json', page.url()).toString();
  const expectedIdentity = releaseIdentityDigest(report.build_info);
  report.qualification_scope = 'ordinary-resident-native-session-browser-offline-continuity';
  report.resident_offline = {schema: 'cybersand-resident-offline-v1', sha256: sourceSha, status: 'running',
    scope: 'Already-loaded native application under Playwright context.setOffline emulation, followed by online identity readback. No cold offline start, PWA/cache installation, unrestricted request-policy or OS-disconnection claim.',
    network_restoration: {}, phases: [], downloads: []};
  const evidence = report.resident_offline;
  const phase = name => { evidence.phases.push({name, remaining_route_budget_ms: deadline()});
    setPhase?.('resident-offline-' + name); };
  try {
    phase('precondition');
    await page.waitForFunction(() => window.CyberSandUX?.schema === 'cybersand-web-ux-lab-v1' &&
      window.CyberSandUX.snapshot().launch === 'ready' && window.cybersand?.workbench?.ready, null, limit());
    if (await page.locator('#cybersand-ux-panel').isVisible())
      await page.locator('#cybersand-ux-focus').click(limit());
    await setPaused(true);
    const initial = await snapshot('resident-offline-loaded-native');
    const before = await readBrowserReleaseIdentity(page, identityURL, limit(10000).timeout);
    evidence.identity_before = {sha256: before.sha256, response_bytes: before.response_bytes,
      response_sha256: before.response_sha256};
    check('resident-offline-original-release-identity-matches', before.sha256 === expectedIdentity);
    const environment = await page.evaluate(() => ({online: navigator.onLine,
      controlling_worker: !!navigator.serviceWorker?.controller,
      application_source: window.CyberSandUX.snapshot().application_source,
      profile: window.CyberSandUX.snapshot().profile}));
    check('resident-offline-starts-with-loaded-native-online-session', environment.online &&
      !environment.controlling_worker && environment.application_source === report.build_info.source_commit &&
      environment.profile === report.build_info.profile && /native/i.test(initial.native?.backend || '') &&
      !initial.native.failed && initial.native.paused && initial.main_paused && initial.scene.endsWith('main.tscn'),
      {environment, native: initial.native});

    await withResidentOffline(page.context(), evidence.network_restoration, async () => {
      phase('http-control');
      await page.waitForFunction(() => navigator.onLine === false, null, limit(10000));
      evidence.http_probe = await probeResidentOfflineHttp(page, identityURL, limit(10000).timeout);
      const probe = evidence.http_probe;
      check('resident-offline-fresh-http-request-actually-fails', probe.rejected && probe.request_failed &&
        probe.error_name === 'TypeError' && !probe.timed_out && probe.online === false && probe.method === 'GET', probe);

      phase('native-workbench');
      const priorGeneration = (await state()).native.generation;
      await clickControl(/^New blank$/);
      await page.waitForFunction(generation => window.cybersand.workbench?.ready &&
        window.cybersand.native.generation > generation, priorGeneration, limit(120000));
      await setPaused(true);
      const blank = await snapshot('resident-offline-new-blank');
      check('resident-offline-ordinary-workbench-creates-native-world', !blank.native.failed &&
        blank.native.generation > priorGeneration && blank.workbench.ready);
      const canvas = await page.locator('canvas').boundingBox(), points = residentPaintPoints(blank, canvas);
      const viewport = page.viewportSize();
      check('resident-offline-native-paint-targets-visible-world', !!viewport &&
        [points.from, points.to].every(point => point.x > 0 && point.x < viewport.width &&
          point.y > 0 && point.y < viewport.height) && await page.evaluate(points => {
          const canvas = document.querySelector('canvas'), surface = document.querySelector('#cybersand-ux-viewport');
          const lab = window.CyberSandUX.snapshot(), bounds = surface?.getBoundingClientRect(), rect = canvas.getBoundingClientRect();
          if (!bounds || lab.panel_open || lab.display?.settings.scale !== 'fit') return false;
          const left = bounds.left + surface.clientLeft, top = bounds.top + surface.clientTop;
          return rect.left >= left-.5 && rect.top >= top-.5 &&
            rect.right <= left+surface.clientWidth+.5 && rect.bottom <= top+surface.clientHeight+.5 &&
            [points.from, points.to].every(point => document.elementFromPoint(point.x, point.y) === canvas);
        }, points), {points, scope: 'Unclipped Fit canvas with tools closed and actual canvas hit targets.'});
      await page.mouse.move(points.from.x, points.from.y);
      await page.mouse.down();
      await page.mouse.move(points.to.x, points.to.y, {steps: 8});
      await page.mouse.up();
      const releasedFrame = (await state()).process_frames;
      await page.waitForFunction(({generation, revision, frame}) => window.cybersand.process_frames > frame &&
        window.cybersand.workbench?.ready === true && window.cybersand.native.generation === generation &&
        window.cybersand.native.simulation_revision > revision &&
        window.cybersand.last_uploaded_revision >= window.cybersand.native.simulation_revision &&
        window.cybersand.input_focus?.left_pressed === false,
      {generation: blank.native.generation, revision: blank.native.simulation_revision, frame: releasedFrame}, limit(60000));
      const painted = await snapshot('resident-offline-native-painted');
      check('resident-offline-real-pointer-paints-paused-native-world', !painted.native.failed &&
        painted.native.paused && painted.native.tick === blank.native.tick &&
        painted.native.simulation_revision > blank.native.simulation_revision,
        {before: blank.native, after: painted.native});

      phase('native-play-pause');
      await setPaused(false);
      await page.waitForFunction(tick => window.cybersand.native.tick > tick + 2,
        painted.native.tick, limit(60000));
      await setPaused(true);
      const progressed = await snapshot('resident-offline-native-progressed-paused');
      check('resident-offline-native-play-and-pause-remain-available', !progressed.native.failed &&
        progressed.native.generation === painted.native.generation && progressed.native.tick > painted.native.tick &&
        progressed.native.paused && progressed.main_paused, {native: progressed.native});

      phase('local-authored-download');
      const beforeDownload = await state();
      const pending = page.waitForEvent('download', limit());
      await clickControl(/^Download start/);
      const download = await pending, path = join(output, 'resident-offline-authored-start.cybersand');
      await download.saveAs(path);
      const bytes = readFileSync(path);
      const artifact = {file: 'resident-offline-authored-start.cybersand', bytes: bytes.length,
        sha256: sha256(bytes), suggested_filename: download.suggestedFilename(),
        scope: 'Original authored-start bytes received by browser automation. Not an evolved native checkpoint or owner-disk durability guarantee.'};
      evidence.downloads.push(artifact);
      await observed(beforeDownload.process_frames);
      check('resident-offline-original-authored-start-download-completes',
        bytes.length > 64 && bytes.length <= 64*1024*1024 && await download.failure() === null &&
        sameNative(beforeDownload, await state()), artifact);
      await capture('resident-offline-painted-paused-exported');
      evidence.offline_terminal_native = (await state()).native;
    });

    phase('online-identity-recovery');
    await page.waitForFunction(() => navigator.onLine === true, null, limit(10000));
    const after = await readBrowserReleaseIdentity(page, identityURL, limit(10000).timeout);
    evidence.identity_after = {sha256: after.sha256, response_bytes: after.response_bytes,
      response_sha256: after.response_sha256};
    const resumed = await snapshot('resident-online-identity-restored');
    check('resident-offline-restores-online-and-exact-release-identity', evidence.network_restoration.online_restored &&
      after.sha256 === expectedIdentity && after.response_sha256 === before.response_sha256 &&
      resumed.native.generation === evidence.offline_terminal_native.generation && !resumed.native.failed,
      {identity_before: evidence.identity_before, identity_after: evidence.identity_after});
    evidence.status = 'passed';
  } catch (error) {
    evidence.status = 'failed';
    throw error;
  }
}
