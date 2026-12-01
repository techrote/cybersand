import assert from 'node:assert/strict';
import {test} from 'node:test';
import vm from 'node:vm';
import {browserSchedulingProbeBootstrap} from './performance_lab_browser.mjs';

function environment({longtasks = false, ...options} = {}) {
  let time = 1000, nextId = 1, observer;
  const raf = new Map(), timers = new Map(), listeners = new Map();
  const listen = (name, callback) => {
    if (!listeners.has(name)) listeners.set(name, new Set());
    listeners.get(name).add(callback);
  };
  const unlisten = (name, callback) => listeners.get(name)?.delete(callback);
  class Observer {
    static supportedEntryTypes = longtasks ? ['longtask'] : [];
    constructor(callback) { this.callback = callback; this.entries = []; observer = this; }
    observe() { this.active = true; }
    disconnect() { this.active = false; }
    takeRecords() { const records = this.entries; this.entries = []; return records; }
  }
  const sandbox = {
    Float64Array, performance: {now: () => time},
    document: {visibilityState: 'visible', addEventListener: listen, removeEventListener: unlisten},
    addEventListener: listen, removeEventListener: unlisten,
    requestAnimationFrame: callback => { const id = nextId++; raf.set(id, callback); return id; },
    cancelAnimationFrame: id => raf.delete(id),
    setTimeout: (callback, delay) => { const id = nextId++; timers.set(id, {callback, at: time + delay}); return id; },
    clearTimeout: id => timers.delete(id), PerformanceObserver: Observer,
    cybersand: {scene: 'main', uptime_ms: 200, observation_clock: {sequence: 1},
      process_frames: 40, frames_drawn: 39, physics_ticks_per_second: 60, max_physics_steps_per_frame: 2,
      main_paused: true, native: {tick: 10, generation: 3, worker_capacity: 4, worker_participation: 2},
      owner_status: {synchronous_turns: 50}, actors: {physical_tick: 8, actor_session_id: '18446744073709551615', actor_epoch: 4},
      last_uploaded_revision: 5, last_uploaded_render_snapshot_serial: 20},
    engine: {rtenv: {PThread: {runningWorkers: [1, 2, 3], unusedWorkers: [4, 5], pthreads: {a: 1, b: 2}}}},
  };
  const context = vm.createContext(sandbox);
  vm.runInContext(`(${browserSchedulingProbeBootstrap.toString()})(${JSON.stringify(options)})`, context);
  const api = context.__cybersandPerfScheduling;
  const clone = value => JSON.parse(JSON.stringify(value));
  return {
    context, api,
    read: () => clone(api.read()), stop: () => clone(api.stop()),
    frame(at) {
      time = at;
      const callbacks = [...raf.values()]; raf.clear();
      for (const callback of callbacks) callback(at);
    },
    timer(at) {
      time = at;
      const due = [...timers.entries()].filter(([, entry]) => entry.at <= time);
      for (const [id, entry] of due) { timers.delete(id); entry.callback(); }
      return due.length;
    },
    setTime(at) { time = at; },
    fire(name, event = {}) { for (const listener of listeners.get(name) ?? []) listener({type: name, ...event}); },
    longtask(startTime, duration, buffered = false) {
      const entry = {startTime, duration};
      if (buffered) observer.entries.push(entry);
      else observer.callback({getEntries: () => [entry]});
    },
    pending: () => ({raf: raf.size, timers: timers.size}),
  };
}

test('each measurement window excludes startup and earlier-condition callback history', () => {
  const env = environment();
  assert.deepEqual(env.pending(), {raf: 0, timers: 0});
  env.api.start('first');
  env.frame(1016); env.frame(1032); env.frame(1064);
  const first = env.stop();
  assert.equal(first.raf_callbacks, 3);
  assert.deepEqual(first.raf_interval_ms.samples_ms, [16, 32]);
  assert.deepEqual(env.pending(), {raf: 0, timers: 0});
  env.setTime(6000); env.api.start('second');
  env.frame(6016); env.frame(6032);
  const second = env.stop();
  assert.deepEqual(second.raf_interval_ms.samples_ms, [16]);
  assert.equal(second.label, 'second');
});

