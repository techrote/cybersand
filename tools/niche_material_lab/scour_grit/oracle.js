"use strict";
// Symbolic local contract only. No native simulation, physical rates or chemistry.
const assert = require("node:assert/strict");
const T=(m, opts={})=>Object.freeze({m,a:0,b:0,water:0,temperature:17,...opts});
const G=T("ScourGrit",{temperature:24});
const M=T("MossyCobblestone",{temperature:10});
const E=T("Empty");
const normal=(c)=>!!c && c.a===0 && c.b===0 && c.water===0 &&
 Number.isFinite(c.temperature);
const ok=(a,b,c)=>a.m==="ScourGrit" && normal(a) &&
 b.m==="MossyCobblestone" && normal(b) &&
 c.geometry==="below" && c.sourceGround && c.targetGround &&
 c.visible && c.dry && !c.hot;
function step(a,b,c) {
 if (!c.snapshot || !c.sourceGround || !c.visible || a.m!=="ScourGrit" ||
     !normal(a)) return {a,b,accepted:false,fall:false};
 if (ok(a,b,c)) {
   if (!c.pairAccept) return {a,b,accepted:false,fall:false};
   return {a:T("Dust",{temperature:a.temperature}),
           b:T("Cobblestone",{temperature:b.temperature}),accepted:true,fall:false};
 }
 // Read-only fallback permission, not a movement result. Hot/wet candidate
 // compatibility is deliberately left to future native baseline qualification.
 return {a,b,accepted:false,fall:c.targetGround && c.geometry==="below" &&
   b.m==="Empty" && normal(b) && c.dry && !c.hot && c.moveAccept};
}
const base={geometry:"below", sourceGround:true,targetGround:true,visible:true,
 dry:true,hot:false,snapshot:true,pairAccept:true,moveAccept:true};
let checks=0, rows=0, accepts=0, falls=0;
function eq(a,b){assert.deepStrictEqual(a,b);checks++;}
function same(a,b){assert.strictEqual(a,b);checks++;}
const candidates=[G,T("Dust"),T("Sand"),T("ScourGrit",{a:1}),T("ScourGrit",{water:1}),T("ScourGrit",{temperature:NaN})];
const targets=[M,T("Cobblestone"),T("WetCobblestone"),T("MossWall"),T("Wall"),T("MossyCobblestone",{b:1}),T("MossyCobblestone",{water:1}),T("MossyCobblestone",{temperature:Infinity}),E];
const keys=["sourceGround","targetGround","visible","dry","hot","snapshot","pairAccept","moveAccept"];
for(let mask=0;mask<256;mask++){
 const ctx={...base};keys.forEach((k,i)=>ctx[k]=!!(mask&(1<<i)));
 for(const geometry of ["below","left","right","diagonal"]){
  ctx.geometry=geometry;
  for(let i=0;i<candidates.length;i++)for(let j=0;j<targets.length;j++){
   const a=candidates[i],b=targets[j];const r=step(a,b,ctx);rows++;
   // Independent matrix truth condition based on exact constructed case identities.
   const shape=geometry==="below" && i===0 && ctx.sourceGround &&
      ctx.targetGround && ctx.visible && ctx.dry && !ctx.hot && ctx.snapshot;
   const yes=shape && j===0 && ctx.pairAccept;
   const fall=shape && j===8 && ctx.moveAccept;
   same(r.accepted,yes);same(r.fall,fall);
   if(yes){accepts++;eq(r.a,T("Dust",{temperature:24}));eq(r.b,T("Cobblestone",{temperature:10}));}
   else {same(r.a,a);same(r.b,b);}
   if(fall)falls++;
  }
 }
}
// Sequential finite authored floor; pair acceptance is deliberately independent from motion.
const floor=Array.from({length:12},()=>M);
const leftover=[];
for(let i=0;i<6;i++){
 const r=step(G,floor[i],base);eq(r.accepted,true);
 floor[i]=r.b;leftover.push(r.a);
 const replay=step(r.a,floor[i],base);same(replay.accepted,false);
 same(replay.a,r.a);same(replay.b,floor[i]);
 const clean=step(G,floor[i],base);same(clean.accepted,false);same(clean.a,G);
}
same(floor.filter(c=>c.m==="Cobblestone").length,6);
same(floor.filter(c=>c.m==="MossyCobblestone").length,6);
same(leftover.filter(c=>c.m==="Dust").length,6);
const stale=step(G,M,{...base,snapshot:false});
same(stale.a,G);same(stale.b,M);same(stale.accepted,false);same(stale.fall,false);
const refused=step(G,M,{...base,pairAccept:false});
same(refused.a,G);same(refused.b,M);same(refused.accepted,false);same(refused.fall,false);
const competing=step(G,floor[0],base);same(competing.a,G);same(competing.accepted,false);
// Closed alternate stock unchanged; opening explicitly permits, never reports, a move.
same(step(G,T("Wall"),base).fall,false);same(step(G,E,base).fall,true);
console.log(JSON.stringify({status:"PASS symbolic only",rows,checks,accepts,fallPermissions:falls,fixture:"6 clean / 6 mossy / 6 spent, no replay"},null,2));
