// LAB-ONLY Firefox WebDriver BiDi driver for two live same-origin Threaded VMs.
// Ordinary input only: controls are located from the app's published, read-only
// window.cybersand.controls and activated with real pointer input. No injected
// application commands, storage writes or lock manipulation.
// Usage: node vm2.mjs <bidi_port> <base_url> <scenario> <label>
const [port, base, scenario, label] = process.argv.slice(2);
const ws = new WebSocket(`ws://127.0.0.1:${port}/session`);
let id = 0; const pend = new Map();
ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { const p = pend.get(d.id); pend.delete(d.id); d.type === 'error' ? p.no(new Error(d.error + ': ' + d.message)) : p.ok(d.result); } };
const cmd = (method, params, ms = 90000) => new Promise((ok, no) => { const i = ++id; pend.set(i, { ok, no }); ws.send(JSON.stringify({ id: i, method, params })); setTimeout(() => { if (pend.has(i)) { pend.delete(i); no(new Error('timeout ' + method)); } }, ms); });
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const t0 = Date.now();
const log = (step, v) => console.log(JSON.stringify({ label, scenario, step, t_ms: Date.now() - t0, ...v }));
const ev = async (ctx, expr) => { const r = await cmd('script.evaluate', { expression: expr, target: { context: ctx }, awaitPromise: true, resultOwnership: 'none' }); if (r.type === 'exception') throw new Error(JSON.stringify(r.exceptionDetails).slice(0, 300)); return r.result.value; };
const SNAP = `JSON.stringify((()=>{const s=window.CyberSandStartup?.snapshot?.()||null;const c=window.cybersand||{};const p=c.persistent_areas||null;
 const areas={};for(const[k,v]of Object.entries(c.persistent_manifest?.areas||{}))areas[k]={native_sha256:v.native_sha256,physical_hash:v.physical_hash,completed_tick:v.completed_tick};
 return {phase:s?.phase,terminal:s?.terminal,admitted:s?.admitted,invoked:s?.engine_invoked,elapsed_ms:s?.elapsed_ms,detail:String(s?.detail||'').slice(0,120),admission:s?.admission||null,pool:s?.pthread_metadata,
  scene:c.scene||null,frames:c.process_frames||0,tick:c.native?.tick??null,native_failed:c.native?.failed??null,
  persistent:p&&{ready:p.ready,busy:p.busy,quarantined:p.quarantined,message:String(p.message||'').slice(0,120),session_id:p.session_id,durable_generation:p.durable_generation},areas};})())`;
