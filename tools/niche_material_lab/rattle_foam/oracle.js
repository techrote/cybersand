// 041 Rattle Foam: local symbolic transition witness only, not native runtime.
'use strict';
const C='RattleFoam', L='RattleFoamLoose', E='Empty', W='Water', P='PulseCell';
const cell=(m,a=0,b=0,finish=0,epoch=0,t=20)=>({m,a,b,finish,epoch,t});
const water=(a=255,b=2)=>cell(W,a,b,7,13,18);
const foam=(a=180,b=0,m=C)=>cell(m,a,b,8,9,22);
const empty=()=>cell(E);
const candidate=(dir,value,delta=0,available=true,commit=true)=>({dir,value,delta,available,commit});
const observe=(value,available=true)=>({value,available});
const OFF=observe(cell(P,0,22)), ON=observe(cell(P,0,23));
const lock=b=>!!(b&16), count=b=>b&15;
const valid=s=>Number.isInteger(s.a)&&s.a>=1&&s.a<=180&&Number.isInteger(s.b)&&s.b>=0&&s.b<32&&
  (s.m===C?count(s.b)===0:s.m===L&&count(s.b)>=1&&count(s.b)<=12);
const isFoam=s=>s.m===C||s.m===L;
function visit(src,left,targets,{due=true,sourceFresh=true,sourceAccept=true}={}){
  const unchanged={origin:src,move:null,updated:false,expired:false,transition:false};
  if(!isFoam(src)||!due||!sourceFresh||!sourceAccept)return unchanged;
  if(!valid(src)||src.a===1)return {...unchanged,origin:empty(),updated:true,expired:true};
  const high=left.available&&left.value.m===P&&left.value.b>=23;
  const locked=left.available?high:lock(src.b);
  const bit=locked?16:0;
  let next={...src,a:src.a-1,b:bit}, transition=false;
  if(src.m===C&&high&&!lock(src.b)){
    next={...next,m:L,b:12|bit}; transition=true;
  }else if(src.m===L){
    const remaining=count(src.b)-1;
    next={...next,m:remaining?L:C,b:remaining|bit};transition=!remaining;
  }
  const out={origin:next,move:null,updated:true,expired:false,transition};
  if(transition)return out;
  const fullWater=v=>v.m===W&&v.a===255;
  // descriptor-only model: 960 Up / 1040 Down, Water 1000 and accepts exchange.
  const score=t=>{
    if(!t.available)return -Infinity;
    if(next.m===L)return t.dir==='down'&&(t.value.m===E||fullWater(t.value))?0:-Infinity;
    if(t.dir==='up'&&fullWater(t.value)&&t.delta>=-1)return 2*t.delta+4;
    if(t.dir==='down'&&t.value.m===E&&t.delta>=0)return 2*t.delta+1;
    if((t.dir==='left'||t.dir==='right')&&t.value.m===E&&t.delta>0)return 2*t.delta;
    return -Infinity;
  };
  const order=['up','down','left','right'];
  let chosen=null,best=-Infinity;
  for(const dir of order){
    const t=targets.find(x=>x.dir===dir);
    if(!t)continue;
    const q=score(t);if(q>best){chosen=t;best=q;}
  }
  if(chosen&&chosen.commit)return {...out,origin:chosen.value,move:{dir:chosen.dir,payload:next}};
  return out;
}
let assertions=0,rows=0,moves=0,expiries=0,transitions=0;
const check=(v,msg)=>{assertions++;if(!v)throw Error(msg)};
const eq=(a,b,msg)=>check(JSON.stringify(a)===JSON.stringify(b),msg);
const both=(a,b)=>[a,b];
const population=[
 foam(180,0),foam(180,16),foam(2,0),foam(1,0),foam(20,12,L),foam(20,28,L),
 foam(20,1,L),foam(2,17,L),foam(0,0),foam(181,0),foam(20,1),foam(20,13,L),
 foam(20,0,L),foam(20,32,L),cell('Sand',11,2)
];
const faces=[OFF,ON,observe(cell(P,0,255)),observe(cell('Spark',30,255)),observe(water()),observe(cell('Smoke',80,0)),observe(foam(80,20,L)),observe(cell(P,0,23),false)];
const dests=[water(),water(254),cell('Brine',71,5),cell('Oil',40,1),cell('Sand',0,0),empty()];
for(const src of population)for(const left of faces)for(const dst of dests)for(const due of [false,true])for(const sourceFresh of [false,true])for(const sourceAccept of [false,true])for(const avail of [false,true])for(const commit of [false,true]){
  rows++;
  const targets=['up','down','left','right'].map(dir=>candidate(dir,dst,1,avail,commit));
  const before=JSON.stringify([src,left,targets]);
  const out=visit(src,left,targets,{due,sourceFresh,sourceAccept});
  eq(JSON.stringify([src,left,targets]),before,'immutable input');
  const gated=isFoam(src)&&due&&sourceFresh&&sourceAccept;
  check(out.updated===gated,'accepted source gate');
  if(!gated){eq(out.origin,src,'denied prior tuple exact');check(!out.move&&!out.expired&&!out.transition,'denied no side effect');continue;}
  if(!valid(src)||src.a===1){eq(out.origin,empty(),'finite fail-closed expiry');check(!out.move&&out.expired,'expiry no motion');expiries++;continue;}
  const final=out.move?out.move.payload:out.origin;
  check(valid(final)&&final.a===src.a-1,'valid no life recharge');
  eq([final.finish,final.epoch,final.t],[src.finish,src.epoch,src.t],'payload finish/epoch/t preserved symbolically');
  const freshHigh=left.available&&left.value.m===P&&left.value.b>=23;
  const expectedLock=left.available?freshHigh:lock(src.b);
  check(lock(final.b)===expectedLock,'correct local lock');
  const released=src.m===C&&freshHigh&&!lock(src.b);
  const recovered=src.m===L&&count(src.b)===1;
  check(out.transition===(released||recovered),'exact phase transition');
  check(released?final.m===L&&count(final.b)===12:recovered?final.m===C&&count(final.b)===0:src.m===L?final.m===L&&count(final.b)===count(src.b)-1:final.m===C&&count(final.b)===0,'exact bounded phase counter');
  if(out.transition){check(!out.move,'phase transitions no motion');transitions++;}
  if(out.move){
    moves++;eq(out.origin,dst,'target complete tuple exchanged');
    check(avail&&commit&&!out.transition,'move admission');
    check(dst.m===E||(dst.m===W&&dst.a===255),'only real vacancy/full Water');
    if(final.m===L)check(out.move.dir==='down','loose direct descent only');
    if(final.m===C&&dst.m===W)check(out.move.dir==='up','cohesive rise only');
  }else check(isFoam(out.origin),'nonmoving aged source retained');
}
// Target selection, true negative and proposal refusal without alternate retry.
let s=foam();
let t=visit(s,OFF,[candidate('up',water(),-2),candidate('left',empty(),1)]);
eq(t.move.dir,'left','too much bond loss disallows upward move');
t=visit(s,OFF,[candidate('up',water(),0,true,false),candidate('left',empty(),1)]);
check(!t.move&&t.origin.a===179,'preferred target rejection retains aged source without retry');
t=visit(s,OFF,[candidate('up',water(),0),candidate('left',empty(),3)]);
eq(t.move.dir,'left','strict bond benefit can choose lateral over vertical');
t=visit(s,OFF,[candidate('left',empty(),0),candidate('right',empty(),0),candidate('down',empty(),-1)]);
check(!t.move,'no dispersed wandering or bond loss');
t=visit(s,ON,[]);s=t.origin;check(s.m===L&&count(s.b)===12,'pulse activates only source');
for(let i=0;i<12;i++)s=visit(s,ON,[]).origin;
check(s.m===C&&s.b===16,'blocked and steady high recovers');
for(let i=0;i<30;i++)s=visit(s,ON,[]).origin;
check(s.m===C&&s.b===16,'steady high cannot refresh');
s=visit(s,observe(cell(P,0,22),false),[]).origin;check(s.b===16,'masked low does not rearm');
s=visit(s,OFF,[]).origin;check(s.b===0,'fresh low rearm');
s=visit(s,ON,[]).origin;check(s.m===L&&count(s.b)===12,'new accepted high repeats within finite life');
let neighbor=visit(foam(),observe(s),[]).origin;check(neighbor.m===C,'no propagation from adjacent loose foam');
// Tiny symbolic water column; exactly 11 descent moves then return via the same conserved water tuples.
const col=[foam(),...Array.from({length:12},(_,i)=>cell(W,255,i+1,i+2,i+3,18+i))];
const waterTuples=()=>col.filter(x=>x.m===W).map(JSON.stringify).sort();
const initialWater=waterTuples();let pos=0,down=0,up=0;
function sample(left){
  const targets=[];
  if(pos>0)targets.push(candidate('up',col[pos-1],0));
  if(pos+1<col.length)targets.push(candidate('down',col[pos+1],0));
  const next=visit(col[pos],left,targets);
  col[pos]=next.origin;
  if(next.move){const d=next.move.dir==='up'?-1:1;pos+=d;col[pos]=next.move.payload;if(d===1)down++;else up++;}
  eq(waterTuples(),initialWater,'water inventory exact');
  check(col.filter(isFoam).length===1,'one foam conserved until expiry');
}
sample(ON);for(let i=0;i<12;i++)sample(OFF);
check(pos===11&&down===11&&col[pos].m===C,'one local cell descends eleven and recovers');
for(let i=0;i<11;i++)sample(OFF);
check(pos===0&&up===11,'cohesive returns in controlled column');
while(col[pos].a>1)sample(OFF);
const expired=visit(col[pos],OFF,[]);check(expired.expired&&expired.origin.m===E,'ultimate finite stock expiry');
console.log(JSON.stringify({rows,assertions,moves,expiries,transitions,column:{down,up,waterTuples:initialWater.length},claim:'standalone symbolic state, movement and ownership oracle only'}));

