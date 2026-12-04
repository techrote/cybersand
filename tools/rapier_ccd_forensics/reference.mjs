// Independent geometric reference and historical predicate reader. Not a physics engine.
function requireThat(p,msg){if(!p)throw Error(msg)}

function fixture(mode){
 const base={duration:1/60,mass:1,gravity:0,linearDamp:0,angularDamp:0,friction:0,bounce:0,rotation:0,angularVelocity:0,com:[0,0],collisionLayer:1,collisionMask:1,moverCcd:2,targetCcd:0,canSleep:false};
 if(mode<2||mode===4)return {...base,mode,mover:{shape:mode===1?"rectangle":"circle",radius:mode===1?null:1,half:mode===1?[5,5]:null,inertia:mode===1?200/12:0.5,position:[16,mode===4?-1.25:32],velocity:[12000,0]},target:{shape:"rectangle",half:[0.5,32],inertia:4097/12,position:[128,32],velocity:[0,0],fixed:true}};
 if(mode===2||mode===3)return {...base,mode,mover:{shape:"circle",radius:5,inertia:12.5,position:[-500,0],velocity:[30000,0]},target:{shape:"rectangle",half:[2,80],inertia:25616/12,position:[-250,mode===2?-250:-500],velocity:[0,30000],fixed:false}};
 throw Error("unknown mode");
}

function slab(p,v,h,T){
 let lo=0,hi=T;
 for(let i=0;i<2;i++){if(v[i]===0){if(Math.abs(p[i])>h[i])return null;continue}
 const a=(-h[i]-p[i])/v[i],b=(h[i]-p[i])/v[i];lo=Math.max(lo,Math.min(a,b));hi=Math.min(hi,Math.max(a,b));if(lo>hi)return null;}
 return lo;
}

function roundedBox(p,v,h,r,T){
 // Closed Minkowski sum: two rectangles and four corner disks. Full corner disks
 // are safe because their inward portions are already contained in the sum.
 const hits=[slab(p,v,[h[0]+r,h[1]],T),slab(p,v,[h[0],h[1]+r],T)].filter(t=>t!==null);
 const a=v[0]**2+v[1]**2;
 for(const sx of [-1,1])for(const sy of [-1,1]){
 const d=[p[0]-sx*h[0],p[1]-sy*h[1]],b=2*(d[0]*v[0]+d[1]*v[1]),c=d[0]**2+d[1]**2-r*r;
 if(c<=0){hits.push(0);continue} if(a===0)continue;
 const disc=b*b-4*a*c;if(disc<0)continue;
 const q=-0.5*(b+(b>=0?1:-1)*Math.sqrt(disc));
 const roots=q===0?[-b/(2*a)]:[q/a,c/q];
 for(const t of roots)if(t>=0&&t<=T)hits.push(t);
 }return hits.length?Math.min(...hits):null;
}

function oracle(f){
 const p=f.mover.position.map((x,i)=>x-f.target.position[i]),v=f.mover.velocity.map((x,i)=>x-f.target.velocity[i]);
 const t=f.mover.shape==="circle"?roundedBox(p,v,f.target.half,f.mover.radius,f.duration):slab(p,v,f.target.half.map((x,i)=>x+f.mover.half[i]),f.duration);
 return {first_geometric_contact_s:t,relative_initial_position_px:p,relative_velocity_px_s:v,mover_center_at_contact_px:t===null?null:f.mover.position.map((x,i)=>x+f.mover.velocity[i]*t),target_center_at_contact_px:t===null?null:f.target.position.map((x,i)=>x+f.target.velocity[i]*t),scope:"constant linear velocity, initially separated, axis-aligned rectangle/circle or rectangle/rectangle; geometric touch only, not impulse or solver result"};
}

