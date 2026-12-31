import assert from 'node:assert/strict';
let cases=0, checks=0;
function check(condition, message) { checks++; assert.ok(condition,message); }
const make = (caps, initial, fuel, enabled) => ({caps, bins:[...initial], fuel, enabled,
  present:0, actors:[0,0], collected:[0,0], offered:0});
const total = s => s.bins[0]+s.bins[1]+s.actors[0]+s.actors[1]+s.present+s.fuel;
function supply(s) { if (!s.present && s.fuel) { s.fuel--; s.present=1; s.offered++; } }
function collect(s, order, refusal) {
  for (const i of order) {
    if (!s.enabled[i] || s.bins[i]===s.caps[i] || !s.present || refusal[i]) continue;
    s.present=0;
    s.bins[i]++;
    s.collected[i]++;
  }
}
function unload(s, i, accept) {
  if (!accept || !s.bins[i]) return false;
  s.bins[i]--; s.actors[i]++; return true;
}
for (let a=1;a<=3;a++) for(let b=1;b<=3;b++)
for(let x=0;x<=a;x++) for(let y=0;y<=b;y++)
for(let fuel=0;fuel<=5;fuel++) for (const order of [[0,1],[1,0]])
for(let em=0;em<4;em++) for(let rm=0;rm<4;rm++) {
  const initial=[x,y], enabled=[!!(em&1),!!(em&2)], refused=[!!(rm&1),!!(rm&2)];
  const s=make([a,b],initial,fuel,enabled), conserved=total(s);
  cases++;
  for(let t=0;t<7;t++){
    supply(s);
    const before=[...s.bins], old=s.present, accepted=order.filter(i=>enabled[i]&&!refused[i]&&before[i]<s.caps[i]);
    collect(s,order,refused);
    const winner=old===1?accepted[0]:undefined;
    for(let i=0;i<2;i++)check(s.bins[i]===before[i]+Number(i===winner),'ordered single claimant');
    check(s.present===old-Number(winner!==undefined),'world slot conservation');
    check(total(s)===conserved,'finite custody/no mint');
    check(s.bins.every((n,i)=>n>=0&&n<=s.caps[i]),'capacity bounds');
    check(s.collected.reduce((a,b)=>a+b,0)+s.present===s.offered,'offered stock balance');
    if(t===2){
      const old=JSON.stringify(s);
      check(!unload(s,0,false)&&JSON.stringify(s)===old,'refused actor deposit unchanged');
      unload(s,0,true);
      check(total(s)===conserved,'successful unload moves one existing slot');
    }
  }
}
const arms=[];
for(const order of [[0,1],[1,0]]) {
  const s=make([2,2],[0,0],4,[true,true]);
  for(let n=0;n<4;n++){supply(s);collect(s,order,[false,false]);unload(s,order[0],true);}
  check(s.actors[order[0]]===4&&s.bins[order[1]]===0,'persistent starvation with repeated first-claim unloading');
  check(total(s)===4,'starved receiver did not lose or mint stock');
  arms.push({order,ordinary:s.actors});
}
const gated=make([2,2],[0,0],4,[true,false]);
for(let n=0;n<4;n++){
  gated.enabled=[n%2===0,n%2===1];
  supply(gated);collect(gated,[0,1],[false,false]);
}
check(gated.bins[0]===2&&gated.bins[1]===2&&total(gated)===4,'explicit mutual exclusion alternates finite stock');
console.log(JSON.stringify({qualification:'SYMBOLIC, no native runtime',cases,checks,arms,gated:gated.bins}));
