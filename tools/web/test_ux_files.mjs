import test from 'node:test';
import assert from 'node:assert/strict';
import {fileAdmission, recoveryAdvice, MAX_STAGED_BYTES} from './ux_files.mjs';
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
