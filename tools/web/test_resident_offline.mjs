import test from 'node:test';
import assert from 'node:assert/strict';
import {releaseIdentityDigest, residentPaintPoints, withResidentOffline,
  isExpectedResidentOfflineConsole, readBrowserReleaseIdentity} from './resident_offline_scenario.mjs';

const identity = {source_commit: 'a'.repeat(40), profile: 'compat', source_tree: 'b'.repeat(40),
  water_runtime: {sha256: 'c'.repeat(64), native_inputs: {one: 'd'.repeat(64)}},
  browser_shell: {assets: ['first', 'second']}};

test('release comparison includes nested identity without relying on object key order', () => {
  const reordered = {browser_shell: identity.browser_shell, water_runtime: identity.water_runtime,
    source_tree: identity.source_tree, profile: identity.profile, source_commit: identity.source_commit};
  assert.equal(releaseIdentityDigest(identity), releaseIdentityDigest(reordered));
  for (const changed of [{...identity, source_commit: 'e'.repeat(40)}, {...identity, profile: 'threaded'},
    {...identity, water_runtime: {...identity.water_runtime, sha256: 'f'.repeat(64)}},
    {...identity, browser_shell: {assets: ['second', 'first']}}, {...identity, additional: false}])
    assert.notEqual(releaseIdentityDigest(identity), releaseIdentityDigest(changed));
  for (const malformed of [null, [], {}, {...identity, profile: 'unknown'}, {...identity, count: NaN}])
    assert.throws(() => releaseIdentityDigest(malformed));
});

test('offline lifecycle restores online after an operation throws', async () => {
  const calls = [], evidence = {}, failure = new Error('owned callback failure');
  await assert.rejects(withResidentOffline({setOffline: async value => calls.push(value)}, evidence,
    async () => { throw failure; }), error => error === failure);
  assert.deepEqual(calls, [true, false]);
  assert.deepEqual(evidence, {offline_requested: true, offline_entered: true, online_restored: true,
    operation_error: {name: 'Error', message: 'owned callback failure'}});
});

test('entry failure still restores and restoration failure never claims success', async () => {
  const calls = [], evidence = {};
  await assert.rejects(withResidentOffline({setOffline: async value => {
    calls.push(value); if (value) throw new Error('entry refused');
  }}, evidence, async () => assert.fail('operation must not run')), /entry refused/);
  assert.deepEqual(calls, [true, false]);
  assert.equal(evidence.offline_entered, false);
  assert.equal(evidence.online_restored, true);
  const failedRestore = {};
  await assert.rejects(withResidentOffline({setOffline: async value => {
    if (!value) throw new Error('restore refused');
  }}, failedRestore, async () => 42), /restore refused/);
  assert.equal(failedRestore.online_restored, false);
  const both = {}, operationError = new Error('operation failed'), restoreError = new Error('restore failed');
  await assert.rejects(withResidentOffline({setOffline: async value => {
    if (!value) throw restoreError;
  }}, both, async () => { throw operationError; }), error => error instanceof AggregateError &&
    error.errors[0] === operationError && error.errors[1] === restoreError);
  assert.deepEqual(both.operation_error, {name: 'Error', message: 'operation failed'});
  assert.deepEqual(both.restoration_error, {name: 'Error', message: 'restore failed'});
  assert.equal(both.online_restored, false);
});

test('World gesture uses aspect-fitted content under CSS scaling', () => {
  const state = {world_view_rect: [0, 0, 1000, 800], camera: {size: [1000, 400]}, viewport: [1000, 800]};
  const points = residentPaintPoints(state, {x: 10, y: 20, width: 500, height: 400});
  assert.deepEqual(points, {from: {x: 150, y: 170}, to: {x: 220, y: 178}});
  assert.throws(() => residentPaintPoints({...state, camera: {size: [0, 400]}},
    {x: 0, y: 0, width: 500, height: 400}));
});

test('resource error classification requires exact proven probe URL and phase', () => {
  const probe = {url: 'http://127.0.0.1:8123/build-info.json?resident_offline_probe=owned',
    rejected: true, request_failed: true, timed_out: false};
  const report = {resident_offline: {http_probe: probe}};
  const item = {type: 'error', phase: 'resident-offline-http-control', location: {url: probe.url},
    text: 'Failed to load resource: net::ERR_INTERNET_DISCONNECTED'};
  assert.equal(isExpectedResidentOfflineConsole(item, report), true);
  for (const changed of [{...item, phase: 'ordinary-workbench'}, {...item, location: {url: 'other'}},
    {...item, text: 'Error: native exception'}, {...item, location: undefined}, {...item, type: 'warning'}])
    assert.equal(isExpectedResidentOfflineConsole(changed, report), false);
  for (const changed of [{...probe, rejected: false}, {...probe, request_failed: false}, {...probe, timed_out: true}])
    assert.equal(isExpectedResidentOfflineConsole(item, {resident_offline: {http_probe: changed}}), false);
});

test('release read refuses redirects, unexpected MIME and oversized identity bytes', async () => {
  const address = 'http://127.0.0.1:8123/build-info.json';
  const good = {status: 200, url: address, content_type: 'application/json; charset=utf-8', text: JSON.stringify(identity)};
  const read = value => readBrowserReleaseIdentity({evaluate: async () => value}, address, 1000);
  assert.equal((await read(good)).sha256, releaseIdentityDigest(identity));
  for (const changed of [{...good, status: 404}, {...good, url: address + '/other'},
    {...good, content_type: 'text/html'}, {...good, text: ' '.repeat(512*1024+1)}])
    await assert.rejects(read(changed), /unavailable or unexpected/);
});