const snap = async (ctx) => { try { return JSON.parse(await ev(ctx, SNAP)); } catch (e) { return { error: String(e).slice(0, 200) }; } };
const until = async (ctx, pred, ms, what) => { const t = Date.now(); let s, last = 0; while (Date.now() - t < ms) { s = await snap(ctx); if (!s.error && pred(s)) return s; if (Date.now() - last > 60000) { last = Date.now(); log('waiting', { what, persistent: s.persistent || null, scene: s.scene, frames: s.frames, err: s.error }); } await sleep(300); } throw new Error('timeout waiting ' + what + ' ' + JSON.stringify(s).slice(0, 300)); };
const terminalStart = (ctx) => until(ctx, s => s.terminal, 200000, 'startup terminal');
const launcher = (ctx) => until(ctx, s => s.phase === 'ready' && /feature_launcher\.tscn$/.test(s.scene || '') && s.frames > 4, 60000, 'launcher');
const tab = async (uc) => { const r = await cmd('browsingContext.create', { type: 'tab', background: true, ...(uc ? { userContext: uc } : {}) }); await cmd('browsingContext.setViewport', { context: r.context, viewport: { width: 1600, height: 1000 } }).catch(() => {}); return r.context; };
const open = async (ctx, query) => { await cmd('browsingContext.navigate', { context: ctx, url: base + '/index.html' + query, wait: 'interactive' }); };
async function click(ctx, pattern) {
  await cmd('browsingContext.activate', { context: ctx }).catch(() => {});
  const t = Date.now(); let target = null;
  while (Date.now() - t < 30000) {
    target = JSON.parse(await ev(ctx, `JSON.stringify((()=>{const re=new RegExp(${JSON.stringify(pattern)});const c=(window.cybersand?.controls||[]).find(i=>re.test(i.text)&&!i.disabled&&i.rect?.[2]>0&&i.rect?.[3]>0);
      if(!c)return null;const b=document.querySelector('canvas').getBoundingClientRect();const v=window.cybersand.viewport||[1280,800];
      const clip=c.clip_rect||[0,0,v[0],v[1]];const x0=Math.max(c.rect[0],clip[0]),y0=Math.max(c.rect[1],clip[1]),x1=Math.min(c.rect[0]+c.rect[2],clip[0]+clip[2]),y1=Math.min(c.rect[1]+c.rect[3],clip[1]+clip[3]);
      if(x1<=x0||y1<=y0){const sr=c.scroll_rect||clip;return {clipped:c.text,sx:Math.round(b.x+(sr[0]+sr[2]*.85)*b.width/v[0]),sy:Math.round(b.y+(sr[1]+sr[3]/2)*b.height/v[1]),dy:Math.sign((c.rect[1]+c.rect[3]/2)-(clip[1]+clip[3]/2))*120}};return {text:c.text,x:Math.round(b.x+(x0+x1)/2*b.width/v[0]),y:Math.round(b.y+(y0+y1)/2*b.height/v[1])};})())`));
    if (target && !target.clipped) break;
    if (target && target.clipped) {
      await cmd('input.performActions', { context: ctx, actions: [{ type: 'pointer', id: 'm', parameters: { pointerType: 'mouse' }, actions: [{ type: 'pointerMove', x: target.sx, y: target.sy }] }] }).catch(e => log('wheel-move-error', { m: String(e) }));
      await cmd('input.performActions', { context: ctx, actions: [{ type: 'wheel', id: 'w', actions: [{ type: 'scroll', x: target.sx, y: target.sy, deltaX: 0, deltaY: target.dy, duration: 50 }] }] }).catch(e => log('wheel-error', { m: String(e) }));
    }
    await sleep(300);
  }
  if (!target || target.clipped) throw new Error('control not clickable ' + pattern + ' ' + JSON.stringify(target));
  await cmd('input.performActions', { context: ctx, actions: [{ type: 'pointer', id: 'm', parameters: { pointerType: 'mouse' }, actions: [{ type: 'pointerMove', x: target.x, y: target.y }, { type: 'pointerDown', button: 0 }, { type: 'pause', duration: 60 }, { type: 'pointerUp', button: 0 }] }] });
  await cmd('input.releaseActions', { context: ctx }).catch(() => {});
  return target.text;
}
const persistentTerminal = (ctx) => until(ctx, s => s.persistent && (!s.persistent.busy || s.persistent.quarantined), 600000, 'persistent terminal');
async function save(ctx) { const b = await snap(ctx); await click(ctx, '^Save all areas$'); return until(ctx, s => s.persistent?.ready && !s.persistent.busy && s.persistent.durable_generation > b.persistent.durable_generation, 600000, 'durable save'); }
const capacity = async (ctx) => ev(ctx, `(async()=>{const B=new Uint8Array([0,97,115,109,1,0,0,0,1,4,1,96,0,0,2,7,1,1,101,1,102,0,0,7,5,1,1,102,0,0]);const k=[];let i=0;try{for(;i<200000;i++)k.push(new WebAssembly.Instance(new WebAssembly.Module(B),{e:{f:()=>{}}}))}catch(e){return i+' '+String(e).slice(0,40)}return String(i)})()`);
const brief = s => ({ phase: s.phase, admitted: s.admitted, invoked: s.invoked, elapsed_ms: s.elapsed_ms, slot: s.admission?.slot, mode: s.admission?.mode, pool: s.pool, detail: s.phase === 'ready' ? undefined : s.detail, persistent: s.persistent, scene: s.scene });