test('OFF-arm endpoint reads start no timers and lightweight input status has no timing histories', () => {
  const env = environment();
  assert.equal(env.api.endpoint().application.native_ticks, 10);
  assert.deepEqual(env.pending(), {raf: 0, timers: 0});
  env.api.start(); env.api.armInput('pause', {witness: 'pause-state'});
  assert.equal(env.api.inputStatus().armed_label, 'pause');
  env.fire('pointerup', {target: {tagName: 'canvas'}, timeStamp: 1000});
  const status = JSON.parse(JSON.stringify(env.api.inputStatus()));
  assert.equal(status.armed_label, null);
  assert.deepEqual(Object.keys(status.events[0]), ['label', 'status', 'witness', 'event_to_witness_plus_two_raf_ms']);
  env.stop();
});

test('bounded rings disclose truncation and preserve all-sample maximum separately', () => {
  const env = environment({capacity: 16}); env.api.start();
  let time = 1000;
  env.frame(time);
  time += 500; env.frame(time);
  for (let interval = 1; interval <= 20; interval++) { time += interval; env.frame(time); }
  const stats = env.stop().raf_interval_ms;
  assert.equal(stats.total_count, 21);
  assert.equal(stats.retained_count, 16);
  assert.equal(stats.truncated, true);
  assert.equal(stats.max_all, 500);
  assert.equal(stats.max, 20);
  assert.deepEqual(stats.samples_ms, Array.from({length: 16}, (_, i) => i + 5));
  assert.equal(stats.p50, 12); assert.equal(stats.p95, 20); assert.equal(stats.p99, 20);
  assert.equal(stats.percentile_scope, 'last retained samples only');
});

test('timer probe measures lateness without a catch-up burst after blockage', () => {
  const env = environment();
  env.context.cybersand.observation_phase_costs = {
    inspection_ms: 12.375, control_collection_ms: 0,
    serialization_ms: 1.125, bridge_publication_ms: 2.5,
  };
  env.api.start();
  assert.equal(env.timer(1016), 1);
  assert.equal(env.timer(1100), 1);
  assert.equal(env.timer(1100), 0);
  const result = env.stop();
  assert.deepEqual(result.timer_lateness_ms.samples_ms, [0, 68]);
  assert.deepEqual(result.timer_interval_ms.samples_ms, [84]);
  assert.equal(result.pool_samples[0].running_entries, 3);
  assert.match(result.scopes.workers, /not executing workers/);
  const completed = result.subsampled_completed_phases.samples[0];
  assert.equal(completed.previous_observer_inspection_ms, 12.375);
  assert.equal(completed.previous_observer_control_collection_ms, 0);
  assert.equal(completed.previous_observer_serialization_ms, 1.125);
  assert.equal(completed.previous_observer_bridge_publication_ms, 2.5);
  assert.match(result.subsampled_completed_phases.scope, /previous completed application observation/);
  env.context.cybersand.observation_phase_costs = {
    inspection_ms: '12.375', serialization_ms: Infinity,
  };
  env.api.start('missing-or-invalid-observer-phases'); env.timer(1116);
  const absent = env.stop().subsampled_completed_phases.samples[0];
  for (const name of ['inspection', 'control_collection', 'serialization', 'bridge_publication']) {
    assert.equal(absent['previous_observer_' + name + '_ms'], null);
  }
});

test('Long Tasks support absence is unavailable, while boundary tasks retain clipped overlap', () => {
  const absent = environment(); absent.api.start();
  assert.equal(absent.stop().longtasks.overlap_ms, null);
  const env = environment({longtasks: true}); env.api.start();
  env.setTime(1080); env.longtask(970, 100);
  env.longtask(1040, 80, true);
  env.setTime(1100);
  const tasks = env.stop().longtasks;
  assert.equal(tasks.supported, true);
  assert.deepEqual(tasks.overlap_ms.samples_ms, [70, 60]);
  assert.deepEqual(tasks.full_duration_ms.samples_ms, [100, 80]);
  assert.equal(tasks.boundary_clipped_entries, 2);
});

test('application deltas use observer time and freeze when the window ends', () => {
  const env = environment(); env.api.start();
  env.context.cybersand.uptime_ms = 700;
  env.context.cybersand.native.tick = 20;
  env.context.cybersand.process_frames = 45;
  env.context.cybersand.frames_drawn = 43;
  env.setTime(1800);
  const result = env.stop();
  assert.equal(result.wall_ms, 800);
  assert.equal(result.application_observation_interval_ms, 500);
  assert.equal(result.application_rates.native_ticks.per_second, 20);
  assert.equal(result.application_rates.process_callbacks.per_second, 10);
  assert.equal(result.application_rates.engine_frames_drawn.per_second, 8);
  assert.equal(result.application_rates.physics_callbacks.per_second, null);
  env.context.cybersand.native.tick = 100;
  env.context.document.visibilityState = 'hidden';
  assert.deepEqual(env.read(), result);
});

