"use strict";
// Fictional CyberSand Pulse-Jam Grit state contract; not native simulation.
const MAX = 12;
const live = c => {
  if (!c) return false;
  if (c.kind === "Spark") return true;
  if (["Metal","ConductiveGranules"].includes(c.kind)) return c.b !== 0;
  if (["CableCore","SentryTripped","Synaptech","MemoryMesh"].includes(c.kind)) return c.a !== 0;
  if (["PulseCell"].includes(c.kind)) return c.b >= 23;
  if (["OilFloat","BrineProbe","FrostStat","SteamBell","GlassCounter","OrePickup","RootTap","FlueStat","DiodePlate","ForkRelay","CoincidenceGate","OddGate","SealRelay","TickRelay"].includes(c.kind)) return c.a >= 240;
  if (["DelayCell","PairCell","MoistCell","ThermoCell","LoadCell","LatchRelay","LanternCap","SparkFuse","FloatSwitch","SmokeEye"].includes(c.kind)) return c.a > 0 && c.a <= 4;
  return false;
};
// hard: actual hard-surface witness supplied by caller, not just nonempty
const supported = t => !!(t.belowHard || (t.left?.kind === "PulseJamGrit" && t.leftBelowHard) || (t.right?.kind === "PulseJamGrit" && t.rightBelowHard));
function transition(old, t) {
  const high = live(t.left) || live(t.right);
  const wet = (t.neighbours || []).some(m => m === "Water" || m === "Brine");
  const support = supported(t);
  const invalid = !Number.isInteger(old.a) || old.a < 0 || old.a > MAX || ![0,1].includes(old.b);
  let a = invalid ? 0 : old.a;
  const b = Number(high);
  if (!invalid && !wet && support) {
    // A rising edge while already active is consumed, never extends life.
    if (a > 0) { if (t.due) a--; }
    else if (high && old.b === 0) a = MAX;
  } else a = 0;
  const changed = old.a !== a || old.b !== b;
  if (changed && t.refused) return {a:old.a,b:old.b,action:"retry",active:true};
  return {a,b,action:a>0?"hold":"fall",active:a>0};
}
const source=(kind,a=0,b=0)=>({kind,a,b});
const SP=source("Spark"), GR=source("PulseJamGrit",12,1);
const base={belowHard:true,neighbours:[],due:true};
let cases=0, combos=0;
function assert(ok,msg) { if(!ok) throw new Error(msg); }
function expect(name,old,over,a,b,action) {
  const r=transition(old,{...base,...over});
  assert(r.a===a&&r.b===b&&r.action===action,name+":"+JSON.stringify(r));
  cases++;
  return r;
}
const D={a:0,b:0}, L={a:MAX,b:1};
expect("no contact",D,{},0,0,"fall");
expect("left spark",D,{left:SP},MAX,1,"hold");
expect("right spark",D,{right:SP},MAX,1,"hold");
expect("ordinary uncharged metal",D,{left:source("Metal")},0,0,"fall");
expect("charged metal",D,{left:source("Metal",0,1)},MAX,1,"hold");
expect("charged ConductiveGranules",D,{left:source("ConductiveGranules",0,1)},MAX,1,"hold");
expect("not a signal from peer grit",D,{left:source("PulseJamGrit",12,1)},0,0,"fall");
expect("non-signalling decorative cell",D,{left:source("NeonCyan",255,255)},0,0,"fall");
expect("PulseCell below threshold",D,{left:source("PulseCell",0,22)},0,0,"fall");
expect("PulseCell threshold",D,{left:source("PulseCell",0,23)},MAX,1,"hold");
expect("appended receiver live",D,{left:source("SteamBell",240,0)},MAX,1,"hold");
expect("appended receiver subthreshold",D,{left:source("SteamBell",239,0)},0,0,"fall");
expect("unsupported consumes edge",D,{left:SP,belowHard:false},0,1,"fall");
expect("left lip",D,{right:SP,left:GR,belowHard:false,leftBelowHard:true},MAX,1,"hold");
expect("right lip",D,{left:SP,right:GR,belowHard:false,rightBelowHard:true},MAX,1,"hold");
expect("floating adjacent grit",D,{right:SP,left:GR,belowHard:false},0,1,"fall");
expect("bare lateral hard floor without grit",D,{left:SP,belowHard:false,leftBelowHard:true},0,1,"fall");
expect("wet edge consumed",D,{left:SP,neighbours:["Water"]},0,1,"fall");
expect("brine edge consumed",D,{left:SP,neighbours:["Brine"]},0,1,"fall");
expect("steam not wet trigger",D,{left:SP,neighbours:["Steam"]},MAX,1,"hold");
expect("smoke not wet trigger",D,{left:SP,neighbours:["Smoke"]},MAX,1,"hold");
expect("mixed wet wins",L,{left:SP,neighbours:["Smoke","Brine"]},0,1,"fall");
expect("support cut immediate",L,{left:SP,belowHard:false,due:false},0,1,"fall");
expect("wet cancel immediate",L,{left:SP,neighbours:["Water"],due:false},0,1,"fall");
expect("no recharge high after wet", {a:0,b:1},{left:SP},0,1,"fall");
expect("no recharge high after support returns",{a:0,b:1},{left:SP},0,1,"fall");
expect("non-due no decrement",L,{left:SP,due:false},MAX,1,"hold");
expect("low sampled while active",L,{},MAX-1,0,"hold");
expect("rising active cannot extend",{a:3,b:0},{left:SP},2,1,"hold");
expect("last sample releases",{a:1,b:1},{left:SP},0,1,"fall");
expect("malformed A consumes edge",{a:13,b:0},{left:SP},0,1,"fall");
expect("malformed B clears A",{a:4,b:2},{left:SP},0,1,"fall");
expect("refused activation",D,{left:SP,refused:true},0,0,"retry");
expect("refused cancellation",L,{neighbours:["Water"],refused:true},MAX,1,"retry");
let s=expect("continuous-high start",D,{left:SP},MAX,1,"hold");
for(let i=1;i<=MAX;i++) s=expect("continuous high "+i,s,{left:SP},MAX-i,1,i===MAX?"fall":"hold");
for(let i=0;i<64;i++) s=expect("cannot restart on sustained high "+i,s,{left:SP},0,1,"fall");
s=expect("complete low",s,{},0,0,"fall");
expect("fresh pulse re-arms",s,{left:SP},MAX,1,"hold");
// At both stable spatial phase offsets, timer expires after 12 due samples.
// Signals and state are immutable inputs; the oracle never edits contact materials.
for(const phase of [0,1]){
  let st=transition(D,{...base,left:SP,due:false});
  let samples=0;
  for(let tick=1;tick<=28;tick++){
    const due=tick%2===phase;
    if(due) samples++;
    st=transition(st,{...base,left:SP,due});
    assert(st.a===Math.max(0,MAX-samples),"phase countdown");
  }
  assert(st.a===0&&st.b===1,"phase release");
  cases++;
}
for(const a of [-1,0,1,2,6,11,12,13,65535])
for(const b of [-1,0,1,2,255])
for(const left of [null,SP,source("Metal",0,1),source("PulseJamGrit",12,1)])
for(const right of [null,SP,GR])
for(const belowHard of [false,true])
for(const leftBelowHard of [false,true])
for(const rightBelowHard of [false,true])
for(const neighbours of [[],["Water"],["Brine"],["Steam"]])
for(const due of [false,true]) {
  const old={a,b}, t={left,right,belowHard,leftBelowHard,rightBelowHard,neighbours,due};
  const before=JSON.stringify([old,t]);
  const r=transition(old,t);
  assert(JSON.stringify([old,t])===before,"inputs immutable");
  assert(r.a>=0&&r.a<=MAX&&[0,1].includes(r.b),"bounded");
  assert(r.action==="hold" ? r.a>0&&supported(t)&& !neighbours.some(m=>m==="Water"||m==="Brine") : r.a===0,"hold validity");
  assert(r.b===Number(live(left)||live(right)),"edge read");
  if(a>0&&a<=MAX&&[0,1].includes(b)) assert(r.a<=a,"no active extension");
  if(a===0&&b===1&&(live(left)||live(right))) assert(r.a===0,"no sustained-high retrigger");
  combos++;
}
const result={cases,combos,modelOnly:true};
if(typeof console!=="undefined") console.log(JSON.stringify(result));
