// Regression for the Firefox Threaded runtime admission in browser_startup.js.
// Executes the real script against a minimal DOM and an in-memory Web Locks
// manager (exclusive, ifAvailable, released when the holder's promise settles).
// Guards: the default exclusive refusal is unchanged; the opt-in shared mode
// admits at most SHARED_CAPACITY VMs, only with the batched loader; a default
// tab still refuses while any shared tab holds slot 0.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';

const SOURCE = readFileSync(new URL('./browser_startup.js', import.meta.url), 'utf8');

function lockManager() {
  const held = new Map();
  return {
    held,
    request(name, options, callback) {
      if (held.has(name)) return Promise.resolve(callback(null));
      held.set(name, true);
      return Promise.resolve(callback({name})).finally(() => held.delete(name));
    },
  };
}

function element() {
  return {style: {}, hidden: false, textContent: '', setAttribute() {}, append() {}, appendChild() {},
    addEventListener() {}, remove() {}, focus() {}, blur() {}, click() {}, getBoundingClientRect: () => ({height: 0})};
}

// Start one document; returns its startup snapshot after admission settles.
async function start({locks, search = '', firefox = true, batched = true, profile = 'threaded'}) {
  const doc = {body: element(), createElement: element, getElementById: () => null, querySelector: () => null,
    addEventListener() {}, removeEventListener() {}};
  const startGame = async () => new Promise(() => {}); // engine stays initializing
  const engine = {startGame};
  const win = {
    navigator: {userAgent: firefox ? 'Mozilla/5.0 Firefox/142.0' : 'Mozilla/5.0 Chrome/140', locks},
    location: {search, reload() {}}, isSecureContext: true, crossOriginIsolated: true, SharedArrayBuffer,
    performance: {getEntriesByType: () => []}, URL, Blob, setInterval: () => 1, clearInterval() {},
    setTimeout: () => 1, addEventListener() {}, removeEventListener() {},
    Godot: batched ? function Godot() { return 'cybersandBatchWrap'; } : function Godot() { return 'addFunction'; },
  };
  const context = vm.createContext({window: win, document: doc, engine, URLSearchParams, Function, Promise,
    Object, JSON, String, Number, Date, Math, Error, Array, Map});
  win.CyberSandBrowserIdentity = {profile, source_commit: 'x', source_tree: 'y', native_sha256: 'z'};
  context.window = win;
  vm.runInContext(SOURCE, context);
  engine.startGame({}).catch(() => {}); // refusal rejects the shell's startGame by design
  for (let i = 0; i < 20; i++) await new Promise(r => setImmediate(r));
  return win.CyberSandStartup.snapshot();
}

test('default Firefox Threaded admission stays exclusive with the original refusal', async () => {
  const locks = lockManager();
  const a = await start({locks});
  assert.equal(a.admitted, true); assert.equal(a.admission.mode, 'exclusive'); assert.equal(a.admission.slot, 0);
  const b = await start({locks});
  assert.equal(b.phase, 'busy'); assert.equal(b.admitted, false); assert.equal(b.engine_invoked, false);
  assert.match(b.detail, /^Save and close the other Firefox Threaded CyberSand tab/);
  assert.deepEqual([...locks.held.keys()], ['cybersand.threaded.firefox.runtime.v1']);
});

test('opt-in shared admission allows two batched VMs and refuses the third before the engine', async () => {
  const locks = lockManager(), q = '?firefox_threaded_admission=shared';
  const a = await start({locks, search: q}), b = await start({locks, search: q}), c = await start({locks, search: q});
  assert.deepEqual([a.admission.slot, b.admission.slot], [0, 1]);
  assert.equal(a.admission.mode, 'shared-opt-in'); assert.equal(a.admission.capacity, 2);
  assert.equal(c.phase, 'busy'); assert.equal(c.engine_invoked, false);
  assert.match(c.detail, /All 2 shared Firefox Threaded slots/);
  const d = await start({locks}); // a default tab never joins shared slots
  assert.equal(d.phase, 'busy'); assert.equal(d.admission.mode, 'exclusive');
});

test('shared request without the batched loader stays exclusive', async () => {
  const locks = lockManager(), q = '?firefox_threaded_admission=shared';
  const a = await start({locks, search: q, batched: false});
  const b = await start({locks, search: q, batched: false});
  assert.equal(a.admission.mode, 'exclusive'); assert.equal(a.admission.batched_loader, false);
  assert.equal(b.phase, 'busy');
});

test('non-Firefox and Compatibility builds are not runtime-guarded', async () => {
  const locks = lockManager();
  const chrome = await start({locks, firefox: false, search: '?firefox_threaded_admission=shared'});
  assert.equal(chrome.capabilities.firefox_threaded_origin_admission, false);
  assert.equal(chrome.admission.mode, 'exclusive');
  assert.equal(locks.held.size, 0);
});
