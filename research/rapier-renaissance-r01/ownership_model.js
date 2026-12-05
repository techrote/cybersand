// Abstract ownership transition enumeration. Run: node ownership_model.js
function exploreOwnership() {
  // Proposed abstract protocol, not Rust implementation or proof of Rayon.
  // One outstanding target, one result consumer, one claim per target.
  const init={phase:"pending",owner:null,receiver:"live",claims:0,starts:0,finishes:0,restores:0,discards:0,failuresObserved:0};
  const key=s=>JSON.stringify(s);
  const set=(s,d)=>({...s,...d});
  function transitions(s) {
    const next=[];
    const add=(action,d)=>next.push([action,set(s,d)]);
    if(s.phase==="pending") {
      for(const who of ["joiner","worker"])
        add("atomic_claim_"+who,{phase:"claimed",owner:who,claims:s.claims+1});
      // Cancellation policy: cancellation can win only before claim.
      add("drop_receiver_pending",{phase:"cancelled",receiver:"closed",discards:s.discards+1});
    }
    if(s.phase==="claimed"){
      add("start_owner",{phase:"running",starts:s.starts+1});
    }
    if(s.phase==="running"){
      add("finish_ok",{phase:s.receiver==="live"?"ready":"discarded",finishes:s.finishes+1,discards:s.discards+(s.receiver==="closed"?1:0)});
      add("finish_err",{phase:s.receiver==="live"?"failed":"discarded",finishes:s.finishes+1,discards:s.discards+(s.receiver==="closed"?1:0)});
    }
    if(["claimed","running"].includes(s.phase)&&s.receiver==="live")add("drop_receiver_inflight",{receiver:"closed"});
    if(s.phase==="ready"){
      add("restore_result",{phase:"restored",receiver:"closed",restores:s.restores+1});
      add("drop_receiver_ready",{phase:"discarded",receiver:"closed",discards:s.discards+1});
    }
    if(s.phase==="failed"){
      add("observe_failure",{phase:"failure_observed",receiver:"closed",failuresObserved:s.failuresObserved+1});
      add("drop_receiver_failed",{phase:"discarded",receiver:"closed",discards:s.discards+1});
    }
    return next;
  }
  function valid(s) {
    if(!(0<=s.finishes && s.finishes<=s.starts && s.starts<=s.claims && s.claims<=1))return false;
    if(s.claims===0&&s.owner!==null || s.claims===1&&s.owner===null)return false;
    if(s.restores+s.discards+s.failuresObserved>1)return false;
    if(s.restores===1&&(s.finishes!==1||s.phase!=="restored"))return false;
    if(s.phase==="cancelled"&&(s.claims!==0||s.starts!==0||s.finishes!==0))return false;
    if(["ready","failed"].includes(s.phase)&&(s.finishes!==1||s.receiver!=="live"))return false;
    if(["restored","discarded","cancelled","failure_observed"].includes(s.phase)&&s.receiver!=="closed")return false;
    return true;
  }
  const seen=new Map([[key(init),{s:init,trace:[]}]]),todo=[key(init)], terminals=[],edges=[];
  while(todo.length){
    const id=todo.shift(), {s,trace}=seen.get(id);
    if(!valid(s))throw Error("invariant violation: "+id);
    const t=transitions(s);
    if(!t.length)terminals.push({state:s,trace});
    for(const [action,ns] of t){
      const nid=key(ns);edges.push({from:id,action,to:nid});
      if(!seen.has(nid)){seen.set(nid,{s:ns,trace:[...trace,action]});todo.push(nid);}
    }
  }
  // Check absence of cycles in this deliberately finite, no-stutter protocol.
  const adjacency=new Map();
  for(const e of edges){if(!adjacency.has(e.from))adjacency.set(e.from,[]);adjacency.get(e.from).push(e.to);}
  const visiting=new Set(),visited=new Set();
  function dfs(id){if(visiting.has(id))throw Error("unexpected cycle");if(visited.has(id))return;visiting.add(id);for(const n of adjacency.get(id)||[])dfs(n);visiting.delete(id);visited.add(id);}
  dfs(key(init));
  const terminalCounts={};for(const t of terminals)terminalCounts[t.state.phase]=(terminalCounts[t.state.phase]||0)+1;
  return {schema:"r01-ownership-abstract-v1",assumptions:["one target, one receiver","claim and pending cancellation are linearizable","one owner executes at most once","owner execution terminates success/failure, no nested scheduling represented","receiver closure discards a result rather than restoring it","no stutter, no memory-model, no mutex poison or FFI modeled"],states:seen.size,edges:edges.length,terminalCounts,terminals,allInvariantsHold:true,acyclic:true,negativeExamples:[{weakenedRule:"split check and claim",trace:["joiner observes pending","worker observes pending","joiner claims based on stale observation","worker claims based on stale observation"],violation:"two claims possible without atomic transition"},{weakenedRule:"running owner assumed to guarantee completion",trace:["worker claims","joiner blocks","worker enters unrelated job dependent on joiner return"],violation:"progress fails despite unique ownership"},{weakenedRule:"consume implies quiescence",trace:["worker publishes result","joiner consumes","worker performs additional application work"],violation:"result transfer alone is not a structured join"}]};
}
console.log(JSON.stringify(exploreOwnership(),null,2));
