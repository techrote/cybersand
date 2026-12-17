// Pure qualification oracle: not a Godot/Rapier integration or force implementation.
// Positive y is up here; translate and prove signed axes at the real solver boundary.
// Reaction to uniform sleeping-grain gravity is evaluated using GRAIN mass, not owner mass.
import assert from "node:assert/strict";
const eq=(a,b)=>assert(Math.abs(a-b)<1e-10,`${a} != ${b}`);
export function reaction(cohort, owner, auth, g, dt) {
  if (!Number.isFinite(g) || g<0 || !Number.isFinite(dt) || dt<=0 ||
      !Number.isFinite(owner.comX)) throw Error("invalid geometry or clock");
  let normal=0,moment=0;const seen=new Set();
  for(const p of cohort){
    if(seen.has(p.id))throw Error("duplicate grain");
    seen.add(p.id);
    if(!p.skippedGravity || p.activeBeforeGravity) continue;
    if(!auth(p,owner))throw Error("unsafe owner/root: use active fallback before gravity");
    if(!Number.isFinite(p.mass)||p.mass<=0||!Number.isFinite(p.x))throw Error("invalid grain");
    normal+=p.mass*g*dt;moment-=p.mass*g*dt*(p.x-owner.comX);
  }
  return {jy:-normal,tau:moment};
}
export function replay(plan, current, phases) {
  // Memoized generation below stands for full runtime identity and support validation.
  // If any solver step already committed, do not restart the complete interval.
  const applied=[]; let status="complete";
  for(const s of phases) {
    if(s.generation!==current || plan.generation!==s.generation || !s.prepared) {
      status=applied.length?"hold-no-replay":"refused-before-commit";break;
    }
    if(!s.backendAccepted){status="hold-no-replay";break;}
    applied.push(s.amount);
  }
  return {status,applied};
}
const g=10, tick=1/60, owner={id:"platform",generation:2,mass:3,comX:0};
const grain=(id,x,mass=1)=>({id,x,mass,root:"platform",generation:2,skippedGravity:true,activeBeforeGravity:false});
const auth=(p,o)=>p.root===o.id && p.generation===o.generation;
const single=reaction([grain(1,0)],owner,auth,g,tick);
eq(single.jy,-1/6);eq(single.tau,0);
const dts=[1/120,1/240,1/240];
const amounts=dts.map(dt=>reaction([grain(1,0)],owner,auth,g,dt).jy);
amounts.forEach((j,i)=>eq(j,[-1/12,-1/24,-1/24][i]));eq(amounts.reduce((a,b)=>a+b),single.jy);
eq(amounts.reduce((a,b)=>a+b)/owner.mass,-1/18); // Delta-v uses OWNER mass after load calculation.
eq(reaction([grain(1,2)],owner,auth,g,tick).tau,-1/3);
eq(reaction([grain(1,-2)],owner,auth,g,tick).tau,1/3);
eq(reaction([grain(1,2,2),grain(2,-4)],owner,auth,g,tick).tau,0);
eq(reaction([grain(1,0),{...grain(2,0),activeBeforeGravity:true},{...grain(3,0),skippedGravity:false}],owner,auth,g,tick).jy,single.jy);
assert.throws(()=>reaction([grain(1,0),grain(1,1)],owner,auth,g,tick),/duplicate/);
assert.throws(()=>reaction([{...grain(1,0),generation:1}],owner,auth,g,tick),/unsafe/);
const phase=amounts.map(amount=>({generation:2,prepared:true,backendAccepted:true,amount}));
assert.deepEqual(replay({generation:2},2,phase),{status:"complete",applied:amounts});
assert.deepEqual(replay({generation:2},3,phase),{status:"refused-before-commit",applied:[]});
assert.deepEqual(replay({generation:2},2,[phase[0],{...phase[1],generation:3},phase[2]]),{status:"hold-no-replay",applied:[amounts[0]]});
assert.deepEqual(replay({generation:2},2,[{...phase[0],backendAccepted:false},...phase.slice(1)]),{status:"hold-no-replay",applied:[]});
console.log("PASS 17 analytical assertions; no native or solver execution");
