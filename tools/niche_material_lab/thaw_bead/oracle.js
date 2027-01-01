// Standalone symbolic phase/accounting model, no engine or filesystem access.
'use strict';
const MATS={BEAD:'Bead',WATER:'Water',SAND:'Sand'};
let assertions=0, rows=0;
function assert(c,msg){assertions++;if(!c)throw Error(msg);}
function step(old,ctx){
  // The symbolic payload is implicit in the provisional identity.
  if(old.m!==MATS.BEAD||old.a<0||old.a>7||old.b!==0||
    !Number.isInteger(old.a)||!ctx.due||!ctx.owned||!ctx.accepted) return old;
  const warm=ctx.targetValid&&ctx.mask!==0;
  if(!warm) return old.a===0?old:{...old,a:0};
  if(old.a<7)return {...old,a:old.a+1};
  return {m:MATS.WATER,a:ctx.maximum,b:0,tag:old.tag};
}
const stock=(s,max)=>s.m===MATS.BEAD?max:s.m===MATS.WATER?s.a:0;
for(let a=0;a<=8;a++)for(let b=0;b<=1;b++)
for(const due of [false,true])for(const owned of [false,true])
for(const accepted of [false,true])for(const targetValid of [false,true])
for(let mask=0;mask<16;mask++)for(const maximum of [63,127,255]){
  rows++;const old={m:MATS.BEAD,a,b,tag:42};
  const ctx={due,owned,accepted,targetValid,mask,maximum};
  const out=step(old,ctx);
  const good=a<=7&&b===0&&due&&owned&&accepted;
  const warm=targetValid&&mask!==0;
  if(!good)assert(out===old,'refusal');
  else if(!warm)assert(out.m===MATS.BEAD&&out.a===0,'cold reset');
  else if(a<7)assert(out.m===MATS.BEAD&&out.a===a+1,'one increment');
  else assert(out.m===MATS.WATER&&out.a===maximum&&out.b===0,'one phase change');
  assert(stock(out,maximum)===stock(old,maximum),'latent parcel conservation');
  assert(out.tag===old.tag,'unrelated tuple marker preserved');
  assert(old.a===a&&old.b===b,'input not mutated');
}
const ctx={due:true,owned:true,accepted:true,targetValid:true,mask:15,maximum:255};
let bead={m:MATS.BEAD,a:0,b:0,tag:9};
for(let t=1;t<=7;t++){bead=step(bead,ctx);assert(bead.m===MATS.BEAD&&bead.a===t,'successive accepted samples');}
assert(step(bead,{...ctx,accepted:false})===bead,'denied terminal sample');
assert(step(bead,{...ctx,due:false})===bead,'not due');
bead=step(bead,{...ctx,mask:0});assert(bead.a===0,'cold interrupts');
for(let t=1;t<=8;t++)bead=step(bead,ctx);
assert(bead.m===MATS.WATER&&bead.a===255,'eight new samples');
for(let t=0;t<100;t++)assert(step(bead,ctx)===bead,'spent payload cannot thaw again');
let batch=Array.from({length:12},(_,tag)=>({m:MATS.BEAD,a:0,b:0,tag}));
for(let t=0;t<8;t++)batch=batch.map((s,i)=>step(s,{...ctx,mask:i<8?1:0}));
assert(batch.filter(s=>s.m===MATS.WATER).length===8,'eight warm, four cold');
assert(batch.filter(s=>s.m===MATS.BEAD).length===4,'four retained');
assert(batch.reduce((sum,s)=>sum+stock(s,255),0)===12*255,'batch finite balance');
console.log('Thaw Bead oracle PASS '+rows+' rows / '+assertions+' assertions; 8/12 warm conversion, 4 cold retained; exact symbolic payload balance.');
