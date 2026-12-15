// LAB-ONLY reporter (not product): roles from location.hash.
// owner: after ready, wait `leave` ms then leave the document (owner document closed).
// contender: when refused as busy, poll Web Locks until the lease is free, wait
// `reload` ms, then reload (the "Reload this evaluator" action). Posts snapshots.
(function(){
  const q=new URLSearchParams(location.hash.slice(1)); const role=q.get('role')||'solo';
  const LOCK='cybersand.threaded.firefox.runtime.v1'; let sent=false; const t0=Date.now();
  const post=(extra)=>{ const s=window.CyberSandStartup?.snapshot?.()||{}; const a={};
    for(const x of (s.assets||[])) a[x.file]=(a[x.file]||0)+1;
    return fetch('/report',{method:'POST',body:JSON.stringify({role,run:q.get('run'),gen:sessionStorage.getItem('gen')||'0',phase:s.phase,detail:s.detail,elapsed_ms:s.elapsed_ms,admitted:s.admitted,invoked:s.engine_invoked,linear:s.wasm_linear_capacity_bytes,pool:s.pthread_metadata,assets:a,events:s.events,wall:Date.now(),...extra})}).catch(()=>{}); };
  const tick=async()=>{
    const s=window.CyberSandStartup?.snapshot?.(); if(!s) return;
    if(s.phase==='ready' && !sent){ sent=true; await post({}); if(role==='owner'){ setTimeout(async()=>{ await post({event:'owner-leaving'}); location.replace('/blank.html#owner-left'); }, +(q.get('leave')||1000)); } }
    else if(s.terminal && s.phase!=='ready' && !sent){ sent=true; await post({});
      if(role==='contender' && s.phase==='busy' && !sessionStorage.getItem('gen')){
        const w0=Date.now();
        while(true){ const st=await navigator.locks.query(); if(!(st.held||[]).some(h=>h.name===LOCK)) break; await new Promise(r=>setTimeout(r,25)); }
        await post({event:'lease-free', waited_ms:Date.now()-w0});
        sessionStorage.setItem('gen','1');
        setTimeout(()=>location.reload(), +(q.get('reload')||0));
      } }
  };
  setInterval(tick,100);
})();
