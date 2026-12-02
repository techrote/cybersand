import test from 'node:test';
import assert from 'node:assert/strict';
import {fileAdmission, recoveryAdvice, transferObservation, MAX_STAGED_BYTES} from './ux_files.mjs';
import {installAcknowledgementProbe} from './persistence_adversarial_scenarios.mjs';
const file = (name, size = 24, type = 'application/json') => ({name, size, type, arrayBuffer: async () => new ArrayBuffer(size)});
const profile = delta => ({persistent_areas: {ready: true, durable_generation: 7, areas: {}, ...delta}});

test('file inbox bounds and explicit importer selection', () => {
  assert.equal(fileAdmission(file('scene.CYBERSAND')), '');
  assert.equal(fileAdmission(file('ambiguous.json'), 1024, '.json'), '');
  assert.match(fileAdmission(file('ambiguous.json'), 1024, '.cyspbackup'), /import you chose accepts/);
  assert.match(fileAdmission(file('world.cyspbackup', 0)), /empty/);
  assert.match(fileAdmission(file('world.cyspbackup', MAX_STAGED_BYTES + 1)), /limit/);
  assert.match(fileAdmission(file('profile.json', 1025), 1024, '.json'), /limit/);
  assert.match(fileAdmission(file('world.json.exe')), /Stage a/);
  assert.match(fileAdmission({name: 'world.json', size: 5}), /local file/);
  assert.equal(fileAdmission(file('scene.png', 24, 'image/png'), 1024, 'image/*'), '');
});

test('save states retain application ACK, busy and recovery precedence', () => {
  assert.equal(recoveryAdvice(profile({})).code, 'acknowledged');
  assert.equal(recoveryAdvice(profile({durable_generation: 0})).code, 'not-ready');
  assert.equal(recoveryAdvice(profile({areas: {a: {dirty: true}}})).code, 'unsaved');
  assert.equal(recoveryAdvice(profile({busy: true, areas: {a: {dirty: true}}})).code, 'busy');
  assert.equal(recoveryAdvice(profile({publication_uncertain: true, busy: true})).code, 'uncertain');
  assert.equal(recoveryAdvice(profile({quarantined: true})).code, 'recovery');
  assert.equal(recoveryAdvice(profile({}), true).code, 'isolated');
  for (const delta of [{busy: true}, {publication_uncertain: true}, {resident_clock_dirty: true}, {quarantined: true}]) {
    assert.equal(recoveryAdvice(profile(delta)).guard, true);
  }
  assert.equal(recoveryAdvice(profile({})).guard, false);
});

test('unopened lock refusal is visible without an active session id', () => {
  const advice = recoveryAdvice(profile({ready: false, quarantined: true,
    message: 'This persistent profile is open in another browser tab.'}));
  assert.equal(advice.code, 'locked');
  assert.equal(advice.guard, false);
  assert.match(advice.detail, /Save & Menu/);
});

test('runtime refusal does not mistake normal loading for incompatibility', () => {
  assert.equal(recoveryAdvice(profile({ready: false, busy: true,
    message: 'Opening the isolated profile and verifying its runtime and storage identities…'})).code, 'busy');
  assert.equal(recoveryAdvice(profile({ready: false, message:
    'Persistent manifest version, profile, runtime or transaction identity is incompatible'})).code, 'incompatible');
  assert.equal(recoveryAdvice(profile({ready: false, message:
    'The imported checkpoint selection does not identify this exact native runtime.'})).code, 'incompatible');
});

test('storage eviction and no profile never imply a saved native world', () => {
  assert.equal(recoveryAdvice({capabilities: {secure_context: true, indexed_db: true, web_locks: true,
    storage: {available: true, persisted: true}}}).code, 'session');
  assert.equal(recoveryAdvice({capabilities: {secure_context: true, indexed_db: true, web_locks: false}}).code, 'unavailable');
  assert.equal(recoveryAdvice(undefined).guard, false);
});

