// Dry Quench Shot: symbolic direct-contact transaction, not a native World test.
// All materials and state fields are fictional simulation symbols.
// The full owner transaction must validate both tuples and both destinations.
const cell=(id,a=0,b=0,t=0)=>({id,a,b,t});
const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
function step(source,below,c) {
  const unchanged={source:{...source},below:{...below},fired:false,hold:false};
  // A spent cell, a foreign Play owner, or an unrelated phase cannot offer.
  if(source.id!=="shot"||source.a!==0||source.b!==0||!c.sourceOwned) return unchanged;
  if(c.offset!=="below"||below.id!=="molten-glass"||!c.targetOwned) return unchanged;
  // Only an eligible current source/target pair is allowed to hold in contact.
  // Contact remains in place until an eligible contact lane or an owner update.
  if(!c.due||!c.accept||!c.current) return {...unchanged,hold:true};
  // This branch models one indivisible commit. Never perform these writes
  // separately in native code; neither may be visible without the other.
  return {source:cell("sand",0,0,source.t),below:cell("glass",0,0,below.t),fired:true,hold:false};
}
function run(){
 let rows=0,fired=0,checks=0;
 const assert=(condition,msg)=>{checks++;if(!condition)throw Error(msg)};
 const materials=["molten-glass","lava","water","brine","glass","fire","empty","wall","shot","sand"];
 for(const sourceId of ["shot","sand","glass"])
 for(const offset of ["below","above","side","diagonal"])
 for(const mat of materials)
 for(let mask=0;mask<32;mask++){
  const [sourceOwned,targetOwned,due,accept,current]=Array.from({length:5},(_,i)=>Boolean(mask&(1<<i)));
  const src=cell(sourceId,0,0,11),dst=cell(mat,179,4,200);
  const c={offset,sourceOwned,targetOwned,due,accept,current};
  const r=step(src,dst,c);
  const expected=sourceId==="shot"&&offset==="below"&&mat==="molten-glass"&&sourceOwned&&targetOwned&&due&&accept&&current;
  assert(r.fired===expected,"exact eligibility");
  assert(r.hold===(sourceId==="shot"&&offset==="below"&&mat==="molten-glass"&&sourceOwned&&targetOwned&&!expected),"hold only at eligible contact while awaiting acceptance");
  if(expected){
   fired++;
   assert(same(r.source,cell("sand",0,0,11))&&same(r.below,cell("glass",0,0,200)),"both products and preserved toy temperature");
  }else assert(same(r.source,src)&&same(r.below,dst),"rejected tuple unchanged");
  assert(same(src,cell(sourceId,0,0,11))&&same(dst,cell(mat,179,4,200)),"no input mutation");
  rows++;
 }
 const ok={offset:"below",sourceOwned:true,targetOwned:true,due:true,accept:true,current:true};
 let s=cell("shot"),m=cell("molten-glass",180,6,220);
 for(const patch of [{due:false},{accept:false},{current:false},{targetOwned:false},{sourceOwned:false},{offset:"diagonal"}]){
  const r=step(s,m,{...ok,...patch});assert(!r.fired&&same(r.source,s)&&same(r.below,m),"denied sequence");
 }
 const committed=step(s,m,ok);assert(committed.fired,"accepted contact");
 let remaining=cell("molten-glass",180,6,220);
 for(let i=0;i<100;i++){const r=step(committed.source,remaining,ok);assert(!r.fired&&same(r.below,remaining),"spent grain cannot cool");}
 const stale=step(s,cell("water",255,0,25),ok);
 assert(!stale.fired&&same(stale.source,s)&&stale.below.a===255,"water unchanged");
 const nonFresh=step(cell("shot",1,0),m,ok);assert(!nonFresh.fired,"malformed source state refuses");
 // Sixteen distinct cells offer one transaction each, only twelve fresh
 // eligible molten targets; a second pass cannot increase conversion count.
 let track=Array.from({length:16},(_,i)=>({s:cell("shot"),t:cell(i<12?"molten-glass":"lava",180,6,220)}));
 for(let pass=0;pass<2;pass++)track=track.map(v=>{const r=step(v.s,v.t,ok);return{s:r.source,t:r.below}});
 assert(track.filter(v=>v.s.id==="sand").length===12,"twelve source debits");
 assert(track.filter(v=>v.t.id==="glass").length===12,"twelve target changes");
 assert(track.filter(v=>v.s.id==="shot"&&v.t.id==="lava").length===4,"unspent lava controls");
 return {rows,fired,checks,matched:12,untouched:4};
}
if(typeof module!=="undefined"&&require.main===module) console.log("PASS",JSON.stringify(run()));
