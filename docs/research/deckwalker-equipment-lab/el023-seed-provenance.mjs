// EL-023: fictional game attribution diagnostic, not the native engine.
import assert from "node:assert/strict";
let checks = 0, cases = 0;
function eq(a,b) { checks++; assert.deepEqual(a,b); }
const step = (s) => {
  const out = {...s};
  let status;
  if (s.stock <= 0) status = "exhausted";
  else if (!s.ready) status = "cooldown";
  else if (s.seed !== "seed" || s.water !== "water") status = "waiting-input";
  else if (s.out !== "empty") status = "blocked-output";
  else if (s.writes < 3 || !s.readBudget) status = "capacity";
  else {
    status = "processed";
    Object.assign(out, {seed:"empty",water:"empty",out:"plant",
      stock:s.stock-1,cycles:s.cycles+1,ready:false});
  }
  return {state:out,status};
};
// A display-only interpretation of separately copied receipts. Native growth
// is an independent scene observation; neither it nor total Plant count awards
// machine throughput. No origin-cell provenance exists in this model.
function display(s, status, observedPlant) {
  return {status, verifiedMachineBatches:s.cycles, observedPlant};
}
for (const seed of ["seed","empty","other"])
for (const water of ["water","empty","other"])
for (const out of ["empty","plant","other"])
for (const stock of [0,1,16])
for (const ready of [false,true])
for (const writes of [0,2,3,4])
for (const readBudget of [false,true])
for (const observedPlant of [0,1,40]) {
  cases++;
  const s = {seed,water,out,stock,ready,writes,readBudget,cycles:16-stock};
  const r = step(s); 
  const eligible = stock>0 && ready && seed==="seed" && water==="water" &&
    out==="empty" && writes>=3 && readBudget;
  eq(r.status==="processed",eligible);
  eq(r.state.cycles-s.cycles,Number(eligible));
  eq(s.stock-r.state.stock,Number(eligible));
  eq(r.state.stock+r.state.cycles,16);
  eq(r.state.seed,eligible?"empty":seed);
  eq(r.state.water,eligible?"empty":water);
  eq(r.state.out,eligible?"plant":out);
  eq(display(r.state,r.status,observedPlant).verifiedMachineBatches,r.state.cycles);
  eq(display(r.state,r.status,observedPlant).observedPlant,observedPlant);
  if (!eligible) eq(r.state,s);
}
const fresh = {seed:"seed",water:"water",out:"empty",stock:16,ready:true,writes:3,readBudget:true,cycles:0};
const planted = step(fresh);
eq(planted.status,"processed"); eq(planted.state.cycles,1);
const naturallyGrown = step({...fresh,seed:"empty"});
eq(naturallyGrown.status,"waiting-input");
eq(display(naturallyGrown.state,naturallyGrown.status,220).verifiedMachineBatches,0);
eq(display(planted.state,planted.status,0).verifiedMachineBatches,1);
const blocked = step({...fresh,out:"plant"});
eq(blocked.status,"blocked-output"); eq(blocked.state.cycles,0);
const recovered = step({...blocked.state,out:"empty"});
eq(recovered.state.cycles,1); eq(recovered.state.stock,15);
let series=fresh;
for(let i=0;i<16;i++){
  const p=step(series); eq(p.status,"processed"); eq(p.state.cycles,i+1);
  const repeated=step(p.state); eq(repeated.status,i===15?"exhausted":"cooldown");
  eq(repeated.state,p.state);
  series={...p.state,seed:"seed",water:"water",out:"empty",ready:true};
}
eq(step(series).status,"exhausted"); eq(step(series).state,series);
console.log(JSON.stringify({fixture:"EL-023-symbolic",cases,checks,failures:0}));
