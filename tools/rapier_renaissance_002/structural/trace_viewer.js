"use strict";

const $ = id => document.getElementById(id);
let datasets = [], playing = false, lastFrame = null, fractionalTicks = 0;
const format = (n,d=4) => Number.isFinite(n) ? n.toFixed(d) : "—";
const escapeHTML = value => String(value).replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));

function mutations(trace) {
  return trace.mutation_records?.length ? trace.mutation_records : (trace.mutation ? [{tick:trace.fixture.settle_steps,...trace.mutation}] : []);
}

function geometryAt(dataset,tick) {
  const spec=dataset.trace.fixture;
  if(spec.variant==="unchanged_control" || tick<spec.settle_steps)return spec.before;
  if(spec.mutations?.length) {
    let result=spec.before;
    for(const edit of spec.mutations)if(edit.tick<=tick)result=edit.rectangles;
    return result;
  }
  return spec.after;
}

function sampleAt(dataset,tick) {
  const samples=dataset.trace.samples;
  let low=0,high=samples.length-1;
  while(low<high) {
    const middle=Math.ceil((low+high)/2);
    if(samples[middle].tick<=tick)low=middle;else high=middle-1;
  }
  return samples[low];
}

function transformed(pose,x,y) {
  const c=Math.cos(pose.rotation),s=Math.sin(pose.rotation);
  return [pose.x+c*x-s*y,pose.y+s*x+c*y];
}

function boundsFor(dataset) {
  const [w,h]=dataset.trace.fixture.physical_dimensions || [32,16];
  let minX=Infinity,maxX=-Infinity,minY=Infinity,maxY=128;
  for(const row of dataset.trace.samples)for(const [x,y] of [[0,0],[w,0],[w,h],[0,h]]) {
    const p=transformed(row,x,y);minX=Math.min(minX,p[0]);maxX=Math.max(maxX,p[0]);minY=Math.min(minY,p[1]);maxY=Math.max(maxY,p[1]);
  }
  if(dataset.trace.pin_fixture) {
    const [x,y]=dataset.trace.pin_fixture.fixed_world_anchor;
    minX=Math.min(minX,x);maxX=Math.max(maxX,x);minY=Math.min(minY,y);maxY=Math.max(maxY,y);
  }
  return [minX-12,minY-12,maxX+12,maxY+12];
}

function panelFor(dataset,index) {
  const element=document.createElement("section");element.className="panel";
  element.innerHTML=`<div class="panelhead"><h2></h2><div class="phase"></div></div><canvas role="img" aria-label="Recorded subject geometry and floor"></canvas><div class="metrics"></div>`;
  $("panels").append(element);dataset.panel=element;dataset.letter=String.fromCharCode(65+index);
}

