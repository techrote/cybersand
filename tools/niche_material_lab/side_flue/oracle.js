'use strict';
const assert = require('node:assert/strict');
let checks = 0, rows = 0, delivered = 0;
const equal = (a,b) => { assert.deepEqual(a,b); ++checks; };
const cell = (id,a=0,b=0,t=17) => ({id,a,b,t});
const shell = cell('SideFlue',0,0,71);
const empty = cell('Empty');
const copy = x => structuredClone(x);
// Distinct positions: hardware (0,0), inlet (-1,0), outlet (1,0).
// Token names are symbolic. The result is one proposed transaction, not native motion.
function step(snapshot, context) {
  const valid = snapshot.self.id === 'SideFlue' && snapshot.self.a === 0 &&
    snapshot.self.b === 0 && snapshot.inlet.id === 'Smoke' &&
    snapshot.inlet.a > 0 && snapshot.outlet.id === 'Empty' &&
    context.due && context.selfOwned && context.inOwned && context.outOwned &&
    context.allStored && context.accept && !context.stale;
  if (!valid) return {changed:false, state:copy(snapshot)};
  return {changed:true, state:{...copy(snapshot),
    inlet:cell('Empty',0,0,snapshot.inlet.t),outlet:copy(snapshot.inlet)}};
}
const good = {due:true,selfOwned:true,inOwned:true,outOwned:true,allStored:true,accept:true,stale:false};
const bits = Object.keys(good);
for (const self of [shell,cell('Wall'),cell('SideFlue',1)])
for (const inlet of [cell('Smoke',1,12,90),cell('Smoke',240,255,-3),cell('Smoke'),empty,cell('Steam',120,17),cell('Fire',240),cell('Dust'),cell('Foam',3)])
for (const outlet of [empty,cell('Smoke',10),cell('Wall'),cell('Water',255)])
for (let mask=0; mask < 1<<bits.length; ++mask) {
  const ctx = Object.fromEntries(bits.map((key,i)=>[key,Boolean(mask & (1<<i))]));
  const original = {self,inlet,outlet,below:cell('Smoke',89,11,23),above:cell('Empty')};
  const before=copy(original); const result=step(original,ctx);
  const expected=self===shell && inlet.id==='Smoke' && inlet.a>0 && outlet===empty &&
    bits.every(key=>ctx[key]===good[key]);
  ++rows; equal(result.changed,expected); equal(original,before);
  if (expected) {
    ++delivered;
    equal(result.state.self,shell); equal(result.state.outlet,inlet);
    equal(result.state.inlet,cell('Empty',0,0,inlet.t));
    equal(result.state.below,original.below); equal(result.state.above,original.above);
    const replay=step(result.state,good);
    equal(replay,{changed:false,state:result.state});
  } else equal(result.state,before);
}
// Fixed side port, no claim of engine timing.
// Repeated blocked destination cannot eat or refresh life; side inputs never reverse the port.
let payload=cell('Smoke',137,51,84);
let fixture={self:shell,inlet:payload,outlet:cell('Wall'),below:cell('Smoke',200),above:empty};
for(let i=0;i<400;i++) equal(step(fixture,good),{changed:false,state:fixture});
fixture.outlet=empty;
equal(step(fixture,good).state.outlet,payload);
let blocked={self:shell,inlet:empty,outlet:payload,below:payload,above:payload};
equal(step(blocked,good),{changed:false,state:blocked});
console.log(JSON.stringify({rows,checks,delivered,blocked_samples:400,scope:'symbolic transaction contract only'}));
