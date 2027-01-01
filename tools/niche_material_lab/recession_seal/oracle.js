"use strict";
// Symbolic local transition model only. No World execution or numeric material ID.
const assert = require("node:assert/strict");
const F = "RecessionSeal", C = "Cullet";
let assertions = 0, rows = 0, releases = 0;
function same(a,b,msg) { ++assertions; assert.deepEqual(a,b,msg); }
function step(tile, left, ctx) {
  if (tile.material !== F || ![0,1,2].includes(tile.a) || tile.b !== 0 ||
      !ctx.due || !ctx.eligibleSelf || !ctx.authoritativeLeft ||
      !ctx.uniqueSample || !ctx.coherent || !ctx.accepted) return tile;
  // An explicit invalid/stale context is refused above. In a valid context
  // other genuine stored material interrupts the sequence.
  if (left.material === "Water") return {...tile, a:1};
  if (left.material !== "Empty") return {...tile, a:0};
  if (tile.a === 0) return tile;
  if (tile.a === 1) return {...tile,a:2};
  return {...tile,material:C,a:0,b:0};
}
const good={due:true,eligibleSelf:true,authoritativeLeft:true,uniqueSample:true,coherent:true,accepted:true};
const source=(a=0,b=0,material=F)=>({material,a,b,temp:37,owner:"play"});
const observation=(material)=>({material,a:17,b:13,temp:42,owner:"play"});
// Include malformed states, ordinary product, real blocked stock and fault combinations.
for(const material of [F,C,"Wall"])
for(const a of [0,1,2,3,255])
for(const b of [0,7])
for(const input of ["Water","Empty","Brine","Steam","Oil","Wall","Sand"])
for(let mask=0;mask<64;++mask) {
  const ctx=Object.fromEntries(Object.keys(good).map((k,i)=>[k,!!(mask&(1<<i))]));
  const tile=Object.freeze(source(a,b,material)), left=Object.freeze(observation(input));
  const before={...tile}, incoming={...left};
  const got=step(tile,left,ctx);
  const valid=material===F&&a<=2&&b===0&&mask===63;
  let expected=before;
  if(valid) {
    // Separate declarative transition table: accepted symbolic samples only.
    const table={Water:[1,1,1],Empty:[0,2,C]};
    const next=(table[input]||[0,0,0])[a];
    expected=typeof next==="string"?{...before,material:next,a:0,b:0}:{...before,a:next};
  }
  same(got,expected,"full tuple");
  same(tile,before,"immutable source"); same(left,incoming,"read-only input");
  same(got.temp,before.temp,"temperature sample unchanged");
  if(got.material!==before.material)++releases;
  ++rows;
}
const seq=(initial,series)=>series.reduce((t,[name,overrides])=>step(t,observation(name),{...good,...overrides}),initial);
const W=["Water"], E=["Empty"], B=["Brine"], S=["Steam"], wall=["Wall"];
same(seq(source(),Array(100).fill(E)),source(),"dry forever never arm");
same(seq(source(),Array(100).fill(W)),source(1),"wet forever never release");
same(seq(source(),[W,E]),source(2),"first dry sample waits");
same(seq(source(),[W,E,E]),source(0,0,C),"wet then two accepted empty samples release");
same(seq(source(),[W,E,["Empty",{uniqueSample:false}]]),source(2),"replay cannot release");
same(seq(source(),[W,E,["Empty",{accepted:false}]]),source(2),"denied terminal write retained");
same(seq(source(),[W,E,["Empty",{authoritativeLeft:false}]]),source(2),"masked or external vacancy refused");
same(seq(source(),[W,E,["Empty",{coherent:false}]]),source(2),"repaint/stale write refused");
same(seq(source(),[W,E,W,E]),source(2),"reflood restarts dry proof");
same(seq(source(),[W,E,B,E,E]),source(),"wrong liquid interrupts");
same(seq(source(),[W,E,S,E,E]),source(),"Steam interrupts");
same(seq(source(),[W,E,wall,E,E]),source(),"solid replacement interrupts");
same(seq(source(),[B,E,E]),source(),"Brine alone cannot arm");
same(seq(source(),[W,E,E,W,E,E]),source(0,0,C),"terminal product cannot rearm");
same(rows,13440);same(releases,1);
console.log(JSON.stringify({symbolicRows:rows,assertions,releases,sequenceWitnesses:14}));