test('transport observations preserve request ownership through fallback and late completion', () => {
  const first = transferObservation(null, {request_id: 1, phase: 'choosing'});
  const staged = transferObservation(first, {request_id: 1, phase: 'confirming', source: 'staged'});
  const fallback = transferObservation(staged, {request_id: 1, phase: 'choosing', source: 'chooser'});
  assert.equal(fallback.request_id, first.request_id);
  assert.equal(fallback.pending, true);
  const reading = transferObservation(fallback, {request_id: 1, phase: 'reading', bytes: 12});
  const cancelled = transferObservation(reading, {request_id: 1, phase: 'cancelled'});
  assert.equal(cancelled.pending, false);
  assert.equal(transferObservation(cancelled, {request_id: 1, phase: 'delivered', bytes: 12}), cancelled);
  const replacement = transferObservation(cancelled, {request_id: 2, phase: 'choosing'});
  assert.equal(transferObservation(replacement, {request_id: 1, phase: 'failed'}), replacement);
  assert.equal(replacement.pending, true);
});

test('transport feedback cannot skip reading or manufacture validation success', () => {
  const choosing = transferObservation(null, {request_id: 5, phase: 'choosing'});
  assert.equal(transferObservation(choosing, {request_id: 5, phase: 'delivered'}), choosing);
  assert.equal(transferObservation(choosing, {request_id: 5, phase: 'validated'}), choosing);
  const reading = transferObservation(choosing, {request_id: 5, phase: 'reading', bytes: 32});
  const delivered = transferObservation(reading, {request_id: 5, phase: 'delivered', bytes: 32,
    filename: 'private.json', payload: 'not telemetry', detail: 'application data'});
  assert.equal(delivered.phase, 'delivered');
  assert.equal(delivered.pending, false);
  assert.equal(delivered.bytes, 32);
  for (const key of ['filename', 'payload', 'detail', 'validated', 'saved']) assert.equal(key in delivered, false);
});

test('invalid transport receipts do not replace the latest bounded observation', () => {
  const choosing = transferObservation(null, {request_id: 3, phase: 'choosing'});
  for (const event of [null, {request_id: -1, phase: 'choosing'}, {request_id: 4.5, phase: 'choosing'},
    {request_id: 4, phase: 'reading'}, {request_id: Number.MAX_SAFE_INTEGER + 1, phase: 'choosing'}]) {
    assert.equal(transferObservation(choosing, event), choosing);
  }
  const reading = transferObservation(choosing, {request_id: 3, phase: 'reading', bytes: MAX_STAGED_BYTES + 1});
  assert.equal(reading.bytes, 0);
  const failed = transferObservation(reading, {request_id: 3, phase: 'failed'});
  assert.equal(transferObservation(failed, {request_id: 3, phase: 'reading'}), failed);
  assert.equal(failed.pending, false);
});

test('unarmed ACK probe preserves original callback receiver, arguments and return values', () => {
  const previous = globalThis.window;
  let installed, observed, opened;
  const bindResult = {}, openResult = {}, callbackResult = {}, receiver = {owner: 'original callback receiver'};
  const api = {
    bind(id, callback) { assert.equal(this, api); installed = callback; return bindResult; },
    open(...args) { assert.equal(this, api); opened = args; return openResult; },
  };
  try {
    globalThis.window = {CyberSandPersistent: api};
    installAcknowledgementProbe();
    assert.equal(api.bind('owner', function(...args) { observed = {receiver: this, args}; return callbackResult; }), bindResult);
    assert.equal(api.open('owner', 4, 'fixture-key'), openResult);
    assert.deepEqual(opened, ['owner', 4, 'fixture-key']);
    const originalReply = '{"ok":true,"generation":7}';
    assert.equal(installed.call(receiver, 4, originalReply), callbackResult);
    assert.equal(observed.receiver, receiver);
    assert.deepEqual(observed.args, [4, originalReply]);
    assert.equal(window.__cyuxAckProbe.held, false);
    assert.equal(window.__cyuxAckProbe.received, window.__cyuxAckProbe.forwarded);
  } finally {
    if (previous === undefined) delete globalThis.window;
    else globalThis.window = previous;
  }
});
