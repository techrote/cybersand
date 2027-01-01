'use strict';
const assert = require('node:assert/strict');
let checks = 0, rows = 0, transferred = 0;
const check = (a,b) => { assert.deepEqual(a,b); checks++; };
const cell = (a, extra={}) => ({mat:'Hearthstone',a,b:0,temp:17,owner:'Play',stationary:true,masked:false,...extra});
const centre = {mat:'ThermalStrap',a:0,b:0,temp:11,owner:'Play',stationary:true,masked:false};
const valid = c => c.mat==='Hearthstone' && c.owner==='Play' && c.stationary && !c.masked && c.b===0 && Number.isInteger(c.a) && c.a>=0 && c.a<=240;
const testValidCentre = c => c.mat==='ThermalStrap' && c.owner==='Play' && c.stationary && !c.masked && c.a===0 && c.b===0;
// Only a symbolic accepted-state transaction, not native World code.
function step(s, ctx) {
  if(!ctx.due || !ctx.coherent || !ctx.accept || ctx.replay || !ctx.horizontal || !testValidCentre(s.c) || !valid(s.l) || !valid(s.r)) return s;
  const delta = s.l.a-s.r.a;
  if(Math.abs(delta)<4) return s;
  const q=Math.sign(delta)*Math.min(8,Math.floor(Math.abs(delta)/2));
  return {c:s.c,l:{...s.l,a:s.l.a-q},r:{...s.r,a:s.r.a+q}};
}
const ok={due:true,coherent:true,accept:true,replay:false,horizontal:true};
for(let l=0;l<=240;l++) for(let r=0;r<=240;r++){
 const s={c:centre,l:cell(l),r:cell(r,{temp:31})};
 const n=step(s,ok), d=l-r;
 rows++;
 check(n.l.a+n.r.a,l+r);
 check(n.c,s.c);
 check({...n.l,a:l},s.l);
 check({...n.r,a:r},s.r);
 check(n.l.a>=0 && n.l.a<=240 && n.r.a>=0 && n.r.a<=240,true);
 if(Math.abs(d)<4){check(n,s);}
 else {
   transferred++;
   check(Math.abs(n.l.a-l),Math.min(8,Math.floor(Math.abs(d)/2)));
   check(Math.abs(n.l.a-n.r.a)<Math.abs(d),true);
   check((n.l.a-n.r.a)*d>=0,true);
 }
}
const s={c:centre,l:cell(240),r:cell(0)};
for(const [k,v] of Object.entries({due:false,coherent:false,accept:false,replay:true,horizontal:false})) { check(step(s,{...ok,[k]:v}),s); }
for(const extra of [{mat:'Wall'},{mat:'Empty'},{mat:'KilnShelf'},{owner:'Attached'},{owner:'Foreign'},{stationary:false},{masked:true},{b:1},{a:-1},{a:241},{a:1.5}]){
 for(const key of ['l','r']) {
   const t={...s,[key]:{...s[key],...extra}};
   check(step(t,ok),t);
 }
}
for(const extra of [{mat:'Wall'},{owner:'Foreign'},{stationary:false},{masked:true},{a:1},{b:1}]){
 const t={...s,c:{...s.c,...extra}};
 check(step(t,ok),t);
}
let a=s, steps=0;
while(step(a,ok)!==a){a=step(a,ok);steps++;check(a.l.a+a.r.a,240);assert(steps<=31);}
check(steps,15);check(a.l.a,120);check(a.r.a,120);check(step(a,ok),a);
const reversed={c:centre,l:cell(0),r:cell(240)};
check(step(reversed,ok).l.a,8);check(step(reversed,ok).r.a,232);
const first=step(s,ok);
check(step(first,{...ok,replay:true}),first);
check(step(first,{...ok,coherent:false}),first);
console.log(JSON.stringify({rows,checks,transferred,steps,final:[a.l.a,a.r.a]}));
