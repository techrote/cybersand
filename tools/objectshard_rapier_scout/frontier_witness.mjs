// OBJECTSHARD-M4-RAPIER-CONVERGENCE-SCOUT-001
// Synthetic contract model only. No engine or native library is loaded.
// Run: node tools/objectshard_rapier_scout/frontier_witness.mjs
function makeModel() {
  const same = (a,b) => JSON.stringify(a) === JSON.stringify(b);
  const copy = v => JSON.parse(JSON.stringify(v));
  class Leases {
    constructor(){this.next=0;this.spaces=new Map()}
    acquire(space){if(this.spaces.has(space))return null;const generation=++this.next;this.spaces.set(space,generation);return generation}
    release(space,generation,resourcesComplete){if(!resourcesComplete||this.spaces.get(space)!==generation)return false;this.spaces.delete(space);return true}
  }
  class Frontier {
    constructor(generation,roster){
      this.generation=generation;this.roster=copy(roster);this.turn=0;this.steps=0;this.nativeTicks=0;this.actorTicks=0;this.effects=0;this.state="idle";this.pending=null;this.usedLeases=new Set()
    }
    begin(p){
      if(this.state!=="idle"||p.generation!==this.generation||p.turn!==this.turn+1||p.nativeTick!==this.nativeTicks||!Number.isSafeInteger(p.lease)||p.lease<=0||this.usedLeases.has(p.lease)||!p.terrainReady||!p.nativeReady||!same(p.roster,this.roster))return false;
      this.usedLeases.add(p.lease);this.lease=p.lease;this.activeTurn=p.turn;this.total=0;this.segments=0;this.effects++;this.state="ready";return true
    }
    // Call after a real owner step. The externally supplied step/pose receipt is
    // a fixture input here, not a physical solver or source of mechanical authority.
    segment(q,receipt){
      if(this.state!=="ready")return false;
      if(!Number.isSafeInteger(q)||q<=0||q>16-this.total||this.segments>=16)return false;
      const expected={generation:this.generation,turn:this.activeTurn,lease:this.lease,segment:this.segments+1,step:this.steps+1,quanta:q,roster:this.roster};
      if(!receipt||!same(receipt.identity,expected)||typeof receipt.poseDigest!=="string"||!receipt.poseDigest||receipt.actualStepCount!==this.steps+1){this.state="quarantined";return false}
      this.steps++;this.segments++;this.pending=copy({identity:expected,poseDigest:receipt.poseDigest});this.state="awaiting_ack";return true
    }
    expected(q){return {generation:this.generation,turn:this.activeTurn,lease:this.lease,segment:this.segments+1,step:this.steps+1,quanta:q,roster:copy(this.roster)}}
    acknowledge(a){
      if(this.state!=="awaiting_ack")return false;
      if(!a||a.accepted!==true||!same(a.identity,this.pending.identity)||a.poseDigest!==this.pending.poseDigest){this.state="quarantined";return false}
      this.total+=this.pending.identity.quanta;this.pending=null;
      if(this.total===16){this.turn=this.activeTurn;this.nativeTicks++;this.actorTicks++;this.state="idle"}else this.state="ready";
      return true
    }
    capture(){return this.state==="idle"?copy({generation:this.generation,turn:this.turn,steps:this.steps,nativeTicks:this.nativeTicks,roster:this.roster}):null}
    mutateRoster(roster){if(this.state!=="idle")return false;this.roster=copy(roster);return true}
    failAfterDispatch(){if(this.state==="ready"||this.state==="awaiting_ack"){this.state="quarantined";return true}return false}
  }
  class Promotion {
    constructor(){this.state="world";this.cells={world:12,shard:0};this.geometry=1}
    transition(action){
      const next={world:{prepare:"prepared"},prepared:{reserve:"reserved"},reserved:{commit:"committed"},committed:{terrain:"terrain"},terrain:{activate:"active"},active:{freeze:"frozen"},frozen:{return:"returned"},returned:{retire:"retired"}};
      const n=next[this.state]?.[action];if(!n)return false;
      if(action==="commit"){this.cells.world-=12;this.cells.shard+=12}
      if(action==="return"){this.cells.shard-=12;this.cells.world+=12}
      this.state=n;return true
    }
    canStep(){return this.state==="active"}
    installGeometry(previous,next){if(this.state!=="active"||previous!==this.geometry||next!==previous+1)return false;this.geometry=next;return true}
  }
  const comVelocity = (vx,vy,omega,dx,dy) => [vx-omega*dy,vy+omega*dx];
  const angularImpulse = (point,worldCom,impulse) => (point[0]-worldCom[0])*impulse[1]-(point[1]-worldCom[1])*impulse[0];
  return {Leases,Frontier,Promotion,comVelocity,angularImpulse,copy,same};
}
function runWitnesses() {
  const {Leases,Frontier,Promotion,comVelocity,angularImpulse,copy,same}=makeModel();
  const results=[];
  const assert=(v,msg="assertion")=>{if(!v)throw Error(msg)};
  const test=(name,fn)=>{try{fn();results.push({name,result:"PASS"})}catch(e){results.push({name,result:"FAIL",error:String(e)})}};
  const roster=[{world:7,session:3,id:1,bodyGeneration:4,geometryRevision:2,digest:"a"}];
  const fresh=()=>new Frontier(11,roster);
  const permit=(f,over={})=>({generation:11,turn:f.turn+1,nativeTick:f.nativeTicks,lease:f.turn+1,terrainReady:true,nativeReady:true,roster:copy(roster),...over});
  const receipt=(f,q,over={})=>({identity:f.expected(q),poseDigest:"pose-"+(f.steps+1),actualStepCount:f.steps+1,...over});
  const step=(f,q)=>assert(f.segment(q,receipt(f,q)));
  const ack=(f,over={})=>({accepted:true,...copy(f.pending),...over});
  const advance=(f,q)=>{step(f,q);assert(f.acknowledge(ack(f)))};
  test("one space one lease; successor not removed by stale release",()=>{const l=new Leases();let a=l.acquire("s");assert(l.acquire("s")===null);assert(!l.release("s",a,false));assert(l.acquire("s")===null);assert(l.release("s",a,true));let b=l.acquire("s");assert(b>a);assert(!l.release("s",a,true));assert(l.acquire("s")===null)});
  test("four segments, one semantic tick, one effect consumption",()=>{const f=fresh();assert(f.begin(permit(f)));for(let i=0;i<4;i++)advance(f,4);assert(f.state==="idle"&&f.turn===1&&f.steps===4&&f.actorTicks===1&&f.nativeTicks===1&&f.effects===1)});
  test("ordinary one segment remains possible",()=>{const f=fresh();assert(f.begin(permit(f)));advance(f,16);assert(f.steps===1&&f.turn===1)});
  test("sixteen segment cap",()=>{const f=fresh();assert(f.begin(permit(f)));for(let i=0;i<16;i++)advance(f,1);assert(f.steps===16&&f.turn===1)});
  test("unequal adaptive partitions",()=>{const f=fresh();assert(f.begin(permit(f)));for(const q of [3,2,4,1,6])advance(f,q);assert(f.total===16&&f.steps===5&&f.turn===1)});
  test("stale generation before dispatch",()=>{const f=fresh();assert(!f.begin(permit(f,{generation:10})));assert(f.effects===0&&f.steps===0)});
  test("unready terrain and native gate do not consume effects",()=>{const f=fresh();assert(!f.begin(permit(f,{terrainReady:false})));assert(!f.begin(permit(f,{nativeReady:false})));assert(f.effects===0)});
  test("wrong native tick and turn refuse",()=>{const f=fresh();assert(!f.begin(permit(f,{nativeTick:1})));assert(!f.begin(permit(f,{turn:2})));assert(f.effects===0)});
  test("stale geometry/body generation refuse",()=>{const f=fresh();for(const key of ["geometryRevision","bodyGeneration"]){const r=copy(roster);r[0][key]--;assert(!f.begin(permit(f,{roster:r})))}assert(f.effects===0)});
  test("duplicate begin and pending step refuse",()=>{const f=fresh();assert(f.begin(permit(f)));assert(!f.begin(permit(f)));step(f,4);assert(!f.segment(4,receipt(f,4)));assert(f.effects===1&&f.steps===1)});
  test("bad actual completed-step count quarantines",()=>{const f=fresh();assert(f.begin(permit(f)));assert(!f.segment(4,receipt(f,4,{actualStepCount:2})));assert(f.state==="quarantined"&&f.capture()===null)});
  test("wrong segment identity quarantines",()=>{const f=fresh();assert(f.begin(permit(f)));const r=receipt(f,4);r.identity.roster[0].id=2;assert(!f.segment(4,r));assert(f.state==="quarantined")});
  test("late or mismatched native ACK cannot resume",()=>{const f=fresh();assert(f.begin(permit(f)));step(f,4);const a=ack(f);a.identity.segment=0;assert(!f.acknowledge(a));assert(f.state==="quarantined"&&!f.acknowledge(ack(f))&&!f.begin(permit(f)))});
  test("native refusal quarantines, no semantic progress",()=>{const f=fresh();assert(f.begin(permit(f)));step(f,4);assert(!f.acknowledge(ack(f,{accepted:false})));assert(f.nativeTicks===0&&f.actorTicks===0&&f.state==="quarantined")});
  test("wrong pose digest quarantines",()=>{const f=fresh();assert(f.begin(permit(f)));step(f,4);assert(!f.acknowledge(ack(f,{poseDigest:"other"})));assert(f.state==="quarantined")});
  test("duplicate ACK cannot advance time",()=>{const f=fresh();assert(f.begin(permit(f)));step(f,4);const a=ack(f);assert(f.acknowledge(a));assert(!f.acknowledge(a));assert(f.total===4&&f.steps===1&&f.nativeTicks===0)});
  test("capture and roster mutation blocked mid-interval",()=>{const f=fresh();assert(f.begin(permit(f)));assert(f.capture()===null&&!f.mutateRoster([]));step(f,4);assert(f.capture()===null&&!f.mutateRoster([]))});
  test("publication copied and mutation only at frontier",()=>{const f=fresh();const v=f.capture();v.roster[0].id=77;assert(f.capture().roster[0].id===1);assert(f.mutateRoster([]));assert(f.capture().roster.length===0)});
  test("duration overshoot rejected",()=>{const f=fresh();assert(f.begin(permit(f)));advance(f,12);assert(!f.segment(5,receipt(f,5)));assert(f.total===12&&f.steps===1);advance(f,4);assert(f.turn===1)});
  test("no retry after partial dispatch",()=>{const f=fresh();assert(f.begin(permit(f)));assert(f.failAfterDispatch());assert(!f.begin(permit(f))&&f.capture()===null&&f.effects===1)});
  test("old permit lease cannot replay next turn",()=>{const f=fresh();assert(f.begin(permit(f)));advance(f,16);assert(!f.begin(permit(f,{lease:1})));assert(f.begin(permit(f)));advance(f,16);assert(f.effects===2)});
  test("native promotion custody and terrain before activation",()=>{const p=new Promotion();assert(!p.transition("activate"));for(const a of ["prepare","reserve","commit","terrain","activate"]){assert(p.transition(a));assert(p.cells.world+p.cells.shard===12)}assert(p.canStep()&&p.cells.shard===12&&p.cells.world===0)});
  test("geometry revision stale/refused",()=>{const p=new Promotion();for(const a of ["prepare","reserve","commit","terrain","activate"])assert(p.transition(a));assert(p.installGeometry(1,2));assert(!p.installGeometry(1,2));assert(!p.installGeometry(2,4));assert(p.geometry===2)});
  test("reabsorption freeze then native return then retirement",()=>{const p=new Promotion();for(const a of ["prepare","reserve","commit","terrain","activate"])assert(p.transition(a));assert(!p.transition("return"));assert(p.transition("freeze")&&!p.canStep());assert(!p.transition("retire"));assert(p.transition("return"));assert(p.cells.world===12&&p.cells.shard===0);assert(p.transition("retire")&&!p.canStep())});
  test("COM shift preserves storage-origin velocity",()=>{const old=comVelocity(2,3,4,1,0);const now=comVelocity(old[0],old[1],4,2,1);assert(same(now,[-2,15]));assert(same(comVelocity(now[0],now[1],4,-3,-1),[2,3]))});
  test("off-centre moment sign, mirror, centered",()=>{assert(angularImpulse([3,2],[1,2],[0,5])===10);assert(angularImpulse([-1,2],[1,2],[0,5])===-10);assert(angularImpulse([1,2],[1,2],[0,5])===0)});
  return results;
}
const results=runWitnesses(); for(const row of results) console.log(JSON.stringify(row));
if(results.some(x=>x.result!=="PASS")) process.exitCode=1;
