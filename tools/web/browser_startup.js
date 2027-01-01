// The Firefox runtime and IDBFS leases are independent of native profile locks.
(function (win, doc, engine, identity) {
  'use strict';
  const deadline = 180000, begun = Date.now();
  const firefox = /Firefox\//.test(win.navigator.userAgent);
  const guarded = identity.profile === 'threaded' && firefox;
  const lockName = 'cybersand.threaded.firefox.runtime.v1';
  const events = [];
  let phase = 'checking', detail = '', terminal = false, invoked = false;
  let engineResolved = false, admitted = false, releaseLease = null;
  let userfs = 'pending', releaseUserfs = null;
  const reload = win.performance.getEntriesByType('navigation')[0]?.type === 'reload';
  const handovers = [];
  let attempt, readyResolve, timer, progress = null, observedError = null;
  const titles = {
    checking:'Checking browser capabilities', admission:'Checking runtime admission',
    downloading:'Downloading application', initializing:'Initializing engine / WASM',
    preparing:'Preparing native simulation', ready:'Application ready',
    unsupported:'Unsupported browser capability', busy:'Another active Firefox Threaded instance',
    exhausted:'Resource exhaustion reported', timeout:'Initialization timed out',
    lost:'Graphics context lost', stopped:'WebAssembly execution stopped',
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
      admitted,userfs,handovers:handovers.map(h=>({...h})),engine_invoked:invoked,engine_start_promise_resolved:engineResolved,progress,
      observation_error:observedError,wasm_linear_capacity_bytes:linearBytes,pthread_metadata:pool,
      frame_queue:win.CyberSandFrames?.snapshot() ?? null,assets,events:events.map(e=>({...e})),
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
    if (next!=='ready' && !invoked) {
      releaseLease?.();
      releaseUserfs?.();
    }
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
  // A successful start does not imply that later allocations or GPU work
  // will succeed. Keep the document lease until the actual VM is destroyed.
  // Ignore unrelated script errors. Never mark a pending save successful.
  function runtimeStop(next, message) {
    if (phase !== 'ready') return;
    observedError = message;
    phase = next;
    detail = message + ' Unacknowledged changes may be lost. Reload to reopen a saved start.';
    events.push({phase:next,elapsed_ms:Date.now()-begun});
    render();
  }
  function trap(event) {
    const cause = event.error || event.reason;
    if (!cause) return;
    const message = errorMessage(cause);
    if ((win.WebAssembly && cause instanceof win.WebAssembly.RuntimeError) || (isOOM(message) && /wasm|abort/i.test(message)))
      runtimeStop(isOOM(message) ? 'exhausted' : 'stopped',message);
  }
  win.addEventListener('error',trap);
  win.addEventListener('unhandledrejection',trap);
  doc.querySelector('#canvas')?.addEventListener('webglcontextlost',() => {
    const message = 'The browser lost the WebGL drawing context.';
    if (!terminal) fail(new Error(message));
    else runtimeStop('lost',message);
  });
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
  // page.close() or reload may complete before the departing renderer
  // releases its Web Locks. On explicit reload only, queue one cancellable
  // request. A normal second tab is still tested immediately. Do not steal
  // the lock, unmount a live writer, or switch a running MEMFS to IDBFS.
  function requestLease(name, callback) {
    const locks = win.navigator.locks;
    if (!reload || typeof win.AbortController !== 'function')
      return locks.request(name,{mode:'exclusive',ifAvailable:true},callback);
    const cancellation = new win.AbortController();
    const began = win.performance.now();
    const timer = win.setTimeout(()=>cancellation.abort(),1000);
    let settled = false;
    const accept = lock => {
      settled = true;
      win.clearTimeout(timer);
      const granted = !!lock && !cancellation.signal.aborted && !terminal;
      handovers.push({name,granted,elapsed_ms:Math.round(win.performance.now()-began)});
      return callback(granted ? lock : null);
    };
    return locks.request(name,{mode:'exclusive',signal:cancellation.signal},accept)
      .catch(error=>{
        win.clearTimeout(timer);
        if (!settled && error.name==='AbortError') return accept(null);
        throw error;
      });
  }
  function acquire() {
    if (!guarded) return Promise.resolve(true);
    if (!win.navigator.locks) {
      finish('unsupported','Firefox Threaded admission requires Web Locks. Use the separate Compatibility evaluator.');
      return Promise.resolve(false);
    }
    move('admission','Checking this browser storage partition and origin before expensive WASM startup.');
    return new Promise(resolve=>{
      try {
        requestLease(lockName,lock=>{
          if (terminal) { resolve(false); return; }
          if (!lock) {
            finish('busy','Save and close the other Firefox Threaded CyberSand tab, then reload this tab. Independent browser profiles and origins are not locked by this tab.');
            resolve(false); return;
          }
          admitted=true;
          const lifetime=new Promise(release=>{ releaseLease=release; });
          resolve(true); return lifetime;
        }).catch(error=>{fail(error);resolve(false);});
      } catch(error) { fail(error); resolve(false); }
    });
  }
  function acquireUserfs(options) {
    // Godot reconciles the whole /userfs mirror on sync. Two writers can
    // delete each other's unseen saves even when their filenames differ.
    // Only one document may mount it. A contender still has a writable MEMFS
    // and can import or download starts. Native profiles have their own locks.
    if (!win.navigator.locks || win.CyberSandGoblinBootstrap?.isolated_memfs ||
        (Array.isArray(options.persistentPaths) && !options.persistentPaths.length))
      return Promise.resolve(false);
    return new Promise(resolve=>{
      try {
        requestLease('cybersand.userfs.v1',lock=>{
          if (!lock || terminal) { resolve(false); return; }
          const lifetime=new Promise(release=>{ releaseUserfs=release; });
          resolve(true);
          return lifetime;
        }).catch(()=>resolve(false));
      } catch { resolve(false); }
    });
  }
  const startGame=engine.startGame;
  if (typeof startGame!=='function') { finish('failed','Pinned engine startGame interface unavailable.'); return; }
  engine.startGame=function(options={}) {
    if (attempt) return attempt;
    if (terminal) return stop;
    const run=async()=>{
      if (!await acquire() || terminal) return stop;
      const exclusive=await acquireUserfs(options);
      if (terminal) return stop;
      userfs=exclusive?'exclusive':'transient';
      if (!exclusive) options={...options,persistentPaths:[],persistentDrops:false};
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
