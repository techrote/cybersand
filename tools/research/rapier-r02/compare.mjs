// R02 observation-only reducer, no production integration.
import fs from "node:fs";
function compare(a,b) {
  function check(x) {
    if (!x || x.schema!=="r02-cysd1-trace-v1" || x.ok!==true || typeof x.runtime!=="string" || !x.runtime || typeof x.platform!=="string" || !x.platform || !Number.isInteger(x.native_workers) || x.native_workers<1 || !Number.isInteger(x.checkpoint) || x.checkpoint<1 || !Number.isInteger(x.horizon) || x.horizon<1 || !Array.isArray(x.rows) || x.rows.length!==x.horizon+1 || !["control","capture","restore","repeat","fresh"].includes(x.mode)) throw Error("incomplete or failed trace");
    if(x.mode!=="control"&&!/^[a-f0-9]{64}$/i.test(x.checkpoint_sha))throw Error("checkpoint SHA missing");
    x.rows.forEach((r,i)=>{
      if(r.offset!==i || !Number.isInteger(r.native_tick) || !Number.isInteger(r.physics_step) || r.native_tick<0 || r.physics_step<0 || r.pending_terrain!==0 || typeof r.native_hash!=="string" || !r.native_hash || !Number.isInteger(r.contacts)||r.contacts<0 || !Number.isInteger(r.displaced)||r.displaced<0 || !Array.isArray(r.body_values)||r.body_values.length!==3||!Array.isArray(r.sleep)||r.sleep.length!==3||r.sleep.some(s=>typeof s!=="boolean")||typeof r.body_bits!=="string"||!/^[a-f0-9]{432}$/i.test(r.body_bits))throw Error("invalid observation "+i);
      r.body_values.forEach(v=>{if(!Array.isArray(v)||v.length!==9||v.some(n=>typeof n!=="number"||!Number.isFinite(n)))throw Error("invalid body vector");});
      const bytes=new Uint8Array(216);const view=new DataView(bytes.buffer);r.body_values.flat().forEach((v,j)=>view.setFloat64(j*8,v,true));const hex=Array.from(bytes,v=>v.toString(16).padStart(2,"0")).join("");
      // JSON can normalize negative zero. Permit that sole mismatch, but never a different nonzero value.
      if(hex!==r.body_bits.toLowerCase()){const raw=Uint8Array.from(r.body_bits.match(/../g),s=>parseInt(s,16));const dv=new DataView(raw.buffer);r.body_values.flat().forEach((v,j)=>{if(dv.getFloat64(j*8,true)!==v)throw Error("body bits/value inconsistency");});}
      if(i>0&&(r.native_tick!==x.rows[i-1].native_tick+1||r.physics_step!==x.rows[i-1].physics_step+1))throw Error("nonconsecutive semantic steps");
    });
  }
  check(a);check(b);
  if(a.case!==b.case||a.checkpoint!==b.checkpoint||a.horizon!==b.horizon)throw Error("incompatible fixture dimensions");
  if(a.mode!=="control"&&b.mode!=="control"&&a.checkpoint_sha!==b.checkpoint_sha)throw Error("different checkpoint bytes");
  const out={classification:"observation-only; no qualification threshold",same_runtime:a.runtime===b.runtime,same_platform:a.platform===b.platform,worker_counts:[a.native_workers,b.native_workers],modes:[a.mode,b.mode],checkpoint_sha:[a.checkpoint_sha,b.checkpoint_sha],first:{body_bits:null,sleep:null,native_hash:null,native_tick:null,physics_step:null,contacts:null,displaced:null},max:{basis_component:0,position:0,linear_velocity:0,angular_velocity:0},samples:a.rows.length};
  for(let i=0;i<a.rows.length;i++){
    const x=a.rows[i],y=b.rows[i];
    for(const key of Object.keys(out.first))if(out.first[key]===null&&JSON.stringify(x[key])!==JSON.stringify(y[key]))out.first[key]=i;
    for(let j=0;j<3;j++){const u=x.body_values[j],v=y.body_values[j];for(let k=0;k<4;k++)out.max.basis_component=Math.max(out.max.basis_component,Math.abs(u[k]-v[k]));out.max.position=Math.max(out.max.position,Math.hypot(u[4]-v[4],u[5]-v[5]));out.max.linear_velocity=Math.max(out.max.linear_velocity,Math.hypot(u[6]-v[6],u[7]-v[7]));out.max.angular_velocity=Math.max(out.max.angular_velocity,Math.abs(u[8]-v[8]));}
  }
  return out;
}
function selftest(){
  const clone=x=>JSON.parse(JSON.stringify(x));
  const mkBits=vals=>{const b=new Uint8Array(216),v=new DataView(b.buffer);vals.flat().forEach((n,j)=>v.setFloat64(j*8,n,true));return Array.from(b,x=>x.toString(16).padStart(2,"0")).join("")};
  const row=i=>{const body_values=Array.from({length:3},()=>[1,0,0,1,0,i,0,1,0]);return{offset:i,native_tick:i,physics_step:i,body_values,body_bits:mkBits(body_values),sleep:[false,false,false],native_hash:"hash-"+i,contacts:0,displaced:0,pending_terrain:0}};
  const a={schema:"r02-cysd1-trace-v1",mode:"capture",case:"pit",checkpoint:60,horizon:2,ok:true,runtime:"synthetic",platform:"synthetic",native_workers:1,checkpoint_sha:"a".repeat(64),rows:[0,1,2].map(row)};
  let results=[];
  function assert(name,f){if(!f())throw Error(name);results.push(name);}
  function rejects(name,f){let failed=false;try{f()}catch(e){failed=true}assert(name,()=>failed)}
  assert("identical complete trace",()=>compare(a,clone(a)).first.body_bits===null);
  let b=clone(a);b.rows[1].body_values[0][4]=2;b.rows[1].body_bits=mkBits(b.rows[1].body_values);
  assert("numerical and first-bit divergence",()=>compare(a,b).first.body_bits===1&&compare(a,b).max.position===2);
  b=clone(a);b.rows[2].sleep[1]=true;assert("sleep divergence",()=>compare(a,b).first.sleep===2);
  b=clone(a);b.rows[1].native_hash="different";assert("native divergence independent",()=>compare(a,b).first.native_hash===1&&compare(a,b).first.body_bits===null);
  b=clone(a);b.rows.pop();rejects("missing row rejected",()=>compare(a,b));
  b=clone(a);b.rows[1].physics_step=8;rejects("clock gap rejected",()=>compare(a,b));
  b=clone(a);b.rows[1].body_values[0][0]=9;rejects("forged body bits rejected",()=>compare(a,b));
  b=clone(a);b.checkpoint_sha="b".repeat(64);rejects("unmatched checkpoint rejected",()=>compare(a,b));
  b=clone(a);b.rows[1].native_hash="";rejects("empty hash rejected",()=>compare(a,b));
  b=clone(a);b.ok=false;rejects("failed run rejected",()=>compare(a,b));
  b=clone(a);b.runtime="candidate";b.platform="other";assert("version/platform difference disclosed, not a failure",()=>!compare(a,b).same_runtime&&!compare(a,b).same_platform);
  return results;
}
if(process.argv[2]==="--self-test"){console.log(JSON.stringify({kind:"synthetic reducer controls",passed:selftest()},null,2));}
else{
 if(process.argv.length!==4)throw Error("usage: node compare.mjs trace-A.json trace-B.json");
 console.log(JSON.stringify(compare(JSON.parse(fs.readFileSync(process.argv[2],"utf8")),JSON.parse(fs.readFileSync(process.argv[3],"utf8"))),null,2));
}
