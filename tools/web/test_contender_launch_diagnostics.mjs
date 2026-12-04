import {EventEmitter} from 'node:events';
import assert from 'node:assert/strict';
import {test} from 'node:test';
import {monitorContenderLaunch} from './contender_launch_diagnostics.mjs';

class MockPage extends EventEmitter {
  closed = false;
  isClosed() { return this.closed; }
  async evaluate() { return {worker_attempts: 2, worker_successes: 1}; }
}
const request = {url: () => 'https://example.test/game.wasm?ignored=1', resourceType: () => 'fetch'};

test('request correlation, worker observation, terminal snapshot and listener retirement', async () => {
  const page = new MockPage(), report = {};
  const monitor = monitorContenderLaunch(page, report, {now: () => 1});
  page.emit('request', request);
  page.emit('requestfinished', request);
  page.emit('worker', {url: () => 'https://example.test/worker.js'});
  await monitor.finish('launcher-ready');
  const evidence = report.contender_launch_diagnostics;
  assert.deepEqual(evidence.events.map(row => row.event), ['monitor-attached', 'request', 'requestfinished', 'playwright-worker', 'launch-terminal']);
  assert.equal(evidence.events[1].path, '/game.wasm');
  assert.equal(evidence.events[1].id, evidence.events[2].id);
  assert.equal(evidence.snapshot.worker_attempts, 2);
  assert.equal(evidence.snapshot.worker_successes, 1);
  assert.equal(page.listenerCount('request'), 0);
  await monitor.finish('ignored');
  assert.equal(evidence.outcome, 'launcher-ready');
});

test('bounded events, crash/close evidence and no evaluation after closed page', async () => {
  const page = new MockPage(), report = {};
  const monitor = monitorContenderLaunch(page, report, {limit: 4});
  page.emit('crash');
  page.closed = true;
  page.emit('close');
  for (let n = 0; n < 100; ++n) page.emit('request', request);
  await monitor.finish('launcher-failed');
  const evidence = report.contender_launch_diagnostics;
  assert.equal(evidence.events.length, 4);
  assert.ok(evidence.omitted > 0);
  assert.equal(evidence.snapshot_error, 'page-closed');
  assert.equal(evidence.outcome, 'launcher-failed');
});

test('snapshot hang and exception cannot replace original launcher outcome', async () => {
  for (const evaluate of [() => new Promise(() => {}), async () => { throw Error('closed execution context'); }]) {
    const page = new MockPage(), report = {};
    page.evaluate = evaluate;
    const monitor = monitorContenderLaunch(page, report, {observationMs: 5});
    await monitor.finish('launcher-failed');
    assert.equal(report.contender_launch_diagnostics.outcome, 'launcher-failed');
    assert.ok(report.contender_launch_diagnostics.snapshot_error);
  }
});
