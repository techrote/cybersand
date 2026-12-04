// Test-harness-only observation. Do not alter contender navigation, storage or
// launcher deadlines. Worker events from Playwright are not constructor receipts.
import {performance} from 'node:perf_hooks';

export function monitorContenderLaunch(page, report, {now = () => performance.now(),
  observationMs = 2000, limit = 128} = {}) {
  const start = now();
  const evidence = {schema: 'cybersand-contender-launch-v1', events: [], omitted: 0,
    snapshot: null, snapshot_error: null, scope: 'Contender-local harness events; terminal snapshot only; not an original UX-lab replay.'};
  report.contender_launch_diagnostics = evidence;
  const handlers = [];
  const mark = (event, details = {}) => {
    if (evidence.events.length < limit) evidence.events.push({event, elapsed_ms: now() - start, ...details});
    else ++evidence.omitted;
  };
  const on = (event, listener) => { page.on(event, listener); handlers.push([event, listener]); };
  const path = url => { try { return new URL(url).pathname.slice(0, 240); } catch { return '<unknown>'; } };
  const requestIds = new WeakMap();
  let nextRequest = 0;
  on('request', request => { const id = ++nextRequest; requestIds.set(request, id);
    mark('request', {id, path: path(request.url()), type: request.resourceType()}); });
  on('requestfinished', request => mark('requestfinished', {id: requestIds.get(request) ?? null}));
  on('requestfailed', request => mark('requestfailed', {id: requestIds.get(request) ?? null,
    error: String(request.failure()?.errorText ?? '').slice(0, 240)}));
  for (const event of ['domcontentloaded', 'load', 'crash', 'close']) on(event, () => mark(event));
  on('worker', worker => mark('playwright-worker', {path: path(worker.url())}));
  mark('monitor-attached');
  let finished = false;
  return {
    mark,
    async finish(outcome) {
      if (finished) return;
      finished = true;
      evidence.outcome = outcome;
      mark('launch-terminal', {outcome});
      for (const [event, listener] of handlers) page.off(event, listener);
      if (page.isClosed()) { evidence.snapshot_error = 'page-closed'; return; }
      let timer;
      try {
        evidence.snapshot = await Promise.race([
          page.evaluate(() => {
            const observer = window.__cybersandBrowser;
            const state = window.cybersand;
            let runtime = null;
            try { runtime = typeof engine === 'undefined' ? null : engine?.rtenv ?? null; } catch {}
            const samples = observer?.memory_samples ?? [];
            const first = predicate => samples.find(predicate) ?? null;
            const loader = document.getElementById('status-progress');
            return {ready_state: document.readyState, visibility: document.visibilityState,
              focused: document.hasFocus(), cross_origin_isolated: window.crossOriginIsolated,
              shared_array_buffer: typeof SharedArrayBuffer === 'function', scene: state?.scene ?? null,
              process_frames: state?.process_frames ?? null, native: state?.native?.available ?? null,
              worker_attempts: observer?.worker_constructor_attempts ?? null,
              worker_successes: observer?.workers_created ?? null,
              worker_exceptions: observer?.worker_constructor_exceptions ?? null,
              worker_attempt_events: (observer?.worker_constructor_events ?? []).slice(0, 64),
              worker_errors: (observer?.worker_errors ?? []).slice(0, 64),
              loader_progress: loader ? {value: loader.value, max: loader.max} : null,
              runtime_present: runtime !== null, called_run: runtime?.calledRun ?? null,
              runtime_initialized: runtime?.runtimeInitialized ?? null,
              first_sampled_scene: first(row => row.scene != null),
              first_sampled_generation: first(row => row.generation != null),
              first_sampled_memory: first(row => row.wasm_linear_memory_bytes != null),
              startup_frontier: window.__csStartupFrontier ?? null,
              startup_notice: document.getElementById('status-notice')?.textContent?.slice(0, 1024) ?? null,
              wasm_compile_instantiate_phases: window.__csStartupFrontier ? 'generated startup hooks; combined compile/instantiate operations, not separate compiler phases' : 'not directly observed'};
          }),
          new Promise((_, reject) => { timer = setTimeout(() => reject(new Error('terminal snapshot deadline')), observationMs); }),
        ]);
      } catch (error) { evidence.snapshot_error = String(error).slice(0, 320); }
      finally { clearTimeout(timer); }
    },
  };
}
