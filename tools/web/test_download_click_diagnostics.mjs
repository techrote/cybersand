import assert from 'node:assert/strict';
import {test} from 'node:test';
import {setImmediate} from 'node:timers/promises';
import {readFileSync} from 'node:fs';
import {downloadWithClick} from './download_click_diagnostics.mjs';

const deferred = () => {
  let resolve, reject;
  const promise = new Promise((yes, no) => { resolve = yes; reject = no; });
  return {promise, resolve, reject};
};

test('starts the unchanged event bound before one real click; requires both acknowledgements', async () => {
  const event = deferred(), click = deferred(), report = {}, calls = [];
  const options = {timeout: 8245.886370999971, polling: 100};
  const download = {saveAs() { throw Error('helper must not replace byte/save checks'); }};
  let clock = 100, completed = false;
  const result = downloadWithClick({report, options, label: 'restored.cybersand', now: () => clock,
    page: {waitForEvent(name, received) {
      calls.push('event'); assert.equal(name, 'download'); assert.equal(received, options);
      return event.promise;
    }}, click: () => { calls.push('click'); return click.promise; }});
  result.then(() => { completed = true; });
  await setImmediate();
  assert.deepEqual(calls, ['event', 'click']);
  clock = 104; event.resolve(download);
  await setImmediate();
  assert.equal(completed, false);
  clock = 107; click.resolve();
  assert.equal(await result, download);
  assert.deepEqual(report.download_click_diagnostics.attempts[0], {
    label: 'restored.cybersand', started_ms: 100, timeout_ms: options.timeout,
    event_status: 'completed', click_status: 'completed', outcome: 'completed',
    click_started_ms: 0, event_finished_ms: 4, click_finished_ms: 7,
  });
  assert.equal(options.timeout, 8245.886370999971);
});

test('event timeout propagates while click is pending; later click rejection is handled', async () => {
  const event = deferred(), click = deferred(), report = {};
  const timeout = Error('original download timeout'), late = Error('later click failure');
  const result = downloadWithClick({report, options: {timeout: 30000}, label: 'profile.json',
    page: {waitForEvent: () => event.promise}, click: () => click.promise});
  const rejected = assert.rejects(result, error => error === timeout);
  await setImmediate();
  event.reject(timeout);
  await rejected;
  const row = report.download_click_diagnostics.attempts[0];
  assert.equal(row.outcome, 'failed');
  assert.equal(row.event_status, 'failed');
  assert.equal(row.click_status, 'pending');
  click.reject(late);
  await setImmediate();
  assert.equal(row.click_status, 'failed');
  assert.equal(row.event_error, String(timeout));
  assert.equal(row.click_error, String(late));
  assert.equal(row.outcome, 'failed');
});

test('click failure propagates while event is pending; later event timeout is handled', async () => {
  const event = deferred(), report = {}, original = Error('original UI failure');
  let clicks = 0;
  const result = downloadWithClick({report, options: {timeout: 1}, label: 'late.cybersand',
    page: {waitForEvent: () => event.promise}, click: () => { ++clicks; throw original; }});
  await assert.rejects(result, error => error === original);
  const row = report.download_click_diagnostics.attempts[0];
  assert.equal(row.event_status, 'pending');
  event.reject(Error('event deadline after click failed'));
  await setImmediate();
  assert.equal(row.event_status, 'failed');
  assert.equal(row.outcome, 'failed');
  assert.equal(row.timeout_ms, 1);
  assert.equal(clicks, 1);
});

test('an observed download cannot substitute for failed ordinary click acknowledgement', async () => {
  const click = deferred(), report = {}, original = Error('frame acknowledgement timeout');
  const result = downloadWithClick({report, options: {timeout: 30000}, label: 'profile.json',
    page: {waitForEvent: async () => ({})}, click: () => click.promise});
  const rejected = assert.rejects(result, error => error === original);
  await setImmediate(); click.reject(original); await rejected;
  const row = report.download_click_diagnostics.attempts[0];
  assert.equal(row.event_status, 'completed');
  assert.equal(row.click_status, 'failed');
  assert.equal(row.outcome, 'failed');
});

test('synchronous event setup failure preserves original error and performs no click', async () => {
  const report = {}, original = Error('page already closed');
  let clicks = 0;
  await assert.rejects(downloadWithClick({report, options: {timeout: 30000}, label: 'closed',
    page: {waitForEvent() { throw original; }}, click: () => { ++clicks; }}),
  error => error === original);
  assert.equal(clicks, 0);
  const row = report.download_click_diagnostics.attempts[0];
  assert.equal(row.outcome, 'failed');
  assert.equal(row.event_status, 'failed');
  assert.equal(row.event_error, String(original));
  assert.equal(row.click_status, 'not-started');
});

test('failure report is saved before fallible browser diagnostic collection', () => {
  const source = readFileSync(new URL('./browser_smoke.mjs', import.meta.url), 'utf8');
  const caught = source.slice(source.lastIndexOf('} catch(error){'));
  assert.ok(caught.indexOf("report.status='failed'") < caught.indexOf('save();'));
  assert.ok(caught.indexOf('save();') < caught.indexOf("await snapshot('failure')"));
  assert.ok(source.includes("'download_click_diagnostics.mjs'"));
});
