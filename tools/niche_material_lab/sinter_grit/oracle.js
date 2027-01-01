// Sinter Grit reference transition. Standalone symbolic oracle; not engine code.
function step(a, c) {
  if (!Number.isInteger(a) || a < 0 || a > 7) throw Error("bad dose");
  const unchanged = {mat:"grit",a,offerFall:false};
  if (!c.owned) return unchanged;
  if (!c.backed) {
    if (a && !c.accept) return unchanged;
    return {mat:"grit",a:0,offerFall:true};
  }
  if (!c.wet && !c.due) return unchanged;
  const next = c.wet ? 0 : c.hot ? a+1 : Math.max(0,a-1);
  if (next === a || !c.accept) return unchanged;
  return next === 8 ? {mat:"firebrick",a:0,offerFall:false}
                    : {mat:"grit",a:next,offerFall:false};
}
function assert(test,msg) { if(!test) throw Error(msg); }
let matrix=0, cures=0;
for(let a=0;a<=7;a++) for(let mask=0;mask<64;mask++){
 const [owned,backed,wet,due,hot,accept]=Array.from({length:6},(_,i)=>Boolean(mask&(1<<i)));
 const c={owned,backed,wet,due,hot,accept}, r=step(a,c);
 assert(r.a>=0&&r.a<=7,"dose bound");
 assert(r.mat==="grit"||r.mat==="firebrick","conservation");
 assert(!r.offerFall||(owned&&!backed&&r.a===0),"fall precondition");
 const cure=owned&&backed&&!wet&&due&&hot&&accept&&a===7;
 assert((r.mat==="firebrick")===cure,"cure iff eight accepted doses");
 if(!owned || !accept&&a>0) assert(r.mat==="grit"&&r.a===a,"refusal/ownership");
 if(cure)cures++;
 matrix++;
}
const good={owned:true,backed:true,wet:false,due:true,hot:true,accept:true};
let r={mat:"grit",a:0};
for(let i=0;i<7;i++){r=step(r.a,good);assert(r.mat==="grit"&&r.a===i+1,"dose sequence");}
assert(step(r.a,good).mat==="firebrick","eighth update cures");
assert(step(7,{...good,wet:true}).a===0,"wet cancels");
assert(step(7,{...good,hot:false}).a===6,"cold decays");
assert(step(7,{...good,backed:false}).offerFall,"movement reset");
assert(step(7,{...good,accept:false}).a===7,"retry on refusal");
assert(step(7,{...good,due:false}).a===7,"not due");
console.log("PASS: "+matrix+" rows, "+cures+" cure row; seven progress updates + eighth cure; five edge controls.");