await new Promise((ok, no) => { ws.onopen = ok; ws.onerror = () => no(new Error('ws')); });
await cmd('session.new', { capabilities: {} });
const first = (await cmd('browsingContext.getTree', {})).contexts[0].context;
await cmd('browsingContext.setViewport', { context: first, viewport: { width: 1600, height: 1000 } }).catch(() => {});
const Q = process.env.QUERY ?? '?firefox_threaded_admission=shared';
try {
  if (scenario === 'concurrent' || scenario === 'limit') {
    // Simultaneous opening of N same-origin VMs (N from env), then a probe tab.
    const n = +(process.env.N || 2); const tabs = [first]; for (let i = 1; i < n; i++) tabs.push(await tab());
    await Promise.all(tabs.map(c => open(c, Q)));
    const res = await Promise.all(tabs.map(c => terminalStart(c)));
    res.forEach((s, i) => log('vm' + i, brief(s)));
    const probe = await tab(); await open(probe, '#noop'.replace('#noop', '')).catch(() => {});
    await cmd('browsingContext.navigate', { context: probe, url: base + '/blank.html', wait: 'complete' });
    log('capacity-left-with-' + n + '-live', { slots: await capacity(probe) });
    if (scenario === 'concurrent') {
      const extra = await tab(); await open(extra, Q); log('third-shared', brief(await terminalStart(extra)));
      const dflt = await tab(); await open(dflt, ''); log('default-exclusive', brief(await terminalStart(dflt)));
      // Both live VMs keep progressing.
      for (let i = 0; i < n; i++) { const a = await snap(tabs[i]); await sleep(2000); const b = await snap(tabs[i]); log('vm' + i + '-progress', { frames_before: a.frames, frames_after: b.frames }); }
    }
  } else if (scenario === 'custody' || scenario === 'abrupt') {
    const A = first; await open(A, Q); log('A-start', brief(await terminalStart(A))); await launcher(A);
    await click(A, '^Persistent areas'); const ao = await persistentTerminal(A); log('A-profile-open', brief(ao));
    const as = await save(A); log('A-saved', { gen: as.persistent.durable_generation, areas: as.areas });
    const B = await tab(); await open(B, Q); log('B-start', brief(await terminalStart(B))); await launcher(B);
    await click(B, '^Persistent areas'); const br = await persistentTerminal(B); log('B-profile-contention', brief(br));
    const au = await snap(A); log('A-unaffected', { gen: au.persistent.durable_generation, session: au.persistent.session_id, same_areas: JSON.stringify(au.areas) === JSON.stringify(as.areas), native_failed: au.native_failed });
    let lastSaved = as;
    if (scenario === 'custody') { lastSaved = await save(A); log('A-second-save', { gen: lastSaved.persistent.durable_generation }); await click(A, '^Save & Menu$'); await launcher(A); log('A-released-through-menu', {}); }
    else { await sleep(1500); await cmd('browsingContext.close', { context: A }); log('A-abruptly-closed', { unsaved_after_gen: lastSaved.persistent.durable_generation }); }
    const bf = (await snap(B)).frames; await click(B, '^Retry safely$');
    const bt = await until(B, s => s.frames > bf && s.persistent?.ready && !s.persistent.busy, 600000, 'B takeover');
    log('B-takeover', { ...brief(bt), session_match: bt.persistent.session_id === lastSaved.persistent.session_id, gen: bt.persistent.durable_generation, saved_gen: lastSaved.persistent.durable_generation, exact_checkpoints: JSON.stringify(bt.areas) === JSON.stringify(lastSaved.areas) });
    const bs = await save(B); log('B-saved', { gen: bs.persistent.durable_generation });
    if (scenario === 'abrupt') {
      for (let r = 1; r <= 2; r++) { await cmd('browsingContext.reload', { context: B, wait: 'interactive' }); const s = await terminalStart(B); log('B-reload-' + r, brief(s)); await launcher(B); }
      await click(B, '^Persistent areas'); const ro = await persistentTerminal(B);
      log('B-durable-reopen', { ...brief(ro), gen: ro.persistent.durable_generation, expected_gen: bs.persistent.durable_generation, exact_checkpoints: JSON.stringify(ro.areas) === JSON.stringify(bs.areas) });
    }
  } else if (scenario === 'controls') {
    await open(first, Q); await terminalStart(first); await launcher(first); await sleep(1500);
    log('controls', { list: JSON.parse(await ev(first, `JSON.stringify((window.cybersand?.controls||[]).filter(c=>/Persistent|Save|Retry|Menu/.test(c.text)).map(c=>[c.text.slice(0,60),!!c.disabled,(c.rect||[]).map(Math.round),(c.clip_rect||[]).map(Math.round),(c.scroll_rect||[]).map(Math.round)]))`)), keys: JSON.parse(await ev(first, `JSON.stringify(Object.keys(window.cybersand||{}))`)) });
  } else if (scenario === 'independent') {
    const A = first; await open(A, Q); await terminalStart(A); await launcher(A); await click(A, '^Persistent areas'); log('A-profile', brief(await persistentTerminal(A)));
    const uc = (await cmd('browser.createUserContext', {})).userContext; const C = await tab(uc);
    await open(C, Q); log('independent-start', brief(await terminalStart(C))); await launcher(C);
    await click(C, '^Persistent areas'); log('independent-profile', brief(await persistentTerminal(C)));
    log('A-still', brief(await snap(A)));
  }
} catch (e) { log('error', { message: String(e).slice(0, 500) }); }
await cmd('session.end', {}).catch(() => {}); ws.close(); process.exit(0);
