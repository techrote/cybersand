// Symbolic contract only. Run: node oracle.js
// No native solver, actual movement, chemistry or engine mutation is modeled.
"use strict";
const M = { binder:"DustBinder", dust:"Dust14", sand:"Sand2", ash:"Ash134", smoke:"Smoke4", empty:"Empty0", water:"Water3" };
const cell = (id, a=0, b=0, temperature=20, owner="play") => ({id,a,b,temperature,owner});
const eq = (a,b) => JSON.stringify(a)===JSON.stringify(b);
const fresh = (c,id) => ({...c,id,a:0,b:0});
function propose(source, below, context) {
  return source.id===M.binder && below.id===M.dust &&
    source.a===0 && source.b===0 && below.a===0 && below.b===0 &&
    source.owner==="play" && below.owner==="play" &&
    context.dry && !context.hot && !context.mask && !context.reserved;
}
function resolve(observed,current,accepted) {
  if (!propose(observed.source,observed.below,observed.context) ||
      !accepted || !eq(observed,current)) return {source:current.source,below:current.below,spent:0};
  return {source:fresh(current.source,M.sand),below:fresh(current.below,M.sand),spent:1};
}
let assertions=0;
function check(p,msg) { ++assertions; if(!p) throw Error(msg); }
let rows=0,spent=0;
for(const sourceId of [M.binder,M.sand])
for(const targetId of [M.dust,M.ash,M.smoke,M.sand,M.empty,M.water])
for(const sa of [0,1]) for(const sb of [0,1])
for(const ta of [0,127]) for(const tb of [0,1])
for(const sourceOwner of ["play","shard"])
for(const targetOwner of ["play","rear","shard"])
for(const dry of [true,false]) for(const hot of [true,false])
for(const mask of [true,false]) for(const reserved of [true,false])
for(const stale of [false,true]) for(const accepted of [false,true]) {
  ++rows;
  const obs={source:cell(sourceId,sa,sb,23,sourceOwner),below:cell(targetId,ta,tb,-7,targetOwner),context:{dry,hot,mask,reserved}};
  const current=stale?{...obs,below:{...obs.below,temperature:-6}}:obs;
  const should=sourceId===M.binder && targetId===M.dust &&
    sa===0 && sb===0 && ta===0 && tb===0 && sourceOwner==="play" &&
    targetOwner==="play" && dry && !hot && !mask && !reserved && !stale && accepted;
  const result=resolve(obs,current,accepted);
  check(result.spent===Number(should),"acceptance");
  check(eq(result.source,should?cell(M.sand,0,0,23):current.source),"source tuple");
  check(eq(result.below,should?cell(M.sand,0,0,-7):current.below),"target tuple");
  spent+=result.spent;
}
// Two sources contend for one Dust; only a fresh accepted target converts.
// The second must not be consumed by replaying its earlier proposal.
const context={dry:true,hot:false,mask:false,reserved:false};
const original={source:cell(M.binder),below:cell(M.dust),context};
const first=resolve(original,original,true);
const second=resolve(original,{...original,below:first.below},true);
check(first.spent===1 && second.spent===0 && second.source.id===M.binder,"contender remains");
check(second.below.id===M.sand,"spent target remains");
const exhausted={...original,source:first.source};
check(resolve(exhausted,exhausted,true).spent===0,"spent source never repeats");
console.log(JSON.stringify({rows,assertions,spent,contendedSecondIntact:true}));
