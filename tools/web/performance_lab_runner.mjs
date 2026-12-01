#!/usr/bin/env node
/** Standalone, source-bound scheduling/pixel-area laboratory. No app mutation hooks. */
import {createHash} from 'node:crypto';
import {existsSync, mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import {resolve, basename} from 'node:path';
import os from 'node:os';
import {performance} from 'node:perf_hooks';
import {chromium, firefox} from 'playwright';
import {installBrowserSchedulingProbe, startBrowserSchedulingWindow, finishBrowserSchedulingWindow}
  from './performance_lab_browser.mjs';
import {runActorLab} from './performance_lab_actor_scenarios.mjs';
import {prepareWave512Workload} from './performance_lab_workloads.mjs';

const args = new Map();
for (let index = 2; index < process.argv.length; index += 2) args.set(process.argv[index], process.argv[index + 1]);
if (!args.has('--url') || !args.has('--output')) {
  throw new Error('Usage: --url URL --output NEW_DIR [--browser chromium|firefox] [--window-ms 8000] '
    + '[--viewports 1280x800,640x400,640x400,1280x800] [--modes paused,running] '
    + '[--fixture authored-start.cybersand] [--entry workbench] [--workload default|wave512] [--warmup-ticks 120] '
    + '[--input-probe true|false] [--actor-probe true|false] [--overhead true|false] [--overhead-window-ms 4000] '
    + '[--render-backend software|default] [--timeout-ms 600000] [--headed true] [--executable PATH]');
}
const browserName = args.get('--browser') ?? 'chromium';
if (!['chromium', 'firefox'].includes(browserName)) throw new Error('Unknown browser');
const renderBackend = args.get('--render-backend') ?? 'software';
if (!['software', 'default'].includes(renderBackend)) throw new Error('Unknown render backend request');
const windowMs = Number(args.get('--window-ms') ?? 8000);
const timeoutMs = Number(args.get('--timeout-ms') ?? 600000);
const warmupTicks = Number(args.get('--warmup-ticks') ?? 120);
const booleanArgument = (name, fallback) => {
  const value = args.get(name) ?? fallback;
  if (!['true', 'false'].includes(value)) throw new Error('Expected true|false for ' + name);
  return value === 'true';
};
const inputProbe = booleanArgument('--input-probe', 'true');
const actorProbe = booleanArgument('--actor-probe', 'false');
const overheadProbe = booleanArgument('--overhead', 'false');
const overheadWindowMs = Number(args.get('--overhead-window-ms') ?? 4000);
if (!Number.isInteger(windowMs) || windowMs < 1000 || windowMs > 60000
  || !Number.isInteger(timeoutMs) || timeoutMs < 30000 || timeoutMs > 1800000
  || !Number.isInteger(warmupTicks) || warmupTicks < 0 || warmupTicks > 1200
  || !Number.isInteger(overheadWindowMs) || overheadWindowMs < 1000 || overheadWindowMs > 10000) {
  throw new Error('Invalid bounded measurement duration, timeout or warmup count');
}
const sizes = (args.get('--viewports') ?? '1280x800,640x400,640x400,1280x800').split(',').map(value => {
  const match = /^(\d+)x(\d+)$/.exec(value);
  if (!match) throw new Error('Invalid viewport: ' + value);
  const [width, height] = match.slice(1).map(Number);
  if (width < 320 || width > 4096 || height < 240 || height > 2160) throw new Error('Viewport outside lab bounds');
  return {width, height};
});
if (!sizes.length || sizes.length > 16) throw new Error('Request 1–16 viewport conditions');
const modes = (args.get('--modes') ?? 'paused,running').split(',');
if (!modes.length || modes.some(value => !['paused', 'running'].includes(value))) throw new Error('Unknown mode');
const entry = args.get('--entry') ?? 'workbench';
if (entry !== 'workbench') throw new Error('Only --entry workbench is supported. The separate Wave diagnostic scene has a different owner and controls; use --workload wave512 for ordinary Workbench Water.');
const workload = args.get('--workload') ?? 'default';
if (!['default', 'wave512'].includes(workload)) throw new Error('Unknown ordinary Workbench workload');
if (workload !== 'default' && args.has('--fixture')) throw new Error('Choose either --fixture or --workload; no silent fixture replacement');
const output = resolve(args.get('--output'));
mkdirSync(output, {recursive: true});
if (existsSync(output + '/report.json')) throw new Error('Use a fresh evidence directory');
const url = new URL(args.get('--url'));
url.searchParams.set('web_test', '1');
for (const name of ['web_native_test', 'web_memory_test', 'web_memory_replacement_test', 'web_residency_test', 'web_performance_test']) {
  if (url.searchParams.has(name)) throw new Error('Private qualification probes cannot share this ordinary-workload measurement');
}
if (args.has('--render-quality')) {
  if (!['efficient', 'detailed'].includes(args.get('--render-quality'))) throw new Error('Unknown rendering quality');
  url.searchParams.set('render_quality', args.get('--render-quality'));
}
const sha256 = bytes => createHash('sha256').update(bytes).digest('hex');
const started = performance.now();
const cgroupRead = name => { try { return readFileSync('/sys/fs/cgroup/' + name, 'utf8').trim(); } catch { return null; } };
const hostState = () => ({platform: os.platform(), release: os.release(), arch: os.arch(),
  logical_processors: os.cpus().length, cpu_model: os.cpus()[0]?.model ?? null,
  load_average: os.loadavg(), cpu_max: cgroupRead('cpu.max'), cpu_stat: cgroupRead('cpu.stat'),
  cpu_pressure: cgroupRead('cpu.pressure'), memory_current: cgroupRead('memory.current'),
  memory_max: cgroupRead('memory.max')});
const report = {
  schema: 'cybersand-web-viewport-scheduling-lab-v1', status: 'running', browser: browserName,
  source_scope: 'Application identity comes from the served export. Harness source is independently hashed. Retained predecessor bytes are never relabelled as current application source.',
  scope: 'Ordinary browser Workbench; same live native World across viewport changes. Paused windows hold authoritative ticks/revisions constant. Running windows have evolving state, so their viewport ordering alone is not an equal-work causal speedup proof. Recorded host and observed renderer define the evidence boundary. A default-backend request alone does not establish hardware acceleration or owner Firefox/TITAN RTX performance.',
  conditions: [], startup: {}, checks: [], console: [], page_errors: [],
  host_start: hostState(), options: {url: url.toString(), window_ms: windowMs, timeout_ms: timeoutMs,
    viewports: sizes, modes, entry, workload, warmup_ticks: warmupTicks, headless: args.get('--headed') !== 'true',
    render_backend_request: renderBackend},
  harness_sources: {},
};
report.options.input_probe = inputProbe;
report.options.actor_probe = actorProbe;
report.options.observer_overhead_probe = overheadProbe;
report.options.observer_overhead_window_ms = overheadWindowMs;
for (const filename of ['performance_lab_runner.mjs', 'performance_lab_browser.mjs', 'performance_lab_actor_scenarios.mjs', 'performance_lab_workloads.mjs']) {
  const bytes = readFileSync(new URL(filename, import.meta.url));
  report.harness_sources[filename] = sha256(bytes);
  writeFileSync(output + '/harness-' + filename, bytes);
}
const save = () => writeFileSync(output + '/report.json', JSON.stringify(report, null, 2) + '\n');
const remaining = maximum => Math.max(1, Math.min(maximum, timeoutMs - (performance.now() - started)));
const check = (name, ok, detail = {}) => {
  report.checks.push({name, ok: Boolean(ok), ...detail}); save();
  if (!ok) throw new Error(name);
};
let browser, page, phase = 'startup', closing = false;
const snapshot = () => page.evaluate(() => {
  const canvas = document.querySelector('canvas'), gl = window.cybersand ? canvas?.getContext('webgl2') : null;
  const debug = gl?.getExtension('WEBGL_debug_renderer_info');
  let wasmBytes = null;
  try { wasmBytes = engine?.rtenv?.HEAPU8?.buffer?.byteLength ?? null; } catch { /* not initialized */ }
  return {application: window.cybersand ?? null, browser: {
    user_agent: navigator.userAgent, hardware_concurrency: navigator.hardwareConcurrency,
    isolated: crossOriginIsolated, visibility: document.visibilityState,
    canvas_pixels: canvas ? [canvas.width, canvas.height] : null,
    canvas_css: canvas ? [canvas.getBoundingClientRect().width, canvas.getBoundingClientRect().height] : null,
    device_pixel_ratio: devicePixelRatio,
    renderer: debug ? gl.getParameter(debug.UNMASKED_RENDERER_WEBGL) : null,
    wasm_linear_memory_capacity_bytes: wasmBytes,
    javascript_heap: performance.memory ? {used_bytes: performance.memory.usedJSHeapSize,
      capacity_bytes: performance.memory.totalJSHeapSize} : null,
    memory_scope: 'WASM allocated linear capacity and browser-reported JS heap; not live native bytes or browser process RSS.',
  }};
});
const state = () => page.evaluate(() => window.cybersand);
const waitState = async predicate => page.waitForFunction(predicate, null,
  {timeout: remaining(120000), polling: 250});
const freshObservation = async (frames = 1) => {
  const before = await state();
  await page.waitForFunction(({frame, amount}) => window.cybersand.process_frames >= frame + amount,
    {frame: before.process_frames, amount: frames}, {timeout: remaining(60000), polling: 100});
};
async function clickControl(pattern, expectedPath = null) {
  await page.waitForFunction(({source, flags, path}) => window.cybersand?.controls?.some(control =>
    new RegExp(source, flags).test(control.text) && !control.disabled && (path === null || control.path === path)),
  {source: pattern.source, flags: pattern.flags, path: expectedPath}, {timeout: remaining(30000), polling: 100});
  let observed = await state();
  for (let attempt = 0; attempt < 16; attempt++) {
    const control = observed.controls.find(item => pattern.test(item.text) && !item.disabled
      && (expectedPath === null || item.path === expectedPath));
    if (!control) throw new Error('Control disappeared: ' + pattern);
    const canvas = await page.locator('canvas').boundingBox(), viewport = observed.viewport;
    if (!canvas || !viewport) throw new Error('Missing observed canvas coordinate mapping');
    const bounds = control.clip_rect ?? [0, 0, ...viewport], rect = control.rect;
    const left = Math.max(bounds[0], rect[0]), top = Math.max(bounds[1], rect[1]);
    const right = Math.min(bounds[0] + bounds[2], rect[0] + rect[2]);
    const bottom = Math.min(bounds[1] + bounds[3], rect[1] + rect[3]);
    if (right > left + 2 && bottom > top + 2) {
      await page.mouse.click(canvas.x + (left + right) * .5 * canvas.width / viewport[0],
        canvas.y + (top + bottom) * .5 * canvas.height / viewport[1]);
      return;
    }
    const scroll = control.scroll_rect ?? bounds;
    await page.mouse.move(canvas.x + (scroll[0] + scroll[2] * .8) * canvas.width / viewport[0],
      canvas.y + (scroll[1] + scroll[3] * .5) * canvas.height / viewport[1]);
    const direction = rect[1] < bounds[1] ? -1 : 1;
    await page.mouse.wheel(0, direction * 40);
    await freshObservation();
    observed = await state();
  }
  throw new Error('Visible control was not reached with bounded ordinary scrolling: ' + pattern);
}
async function setPaused(wanted) {
  const before = await state();
  if (before.main_paused === wanted && before.native?.paused === wanted) return;
  await clickControl(/Play \/ Pause/);
  await page.waitForFunction(({paused, frame}) => window.cybersand.process_frames > frame
    && window.cybersand.main_paused === paused && window.cybersand.native?.paused === paused,
  {paused: wanted, frame: before.process_frames}, {timeout: remaining(60000), polling: 100});
}
const phaseSummary = receipt => {
  const keys = ['native_tick_ms', 'worker_step_ms', 'owner_turn_ms', 'process_elapsed_ms',
    'material_consumption_ms', 'render_exchange_ms', 'snapshot_copy_ms', 'upload_ms',
    'rapier_step_ms', 'rapier_flush_ms', 'collider_build_ms', 'previous_observer_cost_ms',
    'previous_observer_inspection_ms', 'previous_observer_control_collection_ms',
    'previous_observer_serialization_ms', 'previous_observer_bridge_publication_ms'];
  const samples = receipt.subsampled_completed_phases.samples;
  return Object.fromEntries(keys.map(key => {
    const sorted = samples.map(row => row[key]).filter(value => typeof value === 'number' && Number.isFinite(value))
      .sort((a, b) => a - b);
    const count = sorted.length, percentile = p => count ? sorted[Math.ceil(count * p) - 1] : null;
    return [key, {count, p50: percentile(.5), p95: percentile(.95), p99: percentile(.99),
      max: count ? sorted.at(-1) : null, scope: 'Subsampled last-completed phase values; not a full tick/callback distribution'}];
  }));
};

async function measureInputLatency() {
  // This action episode starts after every throughput/overhead window ends.
  // Deliberately run first so the recorded pause response is under actual load.
  phase = 'input-pause-preparation';
  await setPaused(false);
  await freshObservation(2);
  report.input_latency = {status: 'running',
    scope: 'Ordinary Play/Pause pointer event while running. Listener to observed pause-state witness plus two later RAF callbacks; includes observer delay, not GPU completion or physical input-to-photon latency.',
    before: await snapshot()}; save();
  phase = 'input-pause-under-load';
  await startBrowserSchedulingWindow(page, 'input-pause-under-load', {kind: 'input-latency-proxy'});
  await page.evaluate(() => window.__cybersandPerfScheduling.armInput('ordinary-pause',
    {witness: 'pause-state', eventType: 'pointerup', timeoutMs: 10000}));
  await clickControl(/Play \/ Pause/);
  await page.waitForFunction(() => window.__cybersandPerfScheduling.inputStatus().events.some(row =>
    row.label === 'ordinary-pause' && row.status !== 'pending'), null,
  {timeout: remaining(30000), polling: 100});
  const receipt = await finishBrowserSchedulingWindow(page);
  report.input_latency.scheduling = receipt;
  report.input_latency.after = await snapshot();
  const witness = receipt.input_events.find(row => row.label === 'ordinary-pause');
  report.input_latency.status = witness?.status ?? 'event-not-observed'; save();
  check('ordinary-pause-event-observed-with-bounded-proxy', witness?.status === 'observed'
    && witness.before.paused === false && report.input_latency.after.application.main_paused === true,
  {witness});
  await setPaused(true);
}

async function measureObserverOverhead(world) {
  phase = 'observer-overhead-preparation';
  await setPaused(true);
  await freshObservation(2);
  report.observer_overhead = {schema: 'cybersand-browser-observer-overhead-v1', conditions: [],
    order: ['off', 'on', 'on', 'off'], requested_window_ms: overheadWindowMs,
    scope: 'Incremental scheduling-probe OFF/ON ABBA on one paused native World. The existing application observer and test-mode control metadata remain unchanged in both arms. This does not measure all Engine Lab or application-observer overhead.'}; save();
  const endpoint = () => page.evaluate(() => window.__cybersandPerfScheduling.endpoint());
  for (const [index, mode] of ['off', 'on', 'on', 'off'].entries()) {
    phase = 'observer-overhead-' + (index + 1) + '-' + mode;
    const before = await endpoint();
    if (mode === 'on') await startBrowserSchedulingWindow(page, phase, {kind: 'observer-overhead'});
    await page.evaluate(duration => new Promise(resolve => setTimeout(resolve, duration)), overheadWindowMs);
    const scheduling = mode === 'on' ? await finishBrowserSchedulingWindow(page) : null;
    const after = await endpoint();
    const interval = after.application.observation_uptime_ms - before.application.observation_uptime_ms;
    const completed = after.application.process_callbacks - before.application.process_callbacks;
    const row = {order: index + 1, mode, before, after, scheduling,
      browser_wall_ms: after.browser_now_ms - before.browser_now_ms,
      application_observation_interval_ms: interval,
      process_callbacks: completed,
      process_callbacks_per_second: interval > 0 && completed >= 0 ? completed * 1000 / interval : null};
    report.observer_overhead.conditions.push(row); save();
    check(phase + '-stable-paused-authority', before.application.world_generation === world
      && after.application.world_generation === world && before.application.paused && after.application.paused
      && before.application.native_ticks === after.application.native_ticks
      && before.visibility === 'visible' && after.visibility === 'visible'
      && interval > 0 && completed > 0);
  }
  const rateMeans = Object.fromEntries(['off', 'on'].map(mode => {
    const rates = report.observer_overhead.conditions.filter(row => row.mode === mode)
      .map(row => row.process_callbacks_per_second);
    return [mode, rates.reduce((sum, value) => sum + value, 0) / rates.length];
  }));
  report.observer_overhead.comparison = {mean_process_callbacks_per_second: rateMeans,
    on_over_off_rate: rateMeans.off > 0 ? rateMeans.on / rateMeans.off : null,
    scope: 'Two windows per arm; advisory comparison with raw ordered observations, no tight regression threshold or general zero-overhead claim.'};
  save();
}

try {
  save();
  const response = await fetch(new URL('build-info.json', url));
  if (!response.ok) throw new Error('The served evaluator has no source identity');
  report.build_info = await response.json();
  report.response_headers = Object.fromEntries(response.headers);
  writeFileSync(output + '/served-build-info.json', JSON.stringify(report.build_info, null, 2) + '\n');
  for (const filename of ['SHA256SUMS', 'web-application-source.json']) {
    const identity = await fetch(new URL(filename, url));
    if (!identity.ok) throw new Error('Missing served seal: ' + filename);
    const bytes = Buffer.from(await identity.arrayBuffer());
    writeFileSync(output + '/served-' + filename, bytes);
    report.harness_sources['served-' + filename] = sha256(bytes);
  }
  const launch = {headless: report.options.headless, timeout: 60000};
  if (args.has('--executable')) launch.executablePath = resolve(args.get('--executable'));
  // Software remains the reproducible cloud default. The optional default mode
  // delegates backend selection to the browser; capability readback must still
  // establish the actual renderer before a physical-hardware claim is made.
  if (renderBackend === 'software') {
    if (browserName === 'chromium') launch.args = ['--no-sandbox', '--use-angle=swiftshader',
      '--enable-unsafe-swiftshader', '--disable-dev-shm-usage'];
    else launch.firefoxUserPrefs = {'webgl.force-enabled': true, 'webgl.disabled': false, 'gfx.webrender.software': true};
  }
  report.launch_options = launch;
  browser = await ({chromium, firefox}[browserName]).launch(launch);
  report.browser_version = browser.version();
  const context = await browser.newContext({viewport: {width: 1280, height: 800}, deviceScaleFactor: 1, acceptDownloads: true});
  page = await context.newPage();
  page.on('console', message => {
    if (report.console.length < 512) report.console.push({phase, type: message.type(), text: message.text()});
    else report.console_dropped = (report.console_dropped ?? 0) + 1;
  });
  page.on('pageerror', error => { report.page_errors.push({phase, error: String(error)}); save(); });
  page.on('crash', () => {
    report.page_errors.push({phase, error: 'browser renderer crashed'}); save();
    // A crashed renderer cannot satisfy a page promise. Close only this owned
    // page so the current operation fails and the wrapper can retain evidence.
    page.close().catch(() => {});
  });
  browser.on('disconnected', () => { if (!closing) { report.page_errors.push({phase, error: 'browser disconnected'}); save(); } });
  await installBrowserSchedulingProbe(page);
  const coldStarted = performance.now();
  await page.goto(url.toString(), {waitUntil: 'load', timeout: remaining(120000)});
  await waitState(() => {
    if (window.cybersand?.scene?.endsWith('feature_launcher.tscn') && window.cybersand.process_frames > 4) return true;
    const notice = document.querySelector('#status-notice');
    return notice && notice.getBoundingClientRect().height > 0
      && /required.*missing|WebGL2|Cross Origin Isolation|SharedArrayBuffer/i.test(notice.textContent);
  });
  const startupState = await state();
  if (!startupState?.scene?.endsWith('feature_launcher.tscn')) {
    report.startup.engine_refusal = await page.locator('#status-notice').textContent();
    throw new Error('Required browser capability unavailable: ' + report.startup.engine_refusal);
  }
  report.startup.cold_launcher_ms = performance.now() - coldStarted;
  report.startup.launcher = await snapshot();
  check('real-native-extension-available', report.startup.launcher.application.capabilities.native_available === true);
  const adoptionStarted = performance.now();
  await clickControl(/^Development workbench/);
  await waitState(() => window.cybersand?.workbench?.ready && window.cybersand.native
    && !window.cybersand.native.failed);
  await setPaused(true);
  report.startup.first_world_ms = performance.now() - adoptionStarted;
  report.startup.first_world = await snapshot();
  if (args.has('--fixture')) {
    const fixture = resolve(args.get('--fixture')), bytes = readFileSync(fixture);
    report.fixture = {file: basename(fixture), sha256: sha256(bytes), bytes: bytes.length};
    const before = await state();
    const chooser = page.waitForEvent('filechooser', {timeout: remaining(30000)});
    await clickControl(/^Import start/);
    await (await chooser).setFiles(fixture);
    await page.waitForFunction(generation => window.cybersand.workbench?.ready
      && window.cybersand.native.generation !== generation && window.cybersand.main_paused
      && !window.cybersand.native.failed, before.native.generation, {timeout: remaining(180000)});
    report.fixture.adopted = await snapshot();
  }
  if (workload === 'wave512') await prepareWave512Workload({page, report, output, remaining, check,
    save, setPhase: value => { phase = value; }, state, snapshot, clickControl, setPaused, freshObservation});
  const world = (await state()).native.generation;
  for (const mode of modes) {
    phase = mode + '-preparation';
    await page.setViewportSize({width: 1280, height: 800});
    await freshObservation(2);
    await setPaused(mode === 'paused');
    if (mode === 'running' && warmupTicks) {
      const warmupStart = await state(), warmupWall = performance.now();
      await page.waitForFunction(({tick, amount, generation}) => window.cybersand.native?.generation === generation
        && window.cybersand.native.tick >= tick + amount, {tick: warmupStart.native.tick,
        amount: warmupTicks, generation: world}, {timeout: remaining(180000), polling: 250});
      report.running_warmup = {requested_ticks: warmupTicks, wall_ms: performance.now() - warmupWall,
        start: warmupStart, end: await state()}; save();
    }
    for (let repeat = 0; repeat < sizes.length; repeat++) {
      const viewport = sizes[repeat], label = `${mode}-${repeat + 1}-${viewport.width}x${viewport.height}`;
      phase = label + '-resize';
      const resizeStarted = performance.now();
      await page.setViewportSize(viewport);
      await freshObservation(2);
      const before = await snapshot();
      const resizeAndSettleMs = performance.now() - resizeStarted;
      check(label + '-same-world-and-fixed-quanta', before.application.native.generation === world
        && before.application.physics_ticks_per_second === report.startup.first_world.application.physics_ticks_per_second,
      {native_generation: world, viewport});
      phase = label + '-measurement';
      await startBrowserSchedulingWindow(page, label, {mode, viewport, order: repeat + 1,
        source_commit: report.build_info.source_commit, profile: report.build_info.profile});
      // The timer is the explicit measurement window. A busy callback may finish
      // late; the receipt retains actual elapsed wall time instead of pretending
      // the requested duration was achieved exactly.
      await page.evaluate(duration => new Promise(resolve => setTimeout(resolve, duration)), windowMs);
      const receipt = await finishBrowserSchedulingWindow(page);
      const after = await snapshot();
      const condition = {label, mode, viewport, host_resize_and_settle_ms: resizeAndSettleMs,
        before, after, scheduling: receipt, subsampled_phase_summary: phaseSummary(receipt)};
      report.conditions.push(condition); save();
      check(label + '-lifetime-and-native-health', receipt.same_world && after.application.native.generation === world
        && !after.application.native.failed && receipt.document_visibility_start === 'visible'
        && receipt.document_visibility_end === 'visible' && receipt.hidden_transitions === 0);
      if (mode === 'paused') {
        check(label + '-paused-authority-retained', after.application.main_paused && after.application.native.paused
          && after.application.native.tick === before.application.native.tick
          && after.application.native.simulation_revision === before.application.native.simulation_revision,
        {tick_before: before.application.native.tick, tick_after: after.application.native.tick,
          revision_before: before.application.native.simulation_revision,
          revision_after: after.application.native.simulation_revision});
      } else {
        check(label + '-semantic-progress', receipt.application_rates.native_ticks.completed > 0);
        if (workload === 'wave512') {
          condition.wave_activity = {before: before.application.wave_flow, after: after.application.wave_flow,
            active_rounds_observed: after.application.wave_flow.rounds > before.application.wave_flow.rounds,
            upload_serial_start: receipt.application_start.upload_serial,
            upload_serial_end: receipt.application_end.upload_serial,
            presentation_update_observed: receipt.application_end.upload_serial > receipt.application_start.upload_serial,
            scope: 'Actual per-window activity. A settled window is retained without forcing wakefulness or calling stale upload timing a new upload.'};
          check(label + '-wave-law-and-health-retained', after.application.wave_flow?.enabled === true
            && after.application.wave_flow.healthy === true && after.application.wave_flow.water_cells > 0,
          {wave_flow: after.application.wave_flow, activity: condition.wave_activity});
        }
      }
      phase = label + '-screenshot';
      const image = await page.screenshot({path: output + '/' + label + '.png', timeout: remaining(60000)});
      condition.screenshot = {file: label + '.png', sha256: sha256(image)}; save();
    }
  }
  phase = 'finish';
  await page.setViewportSize({width: 1280, height: 800});
  await freshObservation(2);
  await setPaused(true);
  if (overheadProbe) await measureObserverOverhead(world);
  if (inputProbe) await measureInputLatency();
  if (actorProbe) await runActorLab({page, report, output, remaining, check, save,
    setPhase: value => { phase = value; }, state, snapshot, clickControl, setPaused,
    phaseSummary, windowMs});
  phase = 'finish';
  check('no-browser-runtime-exceptions', report.page_errors.length === 0, {count: report.page_errors.length});
  const errors = report.console.filter(row => row.type === 'error' && !/favicon.*404/.test(row.text));
  check('no-engine-console-errors', errors.length === 0, {errors});
  report.status = 'completed';
} catch (error) {
  report.status = 'failed'; report.error = {phase, message: String(error), stack: error.stack};
  try { report.partial_scheduling = await finishBrowserSchedulingWindow(page); } catch { /* preserve other evidence */ }
  try { report.failure_observation = await snapshot(); } catch { /* retain existing partial evidence */ }
  process.exitCode = 1;
} finally {
  report.host_end = hostState(); report.total_wall_ms = performance.now() - started; save();
  closing = true;
  if (browser) await browser.close();
}
console.log(JSON.stringify({status: report.status, source: report.build_info?.source_commit,
  profile: report.build_info?.profile, browser: browserName, conditions: report.conditions.map(condition => ({
    label: condition.label, native_hz: condition.scheduling.application_rates.native_ticks.per_second,
    process_hz: condition.scheduling.application_rates.process_callbacks.per_second,
    raf_hz: condition.scheduling.raf_callback_hz,
    raf_p95_ms: condition.scheduling.raf_interval_ms.p95,
    timer_lateness_p95_ms: condition.scheduling.timer_lateness_ms.p95,
  })), error: report.error}));
