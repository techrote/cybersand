#!/usr/bin/env node
/** Retain original private-world replacement rows while an actual Web app runs. */
import {createHash} from 'node:crypto';
import {appendFileSync, existsSync, mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import {resolve} from 'node:path';
import os from 'node:os';
import {performance} from 'node:perf_hooks';
import {chromium, firefox} from 'playwright';

const args = new Map();
for (let index = 2; index < process.argv.length; index += 2) {
  if (process.argv[index + 1] === undefined) throw new Error('Every option needs a value');
  args.set(process.argv[index], process.argv[index + 1]);
}
if (!args.has('--url') || !args.has('--output')) throw new Error('--url URL --output NEW_DIR are required');
const browserName = args.get('--browser') ?? 'chromium';
if (!['chromium', 'firefox'].includes(browserName)) throw new Error('Unknown browser');
const timeoutMs = Number(args.get('--timeout-ms') ?? 900000);
if (!Number.isInteger(timeoutMs) || timeoutMs < 30000 || timeoutMs > 900000) throw new Error('Deadline must be 30000–900000 ms');
for (const name of ['--headed', '--scheduling-probe']) {
  if (args.has(name) && !['true', 'false'].includes(args.get(name))) throw new Error(name + ' expects true|false');
}
const schedulingProbe = args.get('--scheduling-probe') === 'true';
const output = resolve(args.get('--output'));
mkdirSync(output, {recursive: true});
for (const name of ['report.json', 'progress.jsonl', 'terminal-original.json', 'samples']) {
  if (existsSync(resolve(output, name))) throw new Error('Refusing to overwrite retained memory evidence: ' + name);
}
mkdirSync(resolve(output, 'samples'));
const url = new URL(args.get('--url'));
for (const name of ['web_native_test', 'web_memory_test', 'web_residency_test', 'web_performance_test']) {
  if (url.searchParams.has(name)) throw new Error('Other private probes cannot share this replacement run');
}
url.searchParams.set('web_test', '1');
url.searchParams.set('web_memory_replacement_test', '1');
const hash = value => createHash('sha256').update(value).digest('hex');
const source = readFileSync(new URL(import.meta.url));
writeFileSync(resolve(output, 'harness-run_memory_replacement_lab.mjs'), source);
const started = performance.now();
const hostState = () => ({platform: os.platform(), arch: os.arch(), cpu_model: os.cpus()[0]?.model ?? null,
  logical_processors: os.cpus().length, load_average: os.loadavg(), total_host_bytes: os.totalmem(),
  free_host_bytes: os.freemem(), scope: 'Shared-host observations, not browser process RSS'});
const report = {schema: 'cybersand-web-memory-replacement-run-v1', status: 'running',
  browser: browserName, started_utc: new Date().toISOString(),
  harness_sha256: hash(source), build_info: null, sample_files: [], checks: [], console: [],
  page_errors: [], request_failures: [], host_start: hostState(),
  options: {url: url.toString(), timeout_ms: timeoutMs, scheduling_probe: schedulingProbe,
    headless: args.get('--headed') !== 'true'},
  scope: 'Exact served application and private native replacement probe. WASM capacity is not live native allocation, physical committed/resident memory or process RSS. Samples include native render copies, no GPU upload qualification. Shared-cloud evidence is not owner hardware acceptance.'};
const save = () => writeFileSync(resolve(output, 'report.json'), JSON.stringify(report, null, 2) + '\n');
const remaining = maximum => Math.max(1, Math.min(maximum, timeoutMs - (performance.now() - started)));
const check = (name, ok, details = {}) => {
  report.checks.push({name, ok: Boolean(ok), ...details}); save();
  if (!ok) throw new Error(name);
};
let resolveTerminal, rejectFatal;
const terminal = new Promise(resolvePromise => {resolveTerminal = resolvePromise;});
const fatal = new Promise((_, reject) => {rejectFatal = reject;});
fatal.catch(() => {});
const deadline = setTimeout(() => rejectFatal(new Error('Memory experiment host deadline exceeded')), timeoutMs);
let browser, page, closing = false;

try {
  save();
  for (const name of ['build-info.json', 'SHA256SUMS', 'web-application-source.json']) {
    const response = await fetch(new URL(name, url), {signal: AbortSignal.timeout(remaining(30000))});
    if (!response.ok) throw new Error('Missing served source seal: ' + name);
    const bytes = Buffer.from(await response.arrayBuffer());
    writeFileSync(resolve(output, 'served-' + name), bytes);
    report.seals ??= {};
    report.seals[name] = hash(bytes);
    if (name === 'build-info.json') {
      report.build_info = JSON.parse(bytes.toString('utf8'));
      report.response_headers = Object.fromEntries(response.headers);
    }
    if (name === 'web-application-source.json') report.application_source = JSON.parse(bytes.toString('utf8'));
  }
  check('known-export-profile', ['compat', 'threaded'].includes(report.build_info?.profile));
  check('sealed-source-includes-replacement-probe', Boolean(report.application_source?.inputs?.['scripts/web_memory_replacement_probe.gd']));
  const launch = {headless: report.options.headless, timeout: remaining(60000)};
  if (args.has('--executable')) launch.executablePath = resolve(args.get('--executable'));
  if (browserName === 'chromium') launch.args = ['--no-sandbox', '--use-angle=swiftshader',
    '--enable-unsafe-swiftshader', '--disable-dev-shm-usage'];
  else launch.firefoxUserPrefs = {'webgl.force-enabled': true, 'webgl.disabled': false, 'gfx.webrender.software': true};
  report.launch_options = launch; save();
  browser = await Promise.race([({chromium, firefox}[browserName]).launch(launch), fatal]);
  report.browser_version = browser.version();
  const context = await browser.newContext({viewport: {width: 640, height: 400}, deviceScaleFactor: 1});
  page = await context.newPage();
  page.on('console', message => {
    if (report.console.length < 512) report.console.push({type: message.type(), text: message.text()});
    else report.console_dropped = (report.console_dropped ?? 0) + 1;
  });
  page.on('pageerror', error => {report.page_errors.push(String(error)); save();});
  page.on('requestfailed', request => {
    if (report.request_failures.length < 128) report.request_failures.push({url: request.url(), error: request.failure()});
  });
  page.on('crash', () => {report.crashed = true; save(); rejectFatal(new Error('Browser page crashed'));});
  browser.on('disconnected', () => {
    if (!closing) {report.disconnected = true; save(); rejectFatal(new Error('Browser disconnected'));}
  });
  await page.exposeFunction('__retainMemoryReplacement', event => {
    const received = {received_host_wall_ms: performance.now() - started, ...event};
    appendFileSync(resolve(output, 'progress.jsonl'), JSON.stringify(received) + '\n');
    if (event.kind === 'progress') {
      report.progress_events = (report.progress_events ?? 0) + 1;
      if (report.progress_events > 128 || (event.original?.sample && report.sample_files.length >= 36)) {
        rejectFatal(new Error('Replacement publication exceeded the admitted six-round bounds')); return;
      }
      report.latest_progress = event.original;
      report.latest_browser_boundary = event.browser;
      if (event.original?.sample) {
        const filename = 'samples/' + String(report.sample_files.length + 1).padStart(3, '0') + '.json';
        const bytes = JSON.stringify(event.original.sample, null, 2) + '\n';
        writeFileSync(resolve(output, filename), bytes, {flag: 'wx'});
        report.sample_files.push({file: filename, sha256: hash(bytes),
          round: event.original.sample.round, extent: event.original.sample.extent,
          wave: event.original.sample.wave, sample_wall_usec: event.original.sample.sample_wall_usec,
          received_host_wall_ms: received.received_host_wall_ms});
      }
      save();
    } else if (event.kind === 'terminal') {
      const bytes = JSON.stringify(event.original, null, 2) + '\n';
      writeFileSync(resolve(output, 'terminal-original.json'), bytes, {flag: 'wx'});
      report.terminal_file = {file: 'terminal-original.json', sha256: hash(bytes)};
      report.final_browser_boundary = event.browser;
      save(); resolveTerminal(event.original);
    }
  });
  await page.addInitScript(({enabled}) => {
    const safeBytes = value => Number.isSafeInteger(value) && value > 0 ? value : null;
    let rafLast = null, rafSamples = [], timerSamples = [], rafDropped = 0, timerDropped = 0;
    let stopped = false;
    const push = (values, value, kind) => {
      if (values.length < 4096) values.push(value);
      else if (kind === 'raf') rafDropped++; else timerDropped++;
    };
    if (enabled) {
      const frame = now => {
        if (stopped) return;
        if (rafLast !== null) push(rafSamples, now - rafLast, 'raf');
        rafLast = now; requestAnimationFrame(frame);
      };
      requestAnimationFrame(frame);
      const timer = () => {
        const requested = performance.now();
        setTimeout(() => {
          if (stopped) return;
          push(timerSamples, Math.max(0, performance.now() - requested - 50), 'timer'); timer();
        }, 50);
      };
      timer();
    }
    const snapshot = () => {
      let capacity = null, limit = null;
      try {
        if (typeof engine !== 'undefined') {
          capacity = safeBytes(engine.rtenv?.HEAPU8?.buffer?.byteLength);
          limit = safeBytes(engine.rtenv?.getHeapMax?.());
        }
      } catch { /* An uninitialized or unsupported counter remains unavailable. */ }
      const result = {browser_now_ms: performance.now(), user_agent: navigator.userAgent,
        hardware_concurrency: navigator.hardwareConcurrency, isolated: crossOriginIsolated,
        visibility: document.visibilityState, wasm_linear_capacity_bytes: capacity,
        wasm_linear_limit_bytes: limit,
        javascript_heap: performance.memory ? {used_bytes: safeBytes(performance.memory.usedJSHeapSize),
          capacity_bytes: safeBytes(performance.memory.totalJSHeapSize)} : null,
        browser_process_rss_bytes: null,
        memory_scope: 'WASM addressable capacity, browser-reported JS heap and unavailable process RSS are distinct. None supplies live native bytes or physical committed memory.'};
      if (enabled) {
        result.scheduling = {raf_interval_samples_ms: rafSamples, timer_lateness_samples_ms: timerSamples,
          raf_dropped: rafDropped, timer_dropped: timerDropped,
          scope: 'Optional scheduling proxy since previous publication, capped at 4096 samples per channel. RAF opportunities are not simulation ticks or GPU completion; intervals may span publication boundaries.'};
        rafSamples = []; timerSamples = []; rafDropped = 0; timerDropped = 0;
      }
      return result;
    };
    for (const [property, kind] of [['cybersandMemoryReplacementProgress', 'progress'],
      ['cybersandMemoryReplacementProbe', 'terminal']]) {
      let current;
      Object.defineProperty(window, property, {configurable: true, get() {return current;},
        set(value) {
          current = value;
          const browser = snapshot();
          if (kind === 'terminal') stopped = true;
          window.__retainMemoryReplacement({kind, original: value, browser}).catch(() => {});
        }});
    }
  }, {enabled: schedulingProbe});
  await Promise.race([page.goto(url.toString(), {waitUntil: 'domcontentloaded', timeout: remaining(120000)}), fatal]);
  const result = await Promise.race([terminal, fatal]);
  check('terminal-native-replacement-success', result.schema === 'cybersand-web-memory-replacement-v1'
    && result.terminal === true && result.ok === true && result.cancelled === false
    && Array.isArray(result.failures) && result.failures.length === 0);
  check('probe-sources-match-sealed-inputs', [
    ['replacement_probe_sha256', 'scripts/web_memory_replacement_probe.gd'],
    ['envelope_probe_sha256', 'scripts/web_memory_probe.gd'],
    ['fixture_sha256', 'tests/fixtures/persistent_area_native_fixture.gd'],
    ['worker_benchmark_sha256', 'scripts/worker_benchmark.gd'],
  ].every(([key, path]) => typeof result.source_files?.[key] === 'string'
    && result.source_files[key] === report.application_source.inputs[path]));
  check('embedded-source-manifest-matches-served-seal', result.source_identity?.kind === 'embedded_application_source_manifest'
    && result.source_identity.manifest_sha256 === report.seals['web-application-source.json']
    && result.source_identity.source_commit === report.build_info.source_commit);
  check('bounded-rounds-and-complete-corpus', Number.isInteger(result.requested_rounds)
    && result.requested_rounds >= 2 && result.requested_rounds <= 6
    && result.expected_samples === result.requested_rounds * 6
    && result.completed_samples === result.expected_samples
    && result.samples?.length === result.expected_samples
    && result.rounds?.length === result.requested_rounds && result.rounds.every(row => row.complete));
  const identities = new Set();
  for (const sample of result.samples) {
    const side = sample.extent?.[0];
    identities.add(JSON.stringify([sample.round, side, sample.wave]));
    check('sample-' + sample.round + '-' + side + '-' + sample.wave, sample.ok === true
      && [512, 1024, 2048].includes(side) && sample.extent[1] === side
      && Number.isInteger(sample.round) && sample.round >= 0 && sample.round < result.requested_rounds
      && typeof sample.wave === 'boolean' && sample.completed_ticks === 3
      && sample.full_render_bytes === side * side * 2 && sample.render_channels === 2
      && Number.isInteger(sample.workers) && sample.workers > 0
      && (report.build_info.profile !== 'compat' || sample.workers === 1));
  }
  check('unique-complete-fixture-identities', identities.size === result.expected_samples);
  check('each-progress-sample-retained-once', report.sample_files.length === result.samples.length
    && report.sample_files.every((row, index) => JSON.stringify(JSON.parse(readFileSync(resolve(output, row.file), 'utf8')))
      === JSON.stringify(result.samples[index])));
  check('thread-profile-matches-native-probe', result.web === true
    && result.threaded === (report.build_info.profile === 'threaded'));
  const errors = report.console.filter(row => row.type === 'error' || /SCRIPT ERROR|SHADER ERROR/.test(row.text));
  check('no-runtime-errors', report.page_errors.length === 0 && errors.length === 0, {errors});
  report.status = 'completed';
  report.replacement_summary = {requested_rounds: result.requested_rounds,
    completed_samples: result.completed_samples, largest_sample_wall_usec: result.largest_sample_wall_usec,
    largest_sample_identity: result.largest_sample_identity, wall_usec: result.wall_usec,
    before: result.before, after_all_retired: result.after_all_retired,
    retired_memory_change: result.retired_memory_change ?? null,
    progress_publication_usec: result.progress_publication_usec,
    scope: 'Complete repeated capacity observations; no automatic leak verdict. Largest sample wall time includes yields and is not maximum uninterrupted work.'};
} catch (error) {
  report.status = 'failed'; report.error = {message: String(error), stack: error.stack};
  process.exitCode = 1;
} finally {
  clearTimeout(deadline);
  report.host_end = hostState(); report.total_wall_ms = performance.now() - started; save();
  closing = true;
  if (browser) await browser.close().catch(() => {});
}
console.log(JSON.stringify({status: report.status, source: report.build_info?.source_commit,
  profile: report.build_info?.profile, browser: browserName, samples: report.sample_files.length,
  error: report.error?.message ?? null}));
