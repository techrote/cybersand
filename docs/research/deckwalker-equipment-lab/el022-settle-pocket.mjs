// EL-022: isolated, symbolic game-equipment lifecycle oracle (not engine code).
import assert from 'node:assert/strict';
let checks=0, cases=0;
function eq(a,b){checks++;assert.deepEqual(a,b);}
const newBody=()=>({body:17,state:'held',intent:false,streak:0,turn:0,charge:100,paid:0,requests:0,result:'ready'});
function release(s,deploy){s.state='released';s.intent=deploy;s.streak=0;s.turn=0;s.result=deploy?'settling':'released';}
function step(s,support,speed=0,spin=0,fix=true){
 if(!s.intent||s.state!=='released')return;
 s.turn++;
 s.streak=support&&speed<=3&&spin<=.45?s.streak+1:0;
 if(s.streak>=8){s.intent=false;if(!fix){s.result='cannot_fix_equipment';return;}
 s.state='fixed';s.requests++;s.result='awaiting';}
 else if(s.turn>=360){s.intent=false;s.result='deployment_did_not_settle';}
}
function admit(s,clear){if(s.state!=='fixed'||s.result!=='awaiting')return;
 if(!clear){s.result='blocked_port';return;}
 s.state='deployed';s.charge-=18;s.paid++;s.result='deployed';}
function retry(s){if(s.state==='released'){s.intent=true;s.turn=0;s.result='settling';}
 else if(s.state==='fixed'){s.requests++;s.result='awaiting';}}
function cancel(s){s.intent=false;s.streak=0;s.result='cancelled';}
function recover(s,near,clear){if(s.state==='held'||!near||!clear)return false;s.state='held';s.intent=false;s.result='reattached_release_to_arm';return true;}
for(let n=0;n<=12;n++)for(let cut=0;cut<=12;cut++)for(const obstruction of ['none','unsupported','speed','spin'])for(const clear of [false,true])for(const fix of [false,true]){
 const s=newBody();release(s,true);let expectedStreak=0,expectedFixTurn=0;
 for(let t=1;t<=n;t++){
 const disrupted=t===cut&&obstruction!=='none';
 step(s,!(disrupted&&obstruction==='unsupported'),disrupted&&obstruction==='speed'?3.01:3,disrupted&&obstruction==='spin'?.451:.45,fix);
 if(!expectedFixTurn){expectedStreak=disrupted?0:expectedStreak+1;if(expectedStreak===8)expectedFixTurn=t;}
 }
 const fixed=expectedFixTurn!==0&&fix;
 eq(s.state,fixed?'fixed':'released');eq(s.requests,fixed?1:0);eq(s.charge,100);eq(s.body,17);
 admit(s,clear);
 eq(s.state,fixed&&clear?'deployed':fixed?'fixed':'released');
 eq(s.paid,fixed&&clear?1:0);eq(s.charge,fixed&&clear?82:100);
 if(fixed&&!clear){eq(s.result,'blocked_port');retry(s);admit(s,true);admit(s,true);
 eq(s.state,'deployed');eq(s.requests,2);eq(s.paid,1);eq(s.charge,82);}
 cases++;
}
for(const stop of [0,1,7,8,9])for(const near of [false,true])for(const grip of [false,true]){
 const s=newBody();release(s,true);for(let i=0;i<stop;i++)step(s,true);
 cancel(s);for(let i=0;i<16;i++)step(s,true);
 eq(s.state,stop>=8?'fixed':'released');eq(s.charge,100);eq(s.body,17);
 eq(recover(s,near,grip),near&&grip);
 eq(s.state,near&&grip?'held':stop>=8?'fixed':'released');
 eq(s.paid,0);cases++;
}
{
 const s=newBody();release(s,true);for(let i=0;i<359;i++)step(s,false);
 eq(s.intent,true);step(s,false);eq(s.result,'deployment_did_not_settle');eq(s.intent,false);
 eq(s.requests,0);eq(s.charge,100);retry(s);for(let i=0;i<8;i++)step(s,true);admit(s,true);
 eq(s.state,'deployed');eq(s.paid,1);eq(s.body,17);cases++;
}
{
 const s=newBody();release(s,false);for(let i=0;i<360;i++)step(s,true);
 eq(s.state,'released');eq(s.requests,0);eq(s.paid,0);eq(s.intent,false);eq(s.charge,100);
 retry(s);for(let i=0;i<8;i++)step(s,true);admit(s,true);eq(s.state,'deployed');eq(s.paid,1);cases++;
}
console.log(JSON.stringify({cases,assertions:checks,failures:0,qualification:'symbolic only'}));
