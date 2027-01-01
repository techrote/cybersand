"use strict";
// Standalone fictional game contract: no native World, palette IDs or real materials.
const assert = require("node:assert/strict");
let checks=0, rows=0, accepted=0;
function same(actual, expected, label) { ++checks; assert.deepEqual(actual,expected,label); }
const cell=(material,a=0,b=0,temp=20,marker=material)=>({material,a,b,temp,marker});
const T="FacingTab", P="SteelPlate", E="EnamelSteel", C="Cullet";
const good={srcOwner:true,dstOwner:true,coverOwner:true,stored:true,domain:true,
  clear:true,epoch:true,coherent:true,due:true,commit:true};
const fresh=(v,material)=>({...v,material,a:0,b:0});
function attempt(tab, plate, cover, dx, dy, ctx) {
  const prior=[tab,plate,cover], none={accepted:false,slots:prior};
  if(tab.material!==T || tab.a!==0 || tab.b!==0 ||
     dx!==0 || dy!==1 || plate.material!==P || plate.a!==0 || plate.b!==0 ||
     cover.material!=="Empty" || cover.a!==0 || cover.b!==0 ||
     !ctx.srcOwner || !ctx.dstOwner || !ctx.coverOwner ||
     !ctx.stored || !ctx.domain || !ctx.clear || !ctx.epoch ||
     !ctx.coherent || !ctx.due || !ctx.commit) return none;
  // Models a single accepted atomic transaction, never a native write primitive.
  return {accepted:true,slots:[fresh(tab,C),fresh(plate,E),cover]};
}
const sources=[cell(T,0,0,31,"tab"),cell(T,1),cell(T,0,1),cell(C),cell("Stone")];
const targets=[cell(P,0,0,47,"plate"),cell(P,1),cell(P,0,1),cell(E),cell("PaintedSteel"),cell("Empty")];
const covers=[cell("Empty",0,0,89,"opening"),cell("Empty",1),cell("Empty",0,1),cell("Wall"),cell("Water")];
const offsets=[[0,1],[1,1],[-1,1],[0,-1],[1,0]];
const keys=Object.keys(good), all=(1<<keys.length)-1;
for (let si=0;si<sources.length;++si)
for (let ti=0;ti<targets.length;++ti)
for (let ci=0;ci<covers.length;++ci)
for (let di=0;di<offsets.length;++di)
for (let mask=0;mask<=all;++mask) {
  const tab=Object.freeze({...sources[si]}), plate=Object.freeze({...targets[ti]}),
    cover=Object.freeze({...covers[ci]});
  const before=[{...tab},{...plate},{...cover}];
  const ctx=Object.fromEntries(keys.map((key,i)=>[key,!!(mask&(1<<i))]));
  const result=attempt(tab,plate,cover,...offsets[di],ctx);
  // Independent matrix: unique accepted source/target/cover/direction row,
  // and no missing authority bit.
  const expect=si===0 && ti===0 && ci===0 && di===0 && mask===all;
  same(result.accepted,expect,"explicit acceptance matrix");
  same([tab,plate,cover],before,"no in-place mutation");
  same(result.slots,expect?[{...before[0],material:C},{...before[1],material:E},before[2]]:before,
       "exact output tuple; no partial commit or read-slot change");
  if(result.accepted) {
    accepted++;
    same(result.slots.filter(x=>x.material!=="Empty").length,2,"occupied slots conserved");
    same(result.slots[2],before[2],"cover read-only");
  }
  rows++;
}
function step(slots,ctx=good) { return attempt(...slots,0,1,ctx).slots; }
const start=Array.from({length:8},(_,i)=>[
  cell(T,0,0,21+i,"tab-"+i),
  cell(i===7?"PaintedSteel":P,0,0,45+i,"plate-"+i),
  cell("Wall",0,0,18,"cover-"+i)]);
const keep=start.map(a=>a.map(b=>({...b})));
let row=start;
for(let i=0;i<10;++i) row=row.map(s=>step(s));
same(row,keep,"covered row sleeps without spending");
row=row.map((s,i)=>i%2===0?[s[0],s[1],cell("Empty",0,0,5+i,"opening-"+i)]:s);
const revealed=row;
const stale=row.map(s=>step(s,{...good,epoch:false}));
same(stale,revealed,"stale opening cannot spend");
const rejected=row.map(s=>step(s,{...good,commit:false}));
same(rejected,revealed,"denied pair cannot partially cover plate");
row=row.map(s=>step(s));
same(row.map(s=>s[0].material),[C,T,C,T,C,T,C,T],"uncovered only");
same(row.map(s=>s[1].material),[E,P,E,P,E,P,E,"PaintedSteel"],"four real transfers");
same(row.map(s=>s[2]),revealed.map(s=>s[2]),"independent read-only openings");
for(let i=0;i<4;++i) {
  const at=i*2;
  same(row[at][0].marker,"tab-"+at,"own provenance");
  same(row[at][1].marker,"plate-"+at,"plate provenance");
  same(row[at][0].temp,21+at,"own temp unchanged");
  same(row[at][1].temp,45+at,"plate temp unchanged");
}
const once=row;
for(let i=0;i<30;++i)row=row.map(s=>step(s));
same(row,once,"no repeat or adjacent propagation");
row=row.map(s=>[s[0],s[1],cell("Empty")]);
row=row.map(s=>step(s));
same(row.map(s=>s[1].material),[E,E,E,E,E,E,E,"PaintedSteel"],"opening remainder converts only exact plates");
same(row.map(s=>s[0].material),[C,C,C,C,C,C,C,T],"wrong stock never spends");
const restoredPlate=[row[0][0],cell(P),cell("Empty")];
same(step(restoredPlate),restoredPlate,"native later plate identity recovery cannot recharge spent tab");
same(rows,768000);
same(accepted,1);
console.log(JSON.stringify({symbolicRows:rows,checks,acceptedMatrixRows:accepted,sequenceConverted:7}));