function draw(dataset,tick) {
  const row=sampleAt(dataset,tick),canvas=dataset.panel.querySelector("canvas"),ctx=canvas.getContext("2d");
  const logicalWidth=canvas.clientWidth,logicalHeight=canvas.clientHeight,dpr=window.devicePixelRatio||1;
  if(canvas.width!==Math.round(logicalWidth*dpr)||canvas.height!==Math.round(logicalHeight*dpr)) {
    canvas.width=Math.round(logicalWidth*dpr);canvas.height=Math.round(logicalHeight*dpr);
  }
  ctx.setTransform(dpr,0,0,dpr,0,0);ctx.clearRect(0,0,logicalWidth,logicalHeight);
  const [left,top,right,bottom]=dataset.bounds;
  const scale=Math.min((logicalWidth-36)/(right-left),(logicalHeight-36)/(bottom-top));
  const offsetX=(logicalWidth-(right-left)*scale)/2-left*scale,offsetY=(logicalHeight-(bottom-top)*scale)/2-top*scale;
  const screen=p=>[offsetX+p[0]*scale,offsetY+p[1]*scale];
  const floorY=offsetY+128*scale;
  ctx.fillStyle="#526879";ctx.fillRect(0,floorY,logicalWidth,Math.max(4,logicalHeight-floorY));
  ctx.strokeStyle="#dce5eb";ctx.lineWidth=1;
  for(let y=Math.ceil(top/8)*8;y<Math.min(bottom,128);y+=8) {
    const sy=offsetY+y*scale;ctx.beginPath();ctx.moveTo(0,sy);ctx.lineTo(logicalWidth,sy);ctx.stroke();
  }
  function paint(pose,rectangles,ghost=false) {
    for(const [x,y,w,h] of rectangles) {
      const corners=[[x,y],[x+w,y],[x+w,y+h],[x,y+h]].map(p=>screen(transformed(pose,...p)));
      ctx.beginPath();ctx.moveTo(...corners[0]);for(const point of corners.slice(1))ctx.lineTo(...point);ctx.closePath();
      if(!ghost){ctx.fillStyle="#237f9c";ctx.fill();}
      if(ghost||$("edges").checked) {ctx.strokeStyle=ghost?"#af6b9e":"#12546c";ctx.lineWidth=ghost?1:.5;ctx.stroke();}
    }
  }
  const latest=mutations(dataset.trace).filter(m=>m.tick<=row.tick).at(-1);
  if($("ghost").checked&&latest?.before)paint(latest.before,geometryAt(dataset,latest.tick-1),true);
  paint(row,geometryAt(dataset,row.tick));
  const com=screen([row.world_com_x,row.world_com_y]);ctx.fillStyle="#fff";ctx.beginPath();ctx.arc(...com,3,0,Math.PI*2);ctx.fill();
  if(dataset.trace.pin_fixture) {
    const pin=dataset.trace.pin_fixture,anchor=screen(pin.fixed_world_anchor),actual=screen(transformed(row,...pin.local_anchor));
    ctx.strokeStyle="#b45238";ctx.lineWidth=2;ctx.beginPath();ctx.moveTo(anchor[0]-6,anchor[1]);ctx.lineTo(anchor[0]+6,anchor[1]);ctx.moveTo(anchor[0],anchor[1]-6);ctx.lineTo(anchor[0],anchor[1]+6);ctx.moveTo(...anchor);ctx.lineTo(...actual);ctx.stroke();
  }
  const spec=dataset.trace.fixture;
  dataset.panel.querySelector("h2").textContent=`Trace ${dataset.letter}${$("blind").checked?"":" · "+spec.variant}`;
  dataset.panel.querySelector(".phase").textContent=`${row.phase.replaceAll("_"," ")} · ${geometryAt(dataset,row.tick).length} rectangles${latest?" · latest publication at tick "+latest.tick:""}`;
  const values=[["COM y",format(row.world_com_y)],["Angle, rad",format(row.rotation,6)],["Penetration, cells",format(row.floor_penetration,6)],
    ["Speed, cells/s",format(Math.hypot(row.vx,row.vy))],["Kinetic energy",format(row.kinetic_energy,3)],
    [dataset.trace.pin_fixture?"Anchor error, cells":"Reported contacts",dataset.trace.pin_fixture?format(row.world_anchor_error,6):String(row.reported_contacts)]];
  dataset.panel.querySelector(".metrics").innerHTML=values.map(([name,value])=>`<div class="metric">${escapeHTML(name)}<strong>${escapeHTML(value)}</strong></div>`).join("");
}

function render() {
  if(!datasets.length)return;
  const tick=Number($("scrub").value),dt=datasets[0].trace.fixture.dt || 1/60;
  $("tick").textContent=`Tick ${tick} · ${format((tick+1)*dt,3)} simulated s`;
  for(const dataset of datasets)draw(dataset,tick);
}

async function loadFile(file) {
  const raw=new Uint8Array(await file.arrayBuffer());
  let content=raw;
  if(raw[0]===0x1f&&raw[1]===0x8b) {
    if(typeof DecompressionStream==="undefined")throw new Error("This browser cannot open gzip directly. Select an uncompressed JSON trace.");
    content=new Uint8Array(await new Response(new Blob([raw]).stream().pipeThrough(new DecompressionStream("gzip"))).arrayBuffer());
  }
  const data=JSON.parse(new TextDecoder().decode(content)),trace=data.trace || data;
  if(!trace.fixture || !Array.isArray(trace.samples) || !trace.samples.length)throw new Error(`${file.name}: choose an individual structural trace from the *-traces folder.`);
  if(!trace.schema?.startsWith("cybersand.rr002.structural.physics."))throw new Error(`${file.name}: this viewer expects a structural body-motion trace.`);
  const hash=crypto.subtle?Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",raw))).map(x=>x.toString(16).padStart(2,"0")).join(""):null;
  return {name:file.name,sha256:hash,trace,bounds:null};
}

