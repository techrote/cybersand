// GPL-3.0-only. Fictional game descriptor-law witness, not native simulation.
// Reviewed catalogue 52a7283b9db598717fcbda2884d9023bc49f19d7.
"use strict";
const assert = require("node:assert/strict");
const rows = [
 ["wall",1,65535,0,false], ["sand",2,1600,1,true], ["water",3,1000,1,true],
 ["smoke",4,20,2,true], ["lava",3,2600,1,true], ["acid",3,1050,1,true],
 ["oil",3,800,1,true], ["paste",3,1300,1,true], ["slush",3,1080,1,true],
 ["brine",3,1120,1,true], ["cement",3,2600,1,true], ["toxic-sludge",3,1050,1,true],
 ["mercury",3,13500,1,true], ["molten-glass",3,2500,1,true], ["resin",3,1120,1,true],
 ["morph-gel",3,1150,1,true], ["repair-gel",3,1400,1,true], ["grey-goo",3,1180,1,true],
 ["crystal-solution",3,1350,1,true],
].map(([name,state,density,motion,accepts])=>({name,state,density,motion,accepts,valid:true,current:true}));
const byName=Object.fromEntries(rows.map(row=>[row.name,row]));
const gel={name:"partition-gel",state:3,density:1100,motion:0,accepts:false,valid:true,current:true};
let checks=0, exchangeProbes=0;
function check(ok,label){ checks++; assert.ok(ok,label); }
// Reviewed MaterialRules::can_density_exchange. Does not model audition,
// liquid solver-specific movement or additional exchange_permitted restrictions.
function canExchange(source,target,dy){
 if(dy===0 || source.state===2&&target.state===2 || source.name==="oil"&&target.state===2) return false;
 if(!source.valid || !target.valid || !target.current || !target.accepts) return false;
 return dy>0 ? source.motion===1&&source.density>target.density
             : source.motion===2&&source.density<target.density;
}
const liquids=rows.filter(row=>row.state===3);
check(liquids.length===16&&liquids.every(row=>row.motion===1&&row.accepts),"all current liquid rows use both exchange settings");
for(const stock of rows) for(const dy of [-1,0,1]){
 check(!canExchange(gel,stock,dy),"candidate cannot exchange into "+stock.name);
 check(!canExchange(stock,gel,dy),stock.name+" cannot exchange into candidate");
 exchangeProbes+=2;
}
// Positive controls show the same law isn't simply a blanket no-swap rule.
check(canExchange(byName.mercury,byName.water,1),"stock heavy liquid downward");
check(canExchange(byName.paste,byName.oil,1),"stock yielding paste downward");
check(canExchange(byName.smoke,byName.water,-1),"stock gas upward");
check(canExchange(byName.sand,byName.water,1),"stock powder into liquid");
check(!canExchange(byName.water,byName.mercury,1),"strict downward density comparison");
check(!canExchange(byName.mercury,byName.oil,0),"horizontal never density-swaps");
// Incomplete proposals: both flags are individually necessary.
check(canExchange(byName.mercury,{...gel,accepts:true},1),"None alone fails inbound refusal");
check(canExchange({...gel,motion:1},byName.oil,1),"accepts false alone fails outbound refusal");
// Selected World::try_move branches; result is permission only.
function permit(source,target,{obstacle=false,spaceAvailable=true,allowSwap=true,dy=1,exchangeAllowed=true}={}){
 if(obstacle)return "blocked";
 if(target===null)return spaceAvailable?"vacancy":"blocked";
 if(allowSwap&&canExchange(source,target,dy)&&exchangeAllowed)return "swap";
 return "blocked";
}
for(const dy of [1,0]){
 check(permit(gel,null,{dy})==="vacancy","candidate true vacancy independent of density motion");
 check(permit(gel,null,{dy,obstacle:true})==="blocked","body obstacle precedes vacancy");
 check(permit(gel,null,{dy,spaceAvailable:false})==="blocked","unavailable destination cannot admit movement");
}
for(const target of [byName.oil,byName.water,byName.brine,byName.paste]){
 check(permit(gel,target)==="blocked","occupied outlet not ordinary empty");
 check(permit(target,gel)==="blocked","candidate filled pocket is not density exchangeable");
}
check(permit(byName.mercury,byName.oil)==="swap","stock normal positive");
check(permit(byName.mercury,byName.oil,{exchangeAllowed:false})==="blocked","native additional exchange gate is necessary");
check(permit(byName.mercury,byName.oil,{allowSwap:false})==="blocked","explicit no-swap respected");
const lateralAccepted=Array.from({length:256},(_,r)=>r).filter(r=>r<256-80).length;
check(lateralAccepted===176,"nominal viscosity threshold, not measured movement speed");
console.log(JSON.stringify({status:"PASS",scope:"symbolic generic descriptor/permission law only",
 liquidRows:liquids.length,stockRows:rows.length,exchangeProbes,checks,lateralAccepted}));
