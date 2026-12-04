// Research only: source-bound value translation, not a physics owner.
function buildVehicleBatch(snapshot, status, frontier, intents) {
  const fail = reason => ({ok:false,reason});
  const integer = v => Number.isSafeInteger(v) && v >= 0;
  const scalar = v => typeof v === "number" && Number.isFinite(v) && Math.abs(v)<=1000000;
  const vector = v => Array.isArray(v) && v.length===2 && v.every(scalar);
  const keys = (x,k) => x && typeof x==="object" && !Array.isArray(x) && Object.keys(x).length===k.length && k.every(y=>Object.prototype.hasOwnProperty.call(x,y));
  if (!snapshot || !status || !frontier || snapshot.schema!==1 || snapshot.retired!==false || status.retired!==false) return fail("owner");
  if (![snapshot.generation,snapshot.step,status.generation,status.completed_step,status.published_step,status.accepted_sequence,status.dispatched_sequence,status.published_sequence,status.retained_count,snapshot.applied_sequence,frontier.generation,frontier.step,frontier.revision,frontier.current_revision].every(integer) || !frontier.generation || !frontier.revision) return fail("identity");
  if (snapshot.generation!==status.generation || snapshot.generation!==frontier.generation || snapshot.step!==status.completed_step || snapshot.step!==status.published_step || snapshot.step!==frontier.step || frontier.revision!==frontier.current_revision) return fail("stale_frontier");
  if (status.retained_count!==0 || status.accepted_sequence!==status.dispatched_sequence || status.accepted_sequence!==status.published_sequence || status.published_sequence!==snapshot.applied_sequence || status.accepted_sequence===Number.MAX_SAFE_INTEGER || snapshot.step===Number.MAX_SAFE_INTEGER) return fail("pending_or_exhausted");
  if (snapshot.stride!==10 || !Array.isArray(snapshot.body_ids) || !snapshot.body_ids.length || !Array.isArray(snapshot.states) || snapshot.states.length!==10*snapshot.body_ids.length || !snapshot.states.every(Number.isFinite)) return fail("observation");
  const origins=new Map();
  for(let i=0;i<snapshot.body_ids.length;i++){
    const id=snapshot.body_ids[i]; if(!integer(id)||!id||origins.has(id))return fail("roster");
    origins.set(id,snapshot.states.slice(i*10,i*10+2));
  }
  if(!Array.isArray(intents)||!intents.length||intents.length>4096)return fail("capacity");
  const commands=[];
  for(const row of intents){
    if(!row||!origins.has(row.body_id))return fail("body_identity");
    const id=row.body_id, origin=origins.get(id);
    if(row.kind==="central_wrench"||row.kind==="central_impulse"){
      if(!keys(row,["kind","body_id","vector","torque"])||!vector(row.vector)||!scalar(row.torque))return fail("wrench");
      const kind=row.kind==="central_wrench"?"force":"impulse";
      commands.push({kind,body_id:id,[kind]:row.vector.slice(),torque:row.torque});
    } else if(row.kind==="point_force"||row.kind==="point_impulse"){
      if(!keys(row,["kind","body_id","vector","point"])||!vector(row.vector)||!Array.isArray(row.point)||row.point.length!==2||!row.point.every(Number.isFinite))return fail("point");
      const offset=row.point.map((v,i)=>v-origin[i]);if(!vector(offset))return fail("offset");
      const kind=row.kind==="point_force"?"force":"impulse";
      commands.push({kind:kind+"_at",body_id:id,[kind]:row.vector.slice(),offset});
    } else if(row.kind==="torque"){
      if(!keys(row,["kind","body_id","torque"])||!scalar(row.torque))return fail("torque");
      commands.push({kind:"torque",body_id:id,torque:row.torque});
    } else return fail("unsupported_operation");
  }
  return {ok:true,envelope:{generation:snapshot.generation,sequence:status.accepted_sequence+1,target_step:snapshot.step+1,commands}};
}

