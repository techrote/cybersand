import {test} from 'node:test';
import assert from 'node:assert/strict';
import {pixelFilter, profileSummary, storageSummary, displaySummary, browserDetails} from './browser_shell.mjs';

test('only explicit presentation values are admitted, without changing other query options', () => {
  assert.equal(pixelFilter('?render_quality=detailed&pixel_filter=smooth', 'crisp'), 'smooth');
  assert.equal(pixelFilter('?pixel_filter=unexpected', 'smooth'), 'smooth');
  assert.equal(pixelFilter('?pixel_filter=unexpected', 'unexpected'), 'crisp');
  assert.equal(pixelFilter('?pixel_filter=crisp', 'smooth'), 'crisp');
});

test('unacknowledged and unsaved profiles never become saved through storage protection', () => {
  const profile = {session_id: 'private-session', ready: true, durable_generation: 4,
    areas: {A: {dirty: false}}, resident_clock_dirty: false};
  const state = {persistent_areas: profile, capabilities: {storage: {persisted: true}}};
  assert.equal(profileSummary(state).status, 'acknowledged');
  assert.equal(profileSummary({...state, persistent_areas: {...profile, publication_uncertain: true}}).status, 'uncertain');
  assert.equal(profileSummary({...state, persistent_areas: {...profile, quarantined: true}}).status, 'refused');
  assert.equal(profileSummary({...state, persistent_areas: {...profile, busy: true}}).status, 'busy');
  assert.equal(profileSummary({...state, persistent_areas: {...profile, resident_clock_dirty: true}}).status, 'dirty');
  assert.equal(profileSummary({...state, persistent_areas: {...profile, areas: {A: {dirty: false}, B: {dirty: true}}}}).status, 'dirty');
  assert.equal(profileSummary({...state, persistent_areas: {...profile, ready: false}}).status, 'unavailable');
  assert.equal(profileSummary({...state, persistent_areas: {...profile, durable_generation: -1}}).status, 'unavailable');
  assert.equal(profileSummary({}).status, 'session');
});

test('storage reports capabilities, eviction protection and isolation separately', () => {
  const supported = {secure_context: true, indexed_db: true, web_locks: true,
    storage: {available: true, persisted: false}};
  assert.equal(storageSummary(supported).status, 'evictable');
  assert.equal(storageSummary(supported).can_request, true);
  assert.equal(storageSummary({...supported, storage: {available: true, persisted: true}}).status, 'protected');
  assert.equal(storageSummary({...supported, secure_context: false}).can_request, false);
  assert.equal(storageSummary({...supported, web_locks: false}).status, 'unavailable');
  assert.equal(storageSummary({...supported, storage: {error: 'denied'}}).status, 'unavailable');
  assert.equal(storageSummary(supported, true).status, 'isolated');
  assert.equal(storageSummary(supported, true).can_request, false);
  assert.equal(storageSummary(null).status, 'starting');
});

test('crisp interpolation does not imply integer or native-world pixel scale', () => {
  assert.equal(displaySummary(1280, 800, 1280, 800, 1).integer_device_scale, true);
  assert.equal(displaySummary(1280, 800, 1280, 800, 2).integer_device_scale, true);
  assert.equal(displaySummary(1280, 800, 1600, 1000, 1).integer_device_scale, false);
  assert.equal(displaySummary(1280, 800, 640, 400, 1).integer_device_scale, false);
  assert.equal(displaySummary(0, 0, 0, 0, 1).integer_device_scale, false);
});

test('owner browser details retain source/native identity but exclude private observer contents', () => {
  const identity = {schema: 'cybersand-web-browser-identity-v1', profile: 'threaded',
    source_commit: 'a'.repeat(40), source_tree: 'b'.repeat(40), source_dirty: false,
    application_inputs_sha256: 'c'.repeat(64), native_sha256: 'd'.repeat(64), godot: '4.7'};
  const state = {uptime_ms: 12000, process_frames: 35, fps: 3, extent: [512, 512], main_paused: false,
    persistent_areas: {session_id: 'secret-session-id', profile: 'private-design-name',
      ready: true, durable_generation: 3, areas: {A: {dirty: true}}},
    imported_document: {text: 'private-authored-content'}, capabilities: {storage: {usage: 512, quota: 4096}}};
  const report = browserDetails(identity, state, {collected_at: 'fixed-time', origin: 'http://localhost:8002',
    display: displaySummary(1280, 800, 1280, 800), pixel_filter: 'crisp'});
  assert.equal(report.identity.native_sha256, identity.native_sha256);
  assert.equal(report.storage.persistent_profile_status, 'dirty');
  assert.equal(report.storage.acknowledged_generation, 3);
  assert.equal(report.last_application_observation.process_callbacks, 35);
  assert.equal(report.last_application_observation.uptime_ms, 12000);
  for (const secret of ['secret-session-id', 'private-design-name', 'private-authored-content'])
    assert.equal(JSON.stringify(report).includes(secret), false);
  assert.match(report.observation_scope, /not an Engine Lab timing capture/);
});

test('runtime details distinguish unknown capacity from idle workers and omit unrelated data', async () => {
  const {runtimeSummary} = await import('./browser_shell.mjs');
  assert.equal(runtimeSummary({},null).native_workers,null);
  const live = runtimeSummary({native:{native_workers:6}}, {pthread_metadata:{running:0,unused:32},
    wasm_linear_capacity_bytes:300154880, frame_queue:{mode:'bounded',submitted:117,deferred:3},
    userfs:'transient', private_data:'secret'});
  assert.deepEqual(live,{native_workers:6,wasm_capacity_bytes:300154880,running_pthreads:0,
    idle_pthreads:32,gpu_queue:'bounded',deferred_frames:3,submitted_frames:117,userfs:'transient'});
});
