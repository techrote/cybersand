// LAB: does a CLOSED tab keep its wasm executable-code budget? Tab A builds
// 33 contexts x 357 wrapper modules; A is closed (or navigated); after gap,
// tab B measures remaining tiny-module capacity (clean process: 16,350).
const [port, base, endMode, gap, label] = process.argv.slice(2);
const ws = new WebSocket(`ws://127.0.0.1:${port}/session`); let id = 0; const pend = new Map();
ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { const p = pend.get(d.id); pend.delete(d.id); d.type === 'error' ? p.no(new Error(d.message)) : p.ok(d.result); } };
const cmd = (method, params) => new Promise((ok, no) => { const i = ++id; pend.set(i, { ok, no }); ws.send(JSON.stringify({ id: i, method, params })); });
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
await new Promise((ok) => ws.onopen = ok); await cmd('session.new', { capabilities: {} });
const a = (await cmd('browsingContext.getTree', {})).contexts[0].context;
await cmd('browsingContext.navigate', { context: a, url: base + '/phase.html?label=A&workers=32&per=357', wait: 'complete' }); await sleep(3000);
const b = (await cmd('browsingContext.create', { type: 'tab', background: true })).context;
if (endMode === 'close') await cmd('browsingContext.close', { context: a }); else await cmd('browsingContext.navigate', { context: a, url: base + '/capacity.html#noop', wait: 'none' }).catch(()=>{});
await sleep(+gap);
await cmd('browsingContext.navigate', { context: b, url: base + '/capacity.html', wait: 'complete' }); await sleep(4000);
ws.close(); process.exit(0);
