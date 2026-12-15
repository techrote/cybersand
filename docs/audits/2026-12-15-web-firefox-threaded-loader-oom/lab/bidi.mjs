// LAB-ONLY Firefox WebDriver BiDi driver (no npm packages). Mirrors the runtime
// resilience transfer: owner ready -> same-origin contender refused -> optional
// independent user context entering the engine with index.wasm withheld ->
// close independent context and owner tab -> contender reload -> terminal.
// Usage: node bidi.mjs <port> <base> <independent:0|1> <gap_ms> <label>
const [port, base, indep, gap, label] = process.argv.slice(2);
const ownerEnd = process.env.OWNER_END || 'close', successor = process.env.SUCCESSOR || 'reload';
const ws = new WebSocket(`ws://127.0.0.1:${port}/session`);
let id = 0; const pending = new Map();
ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.type === 'event' && d.method === 'log.entryAdded') { const e = d.params; if (e.level === 'error' && /memory|ErrorEvent|RangeError/i.test(e.text || '')) console.log(JSON.stringify({ label: process.argv[6], step: 'log', t: Date.now(), text: String(e.text).slice(0, 300), stack: (e.stackTrace?.callFrames || []).slice(0, 8).map(f => f.functionName + '@' + String(f.url).split('/').pop() + ':' + f.columnNumber).join(' < ') })); } if (d.id && pending.has(d.id)) { const p = pending.get(d.id); pending.delete(d.id); d.type === 'error' ? p.no(new Error(d.error + ': ' + d.message)) : p.ok(d.result); } };
const cmd = (method, params) => new Promise((ok, no) => { const i = ++id; pending.set(i, { ok, no }); console.error('>', method); ws.send(JSON.stringify({ id: i, method, params })); setTimeout(() => { if (pending.has(i)) { pending.delete(i); no(new Error('timeout ' + method)); } }, 60000); });
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const evalIn = async (context, expression) => (await cmd('script.evaluate', { expression, target: { context }, awaitPromise: true, resultOwnership: 'none' })).result;
const snap = async (context) => { const r = await evalIn(context, `JSON.stringify(window.CyberSandStartup?.snapshot?.()||null)`); return JSON.parse(r.value || 'null'); };
const waitFor = async (context, pred, ms) => { const t = Date.now(); while (Date.now() - t < ms) { let s = null; try { s = await snap(context); } catch {} if (s && pred(s)) return s; await sleep(250); } return await snap(context); };
const brief = (s) => s && ({ phase: s.phase, detail: String(s.detail).slice(0, 70), elapsed_ms: s.elapsed_ms, admitted: s.admitted, invoked: s.engine_invoked, pool: s.pthread_metadata, linear: s.wasm_linear_capacity_bytes, index_js: (s.assets || []).filter(a => a.file === 'index.js').length, events: (s.events || []).map(e => e.phase + '@' + e.elapsed_ms).join(' ') });
const log = (k, v) => console.log(JSON.stringify({ label, step: k, t: Date.now(), ...v }));
await new Promise((ok, no) => { ws.onopen = ok; ws.onerror = (e) => no(new Error('ws error')); });
console.error('connected');
await cmd('session.new', { capabilities: {} });
await cmd('session.subscribe', { events: ['log.entryAdded'] });
const tree = await cmd('browsingContext.getTree', {}); const owner = tree.contexts[0].context;
await cmd('browsingContext.navigate', { context: owner, url: base + '/index.html', wait: 'complete' });
log('owner-ready', brief(await waitFor(owner, s => s.terminal, 120000)));
const contender = (await cmd('browsingContext.create', { type: 'tab', background: true })).context;
await cmd('browsingContext.navigate', { context: contender, url: base + '/index.html', wait: 'complete' });
log('contender-refused', brief(await waitFor(contender, s => s.terminal, 30000)));
let uc = null;
if (indep === '2') {
  // Competing context: an independent user context fully starts while the owner is live.
  uc = (await cmd('browser.createUserContext', {})).userContext;
  const sep = (await cmd('browsingContext.create', { type: 'tab', userContext: uc, background: true })).context;
  await cmd('browsingContext.navigate', { context: sep, url: base + '/index.html', wait: 'interactive' });
  log('independent-full', brief(await waitFor(sep, s => s.terminal, 120000)));
  await cmd('browser.removeUserContext', { userContext: uc });
}
if (indep === '1') {
  await fetch(base + '/hold/on', { method: 'POST' });
  uc = (await cmd('browser.createUserContext', {})).userContext;
  const sep = (await cmd('browsingContext.create', { type: 'tab', userContext: uc, background: true })).context;
  await cmd('browsingContext.navigate', { context: sep, url: base + '/index.html', wait: 'interactive' });
  log('independent-admitted', brief(await waitFor(sep, s => s.engine_invoked, 30000)));
  await fetch(base + '/hold/off', { method: 'POST' });
  await cmd('browser.removeUserContext', { userContext: uc });
}
if (process.env.MEASURE_LIVE) {
  const m = await evalIn(contender, `(async()=>{const B=new Uint8Array([0,97,115,109,1,0,0,0,1,4,1,96,0,0,2,7,1,1,101,1,102,0,0,7,5,1,1,102,0,0]);const k=[];let i=0;try{for(;i<200000;i++){k.push(new WebAssembly.Instance(new WebAssembly.Module(B),{e:{f:()=>{}}}))}}catch(e){return i+' '+e}return String(i)})()`);
  log('capacity-with-live-owner', { capacity: m.value }); await cmd('session.end', {}).catch(() => {}); ws.close(); process.exit(0);
}
if (ownerEnd === 'close') await cmd('browsingContext.close', { context: owner });
else await cmd('browsingContext.navigate', { context: owner, url: base + '/blank.html', wait: 'complete' });
const closed = Date.now();
if (+gap) await sleep(+gap);
await cmd('browsingContext.activate', { context: contender }).catch(() => {});
let target = contender;
if (process.env.MEASURE) {
  // LAB: remaining wasm wrapper-module capacity in the contender's own process.
  const m = await evalIn(contender, `(async()=>{const B=new Uint8Array([0,97,115,109,1,0,0,0,1,4,1,96,0,0,2,7,1,1,101,1,102,0,0,7,5,1,1,102,0,0]);const k=[];let i=0;try{for(;i<200000;i++){k.push(new WebAssembly.Instance(new WebAssembly.Module(B),{e:{f:()=>{}}}))}}catch(e){return i+' '+e}return String(i)})()`);
  log('capacity-in-contender', { owner_end: ownerEnd, gap_ms: +gap, capacity: m.value });
  await cmd('session.end', {}).catch(() => {}); ws.close(); process.exit(0);
}
if (successor === 'reload') await evalIn(contender, `document.querySelector('#cybersand-startup button')?.click(), true`);
else { await cmd('browsingContext.close', { context: contender }); target = (await cmd('browsingContext.create', { type: 'tab', background: true })).context;
  await cmd('browsingContext.navigate', { context: target, url: base + '/index.html', wait: 'interactive' }); }
await sleep(1500);
const end = await waitFor(target, s => s.terminal && s.elapsed_ms < 175000, 200000);
log('transfer', { owner_end: ownerEnd, successor, gap_ms: +gap, since_close_ms: Date.now() - closed, ...brief(end) });
await cmd('session.end', {}).catch(() => {}); ws.close(); process.exit(0);
