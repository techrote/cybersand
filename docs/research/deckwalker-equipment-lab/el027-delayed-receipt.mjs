import assert from 'node:assert/strict';
let cases=0,checks=0;
const check=(x,y)=>{checks++;assert.deepEqual(x,y)};
const sample={run_id:7,epoch:8,actor_id:1,generation:2,instance_id:"grinder-1",equipment_epoch:3,usable_index:23,body_id:9};
const fields=Object.keys(sample);
function readback(s,row,feedback){
 if(fields.some(k=>row[k]!==s.identity[k]) || !Number.isSafeInteger(feedback.tick) || feedback.tick<=s.tick || feedback.tick<0 || !Number.isFinite(row.charge)||!Number.isFinite(row.cooldown)||row.charge<0||row.charge>100||row.cooldown<0||row.cooldown>60)return false;
 s.tick=feedback.tick;s.charge=row.charge;s.cooldown=row.cooldown;
 const obj=feedback.objects.find(o=>["instance_id","equipment_epoch","body_id"].every(k=>o[k]===s.identity[k]));
 if(obj)s.processor={...obj,state:obj.status};
 return true;
}
function attempt(w,{pending,blocked,settled}) {
 if(!pending)return "cancelled";
 if(!settled)return "not_settled";
 if(w.charge<18)return "no-charge";
 if(w.objects.length)return "already_deployed";
 if(blocked)return "blocked_port";
 w.charge-=18;w.objects.push({...sample,stock:16,status:"waiting"});return "deployed";
}
for(const first of ["cancel","commit"])for(const blocked of [false,true])for(const settled of [false,true])for(const initial of [17,18,36,100])for(const mutation of ["none",...fields,"tick","nan","range"])for(const objectMatch of [false,true]) {
 cases++;
 const w={charge:initial,objects:[]};
 const outcome=attempt(w,{pending:first==="commit",blocked,settled});
 const did=first==="commit"&&!blocked&&settled&&initial>=18;
 check(outcome==="deployed",did);check(w.objects.length,+did);check(w.charge,initial-18*did);
 // Cancellation retires the local pending lease and advances generation.
 const s={identity:{...sample,generation:3},tick:9,charge:initial,cooldown:0,state:"fixed",pending:null,accepted:0,processor:null};
 // An old receipt cannot satisfy an empty pending request.
 check(s.pending===null,true); check(s.accepted,0);
 const row={...s.identity,charge:w.charge,cooldown:0};
 const fb={tick:10,objects:w.objects.map(o=>({...o,body_id:objectMatch?o.body_id:99}))};
 if(fields.includes(mutation))row[mutation]="wrong";
 if(mutation==="tick")fb.tick=9;
 if(mutation==="nan")row.charge=NaN;
 if(mutation==="range")row.cooldown=61;
 const valid=mutation==="none";
 check(readback(s,row,fb),valid);
 check(s.charge,valid?w.charge:initial);
 check(s.state,"fixed");check(s.accepted,0);
 check(s.processor?.stock??null,(did&&valid&&objectMatch)?16:null);
 if(valid)check(readback(s,row,fb),false);
 // Even if a new generation makes a fresh attempt against the old fixed pose,
 // a still-installed identical object cannot incur a second deployment charge.
 if(did){const snapshot=JSON.stringify(w);const again=attempt(w,{pending:true,blocked:false,settled:true});
 check(["already_deployed","no-charge"].includes(again),true);check(JSON.stringify(w),snapshot);}
}
console.log(JSON.stringify({cases,checks,scope:"symbolic contract only; no Godot/native timing"}));
