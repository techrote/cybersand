// Deckwalker Equipment Lab EL-001; standalone transactional reference oracle.
// Pure educational/gameplay model. NO native engine integration or World API calls.
// Run: node docs/research/deckwalker-equipment-lab/el001-custody-oracle.mjs
const EMPTY=0, WALL=1, SAND=2, WATER=3;
const U=100; // illustrative quantity unit; production must query native policy.
const MAX_WRITES=4;
const cell=(material=EMPTY,state_a=0,overfill=0,masked=false)=>({material,state_a,overfill,masked});
const qty=c=>c.material===WATER?c.state_a+c.overfill:0;
const copy=x=>JSON.parse(JSON.stringify(x));
const integer=n=>Number.isSafeInteger(n)&&n>=0;
function install(profile="finite",initial={sand:0,water:0},cap={sand:4,water:400}) {
  if(!["finite","creative"].includes(profile) || !["sand","water"].every(k=>integer(initial[k])&&integer(cap[k])&&initial[k]<=cap[k])) throw Error("invalid_setup");
  if(profile==="creative" && (initial.sand||initial.water)) throw Error("creative_initial_stock");
  return {profile,stock:copy(initial),cap:copy(cap),identity:{run:"test",epoch:1,generation:2,instance:"tool",equipment_epoch:1},seq:-1,quarantine:false};
}
function world(cells){return {cells:copy(cells),writes:0,limit:MAX_WRITES,deny:false,unexpected:false};}
function nativeWrite(w,i,target) {
  if(w.deny)return false;
  if(w.unexpected){w.cells[i]=cell(WALL);w.writes++;return true;}
  w.cells[i]=copy(target);w.writes++;return true;
}
function newRequest(o,patch={}) {return {...o.identity,seq:o.seq+1,...patch};}
function result(status,delta=0){return {status,delta};}
function admit(o,r){
  if(o.quarantine)return "quarantined";
  if(!Object.entries(o.identity).every(([k,v])=>r[k]===v))return "stale_identity";
  if(!integer(r.seq)||r.seq<=o.seq)return "stale_sequence";
  o.seq=r.seq; // consumed on admission even if blocked; no repeat side effects.
  return null;
}
function verify(w,i,want){
  const c=w.cells[i];return c.material===want.material&&c.state_a===want.state_a&&c.overfill===want.overfill&&!c.masked;
}
function perform(o,w,r){
  const bad=admit(o,r);if(bad)return result(bad);
  if(!["collect","deposit","sink","source"].includes(r.op)||!["sand","water"].includes(r.kind))return result("invalid_request");
  if(o.profile==="creative" && (r.op==="collect"||r.op==="deposit"))return result("creative_use_explicit_source_sink");
  if(o.profile==="finite" && (r.op==="sink"||r.op==="source"))return result("explicit_creative_only");
  if(!integer(r.i)||r.i>=w.cells.length||!r.reachable)return result("blocked_geometry");
  if(w.writes>=w.limit)return result("capacity");
  const old=w.cells[r.i];if(old.masked||old.material===WALL)return result("blocked_geometry");
  const id=r.kind==="sand"?SAND:WATER;
  const removing=r.op==="collect"||r.op==="sink";
  let amount,want;
  if(removing){
    if(old.material!==id)return result("wrong_material");
    amount=id===SAND?1:qty(old);
    if(!integer(amount)||amount===0)return result("unknown_quantity");
    // Whole occupied cell only on removal; never erase the overflow for storage overflow.
    want=cell();
    if(o.profile==="finite"&&o.stock[r.kind]+amount>o.cap[r.kind])return result("store_full");
  }else{
    if(id===SAND){
      if(old.material!==EMPTY)return result("blocked_output");
      amount=1;want=cell(SAND);
    }else if(old.material===EMPTY){
      amount=U;want=cell(WATER,U);
    }else if(old.material===WATER&&qty(old)<U&&qty(old)>0){
      amount=U-qty(old);want=cell(WATER,U);
    }else return result("blocked_output");
    if(o.profile==="finite"&&o.stock[r.kind]<amount)return result("empty_store");
  }
  const before=copy(old);
  if(!nativeWrite(w,r.i,want)){
    if(JSON.stringify(w.cells[r.i])!==JSON.stringify(before)){o.quarantine=true;return result("unknown_native_outcome");}
    return result("native_refused");
  }
  if(!verify(w,r.i,want)){
    // Never award guessed stock or debit a guessed amount on an ambiguous native outcome.
    // Real owner must stop and reconcile actual World ledger before further equipment edits.
    o.quarantine=true;return result("unknown_native_outcome");
  }
  if(o.profile==="finite")o.stock[r.kind]+=removing?amount:-amount;
  return result(removing?(o.profile==="finite"?"collected":"sunk"):(o.profile==="finite"?"deposited":"sourced"),removing?amount:-amount);
}
function transfer(from,to,r){
  const bad=admit(from,r);if(bad)return result(bad);
  if(from===to||from.profile!=="finite"||to.profile!=="finite"||to.quarantine)return result("incompatible_store");
  if(!r.reachable ||!Object.entries(to.identity).every(([k,v])=>r.target?.[k]===v))return result("blocked_target");
  if(!["sand","water"].includes(r.kind)||!integer(r.amount)||!r.amount)return result("invalid_request");
  const k=r.kind,n=r.amount;
  if(from.stock[k]<n)return result("empty_store");
  if(to.stock[k]+n>to.cap[k])return result("store_full");
  // Owner serialized inventory-only transaction (no World write).
  from.stock[k]-=n;to.stock[k]+=n;return result("transferred",n);
}
function census(o,w){return {sand:o.stock.sand+w.cells.filter(c=>c.material===SAND).length,water:o.stock.water+w.cells.reduce((s,c)=>s+qty(c),0)};}
let checks=0,rows=0;
function eq(a,b,msg){checks++;if(JSON.stringify(a)!==JSON.stringify(b))throw Error(msg+": "+JSON.stringify(a)+" != "+JSON.stringify(b));}
function run(){
  for(const sand of [0,1,3,4])for(const water of [0,20,99,100,150,280,399,400])
  for(const initial of [cell(),cell(SAND),cell(WATER,20),cell(WATER,100),cell(WATER,100,25),cell(WALL),cell(SAND,0,0,true),cell(WATER,20,0,true),cell(14)])
  for(const op of ["collect","deposit"])for(const kind of ["sand","water"])for(const reachable of [false,true])for(const deny of [false,true]) {
    rows++; const o=install("finite",{sand,water}),w=world([initial]);w.deny=deny;
    const before=census(o,w),state=copy(w.cells),stock=copy(o.stock),r=newRequest(o,{op,kind,i:0,reachable});
    const got=perform(o,w,r);
    eq(census(o,w),before,"finite conservation");
    eq(o.stock.sand>=0&&o.stock.sand<=o.cap.sand&&o.stock.water>=0&&o.stock.water<=o.cap.water,true,"capacity");
    const accepted=["collected","deposited"].includes(got.status);
    if(!accepted){eq(w.cells,state,"refusal unchanged world");eq(o.stock,stock,"refusal unchanged stock");eq(w.writes,0,"no write");}
    else eq(w.writes,1,"exactly one accepted cell edit");
    const after=copy(o.stock),post=copy(w.cells);
    eq(perform(o,w,r).status,"stale_sequence","repeat rejected");
    eq(o.stock,after,"repeat stock");eq(w.cells,post,"repeat world");
  }
  // Partial and overfull Water count exact units; Sand stays in separate ledger.
  const o=install(),w=world([cell(WATER,20),cell(WATER,100,25),cell(),cell(WATER,55)]);
  const before=census(o,w);
  eq(perform(o,w,newRequest(o,{op:"collect",kind:"water",i:0,reachable:true})).delta,20,"partial");
  eq(perform(o,w,newRequest(o,{op:"collect",kind:"water",i:1,reachable:true})).delta,125,"overfill");
  eq(perform(o,w,newRequest(o,{op:"deposit",kind:"water",i:2,reachable:true})).delta,-100,"full water");
  eq(perform(o,w,newRequest(o,{op:"deposit",kind:"water",i:3,reachable:true})).delta,-45,"partial topup");
  eq(o.stock.water,0,"empty after two outputs");eq(census(o,w),before,"water closed loop");
  eq(perform(o,w,newRequest(o,{op:"deposit",kind:"water",i:2,reachable:true})).status,"capacity","budget");
  const a=install("finite",{sand:2,water:125}),b=install();b.identity.instance="hopper";
  eq(transfer(a,b,newRequest(a,{kind:"water",amount:73,target:b.identity,reachable:true})).status,"transferred","transfer");
  eq([a.stock.water,b.stock.water],[52,73],"transfer stock");
  eq(transfer(a,b,newRequest(a,{kind:"water",amount:53,target:b.identity,reachable:true})).status,"empty_store","overflow transfer");
  eq(transfer(a,b,newRequest(a,{kind:"sand",amount:1,target:{...b.identity,equipment_epoch:9},reachable:true})).status,"blocked_target","stale target");
  eq(transfer(a,b,newRequest(a,{kind:"sand",amount:1,target:b.identity,reachable:true})).status,"transferred","sand transfer");
  eq([a.stock.sand,b.stock.sand],[1,1],"sand stock");
  const c=install("creative"),cw=world([cell(SAND),cell()]);
  eq(perform(c,cw,newRequest(c,{op:"collect",kind:"sand",i:0,reachable:true})).status,"creative_use_explicit_source_sink","no creative collection");
  eq(perform(c,cw,newRequest(c,{op:"sink",kind:"sand",i:0,reachable:true})).status,"sunk","creative sink");
  eq(perform(c,cw,newRequest(c,{op:"source",kind:"sand",i:1,reachable:true})).status,"sourced","creative source");
  eq(c.stock,{sand:0,water:0},"creative no inventory");
  eq(transfer(c,b,newRequest(c,{kind:"sand",amount:1,target:b.identity,reachable:true})).status,"incompatible_store","creative no finite minting");
  const x=install(),xw=world([cell(SAND)]);
  eq(perform(x,xw,newRequest(x,{op:"collect",kind:"sand",i:0,reachable:true,epoch:0})).status,"stale_identity","stale request");
  xw.unexpected=true;
  eq(perform(x,xw,newRequest(x,{op:"collect",kind:"sand",i:0,reachable:true})).status,"unknown_native_outcome","quarantine");
  eq(x.stock.sand,0,"no fake credit");
  eq(perform(x,xw,newRequest(x,{op:"collect",kind:"sand",i:0,reachable:true})).status,"quarantined","halt");
  return {rows,checks};
}
console.log(JSON.stringify(run()));