function selftest(){
 const tests=[];
 function check(name,condition){requireThat(condition,name);tests.push(name)}
 const eq=(a,b)=>a!==null&&Math.abs(a-b)<1e-12;
 check("fixed circle",eq(oracle(fixture(0)).first_geometric_contact_s,110.5/12000));
 check("fixed box",eq(oracle(fixture(1)).first_geometric_contact_s,106.5/12000));
 check("transverse crossing",eq(oracle(fixture(2)).first_geometric_contact_s,243/30000));
 check("transverse near miss",oracle(fixture(3)).first_geometric_contact_s===null);
 check("fixed gap",oracle(fixture(4)).first_geometric_contact_s===null);
 check("corner approach",eq(roundedBox([-3,-3],[1,1],[1,1],1,4),2-1/Math.sqrt(2)));
 check("tangent contact geometry only",eq(roundedBox([-3,2],[1,0],[1,1],1,4),2));
 check("stationary separated",roundedBox([3,0],[0,0],[1,1],1,4)===null);
 check("departing separated",roundedBox([3,0],[1,0],[1,1],1,4)===null);
 check("outside time window",roundedBox([-3,0],[1,0],[1,1],1,0.5)===null);
 check("same relative velocity",roundedBox([3,0],[0,0],[1,1],1,1)===null);
 return tests;
}

function buildRegister(historical){
 const tests=selftest(), names=["fixed-circle","fixed-box","transverse-crossing","transverse-near-miss","fixed-gap"];
 requireThat(historical.rows.length===50&&historical.checks===56384&&historical.apparatus_ok===true,"historical census");
 const seen=new Set();
 const rows=historical.rows.map(row=>{
 const {mode,segments,native_workers}=row;
 requireThat([0,1,2,3,4].includes(mode)&&[1,2,4,8,16].includes(segments)&&[1,6].includes(native_workers),"fixture domain");
 const id=names[mode]+"-s"+segments+"-w"+native_workers;requireThat(!seen.has(id),"duplicate");seen.add(id);
 requireThat(row.actual_native_ticks===8&&row.mechanical_steps===8*segments,"time receipt");
 const geometric=oracle(fixture(mode));
 requireThat((geometric.first_geometric_contact_s!==null)===row.expected_contact,"geometric expectation");
 const changed=row.displacement_response_first_turn||row.velocity_response_first_turn;
 const predicate=mode<2?changed&&row.penetration_px<=row.allowed_penetration_px:mode===2?changed:!changed;
 requireThat(predicate===row.physical_predicate_met,"unchanged predicate");
 return {id,fixture:fixture(mode),reference:geometric,original:row,historical_disposition:predicate?"PASS":"FAIL",fresh_engine_disposition:"NOT-RUN",failure_family:predicate?null:mode===0?"excessive completed-interval penetration":"missing first-interval response",earliest_divergence:predicate?null:mode===0?"historical aggregate proves penetration; earliest segment requires full trajectory":"first completed native interval; upstream candidate/TOI frontier not observed",segment_peak_exceeds_bound:mode<2?row.segment_peak_penetration_px>row.allowed_penetration_px:null};
 });
 const fail=rows.filter(x=>x.historical_disposition==="FAIL");
 requireThat(fail.length===12&&rows.length-fail.length===38,"original 38/12");
 requireThat(fail.filter(x=>x.fixture.mode===0).length===10&&fail.filter(x=>x.fixture.mode===2&&x.original.segments===1).length===2,"failure split");
 return {schema:"cybersand.ccd-forensics-002.original-register.v1",original_checks:historical.checks,original_passes:38,original_failures:12,original_runtime:historical.runtime,original_source_base:historical.source_base,source_file_sha256:historical.source_files_sha256,original_log_sha256:historical.log_sha256,analytical_checks:tests,engine_execution:"NOT-RUN",selected_backend_changed:false,rows};
}

import { readFileSync, writeFileSync } from 'node:fs';
const source = process.argv[2];
if (!source) throw Error('Usage: node reference.mjs historical.json [output.json]');
const result = buildRegister(JSON.parse(readFileSync(source, 'utf8')));
if (process.argv[3]) writeFileSync(process.argv[3], JSON.stringify(result, null, 2)+'\n');
console.log(JSON.stringify({original_checks:result.original_checks, original_passes:result.original_passes, original_failures:result.original_failures, analytical_checks:result.analytical_checks, engine_execution:result.engine_execution}));
