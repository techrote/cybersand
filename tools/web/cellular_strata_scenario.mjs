import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {isDeepStrictEqual} from 'node:util';
import {prepareCellular} from './cellular_feature_scenarios.mjs';
import {sourceBoundPickerReceipt,materialPickerNavigation} from './material_catalogue_identity.mjs';
import {downloadWithClick,fileChooserWithClick} from './download_click_diagnostics.mjs';
const sha256=value=>createHash('sha256').update(value).digest('hex');
const exact=value=>new RegExp('^'+value.replace(/[.*+?^${}()|[\]\\]/g,'\\$&')+'$');
const geometryBytes=readFileSync(new URL('./fixtures/strata-window-geometry-review.json',import.meta.url));
const geometryReview=JSON.parse(geometryBytes.toString('utf8'));
const scenarioSha256=sha256(readFileSync(new URL(import.meta.url)));

export async function runCellularStrataScenario(context){
  const {page,report,output,deadline,clickControl,setPaused,snapshot,capture,check,setPhase}=context;
  const limit=maximum=>({timeout:Math.min(deadline(),maximum),polling:100});
  const current=()=>page.evaluate(()=>window.cybersand);
  const wait=(fn,arg=null,maximum=60000)=>page.waitForFunction(fn,arg,limit(maximum));
  await prepareCellular(context,'cellular-strata');
  report.qualification_scope='cellular-only-current-decorative-strata-native-edit-and-authored-roundtrip'+
    (report.core_interaction?.omitted?'; basic interaction explicitly omitted':'');
  report.cellular_case.scenario_sha256=scenarioSha256;
  // web_browser_smoke.py copies this exact manifest after verifying the sealed
  // export, before launching Node. The package serves web-application-source.json.
  const application=JSON.parse(readFileSync(join(output,'served-application-source.json'),'utf8'));
  check('cellular-strata-window-geometry-source-bound',report.build_info.godot===geometryReview.engine.version&&
    geometryReview.production_inputs.every(row=>application.inputs?.[row.path.replace(/^godot\//,'')]===row.sha256),
    {review_sha256:sha256(geometryBytes),reviewed_engine:geometryReview.engine.version,
      production_inputs:geometryReview.production_inputs,
      scope:'Pinned host geometry/API premise only. Actual browser pointer delivery and native retention are required below.'});
  writeFileSync(join(output,'strata-window-geometry-review.json'),geometryBytes);
  report.cellular_case.geometry_review={file:'strata-window-geometry-review.json',sha256:sha256(geometryBytes),
    scope:geometryReview.fixture_context};

  async function control(pattern){
    const frame=(await current()).process_frames;
    await clickControl(pattern);await wait(previous=>window.cybersand.process_frames>previous,frame,30000);
  }
  async function option(item,wanted,nativeMaterial=false){
    const index=typeof wanted==='number'?wanted:item.options.indexOf(wanted);
    if(index<0)throw new Error('Required ordinary Strata option is unavailable');
    if(nativeMaterial)sourceBoundPickerReceipt(item,report.build_info);
    if(item.selected===index)return;
    const windows=(await current()).input_focus.embedded_window_count;
    await clickControl(exact(item.text));
    await wait(count=>window.cybersand.input_focus.embedded_window_count>count,windows,30000);
    const nav=nativeMaterial?materialPickerNavigation(item,index):{key:'ArrowDown',presses:index+1};
    for(let step=0;step<nav.presses;step++)await page.keyboard.press(nav.key);
    await page.keyboard.press('Enter');
    await wait(({path,index,windows})=>window.cybersand.input_focus.embedded_window_count===windows&&
      window.cybersand.controls.some(row=>row.path===path&&row.selected===index),{path:item.path,index,windows},30000);
  }
  function samePlay(a,b){return b.main_paused&&b.native.paused&&!b.native.failed&&
    ['generation','tick','simulation_revision'].every(key=>a.native[key]===b.native[key]);}
  async function closeStrata(label){
    const before=await snapshot(label+'-before-titlebar-close');
    const heading=before.controls.find(row=>row.type==='Label'&&row.text==='STRATA THEATRE');
    const box=heading?.clip_rect,viewport=before.viewport;
    check(label+'-visible-titlebar-geometry',Array.isArray(box)&&box.length===4&&box[2]>=560&&box[3]>=420&&
      box[0]>=0&&box[1]>=36&&box[0]+box[2]<=viewport[0]&&box[1]+box[3]<=viewport[1],{client_clip:box,viewport});
    await capture(label+'-visible-panel');
    const point=[box[0]+box[2]-10,box[1]-16];
    const canvas=await page.locator('canvas').boundingBox();
    await page.mouse.click(canvas.x+point[0]*canvas.width/viewport[0],canvas.y+point[1]*canvas.height/viewport[1]);
    await wait(({sequence,count})=>window.cybersand.observation_clock.sequence>sequence&&
      window.cybersand.input_focus.embedded_window_count===count-1&&
      !window.cybersand.controls.some(row=>row.type==='Label'&&row.text==='STRATA THEATRE'),
      {sequence:before.observation_clock.sequence,count:before.input_focus.embedded_window_count},30000);
    const after=await snapshot(label+'-titlebar-closed');
    check(label+'-ordinary-close-preserves-play-owner',samePlay(before,after),
      {root_pointer:point,client_clip:box,before:before.native,after:after.native});
  }
  async function openLayers(){
    await control(/^Tools & settings$/);await control(/^Strata Theatre/);await control(/^Layers$/);
    await wait(()=>window.cybersand.controls.some(row=>row.options?.includes('Rear architecture')),null,30000);
  }
  async function download(name){
    const click=await clickControl.prepare(/^Download start/);
    const event=await downloadWithClick({page,report,options:limit(30000),
      click,label:name}),path=join(output,name);await event.saveAs(path);
    const bytes=readFileSync(path),record={file:name,bytes:bytes.length,sha256:sha256(bytes),suggested_filename:event.suggestedFilename()};
    report.modern_downloads||=[];report.modern_downloads.push(record);
    check(name+'-original-strata-envelope',bytes.length>52&&bytes.length<=52+8*1024*1024+2048*2048*2&&
      bytes.subarray(0,8).toString('ascii')==='CYSSTRAT',record);
    const manifestBytes=bytes.readUInt32LE(12),payloadBytes=bytes.readUInt32LE(16);
    check(name+'-native-envelope-integrity',bytes.length===52+manifestBytes+payloadBytes&&
      sha256(bytes.subarray(52))===bytes.subarray(20,52).toString('hex'),{manifest_bytes:manifestBytes,payload_bytes:payloadBytes});
    return {path,bytes,record,manifest:JSON.parse(bytes.subarray(52,52+manifestBytes).toString('utf8'))};
  }

  setPhase?.('cellular-strata-ordinary-empty-owner');
  const previous=(await current()).native.generation;
  await control(/^New blank$/);
  await wait(generation=>window.cybersand.workbench.ready&&window.cybersand.native.generation>generation,previous,120000);
  await setPaused(true);const blank=await snapshot('cellular-strata-blank-play');
  check('cellular-strata-blank-512-owner',isDeepStrictEqual(blank.extent,[512,512])&&blank.native.tick===0&&!blank.native.failed);
  await openLayers();
  const initial=(await current()).controls.find(row=>row.text==='Layered presentation');
  if(!initial)throw new Error('The ordinary layered-presentation checkbox is unavailable');
  if(!initial.pressed)await control(/^Layered presentation$/);
  await wait(()=>window.cybersand.strata?.ready&&window.cybersand.strata.enabled&&
    window.cybersand.strata.owner.native_world_count===3,null,120000);
  const active=(await current()).controls.find(row=>row.options?.includes('Rear architecture'));
  await option(active,'Rear architecture');await wait(()=>window.cybersand.strata.active==='scripted');
  const prepared=await snapshot('cellular-strata-three-static-owners');
  check('cellular-strata-activation-borrows-unchanged-play',samePlay(blank,prepared)&&
    prepared.strata.owner.native_world_count===3&&!prepared.strata.owner.owns_play_world&&
    prepared.strata.owner.pending_native_world_count===0&&
    isDeepStrictEqual(Object.keys(prepared.strata.owner.layers).sort(),['background','effects','scripted'])&&
    Object.values(prepared.strata.owner.layers).every(layer=>layer.ready&&!layer.failed&&layer.native_tick===0),
    {before:blank.native,after:prepared.native,owner:prepared.strata.owner});
  await closeStrata('cellular-strata-rear-selection');await control(/^Paint & save$/);
  const picker=(await current()).controls.find(row=>Array.isArray(row.option_rows)&&row.options?.some(text=>/ · 131$/.test(text)));
  if(!picker)throw new Error('Source-bound native material picker is unavailable');
  const pickerReceipt=sourceBoundPickerReceipt(picker,report.build_info);
  check('cellular-strata-brush-source-bound',pickerReceipt.slots===198&&pickerReceipt.valid_ids.includes(131),pickerReceipt);
  const target=picker.options.findIndex(text=>/ · 131$/.test(text));await option(picker,target,true);
  await wait(()=>window.cybersand.workbench.brush_material===131);
  const beforePaint=await snapshot('cellular-strata-before-native-rear-paint');
  const view=beforePaint.world_view_rect,viewport=beforePaint.viewport,canvas=await page.locator('canvas').boundingBox();
  check('cellular-strata-ordinary-canvas-visible',view?.[2]>100&&view?.[3]>100,{view});
  const point=(x,y)=>[canvas.x+(view[0]+view[2]*x)*canvas.width/viewport[0],canvas.y+(view[1]+view[3]*y)*canvas.height/viewport[1]];
  const a=point(.49,.46),b=point(.53,.48);
  await page.mouse.move(...a);await page.mouse.down();
  try{await page.mouse.move(...b,{steps:8});}finally{await page.mouse.up();}
  await wait(revision=>window.cybersand.strata.owner.layers.scripted.native_revision>revision,
    beforePaint.strata.owner.layers.scripted.native_revision,60000);
  const painted=await snapshot('cellular-strata-real-native-rear-edit');
  check('cellular-strata-ordinary-brush-edits-only-rear',painted.strata.last_edit_receipt.ok===true&&
    painted.strata.last_edit_receipt.changed>0&&samePlay(beforePaint,painted)&&
    painted.strata.owner.layers.scripted.revision>beforePaint.strata.owner.layers.scripted.revision&&
    ['effects','background'].every(id=>painted.strata.owner.layers[id].native_revision===beforePaint.strata.owner.layers[id].native_revision),
    {receipt:painted.strata.last_edit_receipt,before:beforePaint.strata.owner,after:painted.strata.owner});
  await page.mouse.move(2,2);await capture('cellular-strata-native-rear-painted');
  const original=await download('cellular-strata-original.cybersand');
  check('cellular-strata-original-authoring-is-actor-free',original.manifest.format==='cybersand-strata-workbench'&&
    original.manifest.starting_setup.actors.length===0&&isDeepStrictEqual(original.manifest.scene.extent,[512,512])&&
    isDeepStrictEqual(original.manifest.scene.planes.map(row=>row.id),['play','scripted','effects','background'])&&
    original.manifest.scene.planes.find(row=>row.id==='scripted').rectangles.some(row=>row[4]===131),
    {play_source:original.manifest.play_source,plane_ids:original.manifest.scene.planes.map(row=>row.id)});

  setPhase?.('cellular-strata-static-clock-ownership');
  await openLayers();
  const selection=(await current()).controls.find(row=>row.options?.includes('Rear architecture'));
  await option(selection,selection.options.findIndex(text=>text.startsWith('Play ·')));
  await wait(()=>window.cybersand.strata.active==='play');await closeStrata('cellular-strata-play-selection');
  await control(/^Paint & save$/);await setPaused(false);
  const running=await snapshot('cellular-strata-play-running');
  await wait(tick=>window.cybersand.native.tick>tick+8,running.native.tick,60000);await setPaused(true);
  const progressed=await snapshot('cellular-strata-play-progressed');
  check('cellular-strata-play-progress-does-not-tick-decorative-owners',progressed.native.tick>running.native.tick+8&&
    progressed.native.generation===running.native.generation&&!progressed.native.failed&&
    Object.values(progressed.strata.owner.layers).every(layer=>layer.native_tick===0),
    {before:running.native,after:progressed.native,owner:progressed.strata.owner});

  setPhase?.('cellular-strata-original-authored-restoration');
  const importClick=await clickControl.prepare(/^Import start/);
  const chooser=await fileChooserWithClick({page,report,options:limit(30000),click:importClick,label:original.path});
  await chooser.setFiles(original.path);
  await wait(generation=>window.cybersand.workbench.ready&&window.cybersand.strata?.ready&&
    window.cybersand.native.generation>generation,progressed.native.generation,120000);await setPaused(true);
  const restored=await snapshot('cellular-strata-complete-original-scene-restored');
  check('cellular-strata-original-four-plane-authoring-restored',restored.strata.enabled&&
    restored.strata.active==='scripted'&&isDeepStrictEqual(restored.extent,[512,512])&&
    restored.strata.owner.native_world_count===3&&!restored.strata.owner.owns_play_world&&
    restored.strata.owner.pending_native_world_count===0&&
    Object.values(restored.strata.owner.layers).every(layer=>layer.ready&&!layer.failed&&layer.native_tick===0)&&
    isDeepStrictEqual(restored.strata.planes.map(row=>row.id),painted.strata.planes.map(row=>row.id))&&
    restored.strata.planes.every(row=>{const old=painted.strata.planes.find(before=>before.id===row.id);
      return old&&old.revision===row.revision&&old.rectangles===row.rectangles;}),
    {original_planes:painted.strata.planes,restored_planes:restored.strata.planes,native:restored.native});
  const redownload=await download('cellular-strata-restored.cybersand');
  check('cellular-strata-canonical-authored-byte-restoration',redownload.bytes.equals(original.bytes),
    {original:original.record,restored:redownload.record,scope:'Exact current authored envelope, not an evolved four-World continuation.'});
  await capture('cellular-strata-original-scene-restored');
  report.modern_features||=[];report.modern_features.push({feature:'Current cellular decorative STRATA',status:'passed',
    scope:'Three actual static native owners, unchanged borrowed Play owner, ordinary native rear-plane paint, separate Play progression, real CYSSTRAT download/chooser/reimport and exact canonical authored byte restoration. No physical actor, unmerged hierarchy or evolved four-World continuation claim.',
    original:original.record,restored:redownload.record});
}
