"use strict";
// Isolated symbolic game contract, not native World or real mechanics.
const assert = require("node:assert/strict");
const D="DrawShim", W="Wall", E="Empty", C="Cullet";
const cell=(material,a=0,b=0,temp=20,marker=material)=>({material,a,b,temp,marker});
const keys=["stored","sameDomain","srcOwn","leftOwn","rightOwn","clear","epoch","due","commit"];
const good=Object.fromEntries(keys.map(k=>[k,true]));
const clean=(v,m)=>v.material===m&&v.a===0&&v.b===0;
let checks=0, rows=0, acceptedRows=0;
function eq(a,b,what){++checks; assert.deepEqual(a,b,what);}
function attempt(slots,ctx) {
  const [left,src,right]=slots;
  const none={direction:0,slots};
  if(!clean(src,D)||keys.some(k=>ctx[k]!==true))return none;
  const dir=clean(left,W)&&clean(right,E)?1:clean(right,W)&&clean(left,E)?-1:0;
  if(!dir)return none;
  // One modeled accepted commit; neither separate native writes nor physics.
  const product={...src,material:C,a:0,b:0};
  return dir===1?{direction:1,slots:[left,right,product]}:
                 {direction:-1,slots:[product,left,right]};
}
const srcs=[cell(D,0,0,73,"source"),cell(D,1),cell(D,0,2),cell(C),cell("Glass")];
const sides=[cell(W,0,0,31,"wall"),cell(E,0,0,88,"vacancy"),cell(W,1),cell(E,0,1),cell("Water"),cell(C),cell("SteelPlate")];
const n=1<<keys.length, all=n-1;
for(let i=0;i<srcs.length;i++)for(let j=0;j<sides.length;j++)for(let k=0;k<sides.length;k++)for(let mask=0;mask<n;mask++){
  const slots=[Object.freeze({...sides[j]}),Object.freeze({...srcs[i]}),Object.freeze({...sides[k]})];
  const prior=slots.map(x=>({...x}));
  const out=attempt(slots,Object.fromEntries(keys.map((key,z)=>[key,Boolean(mask&(1<<z))])));
  const dir=i===0&&mask===all?(j===0&&k===1?1:j===1&&k===0?-1:0):0;
  eq(out.direction,dir,"independent acceptance matrix");
  eq(slots,prior,"immutable source and witnesses");
  eq(out.slots,dir===1?[prior[0],prior[2],{...prior[1],material:C}]:
    dir===-1?[{...prior[1],material:C},prior[0],prior[2]]:prior,"exact mirrored custody");
  if(dir){acceptedRows++;eq(out.slots.filter(x=>x.material!==E).length,2,"one occupied stock and one backing");}
  rows++;
}
// An optimistic snapshot is valid only if all three witnesses remain exact.
function capture(g,idx) {return g.slice(idx-1,idx+2).map(x=>({...x}));}
function apply(g, idx, observed, ctx=good){
  const live=capture(g,idx);
  const exact=JSON.stringify(live)===JSON.stringify(observed);
  const out=attempt(live,{...ctx,epoch:ctx.epoch&&exact});
  if(!out.direction)return g;
  const next=g.slice();next.splice(idx-1,3,...out.slots);
  return next;
}
const prison=[cell(W),cell(D,0,0,19,"left-stock"),cell(W)];
let blocked=prison;
for(let i=0;i<25;i++)blocked=apply(blocked,1,capture(blocked,1));
eq(blocked,prison,"parked start indefinitely");
const opening=[prison[0],prison[1],cell(E,0,0,45,"right-open")];
const snapshot=capture(opening,1);
const reclosed=[opening[0],opening[1],cell("Water")];
eq(apply(reclosed,1,snapshot),reclosed,"stale outlet occupancy");
const missingBacking=[cell(E),opening[1],opening[2]];
eq(apply(missingBacking,1,snapshot),missingBacking,"stale backing removal");
eq(apply(opening,1,snapshot,{...good,commit:false}),opening,"denied pair no partial mutation");
const moved=apply(opening,1,snapshot);
eq(moved,[opening[0],opening[2],{...opening[1],material:C}],"one exposed release");
eq(apply(moved,1,snapshot),moved,"spent stale replay");
const mirror=[cell(E,0,0,41,"left-open"),cell(D,0,0,77,"right-stock"),cell(W)];
eq(apply(mirror,1,capture(mirror,1)),[{...mirror[1],material:C},mirror[0],mirror[2]],"mirrored release");
const both=[cell(E),cell(D),cell(E)];
eq(apply(both,1,capture(both,1)),both,"both vacant ambiguous");
const contested=[cell(W),cell(D,0,0,25,"a"),cell(E,0,0,11,"pocket"),cell(D,0,0,27,"b"),cell(W)];
const ca=capture(contested,1), cb=capture(contested,3);
const aWins=apply(contested,1,ca);
eq(apply(aWins,3,cb),aWins,"second stale contender cannot overwrite winner");
eq(aWins.map(x=>x.material),[W,E,C,D,W],"single accepted stock move");
const bWins=apply(contested,3,cb);
eq(apply(bWins,1,ca),bWins,"opposite order also refuses loser");
eq(bWins.map(x=>x.material),[W,D,C,E,W],"mirrored single accepted stock move");
// A later ordinary external removal frees that exact pocket, not another attempt on a stale snapshot.
const newVacancy=aWins.map((x,i)=>i===2?cell(E,0,0,12,"new-pocket"):x);
eq(apply(newVacancy,3,cb),newVacancy,"old vacancy witness is stale even after refill");
const next=apply(newVacancy,3,capture(newVacancy,3));
eq(next.map(x=>x.material),[W,E,C,E,W],"fresh accepted next release");
eq(next[2].marker,"b","second stock carried only on fresh vacancy");
eq(rows,125440);eq(acceptedRows,2);
console.log(JSON.stringify({symbolicRows:rows,checks,acceptedMatrixRows:acceptedRows,sequence:"blocked, mirrored, contended and fresh-only release"}));
