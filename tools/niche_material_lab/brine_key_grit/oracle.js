"use strict";
// Standalone fictional game movement transaction oracle. No World, no IDs.
const assert = require("node:assert/strict");
let checks=0, rows=0, swapRows=0, vacantRows=0;
function same(actual, expected, label) { ++checks; assert.deepEqual(actual,expected,label); }
const G="BrineKeyGrit";
const grain=(stateA=0,stateB=0)=>({material:G,a:stateA,b:stateB,temp:41,marker:"grain"});
const stock=(material,a=0,b=0,temp=83,marker="stock")=>({material,a,b,temp,marker});
const vacant=()=>stock("Empty",0,0,20,null);
const goods={sourceOwner:true,targetOwner:true,stored:true,domain:true,clear:true,epoch:true,coherent:true,accepted:true,permeabilityDue:true,wholeCellBrine:true};
function attempt(source,target,dx,dy,ctx) {
  const unchanged={kind:"none",pair:[source,target]};
  // All flags are synthetic preconditions, not native authority.
  if (source.material!==G || source.a!==0 || source.b!==0 ||
      !ctx.sourceOwner || !ctx.targetOwner || !ctx.stored || !ctx.domain ||
      !ctx.clear || !ctx.epoch || !ctx.coherent || !ctx.accepted ||
      dy!==1 || Math.abs(dx)>1) return unchanged;
  if (target.material==="Empty" && target.a===0 && target.b===0)
    return {kind:"vacancy",pair:[vacant(),source]};
  if (target.material==="Brine" && dx===0 &&
      ctx.permeabilityDue && ctx.wholeCellBrine)
    return {kind:"brine-swap",pair:[target,source]};
  return unchanged;
}
const rowsSources=[grain(),grain(1),grain(0,1),stock("Sand"),stock("Brine")];
const rowsTargets=[vacant(),stock("Empty",1,0),stock("Brine",5,9,72),stock("Water",222,1),
  stock("Oil"),stock("Smoke"),stock("Salt"),stock("Wall"),grain()];
const offsets=[[-1,-1],[0,-1],[1,-1],[-1,0],[0,0],[1,0],[-1,1],[0,1],[1,1],[2,1]];
const keys=Object.keys(goods);
const baseMask=0xff; // common eight acceptance requirements
for (let si=0;si<rowsSources.length;++si)
for (let ti=0;ti<rowsTargets.length;++ti)
for (const [dx,dy] of offsets)
for (let mask=0;mask<1<<keys.length;++mask) {
  const source=Object.freeze({...rowsSources[si]}), target=Object.freeze({...rowsTargets[ti]});
  const before=[{...source},{...target}];
  const ctx=Object.fromEntries(keys.map((key,i)=>[key,!!(mask&(1<<i))]));
  const actual=attempt(source,target,dx,dy,ctx);
  let expected={kind:"none",pair:before};
  // Independent matrix lookup by row/column and direction.
  if(si===0 && (mask&baseMask)===baseMask && dy===1) {
    if(ti===0 && [-1,0,1].includes(dx))
      expected={kind:"vacancy",pair:[vacant(),before[0]]};
    if(ti===2 && dx===0 && mask===1023)
      expected={kind:"brine-swap",pair:[before[1],before[0]]};
  }
  same(actual,expected,"permission and full payload tuple");
  same([source,target],before,"immutable input");
  if(actual.kind==="brine-swap") {
    ++swapRows;
    same(actual.pair,[before[1],before[0]],"conserved occupied identities, state and temperatures");
  }
  if(actual.kind==="vacancy") {
    ++vacantRows;
    same(actual.pair[1],before[0],"vacancy transports unchanged grain payload");
  }
  ++rows;
}
// Dimensionless descriptor comparison: monotonic density law cannot express
// the selected Brine-only permission with a single ordinary falling density.
// Check every uint16 density, not real-world density or fluid properties.
let impossibleMatches=0;
for(let density=0;density<=65535;++density) {
  const matrix=[density>800,density>1000,density>1120]; // Oil/Water/Brine
  if (matrix[2] && !matrix[0] && !matrix[1]) ++impossibleMatches;
}
same(impossibleMatches,0,"no ordinary scalar density produces selected permission");
same([1600>800,1600>1000,1600>1120],[true,true,true],"stock Sand generic comparisons");
// Illustrative abstract 1D array stepping a single grain to the next actual
// slot. No flow, pressure, timing or native solver invoked.
const initial=material=>[grain(),stock(material,material==="Brine"?17:0,2,54,"first"),
                          stock(material,material==="Brine"?9:0,8,55,"second"),vacant(),stock("Wall")];
function down(col,ctx=goods) {
  const at=col.findIndex(x=>x.material===G);
  if (at<0 || at+1>=col.length) return col;
  const a=attempt(col[at],col[at+1],0,1,ctx);
  const result=col.slice();
  [result[at],result[at+1]]=a.pair;
  return result;
}
const many=(col,n,ctx=goods)=>Array.from({length:n}).reduce(c=>down(c,ctx),col);
const salt=initial("Brine");
const end=many(salt,5);
same(end.map(x=>x.material),["Brine","Brine","Empty",G,"Wall"],"two accepted swaps then actual vacancy");
same(end.slice(0,2),salt.slice(1,3),"both whole-cell Brine tuples retained individually");
same(end[3],salt[0],"grain unchanged");
for(const other of ["Water","Oil","Smoke","Salt","Wall"]) {
  const col=initial(other);
  same(many(col,50),col,other+" remains blocked");
}
same(many(salt,50,{...goods,permeabilityDue:false}),salt,"opportunity can be deferred");
same(many(salt,50,{...goods,wholeCellBrine:false}),salt,"ambiguous/unsupported Brine policy refuses");
const dry=initial("Water"); dry[1]=vacant();
same(down(dry)[1],grain(),"real emptied cell allows ordinary fall");
same(down(dry)[0],vacant(),"source becomes vacant");
const swapped=attempt(grain(),stock("Brine"),0,1,goods);
same(attempt(...swapped.pair,0,1,goods).kind,"none","replayed source is Brine, cannot reuse exception");
same(attempt(grain(),stock("Brine"),0,1,{...goods,epoch:false}).kind,"none","same-endpoint duplicate refused");
same(attempt(grain(),stock("Brine"),1,1,goods).kind,"none","diagonal occupied Brine negative");
same(attempt(grain(),vacant(),1,1,goods).kind,"vacancy","diagonal actual vacancy positive");
same(rows,460800);
same(swapRows,1);
same(vacantRows,12);
console.log(JSON.stringify({symbolicRows:rows,checks,swapRows,vacantRows,densityValues:65536,abstractColumnControls:5}));