function runVehicleBatchTests() {
  const snapshot={schema:1,generation:12,step:7,retired:false,stride:10,applied_sequence:4,body_ids:[101,202],states:[100,200,0,0,0,0,2,8,6,0,105,197,0,0,0,0,4,6,4,0]};
  const status={generation:12,completed_step:7,published_step:7,accepted_sequence:4,dispatched_sequence:4,published_sequence:4,retained_count:0,retired:false};
  const frontier={generation:12,step:7,revision:3,current_revision:3};
  let checks=0;const cases={boats:0,tanks:0,flyers:0,refusals:0,bounds:0};const failures=[];
  const check=(group,ok,label)=>{checks++;cases[group]++;if(!ok)failures.push(label)};
  const eq=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
  const sub=(a,b)=>a.map((x,i)=>x-b[i]);const add=(a,b)=>a.map((x,i)=>x+b[i]);const cross=(a,b)=>a[0]*b[1]-a[1]*b[0];
  const b=(rows,s=snapshot,t=status,f=frontier)=>buildVehicleBatch(s,t,f,rows);
  const boat=[{kind:"central_wrench",body_id:101,vector:[80,-10],torque:272},{kind:"central_wrench",body_id:202,vector:[0,4],torque:-2}];
  const br=b(boat);
  check("boats",br.ok,"boat batch accepted");check("boats",eq(br.envelope.commands[0],{kind:"force",body_id:101,force:[80,-10],torque:272}),"already COM-relative torque unchanged");
  check("boats",br.envelope.commands[1].body_id===202,"equipment body identity");check("boats",eq([br.envelope.generation,br.envelope.sequence,br.envelope.target_step],[12,5,8]),"owner sequence");
  const tank=[{kind:"point_impulse",body_id:101,vector:[3,-8],point:[102,204]},{kind:"point_impulse",body_id:202,vector:[-3,8],point:[102,204]}];
  const tr=b(tank).envelope.commands;
  check("tanks",eq(tr[0].offset,[2,4]),"world axes body-origin offset");check("tanks",eq(tr[1].offset,[-3,7]),"support own origin");
  check("tanks",eq(add(tr[0].impulse,tr[1].impulse),[0,0]),"paired mechanical linear impulses");
  const com1=[1,2],com2=[-1,0],c1=add([100,200],com1),c2=add([105,197],com2);
  check("tanks",cross(sub(tr[0].offset,com1),tr[0].impulse)===cross(sub(tank[0].point,c1),tank[0].vector),"offset applied once");
  check("tanks",cross(sub(tr[1].offset,com2),tr[1].impulse)===cross(sub(tank[1].point,c2),tank[1].vector),"reaction COM moment");
  check("tanks",cross(tr[0].offset,tr[0].impulse)!==cross(sub(tr[0].offset,com1),tr[0].impulse),"detect origin/COM substitution");
  // Synthetic already-limited distributed aero rows; residual control torque, not total torque.
  for(let angleIndex=0;angleIndex<16;angleIndex++){
    const a=angleIndex*Math.PI/8,rot=v=>[v[0]*Math.cos(a)-v[1]*Math.sin(a),v[0]*Math.sin(a)+v[1]*Math.cos(a)];
    const origin=[100,200],com=rot([1,2]),points=[rot([6,0]),rot([-4,2]),com],forces=[[2,-12],[-3,8],[1,0]],control=7;
    const rows=points.map((p,i)=>({kind:"point_force",body_id:101,point:add(origin,p),vector:forces[i]}));rows.push({kind:"torque",body_id:101,torque:control});
    const rr=b(rows);check("flyers",rr.ok,"distributed batch "+angleIndex);
    const c=rr.envelope.commands,net=c.slice(0,3).reduce((acc,x)=>add(acc,x.force),[0,0]),moment=c.slice(0,3).reduce((acc,x)=>acc+cross(sub(x.offset,com),x.force),c[3].torque);
    const expected=points.reduce((acc,p,i)=>acc+cross(sub(p,com),forces[i]),control);
    check("flyers",eq(net,[0,-4]),"net force "+angleIndex);
    check("flyers",Math.abs(moment-expected)<1e-10,"distributed moment "+angleIndex);
    check("flyers",Math.abs(moment-(expected+expected-control))>1e-6 || Math.abs(expected-control)<1e-6,"residual torque not double-counted "+angleIndex);
  }
  const negative=[
    [boat,{...snapshot,generation:11},status,frontier,"stale_frontier"],
    [boat,snapshot,status,{...frontier,current_revision:4},"stale_frontier"],
    [boat,snapshot,status,{...frontier,step:6},"stale_frontier"],
    [boat,snapshot,{...status,retained_count:1},frontier,"pending_or_exhausted"],
    [boat,snapshot,{...status,published_sequence:3},frontier,"pending_or_exhausted"],
    [boat,{...snapshot,retired:true},status,frontier,"owner"],
    [boat,{...snapshot,states:snapshot.states.slice(0,19)},status,frontier,"observation"],
    [boat,{...snapshot,body_ids:[101,101]},status,frontier,"roster"],
    [[...boat,{kind:"mass",body_id:101}],snapshot,status,frontier,"unsupported_operation"],
    [[...boat,{kind:"central_wrench",body_id:101,vector:[NaN,0],torque:0}],snapshot,status,frontier,"wrench"],
    [[...boat,{kind:"central_wrench",body_id:999,vector:[1,0],torque:0}],snapshot,status,frontier,"body_identity"],
    [[...boat,{kind:"point_impulse",body_id:101,vector:[1,0],point:[1000101,200]}],snapshot,status,frontier,"offset"],
    [[{...boat[0],extra:true}],snapshot,status,frontier,"wrench"],
    [[],snapshot,status,frontier,"capacity"],
    [[{...boat[0],vector:[1000001,0]}],snapshot,status,frontier,"wrench"],
    [[{...boat[0],torque:Infinity}],snapshot,status,frontier,"wrench"]
  ];
  for(const [rows,s,t,f,reason] of negative){const got=b(rows,s,t,f);check("refusals",!got.ok&&got.reason===reason&&!got.envelope,"atomic "+reason)}
  const many=Array.from({length:4096},()=>({kind:"torque",body_id:101,torque:0}));
  check("bounds",b(many).envelope.commands.length===4096,"exact capacity");
  check("bounds",b([...many,many[0]]).reason==="capacity","capacity plus one");
  check("bounds",b([{kind:"torque",body_id:101,torque:-1000000}]).ok,"exact scalar bound");
  const mutable=[{kind:"central_wrench",body_id:101,vector:[1,2],torque:3}];const detached=b(mutable);mutable[0].vector[0]=99;
  check("bounds",detached.envelope.commands[0].force[0]===1,"detached vector");
  return {ok:!failures.length,checks,cases,failures,scope:"synthetic interface-level JavaScript reference; no Godot, Rapier, native World or vehicle execution"};
}

export {buildVehicleBatch,runVehicleBatchTests};
const receipt=runVehicleBatchTests();
console.log(JSON.stringify(receipt,null,2));
if (!receipt.ok) throw new Error("vehicle interface witness failed");
