// Pinned official shell adapter. This lock is NOT a persistent-profile lock.
(function (win, doc, engine, identity) {
  'use strict';
  const deadline = 180000, begun = Date.now();
  const firefox = /Firefox\//.test(win.navigator.userAgent);
  const guarded = identity.profile === 'threaded' && firefox;
  const lockName = 'cybersand.threaded.firefox.runtime.v1';
  // Opt-in prototype (default off): ?firefox_threaded_admission=shared admits up to
  // SHARED_CAPACITY concurrent Firefox Threaded VMs per storage partition, and only
  // with the batched loader (one wrapper module per context). Slot 0 is the
  // exclusive lock, so a default (exclusive) tab still refuses while any shared
  // tab holds it. Profile custody is unchanged: the native profile keeps its own
  // single-writer lock and refusal UI. Unbatched loaders stay exclusive.
  const SHARED_CAPACITY = 2;
  const sharedRequested = guarded &&
    new URLSearchParams(win.location.search).get('firefox_threaded_admission') === 'shared';
  let sharedLoader = false;
  try { sharedLoader = sharedRequested && typeof win.Godot === 'function' &&
    Function.prototype.toString.call(win.Godot).includes('cybersandBatchWrap'); } catch { sharedLoader = false; }
  const admission = {mode: sharedRequested && sharedLoader ? 'shared-opt-in' : 'exclusive',
    requested: sharedRequested ? 'shared' : 'exclusive', batched_loader: sharedLoader,
    capacity: sharedRequested && sharedLoader ? SHARED_CAPACITY : 1, slot: null};
  const events = [];
  let phase = 'checking', detail = '', terminal = false, invoked = false;
  let engineResolved = false, admitted = false, releaseLease = null;
  let attempt, readyResolve, timer, progress = null, observedError = null;
  const titles = {
    checking:'Checking browser capabilities', admission:'Checking runtime admission',
    downloading:'Downloading application', initializing:'Initializing engine / WASM',
    preparing:'Preparing native simulation', ready:'Application ready',
    unsupported:'Unsupported browser capability', busy:'Another active Firefox Threaded instance',
    exhausted:'Resource exhaustion reported', timeout:'Initialization timed out',
    failed:'Recoverable initialization failure'
  };
  let stopReject;
  const stop = new Promise((_, reject) => { stopReject = reject; });
  stop.catch(() => {}); // The official shell may decline to call startGame.
  const panel = doc.createElement('section');
  panel.id = 'cybersand-startup';
  panel.setAttribute('aria-label','CyberSand startup');
  panel.style.cssText = 'position:fixed;top:12px;left:12px;max-width:min(540px,calc(100vw - 48px));z-index:2147483646;padding:12px 16px;background:#20242b;color:#fff;border:1px solid #69727d;border-radius:6px;font:14px/1.5 system-ui,sans-serif;box-sizing:border-box';
  const heading = doc.createElement('strong');
  heading.setAttribute('role','status');
  heading.setAttribute('aria-live','polite');
  const explanation = doc.createElement('p'), guidance = doc.createElement('p');
  const retry = doc.createElement('button'), download = doc.createElement('button');
  retry.type = download.type = 'button';
  retry.textContent = 'Reload this evaluator';
  download.textContent = 'Download startup diagnostics';
  retry.addEventListener('click', () => win.location.reload());
  download.addEventListener('click', () => {
    const url = win.URL.createObjectURL(new Blob([JSON.stringify(snapshot(),null,2)+'\n'],{type:'application/json'}));
    const link = doc.createElement('a');
    link.href = url; link.download = 'cybersand-startup-'+identity.profile+'.json';
    doc.body.appendChild(link); link.click(); link.remove();
    win.setTimeout(() => win.URL.revokeObjectURL(url),1000);
  });
  panel.append(heading,explanation,guidance,retry,download);
  doc.body.appendChild(panel);
  function snapshot() {
    let linearBytes = null, pool = null;
    try {
      const env = engine.rtenv;
      linearBytes = env?.HEAPU8?.buffer?.byteLength ?? null;
      const p = env?.PThread;
      if (p) pool = {running:p.runningWorkers?.length ?? null,unused:p.unusedWorkers?.length ?? null};
    } catch { /* Missing observation is not zero allocation. */ }
    const assets = win.performance.getEntriesByType('resource').filter(e => {
      try { const u = new URL(e.name); return u.origin === win.location.origin && /\.(wasm|pck|js)$/.test(u.pathname); }
      catch { return false; }
    }).slice(-64).map(e => ({file:new URL(e.name).pathname.split('/').pop(),
      duration_ms:e.duration,transferred_bytes:e.transferSize,decoded_bytes:e.decodedBodySize}));
    return {schema:'cybersand-startup-v1',profile:identity.profile,source_commit:identity.source_commit,
      source_tree:identity.source_tree,native_sha256:identity.native_sha256,
      phase,detail,terminal,elapsed_ms:Date.now()-begun,timeout_ms:deadline,
      capabilities:{secure_context:win.isSecureContext,cross_origin_isolated:win.crossOriginIsolated,
        shared_array_buffer:typeof win.SharedArrayBuffer==='function',web_locks:!!win.navigator.locks,
        firefox,firefox_threaded_origin_admission:guarded},
      admission:{...admission},
      admitted,engine_invoked:invoked,engine_start_promise_resolved:engineResolved,progress,
      observation_error:observedError,wasm_linear_capacity_bytes:linearBytes,pthread_metadata:pool,
      assets,events:events.map(e=>({...e})),
      scope:'Resource timings and exposed linear capacity, not process RSS, peak allocations or worker participation.'};
  }
  Object.defineProperty(win,'CyberSandStartup',{value:Object.freeze({schema:'cybersand-startup-v1',snapshot}),writable:false,configurable:false});
  function render() {
    panel.style.display = phase === 'ready' ? 'none' : 'block';
    heading.textContent = titles[phase]; explanation.textContent = detail;
    retry.hidden = download.hidden = !terminal || phase === 'ready';
    guidance.textContent = terminal && phase !== 'ready'
      ? 'Keep any working tab and downloaded backups. Reload only this failed tab, or close it and explicitly open the separate Compatibility evaluator. No storage is cleared and no solver is changed. Different origins cannot automatically reopen this origin’s saves.'
      : '';
    if (terminal && phase !== 'ready') {
      panel.style.top='50%'; panel.style.left='50%'; panel.style.transform='translate(-50%,-50%)';
      panel.style.boxShadow='0 0 0 100vmax rgba(0,0,0,.82)';
      const canvas=doc.querySelector('canvas');
      if (canvas) { canvas.style.pointerEvents='none'; canvas.setAttribute('inert',''); canvas.blur(); }
      retry.focus({preventScroll:true});
    }
  }
  function move(next,message) {
    if (terminal) return;
    if ((phase!==next || !events.length) && events.length<40) events.push({phase:next,elapsed_ms:Date.now()-begun});
    phase=next; detail=message; render();
  }
  function finish(next,message) {
    if (terminal) return;
    move(next,message); terminal=true;
    win.clearInterval(timer);
    doc.removeEventListener('visibilitychange',poll);
    win.removeEventListener('error',observeError);
    win.removeEventListener('unhandledrejection',observeError);
    // Before startGame, release is safe. After invocation, document destruction
    // (not a timeout, F2 or a pagehide/BFCache event) establishes runtime retirement.
    if (next!=='ready' && !invoked && releaseLease) releaseLease();
    render();
    if (next==='ready') readyResolve?.();
    else stopReject(new Error(titles[next]+': '+message));
  }
  function errorMessage(e) { return String(e?.message || e || 'Unknown initialization failure').slice(0,300); }
  function isOOM(s) { return /out of memory|cannot allocate memory|failed to allocate/i.test(s); }
  function fail(e) {
    if (terminal) return;
    observedError=errorMessage(e);
    finish(isOOM(observedError)?'exhausted':'failed',observedError);
  }
  function observeError(event) {
    if (terminal) return;
    const message=errorMessage(event.reason || event.error || event.message);
    if (isOOM(message)) fail(message);
    else observedError=message;
  }
  function poll() {
    if (terminal) return;
    if (Date.now()-begun>=deadline) {
      finish('timeout','No acknowledged application readiness within 180 seconds. Last phase: '+titles[phase]+'. Close or reload this tab to retire the possibly live runtime.');
      return;
    }
    if (!invoked) {
      const notice=doc.getElementById('status-notice'), message=notice?.textContent?.trim();
      if (message && notice.getBoundingClientRect().height>0 &&
          /SharedArrayBuffer|Cross Origin Isolation|cross.origin.isolat|WebAssembly|WebGL|missing feature/i.test(message))
        finish('unsupported',message.slice(0,300));
      return;
    }
    if (!engineResolved) return;
    const app=win.cybersand;
    if (app?.schema!=='cybersand-web-observation-v1' || !app.scene || !(app.process_frames>4)) return;
    if (app.capabilities?.native_available===false) {
      finish('failed','Godot started, but the native cellular extension is unavailable.'); return;
    }
    const scene=win.CyberSandGoblinBootstrap?.isolated_memfs?'goblin.tscn':'feature_launcher.tscn';
    if (app.capabilities?.native_available===true && app.scene.endsWith(scene))
      finish('ready','Live application scene and native extension acknowledged; this is not a save acknowledgement.');
  }
  function acquire() {
    if (!guarded) return Promise.resolve(true);
    if (!win.navigator.locks) {
      finish('unsupported','Firefox Threaded admission requires Web Locks. Use the separate Compatibility evaluator.');
      return Promise.resolve(false);
    }
    move('admission','Checking this browser storage partition and origin before expensive WASM startup.');
    const names=[lockName];
    for (let slot=1;slot<admission.capacity;slot++) names.push(lockName+'.shared.'+slot);
    const refuse=()=>finish('busy',admission.capacity>1
      ? 'All '+admission.capacity+' shared Firefox Threaded slots in this browser profile are in use. Save and close another CyberSand tab, then reload this tab.'
      : 'Save and close the other Firefox Threaded CyberSand tab, then reload this tab. Independent browser profiles and origins are not locked by this tab.');
    const tryslot=(index,resolve)=>{
      if (index>=names.length) { refuse(); resolve(false); return; }
      try {
        win.navigator.locks.request(names[index],{mode:'exclusive',ifAvailable:true},lock=>{
          if (terminal) { resolve(false); return; }
          if (!lock) { tryslot(index+1,resolve); return; }
          admitted=true; admission.slot=index;
          const lifetime=new Promise(release=>{ releaseLease=release; });
          resolve(true); return lifetime;
        }).catch(error=>{fail(error);resolve(false);});
      } catch(error) { fail(error); resolve(false); }
    };
    return new Promise(resolve=>tryslot(0,resolve));
  }
  const startGame=engine.startGame;
  if (typeof startGame!=='function') { finish('failed','Pinned engine startGame interface unavailable.'); return; }
  engine.startGame=function(options={}) {
    if (attempt) return attempt;
    if (terminal) return stop;
    const run=async()=>{
      if (!await acquire() || terminal) return stop;
      invoked=true;
      move('downloading','Acquiring sealed application assets; a full progress bar is not readiness.');
      const original=options.onProgress;
      const wrapped={...options,onProgress:function(current,total){
        if (!terminal) {
          progress={current,total};
          if (Number.isFinite(total) && total>0 && current>=total)
            move('initializing','Reported asset download complete; engine/WASM initialization still in progress.');
        }
        if (typeof original==='function') return original.apply(this,arguments);
      }};
      await startGame.call(engine,wrapped);
      if (terminal) return stop;
      engineResolved=true;
      move('preparing','Engine start promise resolved. Waiting for native extension and live application scene.');
      return new Promise(resolve=>{readyResolve=resolve;poll();});
    };
    attempt=Promise.race([run(),stop]).catch(error=>{fail(error);throw error;});
    return attempt;
  };
  win.addEventListener('error',observeError);
  win.addEventListener('unhandledrejection',observeError);
  doc.addEventListener('visibilitychange',poll);
  timer=win.setInterval(poll,250);
  move('checking','Checking the pinned Godot shell and browser capabilities.');
  if (identity.profile==='threaded' &&
      (!win.isSecureContext || !win.crossOriginIsolated || typeof win.SharedArrayBuffer!=='function'))
    finish('unsupported','Threaded mode requires HTTPS or localhost, cross-origin isolation and SharedArrayBuffer.');
})(window,document,engine,window.CyberSandBrowserIdentity);
