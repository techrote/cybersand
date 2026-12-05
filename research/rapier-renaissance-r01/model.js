// R01 simplified state exploration. Run: node model.js
function runModel() {
  // Abstraction: n independent parent continuations, each at its receive;
  // q=queued, r=producer sent, d=parent returned. An occupied/sleeping spare
  // is not represented as an eligible executor. Producers are atomic.
  const explore=(n,cooperative)=>{
    let first="q".repeat(n), seen=new Set([first]), todo=[first], edges=0, stuck=[], done=0;
    while(todo.length){
      const s=todo.pop();
      if(s==="d".repeat(n)){done++;continue;}
      let next=new Set();
      for(let i=0;i<n;i++){
        if(s[i]==="r") next.add(s.slice(0,i)+"d"+s.slice(i+1));
        if(s[i]==="q" && cooperative) next.add(s.slice(0,i)+"r"+s.slice(i+1));
        // Once a parent returns, its worker is eligible to execute queued work.
        if(s[i]==="d")for(let j=0;j<n;j++)if(s[j]==="q")next.add(s.slice(0,j)+"r"+s.slice(j+1));
      }
      edges+=next.size;
      if(!next.size)stuck.push(s);
      for(const t of next)if(!seen.has(t)){seen.add(t);todo.push(t);}
    }
    return {n,policy:cooperative?"cooperative":"blocking",states:seen.size,edges,terminal_success:done,dead_end_count:stuck.length,dead_end_examples:stuck.slice(0,3)};
  };
  const independent=[];
  for(let n=1;n<=6;n++){independent.push(explore(n,false),explore(n,true));}
  // A parent may yield into an unrelated job U. U waits for the parent.
  // Even if a producer on another worker sends, the parent cannot poll again
  // until U returns. This is a stack/dependency model, not Rayon simulation.
  const nested={states:["P waiting, producer queued, U queued","P yields into U; U awaits P return","producer completes independently","P continuation still suspended in U; U cannot return"],cycle:["P continuation -> U return","U return -> P continuation"],producer_completed:true,parent_can_return:false};
  // A finite LIFO backlog delays the older producer by k full job executions.
  const fifoLifo=[0,1,10,100,1000].map(k=>({newer_jobs:k,producer_rank_lifo:k+1,producer_rank_fifo:1}));
  // A finite exact rank proof under the model: queued=2, ready=1, done=0.
  if(independent.some(x=>x.policy==="cooperative"&&(x.dead_end_count!==0||x.terminal_success!==1)))throw Error("unexpected cooperative terminal state");
  if(independent.some(x=>x.policy==="blocking"&&x.dead_end_count!==1))throw Error("missing saturated control");
  return {schema:"r01-abstract-progress-v1",assumptions:["atomic terminating independent producers","all parents start waiting with one queued producer per parent","no external injection, locks, nested tasks or wake transitions in saturation model","only returned parent workers or cooperative waiting workers can make producer progress","no stutter transitions; conditional on scheduling enabled transitions"],independent,nested,fifoLifo};
}
console.log(JSON.stringify(runModel(), null, 2));