$("files").addEventListener("change",async event=>{
  playing=false;$("play").textContent="Play";
  try {
    const files=Array.from(event.target.files);
    if(files.length<1||files.length>2)throw new Error("Choose one or two individual traces.");
    const loaded=await Promise.all(files.map(loadFile));
    const min=Math.max(...loaded.map(d=>d.trace.samples[0].tick)),max=Math.min(...loaded.map(d=>d.trace.samples.at(-1).tick));
    if(min>max)throw new Error("The selected traces have no common recorded tick interval.");
    const individualBounds=loaded.map(boundsFor);
    const sharedBounds=[Math.min(...individualBounds.map(b=>b[0])),Math.min(...individualBounds.map(b=>b[1])),
      Math.max(...individualBounds.map(b=>b[2])),Math.max(...individualBounds.map(b=>b[3]))];
    datasets=loaded;$("panels").replaceChildren();
    for(const [i,dataset] of datasets.entries()){dataset.bounds=sharedBounds;panelFor(dataset,i);}
    $("scrub").min=String(min);$("scrub").max=String(max);$("scrub").value=String(min);
    for(const id of ["play","back","next","scrub","export"])$(id).disabled=false;
    $("empty").hidden=true;
    const keys=datasets.map(d=>JSON.stringify([d.trace.fixture.family,d.trace.fixture.motion,d.trace.fixture.original_oracle?.union_sha256,
      d.trace.fixture.original_oracle?.mass,d.trace.fixture.settle_steps,d.trace.fixture.neighbor_bodies||0,d.trace.fixture.mutations?.length||0]));
    $("status").className="note";
    $("status").textContent=keys.length===2&&keys[0]!==keys[1]?"The selected fixtures differ. Their observed behavior is not a controlled variant comparison.":
      "Recorded samples loaded. Compare the observed motion before assigning an interpretation; independent process repetitions remain separate evidence.";
    $("identity").innerHTML=datasets.map(d=>`<p><strong>Trace ${d.letter}</strong><br>File: ${escapeHTML(d.name)}<br>SHA-256: <code>${escapeHTML(d.sha256||"unavailable")}</code><br>Fixture: <code>${escapeHTML(d.trace.fixture.id)}</code><br>Apparatus: <code>${escapeHTML(d.trace.fixture.apparatus_manifest_sha256||"not recorded")}</code><br>Rapier: <code>${escapeHTML(d.trace.fixture.runtime_identity?.rapier_sha256||"see parent experiment JSON")}</code></p>`).join("");
    render();
  } catch(error) {$("status").className="note error";$("status").textContent=error.message;}
});

$("play").addEventListener("click",()=>{playing=!playing;lastFrame=null;fractionalTicks=0;$("play").textContent=playing?"Pause":"Play";});
$("back").addEventListener("click",()=>{$("scrub").value=String(Math.max(Number($("scrub").min),Number($("scrub").value)-1));render();});
$("next").addEventListener("click",()=>{$("scrub").value=String(Math.min(Number($("scrub").max),Number($("scrub").value)+1));render();});
for(const id of ["scrub","blind","edges","ghost"])$(id).addEventListener("input",render);
window.addEventListener("resize",render);
function animate(now) {
  if(playing&&datasets.length) {
    if(lastFrame!==null)fractionalTicks+=Math.min((now-lastFrame)/1000,.25)*Number($("speed").value)/(datasets[0].trace.fixture.dt||1/60);
    const ticks=Math.floor(fractionalTicks);fractionalTicks-=ticks;
    if(ticks){const next=Math.min(Number($("scrub").max),Number($("scrub").value)+ticks);$("scrub").value=String(next);render();if(next>=Number($("scrub").max)){playing=false;$("play").textContent="Play";}}
  }
  lastFrame=now;requestAnimationFrame(animate);
}
requestAnimationFrame(animate);
$("export").addEventListener("click",()=>{
  const record={schema:"cybersand.rr002.structural.owner-observation.v1",classification:"owner qualitative observation of retained research replay",
    created_utc:new Date().toISOString(),variant_labels_hidden:$("blind").checked,selected_tick:Number($("scrub").value),
    traces:datasets.map(d=>({letter:d.letter,file:d.name,sha256:d.sha256,fixture:d.trace.fixture,engine_version:d.trace.engine_version})),
    ratings:Object.fromEntries(Array.from(document.querySelectorAll("[data-rating]")).map(e=>[e.dataset.rating,e.value])),notes:$("notes").value,
    limitations:["Replay does not run physics or reproduce whole-application latency.","This is owner observation, not a production qualification or numerical acceptance threshold."]};
  const url=URL.createObjectURL(new Blob([JSON.stringify(record,null,2)+"\n"],{type:"application/json"}));
  const link=document.createElement("a");link.href=url;link.download="rr002-structural-owner-observation.json";link.click();setTimeout(()=>URL.revokeObjectURL(url),1000);
});