test('scene or native generation changes invalidate rate comparisons', () => {
  const env = environment(); env.api.start();
  env.context.cybersand.native.generation++;
  env.context.cybersand.native.tick = 100;
  env.context.cybersand.uptime_ms = 1200;
  const result = env.stop();
  assert.equal(result.same_world, false);
  assert.equal(result.application_rates.native_ticks.completed, null);
});

test('optional native task-claimant dictionaries retain their own tick and world identity', () => {
  const env = environment();
  env.context.cybersand.native.worker_participation = {world_generation: 3, completed_tick: 9, workers_observed: 4};
  env.api.start();
  const first = env.stop().application_start;
  assert.equal(first.native_task_claimants_last_sample, 4);
  assert.equal(first.native_task_claimant_sample_tick, 9);
  env.context.cybersand.native.worker_participation.world_generation = 2;
  env.api.start();
  assert.equal(env.stop().application_start.native_task_claimants_last_sample, null);
  env.context.cybersand.native.worker_participation = {};
  env.api.start();
  assert.equal(env.stop().application_start.native_task_claimants_last_sample, null);
});

test('actor step rate requires a lossless unchanged actor session and epoch independent of the World', () => {
  const env = environment(); env.api.start();
  env.context.cybersand.actors.physical_tick = 18;
  env.context.cybersand.uptime_ms = 1200;
  assert.equal(env.stop().application_rates.actor_physics_steps.per_second, 10);
  env.api.start();
  env.context.cybersand.actors.actor_epoch++;
  env.context.cybersand.actors.physical_tick = 30;
  env.context.cybersand.uptime_ms = 2200;
  const replaced = env.stop();
  assert.equal(replaced.same_world, true);
  assert.equal(replaced.same_actor_owner, false);
  assert.equal(replaced.application_rates.actor_physics_steps.completed, null);
  env.context.cybersand.actors.actor_session_id = 2 ** 54;
  env.api.start();
  assert.equal(env.stop().application_start.actor_owner_identity, null);
  env.context.cybersand.actors.actor_session_id = '18446744073709551615';
  env.context.cybersand.actors.actor_epoch = '9007199254740993';
  env.api.start();
  assert.equal(env.stop().application_start.actor_owner_identity.epoch, '9007199254740993');
});

test('input probe observes a real listener, delayed revision witness and two later RAFs', () => {
  const env = environment(); env.api.start('input');
  env.api.armInput('paused-paint');
  env.fire('pointerup', {target: {tagName: 'CANVAS'}, timeStamp: 997, isTrusted: true});
  env.frame(1016);
  env.context.cybersand.last_uploaded_revision = 6;
  env.context.cybersand.observation_clock.sequence++;
  env.frame(1032); env.frame(1048); env.frame(1064);
  const row = env.stop().input_events[0];
  assert.equal(row.event_timestamp_to_listener_ms, 3);
  assert.equal(row.first_raf_after_event_ms, 16);
  assert.equal(row.witness_observed_ms, 32);
  assert.equal(row.event_to_witness_plus_two_raf_ms, 64);
  assert.equal(row.status, 'observed');
  assert.equal(row.before.paused, true);
});

test('input replacement and incomplete windows cannot be reported as latency passes', () => {
  const env = environment(); env.api.start();
  env.api.armInput('replace');
  env.fire('pointerup', {target: {tagName: 'canvas'}, timeStamp: 1000});
  env.context.cybersand.native.generation++;
  env.frame(1016);
  env.api.armInput('pending');
  env.fire('pointerup', {target: {tagName: 'canvas'}, timeStamp: 1016});
  const rows = env.stop().input_events;
  assert.equal(rows[0].status, 'invalidated-by-scene-or-world-replacement');
  assert.equal(rows[1].status, 'window-ended-before-witness');
  assert.equal(rows[0].event_to_witness_plus_two_raf_ms, null);
  assert.equal(rows[1].event_to_witness_plus_two_raf_ms, null);
});

test('overlap is refused, visibility is recorded, and disposal removes callbacks', () => {
  const env = environment(); env.api.start();
  assert.throws(() => env.api.start(), /Finish the active/);
  env.context.document.visibilityState = 'hidden'; env.fire('visibilitychange');
  assert.equal(env.stop().hidden_transitions, 1);
  env.api.dispose();
  assert.throws(() => env.api.start(), /disposed/);
  assert.deepEqual(env.pending(), {raf: 0, timers: 0});
});
