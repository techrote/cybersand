import {returnToLauncher} from './workbench_navigation.mjs';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {PNG} from 'pngjs';
import {sourceBoundPickerReceipt,materialPickerNavigation} from './material_catalogue_identity.mjs';
import {downloadWithClick,fileChooserWithClick} from './download_click_diagnostics.mjs';

// Capture the scenario module when loaded, before an independent lane can
// edit the working tree while a long browser run is already in flight.
const scenarioSourceSha256=createHash('sha256').update(readFileSync(new URL(import.meta.url))).digest('hex');

// A global route budget is independent from any one application phase. Retain
// the time left when each phase actually began, so budget exhaustion during a
// final preview cannot be reported as a full-duration preview timeout.
function timedFeaturePhases(report,key,deadline,setPhase) {
  const began=performance.now();let current=null;
  report[key]=[];
  const finish=()=>{
    if(!current)return;
    current.elapsed_ms=performance.now()-began-current.started_ms;
    current.status='completed';current=null;
  };
  return {finish,mark:name=>{
    finish();
    current={phase:name,started_ms:performance.now()-began,
      remaining_route_budget_ms:deadline(),status:'started'};
    report[key].push(current);setPhase?.(name);
  }};
}

// UI visibility is sampled by the read-only observer. A popup opened by the
// previous real click may not have appeared in that snapshot yet. Wait for the
// requested control and one observed frame after its click, without adding a
// hidden application command or a fixed timing assumption.
function acknowledgedControlClick(page,deadline,click) {
  const acknowledge=async action=>{
    const control=await action();
    const frame=await page.evaluate(()=>window.cybersand.process_frames);
    await page.waitForFunction(before=>window.cybersand.process_frames>before,frame,
      {timeout:Math.min(deadline(),30000)});
    return control;
  };
  const acknowledged=async pattern=>{
    await page.waitForFunction(({source,flags})=>window.cybersand.controls?.some(
      item=>!item.disabled&&new RegExp(source,flags).test(item.text)),
      {source:pattern.source,flags:pattern.flags},{timeout:Math.min(deadline(),30000)});
    return acknowledge(()=>click(pattern));
  };
  acknowledged.prepare=async pattern=>{
    const prepared=await click.prepare(pattern);
    return ()=>acknowledge(prepared);
  };
  return acknowledged;
}

async function observedOption(page,deadline,predicate) {
  const end=Date.now()+Math.min(deadline(),30000);
  while(Date.now()<end) {
    const state=await page.evaluate(()=>window.cybersand);
    const item=state.controls?.find(value=>value.options&&!value.disabled&&predicate(value));
    if(item)return {state,item};
    await page.waitForFunction(frame=>window.cybersand.process_frames>frame,state.process_frames,
      {timeout:Math.max(1,Math.min(deadline(),end-Date.now()))});
  }
  throw new Error('Required enabled option control did not appear in the observed UI');
}

function largestPoseDisplacement(before,after,identity) {
  let maximum=0;
  for(const previous of before||[]) {
    const next=after?.find(row=>String(row[identity])===String(previous[identity]));
    if(next&&previous.position?.length===2&&next.position?.length===2)
      maximum=Math.max(maximum,Math.hypot(next.position[0]-previous.position[0],
        next.position[1]-previous.position[1]));
  }
  return maximum;
}

/** Ordinary Godot UI scenarios. All page evaluation is read-only telemetry.
 * The host harness owns browser/process custody, source seals and console gates.
 */
export async function runModernFeatureScenarios({page,report,output,deadline,
  clickControl:hostClickControl,setPaused,waitState,snapshot,capture,check,setPhase,materialOnly=false,generatorOnly=false}) {
  const clickControl=acknowledgedControlClick(page,deadline,hostClickControl);
  const limit = maximum => ({timeout:Math.min(deadline(),maximum)});
  const current = () => page.evaluate(()=>window.cybersand);
  const phases=timedFeaturePhases(report,'modern_phase_timings',deadline,setPhase);
  const phase=phases.mark;
  report.modern_features ||= [];
  report.modern_scenario={schema:'cybersand-modern-feature-ui-v1',
    feature_scope:generatorOnly?'cellular-native-generator-only':materialOnly?'material-audition-only':'generator-strata-material-audition',
    sha256:scenarioSourceSha256,
    input_scope:'Ordinary mouse, keyboard, browser file chooser and download; page evaluation reads telemetry only'};

  async function clickItem(item, activate=true) {
    let state=await current(),canvas=await page.locator('canvas').boundingBox();
    const sameControl=value=>value.path===item.path&&
      (item.type==='Item'?value.text===item.text:(item.index===undefined||value.index===item.index));
    let target=state.controls.find(sameControl)||item;
    const bounds=()=>target.clip_rect||[0,0,state.viewport[0],state.viewport[1]-24];
    const outside=()=>target.rect[1]<bounds()[1]-.5||target.rect[1]+target.rect[3]>bounds()[1]+bounds()[3]+.5;
    for(let attempt=0;attempt<12&&outside();attempt++){
      const scroll=target.scroll_rect||bounds(),viewport=state.viewport;
      await page.mouse.move(canvas.x+(scroll[0]+scroll[2]*.85)*canvas.width/viewport[0],
        canvas.y+(scroll[1]+scroll[3]*.55)*canvas.height/viewport[1]);
      const amount=Math.min(400,Math.max(24,bounds()[3]*.7));
      await page.mouse.wheel(0,target.rect[1]<bounds()[1]?-amount:amount);
      await page.waitForFunction(frame=>window.cybersand.process_frames>frame,state.process_frames,limit(30000));
      state=await current();canvas=await page.locator('canvas').boundingBox();
      target=state.controls.find(sameControl);
      if(!target)throw new Error('Control disappeared during ordinary scrolling: '+item.path);
    }
    const [x,y,w,h]=target.rect,viewport=state.viewport,[cx,cy,cw,ch]=bounds();
    const left=Math.max(x,cx),right=Math.min(x+w,cx+cw),top=Math.max(y,cy),bottom=Math.min(y+h,cy+ch);
    if(!canvas||!viewport||right<=left||bottom<=top||outside())
      throw new Error('Control has no visible input rectangle: '+target.path);
    if(!activate)return target;
    await page.mouse.click(canvas.x+(left+right)/2*canvas.width/viewport[0],
      canvas.y+(top+bottom)/2*canvas.height/viewport[1]);
    const clickedFrame=await page.evaluate(()=>window.cybersand.process_frames);
    await page.waitForFunction(before=>window.cybersand.process_frames>before,clickedFrame,limit(30000));
  }

  async function selectOption(predicate,choice,materialIdentity=false) {
    const {item}=await observedOption(page,deadline,predicate);
    if(materialIdentity) check('modern-material-picker-source-identity',true,
      sourceBoundPickerReceipt(item,report.build_info));
    const index=typeof choice==='number'?choice:item.options.findIndex(choice);
    if(index<0||index>=item.options.length)throw new Error('Required option is unavailable: '+String(choice));
    const nav=materialIdentity?materialPickerNavigation(item,index):{key:'ArrowDown',presses:index+1,id:null};
    if(item.selected===index){
      if(materialIdentity)check('modern-material-selected-native-id',item.selected_id===nav.id&&
        (await current()).workbench.brush_material===nav.id);
      return item;
    }
    await clickItem(item);
    // A mouse-opened Godot PopupMenu starts with no focused row. Home is
    // not a supported menu action; the first Down focuses index zero.
    for(let i=0;i<nav.presses;i++)await page.keyboard.press(nav.key);
    await page.keyboard.press('Enter');
    await page.waitForFunction(({path,index})=>window.cybersand.controls.some(
      value=>value.path===path&&value.selected===index),{path:item.path,index},limit(30000));
    if(materialIdentity){
      await page.waitForFunction(({path,index,id})=>window.cybersand.controls.some(
        row=>row.path===path&&row.selected===index&&row.selected_id===id)&&
        window.cybersand.workbench.brush_material===id,{path:item.path,index,id:nav.id},limit(30000));
      check('modern-material-selected-native-id',true,{index,id:nav.id});
    }
    return item;
  }

  async function typeField(item,text) {
    await clickItem(item);
    await page.keyboard.press('Control+A');
    // Godot's canvas input consumes ordinary key events. Chromium's direct
    // text insertion does not supply that same keydown/keypress sequence.
    await page.keyboard.type(String(text));
    await page.keyboard.press('Enter');
    await page.keyboard.press('Tab');
    // Filtering is synchronous in Godot, but the read-only observer is sampled.
    // Wait for this actual field acknowledgement before picking an ItemList row
    // whose index/rectangle may have changed during the same user input.
    await page.waitForFunction(({path,text,kind})=>window.cybersand.controls.some(
      value=>value.path===path&&(kind==='SpinBox'?value.value===Number(text):value.text===String(text))),
      {path:item.path,text,kind:item.type},limit(30000));
  }

  async function downloadFrom(pattern,filename) {
    if(!output)throw new Error('Evidence output directory is required for portable downloads');
    const click=await clickControl.prepare(pattern);
    const download=await downloadWithClick({page,report,options:limit(30000),
      click,label:filename}),path=join(output,filename);
    await download.saveAs(path);
    const bytes=readFileSync(path);
    const artifact={file:filename,suggested_filename:download.suggestedFilename(),
      bytes:bytes.length,sha256:createHash('sha256').update(bytes).digest('hex')};
    report.modern_downloads ||= [];
    report.modern_downloads.push(artifact);
    check('portable-modern-download-'+filename,bytes.length>64&&bytes.length<=64*1024*1024,artifact);
    return {path,bytes,artifact};
  }

  async function importFrom(pattern,path) {
    const click=await clickControl.prepare(pattern);
    const chooser=await fileChooserWithClick({page,report,options:limit(30000),click,label:path});
    await chooser.setFiles(path);
  }

  async function canvasStroke() {
    const state=await current(),canvas=await page.locator('canvas').boundingBox();
    const [vx,vy,vw,vh]=state.world_view_rect,viewport=state.viewport;
    check('modern-native-canvas-addressable',vw>100&&vh>100,{rect:state.world_view_rect});
    const point=(x,y)=>({x:canvas.x+(vx+vw*x)*canvas.width/viewport[0],
      y:canvas.y+(vy+vh*y)*canvas.height/viewport[1]});
    const a=point(.49,.46),b=point(.53,.48);
    await page.mouse.move(a.x,a.y);await page.mouse.down();
    await page.mouse.move(b.x,b.y,{steps:8});await page.mouse.up();
  }

  await setPaused(true);
  if(!materialOnly) {
    // Native generation is accepted only after its real preview, source fence,
    // installation acknowledgement and subsequent simulation progression.
    phase('modern-native-generation');
    await setPaused(true);
    await clickControl(/^New from generator/);
    await waitState(()=>window.cybersand.controls.some(item=>item.text==='Generate preview'&&!item.disabled));
    await selectOption(item=>item.options.includes('512 × 512'),text=>text==='512 × 512');
    await selectOption(item=>item.options.includes('gen007-deepworks'),text=>text==='gen007-deepworks');
    await snapshot('modern-generator-form');
    const previewStarted=performance.now();
    await clickControl(/^Generate preview$/);
    // Native authoring is substantially slower than a UI transition on the
    // software-rendered threaded runner: the retained ddc922c run completed
    // its verified 512 preview in 93.88 seconds, after the generic 90-second
    // UI timeout. Give this operation an explicit bounded budget and still
    // fail immediately on a visible refusal. Installation and native source
    // identity/progression checks below are unchanged.
    await page.waitForFunction(()=>window.cybersand.controls.some(item=>
      (item.text==='Install into workbench'&&!item.disabled)||
      (item.type==='Label'&&item.text.startsWith('Refused · '))),null,limit(180000));
    const previewState=await current();
    const previewRefusal=previewState.controls.find(item=>item.type==='Label'&&item.text.startsWith('Refused · '));
    if(previewRefusal)throw new Error('Native generator refused the requested preview: '+previewRefusal.text);
    report.modern_generator_preview={elapsed_ms:performance.now()-previewStarted,budget_ms:180000,
      status:previewState.controls.find(item=>item.type==='Label'&&item.text.startsWith('Verified native proposal'))?.text,
      scope:'Ordinary Generate preview click to observed verified native proposal; correctness budget, not responsiveness acceptance'};
    await snapshot('modern-generator-verified-preview');await capture('07-modern-generator-preview');
    const generationBefore=(await current()).native.generation;
    await clickControl(/^Install into workbench$/);
    await page.waitForFunction(generation=>window.cybersand.workbench.ready&&
      window.cybersand.native.generation>generation,generationBefore,limit(120000));
    await setPaused(true);
    const generated=await snapshot('modern-generated-native-world');
    check('modern-generated-world-source-qualified',generated.extent[0]===512&&generated.extent[1]===512&&
      generated.generated_map?.sha256?.length===64&&!!generated.generated_map.generator_fingerprint,
      {extent:generated.extent,provenance:generated.generated_map});
    await capture('08-modern-generated-world');
    await setPaused(false);
    const generatedTick=(await current()).native.tick;
    await page.waitForFunction(tick=>window.cybersand.native.tick>tick+8,generatedTick,limit(60000));
    await setPaused(true);
    const generatedRun=await snapshot('modern-generated-native-progression');
    check('modern-generated-world-simulates',generatedRun.native.tick>generatedTick+8&&!generatedRun.native.failed);
    report.modern_features.push({feature:'GEN-007 Deepworks',status:'passed',source:generated.generated_map,
      scope:'Native preview, source-qualified 512 installation and actual simulation; no broader Gentek parity claim'});
    if(generatorOnly){phases.finish();return;}

    // Keep a portable four-plane authored start, edit only the rear native plane,
    // advance the actual Play owner, then reopen the exact downloaded scene.
    phase('modern-strata-authoring');
    await clickControl(/^Strata Theatre/);
    await waitState(()=>window.cybersand.controls.some(item=>item.text==='Scenes'&&item.type==='Tab'));
    await clickControl(/^Scenes$/);
    await waitState(()=>window.cybersand.controls.some(item=>/^Load selected example/.test(item.text)&&!item.disabled));
    await selectOption(item=>item.options.some(text=>text.startsWith('Industrial assembly hall')),
      text=>text.startsWith('Industrial assembly hall'));
    const beforeStrata=(await current()).native.generation;
    await clickControl(/^Load selected example/);
    await page.waitForFunction(generation=>window.cybersand.workbench.ready&&
      window.cybersand.native.generation>generation&&window.cybersand.strata?.ready,beforeStrata,limit(120000));
    await clickControl(/^Fit loaded scene$/);
    await clickControl(/^Close Strata Theatre$/);
    await setPaused(true);
    const strataStart=await snapshot('modern-strata-native-scene');
    check('modern-strata-three-independent-native-decorative-owners',strataStart.strata.enabled&&
      strataStart.strata.owner.native_world_count===3&&!strataStart.strata.owner.owns_play_world&&
      strataStart.extent[0]===1024&&strataStart.extent[1]===768,{strata:strataStart.strata,extent:strataStart.extent});
    await capture('10-modern-strata-scene');
    const originalScene=await downloadFrom(/^Download start/,'modern-strata-start.cybersand');
    await clickControl(/^Strata Theatre/);
    await clickControl(/^Layers$/);
    await selectOption(item=>item.options.includes('Rear architecture'),text=>text==='Rear architecture');
    await clickControl(/^Close Strata Theatre$/);
    await waitState(()=>window.cybersand.strata?.active==='scripted');
    await selectOption(item=>item.options.some(text=>/ · 131$/.test(text)),text=>/ · 131$/.test(text),true);
    const beforeRear=await snapshot('modern-strata-before-rear-brush');
    await canvasStroke();
    await page.waitForFunction(revision=>window.cybersand.strata?.owner.layers.scripted.native_revision>revision,
      beforeRear.strata.owner.layers.scripted.native_revision,limit(60000));
    const rear=await snapshot('modern-strata-rear-native-edit');
    check('modern-strata-pointer-edits-native-rear-plane',rear.strata.last_edit_receipt.ok===true&&
      rear.strata.last_edit_receipt.changed>0&&
      rear.strata.owner.layers.scripted.revision>beforeRear.strata.owner.layers.scripted.revision,
      {receipt:rear.strata.last_edit_receipt,owner:rear.strata.owner});
    check('modern-strata-rear-edit-preserves-play-and-other-planes',
      rear.native.generation===beforeRear.native.generation&&
      rear.native.simulation_revision===beforeRear.native.simulation_revision&&
      ['effects','background'].every(id=>rear.strata.owner.layers[id].native_revision===
        beforeRear.strata.owner.layers[id].native_revision));
    await capture('11-modern-strata-rear-painted');
    await clickControl(/^Strata Theatre/);
    await clickControl(/^Layers$/);
    await selectOption(item=>item.options.includes('Rear architecture'),text=>text.startsWith('Play ·'));
    await clickControl(/^Close Strata Theatre$/);
    await selectOption(item=>item.options[0]==='Observer / no human pilot',1);
    await waitState(()=>window.cybersand.workbench.ready);
    await setPaused(false);
    const actorBefore=await snapshot('modern-strata-pilot-before-input');
    const beforeBody=actorBefore.actors?.workbench_bodies?.find(body=>body.instance_id===1);
    check('modern-strata-actual-physical-body-published',beforeBody?.model==='midge',
      {body:beforeBody,consumed_sample:actorBefore.actors?.workbench_completed_sample});
    // The admitted Midge keyboard contract is W/Space propulsion and A/D yaw.
    // Exercise real upward thrust; never reinterpret yaw as lateral force.
    await page.keyboard.down('w');
    try {
      await page.waitForFunction(tick=>window.cybersand.native.tick>tick+32,actorBefore.native.tick,limit(60000));
    } finally { await page.keyboard.up('w'); }
    await setPaused(true);
    await page.waitForFunction(({sample,step})=>
      window.cybersand.actors.workbench_completed_sample>sample&&
      window.cybersand.actors.workbench_presentation?.valid&&
      window.cybersand.actors.workbench_presentation.rapier_step>step,
      {sample:actorBefore.actors.workbench_completed_sample,step:actorBefore.actors.physical_tick},limit(30000));
    const moved=await snapshot('modern-strata-pilot-after-input');
    const afterBody=moved.actors.workbench_bodies.find(body=>body.instance_id===beforeBody.instance_id);
    const deltaX=afterBody?afterBody.position[0]-beforeBody.position[0]:0;
    const deltaY=afterBody?afterBody.position[1]-beforeBody.position[1]:0;
    const displacement=Math.hypot(deltaX,deltaY);
    check('modern-strata-piloted-rapier-body-progresses',!!afterBody&&deltaY<-.25&&
      moved.native.tick>actorBefore.native.tick+32&&moved.native.generation===actorBefore.native.generation&&
      moved.actors.workbench_display.session===actorBefore.actors.workbench_display.session&&
      moved.actors.workbench_display.epoch===actorBefore.actors.workbench_display.epoch,
      {instance_id:beforeBody.instance_id,delta_x:deltaX,delta_y:deltaY,displacement,
        ticks:moved.native.tick-actorBefore.native.tick,input:'W: existing Midge body-axis thrust'});
    const consumedDisplacement=largestPoseDisplacement(actorBefore.actors.workbench_display.instances,
      moved.actors.workbench_display.instances,'native_instance_id');
    const presentedDisplacement=largestPoseDisplacement(actorBefore.actors.workbench_presentation.poses,
      moved.actors.workbench_presentation.poses,'slot');
    check('modern-strata-native-consumed-and-presented-body-progresses',consumedDisplacement>.25&&
      presentedDisplacement>.25&&moved.actors.workbench_presentation.world_generation===moved.native.generation&&
      moved.actors.workbench_presentation.poses.some(pose=>pose.selected_step>actorBefore.actors.physical_tick),
      {consumed_displacement:consumedDisplacement,presented_displacement:presentedDisplacement,
        consumed_before:actorBefore.actors.workbench_completed_sample,consumed_after:moved.actors.workbench_completed_sample,
        presentation:moved.actors.workbench_presentation});
    check('modern-strata-decorative-planes-remain-static',Object.values(moved.strata.owner.layers).every(layer=>layer.native_tick===0));
    await capture('12-modern-strata-physical-progression');
    await importFrom(/^Import start/,originalScene.path);
    await page.waitForFunction(generation=>window.cybersand.workbench.ready&&window.cybersand.strata?.ready&&
      window.cybersand.native.generation>generation,moved.native.generation,limit(120000));
    await setPaused(true);
    const restored=await snapshot('modern-strata-original-authored-scene-restored');
    check('modern-strata-original-four-plane-scene-restored',restored.extent.join(',')===strataStart.extent.join(',')&&
      restored.strata.planes.every(plane=>{const original=strataStart.strata.planes.find(row=>row.id===plane.id);
        return original&&plane.revision===original.revision&&plane.rectangles===original.rectangles;}),
      {before:strataStart.strata.planes,restored:restored.strata.planes});
    await capture('13-modern-strata-restored');
    report.modern_features.push({feature:'Strata Theatre and physical actor',status:'passed',
      scope:'Complete four-plane native scene, actual rear-plane brush, unchanged Play authority during decorative edit, static rear ticks, real keyboard-driven Rapier progression, original authored scene download/import'});

  }

  // Change one actually admitted property, inspect the native effective value,
  // and exercise the original same-runtime profile import/export contract.
  phase('modern-material-audition');
  await clickControl(/^Materials Lab/);
  await waitState(()=>window.cybersand.controls.some(item=>item.type==='Tab'&&item.text==='Current scene'));
  await clickControl(/^Current scene$/);
  await waitState(()=>window.cybersand.material_audition?.available&&!window.cybersand.material_audition.pending);
  const search=(await current()).controls.find(item=>item.type==='LineEdit'&&
    item.placeholder==='Find a material by name or number…');
  check('modern-material-catalogue-search-visible',!!search);
  await typeField(search,'Sand');
  await snapshot('modern-material-search-applied');
  await waitState(()=>window.cybersand.controls.some(item=>item.type==='Item'&&/^002\s+Sand$/i.test(item.text)));
  await clickItem((await current()).controls.find(item=>item.type==='Item'&&/^002\s+Sand$/i.test(item.text)));
  await waitState(()=>window.cybersand.material_audition?.selected_material===2);
  const auditionBefore=await snapshot('modern-audition-native-before');
  const audition=auditionBefore.material_audition;
  const capability=audition.capabilities.find(row=>row.change_class==='live'&&row.kind==='material');
  check('modern-audition-live-native-capability',!!capability,{material:audition.selected_material,capabilities:audition.capabilities});
  const key=`material:${capability.material_id}:${capability.property}`;
  const desired=capability.effective<capability.maximum?capability.effective+1:capability.effective-1;
  const fieldPath=audition.fields[key]?.path;
  const field=auditionBefore.controls.find(item=>item.path===fieldPath&&item.type==='SpinBox');
  check('modern-audition-visible-field-bound-to-capability',!!field,{key,fieldPath,desired});
  await typeField(field,desired);
  // Focus traversal after editing can scroll this embedded window on a later
  // frame. A value acknowledgement does not also acknowledge button geometry.
  // Require two further distinct observer samples with the same visible target,
  // then issue one ordinary pointer click. Native receipt checks below remain
  // authoritative; this neither retries Apply nor mutates application state.
  async function clickSettledAuditionApply() {
    const draftButton=(await current()).controls.find(item=>!item.disabled&&item.text==='Apply draft');
    if(!draftButton)throw new Error('Enabled Apply draft control is unavailable');
    // Import may leave this control outside its scroll viewport. Reveal it with
    // ordinary wheel input before observing stable geometry and activating once.
    await clickItem(draftButton,false);
    const applyBoundaryStarted=await current();
    let applyBoundaryState=applyBoundaryStarted;
    const applyGeometry=state=>{
      const target=state.controls.find(item=>!item.disabled&&item.text==='Apply draft');
      if(!target)return null;
      const [x,y,w,h]=target.rect,[cx,cy,cw,ch]=target.clip_rect||[0,0,...state.viewport];
      if(w<=0||h<=0||x<cx-.5||y<cy-.5||x+w>cx+cw+.5||y+h>cy+ch+.5)return null;
      return JSON.stringify([target.path,target.rect,target.clip_rect,target.scroll_rect]);
    };
    let previousApplyGeometry=applyGeometry(applyBoundaryState),stableApplySamples=0;
    const applyBoundaryDeadline=Date.now()+Math.min(deadline(),30000);
    while(stableApplySamples<2&&Date.now()<applyBoundaryDeadline){
      await page.waitForFunction(frame=>window.cybersand.process_frames>frame,
        applyBoundaryState.process_frames,
        {timeout:Math.max(1,Math.min(deadline(),applyBoundaryDeadline-Date.now()))});
      applyBoundaryState=await current();
      const geometry=applyGeometry(applyBoundaryState);
      stableApplySamples=geometry!==null&&geometry===previousApplyGeometry?stableApplySamples+1:0;
      previousApplyGeometry=geometry;
    }
    if(stableApplySamples<2)throw new Error('Apply draft geometry did not settle after field acknowledgement');
    report.modern_audition_apply_boundary={stable_samples:stableApplySamples,
      first_frame:applyBoundaryStarted.process_frames,last_frame:applyBoundaryState.process_frames,
      target:applyBoundaryState.controls.find(item=>item.text==='Apply draft')};
    await snapshot('modern-audition-draft-ready');
    await clickControl(/^Apply draft$/);
  }
  await clickSettledAuditionApply();
  await page.waitForFunction(({revision,key,value})=>{
    const a=window.cybersand.material_audition;
    return a?.available&&!a.pending&&a.revision>revision&&a.capabilities.some(row=>
      `material:${row.material_id}:${row.property}`===key&&row.effective===value);
  },{revision:audition.revision,key,value:desired},limit(60000));
  const applied=await snapshot('modern-audition-native-effective');
  check('modern-audition-changes-existing-native-world',applied.material_audition.world_id===audition.world_id&&
    applied.native.generation===auditionBefore.native.generation&&
    applied.material_audition.source_identity.startsWith('web-native-wasm-sha256:'),
    {before:audition,after:applied.material_audition});
  await capture('09-modern-material-audition');
  const name=(await current()).controls.find(item=>item.type==='LineEdit'&&item.placeholder==='Name this material profile');
  check('modern-audition-profile-name-editable',!!name);
  await typeField(name,'Web Renaissance qualification');
  const profile=await downloadFrom(/^Save named profile/,'modern-material-profile.json');
  const profileValue=JSON.parse(profile.bytes.toString('utf8'));
  check('modern-audition-profile-retains-web-runtime-identity',
    profileValue.payload.source_identity===applied.material_audition.source_identity&&
    profileValue.payload.native_compatibility===applied.material_audition.native_compatibility,
    {source_identity:profileValue.payload.source_identity,native_compatibility:profileValue.payload.native_compatibility});
  await clickControl(/^Reset to accepted defaults$/);
  await page.waitForFunction(revision=>window.cybersand.material_audition?.available&&
    !window.cybersand.material_audition.pending&&window.cybersand.material_audition.revision>revision,
    applied.material_audition.revision,limit(60000));
  const reset=await snapshot('modern-audition-reset');
  check('modern-audition-reset-native-effective-default',reset.material_audition.capabilities.some(row=>
    `material:${row.material_id}:${row.property}`===key&&row.effective===capability.declared));
  await importFrom(/^Load named profile/,profile.path);
  await page.waitForFunction(({key,value})=>window.cybersand.material_audition?.fields[key]?.value===value,
    {key,value:desired},limit(30000));
  const draft=await snapshot('modern-audition-imported-private-draft');
  check('modern-audition-import-does-not-silently-apply',draft.material_audition.revision===reset.material_audition.revision);
  await clickSettledAuditionApply();
  await page.waitForFunction(({revision,key,value})=>{
    const a=window.cybersand.material_audition;
    return a?.available&&!a.pending&&a.revision>revision&&a.capabilities.some(row=>
      `material:${row.material_id}:${row.property}`===key&&row.effective===value);
  },{revision:reset.material_audition.revision,key,value:desired},limit(60000));
  await snapshot('modern-audition-import-reapplied-native');
  await clickControl(/^Close$/);
  await waitState(()=>!window.cybersand.controls.some(item=>item.text==='Apply draft'&&!item.disabled));
  report.modern_features.push({feature:'Material Audition',status:'passed',material:capability.material_id,
    property:capability.property,effective_before:capability.effective,effective_after:desired,
    scope:'Existing native World configuration readback plus same-runtime profile download/import and explicit reapplication'});
  phases.finish();
}

/** Focused rerun of the identical Material Audition section after an ordinary
 * fresh Workbench launch. The default tools route still executes every section.
 */
export async function runMaterialAuditionScenario(context) {
  context.report.qualification_scope='ordinary-material-audition-only; generator and Strata deliberately omitted';
  return runModernFeatureScenarios({...context,materialOnly:true});
}

export async function runWaveVisualScenario(context) {
  context.report.qualification_scope='ordinary-wave-water-brush-and-paused-overview-render; unrelated advanced sections deliberately omitted';
  return runAdvancedFeatureScenarios({...context,waveVisualOnly:true});
}

/** Owner diagnostic export through the existing ten-second Engine Lab capture.
 * This checks original report transport and actual counters, not hardware speed.
 */
export async function runEngineCaptureScenario({page,report,output,deadline,
  clickControl:hostClickControl,setPaused,waitState,snapshot,capture,check,setPhase}) {
  const clickControl=acknowledgedControlClick(page,deadline,hostClickControl);
  const limit=maximum=>({timeout:Math.min(deadline(),maximum)});
  report.qualification_scope='ordinary-engine-lab-clock-and-pose-download-pause-navigation; diagnostic correctness, not a performance acceptance threshold';
  report.engine_capture_scenario={sha256:scenarioSourceSha256,
    input_scope:'Ordinary mouse, keyboard and original browser download; read-only telemetry'};
  setPhase?.('engine-lab-original-capture-download');
  await setPaused(true);
  await clickControl(/^Place at X\/Y$/);
  await waitState(()=>window.cybersand.actors?.workbench_bodies?.length>0);
  await setPaused(false);
  const before=await snapshot('engine-capture-running-native-world');
  await clickControl(/^Engine Lab/);
  const activationStarted=performance.now();
  await clickControl(/^Measure while I fly$/);
  await page.waitForFunction(previous=>{
    const clock=window.cybersand.engine_capture;
    return clock?.kind==='benchmark'&&clock.started_usec>previous&&
      (clock.active===true||clock.completion_reason==='deadline');
  },before.engine_capture?.started_usec??-1,limit(30000));
  const armed=await snapshot('engine-capture-monotonic-owner-observed');
  check('engine-capture-owns-ten-wall-seconds',armed.engine_capture.kind==='benchmark'&&
    armed.engine_capture.owner==='Time.get_ticks_usec'&&armed.engine_capture.timer==='none'&&
    armed.engine_capture.deadline_usec-armed.engine_capture.started_usec===10000000,
    armed.engine_capture);
  await waitState(()=>window.cybersand.controls.some(row=>
    row.text==='Download latest capture'&&!row.disabled));
  const readyElapsedMs=performance.now()-activationStarted;
  await capture('engine-lab-capture-ready');
  // Attach both rejection handlers immediately. If ordinary UI activation
  // fails, a later browser close must not mask that error with an unhandled
  // pending download rejection.
  const [event]=await Promise.all([
    page.waitForEvent('download',limit(30000)),clickControl(/^Download latest capture$/)]);
  const path=join(output,'engine-lab-original-capture.json');
  await event.saveAs(path);
  const bytes=readFileSync(path),value=JSON.parse(bytes.toString('utf8'));
  const artifact={file:'engine-lab-original-capture.json',suggested_filename:event.suggestedFilename(),
    bytes:bytes.length,sha256:createHash('sha256').update(bytes).digest('hex')};
  report.modern_downloads ||= [];report.modern_downloads.push(artifact);
  check('engine-capture-original-report-downloaded',bytes.length>64&&bytes.length<=64*1024*1024&&
    value.schema==='engine-lab-001-actual-clock-v1'&&value.input_mode==='manual',artifact);
  check('engine-capture-measures-completed-native-and-physical-work',
    value.elapsed_seconds>=10&&value.counts.native_ticks>0&&value.counts.rapier_steps>0&&
    value.counts.process_frames>0&&value.native_actual_hz>0&&value.rapier_actual_hz>0&&
    value.after.native_ticks-value.before.native_ticks===value.counts.native_ticks&&
    value.after.rapier_steps-value.before.rapier_steps===value.counts.rapier_steps,
    {elapsed_seconds:value.elapsed_seconds,counts:value.counts,
      scope:'Ten-second diagnostic with the browser UI open; no hardware performance acceptance claim'});
  const clock=value.capture_clock;
  check('engine-capture-finishes-on-first-wall-deadline-callback',
    clock?.schema==='engine-lab-monotonic-clock-v1'&&clock.completion_reason==='deadline'&&
    clock.started_usec===armed.engine_capture.started_usec&&
    clock.deadline_usec-clock.started_usec===10000000&&
    clock.previous_callback_usec<clock.deadline_usec&&clock.last_callback_usec>=clock.deadline_usec&&
    clock.completed_usec>=clock.last_callback_usec&&clock.first_callback_after_deadline===true&&
    clock.callback_count>0&&clock.process_delta_seconds>=0&&
    Math.abs(value.elapsed_seconds-(clock.completed_usec-clock.started_usec)/1e6)<1e-6,
    {clock,ready_observed_after_activation_ms:readyElapsedMs,
      scope:'Completion latency includes the first available callback; process delta is recorded independently'});
  const identity=value.settings.web_capture_identity,build=report.build_info;
  check('engine-capture-preserves-declared-source-and-native-identities',
    identity?.status==='manifest-declared'&&identity.profile===build.profile&&
    identity.native.wasm_sha256===build.water_runtime.sha256&&
    identity.application.inputs_sha256===build.application_inputs_sha256&&
    identity.application.source_commit===build.source_commit&&
    identity.application.has_local_changes===build.has_local_changes,
    {capture_identity:identity,source_commit:build.source_commit,
      scope:'Original packaged declarations matched independently retained export identities'});
  const after=await snapshot('engine-capture-native-world-after-download');
  check('engine-capture-keeps-original-world-and-actor-owner',
    after.native.generation===before.native.generation&&after.native.tick>before.native.tick&&
    before.actors.workbench_bodies.every(body=>after.actors.workbench_bodies.some(
      candidate=>candidate.instance_id===body.instance_id)),
    {generation:after.native.generation,before_tick:before.native.tick,after_tick:after.native.tick});
  report.engine_capture={artifact,report:value};
  await returnToLauncher({page,deadline,clickControl,report});
  await waitState(()=>window.cybersand.scene==='res://feature_launcher.tscn');
  check('engine-capture-focused-dialog-returns-to-launcher',true);

  // A fresh ordinary session gives the pose writer a new native/actor owner.
  // Explicit pause must not consume, extend or restart its wall deadline.
  setPhase?.('engine-lab-paused-original-pose-download');
  await clickControl(/Development workbench|Shared Workbench/i);
  await waitState(()=>window.cybersand?.native&&window.cybersand.scene?.endsWith('main.tscn')&&
    window.cybersand.workbench?.ready);
  await setPaused(true);
  await clickControl(/^Place at X\/Y$/);
  await waitState(()=>window.cybersand.actors?.workbench_bodies?.length>0);
  await setPaused(false);
  await clickControl(/^Engine Lab/);
  // The original Chromium receipt spent 8.487 s between armed and paused
  // full snapshots, despite only 6.930 s remaining at the armed observation.
  // Do not put full-state transfer, GL queries, disk report writes, duplicate
  // control waits or another observer round trip in the wall-clock input path.
  // The actual Pause button is still clicked with ordinary mouse input.
  const poseInputStarted=performance.now();
  await hostClickControl(/^Trace poses: manual$/);
  const armedHandle=await page.waitForFunction(()=>{
    const s=window.cybersand,c=s?.engine_capture;
    if(c?.kind!=='pose_trace'||c.active!==true||s.main_paused!==false||s.native?.paused!==false)return false;
    const button=s.controls?.find(row=>/Play \/ Pause/.test(row.text)&&!row.disabled);
    const canvas=document.querySelector('canvas')?.getBoundingClientRect();
    const vp=s.viewport;
    if(!button?.rect||!canvas||!vp?.[0]||!vp?.[1])return false;
    const r=button.rect,clip=button.clip_rect||[0,0,...vp];
    const left=Math.max(0,r[0],clip[0]),top=Math.max(0,r[1],clip[1]);
    const right=Math.min(vp[0],r[0]+r[2],clip[0]+clip[2]);
    const bottom=Math.min(vp[1],r[1]+r[3],clip[1]+clip[3]);
    if(right<=left||bottom<=top||canvas.width<=0||canvas.height<=0)return false;
    return {main_paused:s.main_paused,native:{paused:s.native.paused,tick:s.native.tick,generation:s.native.generation},
      process_frames:s.process_frames,engine_capture:c,uptime_ms:s.uptime_ms,
      pause_button:{text:button.text,path:button.path,rect:r,clip_rect:clip,
        x:canvas.left+(left+right)/2*canvas.width/vp[0],
        y:canvas.top+(top+bottom)/2*canvas.height/vp[1]}};
  },null,limit(30000));
  const poseArmed=await armedHandle.jsonValue();
  const pauseIssued=performance.now();
  await page.mouse.click(poseArmed.pause_button.x,poseArmed.pause_button.y);
  // Return the first observed fresh dual-owner acknowledgement itself, not
  // a later full snapshot. A capture already inactive here is still a failure.
  const pausedHandle=await page.waitForFunction(frame=>{
    const s=window.cybersand;
    if(!s||s.process_frames<=frame||s.main_paused!==true||s.native?.paused!==true)return false;
    return {main_paused:s.main_paused,native:{paused:s.native.paused,tick:s.native.tick,generation:s.native.generation},
      process_frames:s.process_frames,engine_capture:s.engine_capture,uptime_ms:s.uptime_ms};
  },poseArmed.process_frames,limit(60000));
  const posePaused=await pausedHandle.jsonValue();
  const pauseAcknowledged=performance.now();
  await armedHandle.dispose();await pausedHandle.dispose();
  report.engine_pose_pause_sequence={scope:'Read-only minimal owner witnesses; ordinary mouse input; unchanged ten-second capture deadline',
    armed:poseArmed,paused:posePaused,
    arm_to_input_ms:pauseIssued-poseInputStarted,input_to_ack_ms:pauseAcknowledged-pauseIssued};
  check('engine-pose-remains-active-after-explicit-pause',
    posePaused.main_paused&&posePaused.native.paused&&posePaused.engine_capture?.active===true&&
    posePaused.engine_capture.started_usec===poseArmed.engine_capture.started_usec&&
    posePaused.native.generation===poseArmed.native.generation,
    {clock:posePaused.engine_capture,native_tick:posePaused.native.tick,sequence:report.engine_pose_pause_sequence});
  await waitState(()=>window.cybersand.engine_capture?.kind==='pose_trace'&&
    window.cybersand.engine_capture.active===false&&
    window.cybersand.engine_capture.completion_reason==='deadline');
  const poseDone=await snapshot('engine-pose-wall-deadline-while-paused');
  check('engine-pose-wall-deadline-does-not-step-paused-native-world',
    poseDone.main_paused&&poseDone.native.paused&&poseDone.native.tick===posePaused.native.tick&&
    poseDone.native.generation===posePaused.native.generation,
    {paused_tick:posePaused.native.tick,completed_tick:poseDone.native.tick,
      clock:poseDone.engine_capture});
  await capture('engine-lab-paused-pose-ready');
  // The real Pause button moved focus to the root Window. Reopen the Lab
  // through its ordinary toolbar action before attempting to scroll it.
  await clickControl(/^Engine Lab/);
  const poseRefocused=await snapshot('engine-pose-lab-reactivated-after-root-pause');
  check('engine-pose-lab-reactivation-retains-paused-completed-capture',
    poseRefocused.main_paused&&poseRefocused.native.paused&&
    poseRefocused.native.tick===poseDone.native.tick&&
    poseRefocused.native.generation===poseDone.native.generation&&
    poseRefocused.engine_capture.started_usec===poseDone.engine_capture.started_usec&&
    poseRefocused.engine_capture.completed_usec===poseDone.engine_capture.completed_usec&&
    poseRefocused.engine_capture.completion_reason==='deadline'&&
    poseRefocused.engine_capture.active===false,
    {clock:poseRefocused.engine_capture,native_tick:poseRefocused.native.tick});
  const [poseDownload]=await Promise.all([
    page.waitForEvent('download',limit(30000)),clickControl(/^Download latest capture$/)]);
  const posePath=join(output,'engine-lab-original-pose.jsonl');
  await poseDownload.saveAs(posePath);
  const poseBytes=readFileSync(posePath),rows=poseBytes.toString('utf8').trim().split(/\r?\n/).map(line=>JSON.parse(line));
  const header=rows[0],summary=rows.at(-1),frames=rows.filter(row=>row.type==='frame');
  const poseArtifact={file:'engine-lab-original-pose.jsonl',suggested_filename:poseDownload.suggestedFilename(),
    bytes:poseBytes.length,sha256:createHash('sha256').update(poseBytes).digest('hex')};
  report.modern_downloads.push(poseArtifact);
  check('engine-pose-original-jsonl-preserves-actual-sample-accounting',
    poseBytes.length>64&&poseBytes.length<=64*1024*1024&&
    header.type==='header'&&header.schema==='cybersand-pose-trace-v1'&&
    summary.type==='summary'&&summary.schema===header.schema&&
    summary.frames===frames.length&&summary.frames>0&&summary.dropped>=0,
    {artifact:poseArtifact,frames:summary.frames,dropped:summary.dropped,duplicates:summary.duplicates});
  const poseIdentity=header.settings?.web_capture_identity,poseClock=summary.capture_clock;
  check('engine-pose-original-header-identifies-web-application-and-native-module',
    header.settings.identity_status==='manifest-declared'&&
    /manifest declarations/.test(header.settings.identity_scope)&&
    header.settings.source_commit===build.source_commit&&
    header.settings.native_sha256===build.water_runtime.sha256&&
    poseIdentity?.status==='manifest-declared'&&poseIdentity.profile===build.profile&&
    poseIdentity.native.wasm_sha256===build.water_runtime.sha256&&
    poseIdentity.application.inputs_sha256===build.application_inputs_sha256&&
    poseIdentity.application.source_commit===build.source_commit&&
    poseIdentity.application.has_local_changes===build.has_local_changes,
    {settings:header.settings,scope:'Packaged declarations in original JSONL; not a hash of executing WASM'});
  check('engine-pose-finishes-on-first-wall-deadline-callback-while-paused',
    poseClock?.schema==='engine-lab-monotonic-clock-v1'&&poseClock.kind==='pose_trace'&&
    poseClock.started_usec===poseArmed.engine_capture.started_usec&&
    poseClock.deadline_usec-poseClock.started_usec===10000000&&
    poseClock.completion_reason==='deadline'&&poseClock.first_callback_after_deadline===true&&
    poseClock.previous_callback_usec<poseClock.deadline_usec&&
    poseClock.last_callback_usec>=poseClock.deadline_usec&&
    poseClock.completed_usec>=poseClock.last_callback_usec&&
    poseClock.wall_elapsed_seconds>=10,
    {clock:poseClock});
  report.engine_pose_capture={artifact:poseArtifact,header,summary};

  // F2 must retire an active owner, including the focused embedded Lab.
  // Remain on the launcher beyond that owner's abandoned wall deadline so a
  // late callback cannot quietly act on a replacement scene before reload.
  setPhase?.('engine-lab-navigation-interrupts-active-capture');
  await setPaused(false);
  await clickControl(/^Engine Lab/);
  await clickControl(/^Measure while I fly$/);
  await waitState(()=>window.cybersand.engine_capture?.kind==='benchmark'&&
    window.cybersand.engine_capture.active===true);
  const interrupted=await snapshot('engine-capture-active-before-f2');
  const retiredDeadlineUptime=interrupted.uptime_ms+
    Math.max(0,interrupted.engine_capture.remaining_usec)/1000+1000;
  check('engine-capture-navigation-starts-from-active-wall-owner',
    interrupted.engine_capture.active===true&&interrupted.engine_capture.remaining_usec>0,
    {clock:interrupted.engine_capture});
  await returnToLauncher({page,deadline,clickControl,report});
  await waitState(()=>window.cybersand.scene==='res://feature_launcher.tscn');
  await page.waitForFunction(until=>window.cybersand.scene==='res://feature_launcher.tscn'&&
    window.cybersand.uptime_ms>=until,retiredDeadlineUptime,limit(30000));
  const retired=await snapshot('engine-capture-retired-owner-deadline-passed');
  check('engine-capture-f2-retires-owner-through-original-deadline',
    retired.scene==='res://feature_launcher.tscn'&&!retired.engine_capture?.active&&
    !retired.controls.some(row=>row.text==='Measure while I fly'),
    {interrupted_clock:interrupted.engine_capture,launcher_uptime_ms:retired.uptime_ms,
      required_launcher_uptime_ms:retiredDeadlineUptime,
      scope:'Ordinary focused F2; original owner deadline passed before warm reload; console gate remains strict'});
  report.engine_capture_interruption={clock:interrupted.engine_capture,
    retired_launcher_uptime_ms:retired.uptime_ms,required_launcher_uptime_ms:retiredDeadlineUptime};
}

/** Optional second route: actual native Gentek composition and staged Architecture.
 * It deliberately starts from the ordinary core harness, independently of the
 * first route, so a later feature failure preserves its completed evidence.
 */
export async function runAdvancedFeatureScenarios({page,report,output,deadline,
  clickControl:hostClickControl,setPaused,waitState,snapshot,capture,check,setPhase,waveVisualOnly=false,cellularArtOnly=false}) {
  const clickControl=acknowledgedControlClick(page,deadline,hostClickControl);
  const limit=maximum=>({timeout:Math.min(deadline(),maximum)});
  const current=()=>page.evaluate(()=>window.cybersand);
  const phases=timedFeaturePhases(report,'advanced_phase_timings',deadline,setPhase);
  const phase=phases.mark;
  report.modern_features ||= [];
  report.advanced_scenario={schema:'cybersand-advanced-feature-ui-v1',
    feature_scope:cellularArtOnly?'cellular-direct-json-and-offline-art-only':waveVisualOnly?'water-visual-only':'full-original-advanced-route',
    sha256:scenarioSourceSha256,
    input_scope:'Ordinary mouse, keyboard, browser chooser and downloads; read-only telemetry'};

  async function clickItem(item) {
    let state=await current(),canvas=await page.locator('canvas').boundingBox();
    const sameControl=value=>value.path===item.path&&
      (item.type==='Item'?value.text===item.text:(item.index===undefined||value.index===item.index));
    let target=state.controls.find(sameControl)||item;
    const bounds=()=>target.clip_rect||[0,0,state.viewport[0],state.viewport[1]-24];
    const outside=()=>target.rect[1]<bounds()[1]-.5||target.rect[1]+target.rect[3]>bounds()[1]+bounds()[3]+.5;
    for(let attempt=0;attempt<12&&outside();attempt++){
      const scroll=target.scroll_rect||bounds(),viewport=state.viewport;
      await page.mouse.move(canvas.x+(scroll[0]+scroll[2]*.85)*canvas.width/viewport[0],
        canvas.y+(scroll[1]+scroll[3]*.55)*canvas.height/viewport[1]);
      const amount=Math.min(400,Math.max(24,bounds()[3]*.7));
      await page.mouse.wheel(0,target.rect[1]<bounds()[1]?-amount:amount);
      await page.waitForFunction(frame=>window.cybersand.process_frames>frame,state.process_frames,limit(30000));
      state=await current();canvas=await page.locator('canvas').boundingBox();
      target=state.controls.find(sameControl);
      if(!target)throw new Error('Control disappeared during ordinary scrolling: '+item.path);
    }
    const [x,y,w,h]=target.rect,viewport=state.viewport,[cx,cy,cw,ch]=bounds();
    const left=Math.max(x,cx),right=Math.min(x+w,cx+cw),top=Math.max(y,cy),bottom=Math.min(y+h,cy+ch);
    if(!canvas||!viewport||right<=left||bottom<=top||outside())
      throw new Error('Control has no visible input rectangle: '+target.path);
    await page.mouse.click(canvas.x+(left+right)/2*canvas.width/viewport[0],
      canvas.y+(top+bottom)/2*canvas.height/viewport[1]);
    const clickedFrame=await page.evaluate(()=>window.cybersand.process_frames);
    await page.waitForFunction(before=>window.cybersand.process_frames>before,clickedFrame,limit(30000));
  }

  async function option(item,text) {
    const {item:latest}=await observedOption(page,deadline,
      row=>item?row.path===item.path:row.options.includes(text));
    const index=latest?.options?.indexOf(text)??-1;
    if(index<0)throw new Error('Advanced scenario option is unavailable: '+text);
    if(latest.selected===index)return;
    await clickItem(latest);
    for(let at=0;at<=index;at++)await page.keyboard.press('ArrowDown');
    await page.keyboard.press('Enter');
    await page.waitForFunction(({path,index})=>window.cybersand.controls.some(
      row=>row.path===path&&row.selected===index),{path:latest.path,index},limit(30000));
  }
  async function download(pattern,filename,decode=JSON.parse) {
    const pending=page.waitForEvent('download',limit(30000));
    await clickControl(pattern);const event=await pending,path=join(output,filename);
    await event.saveAs(path);const bytes=readFileSync(path);
    const record={file:filename,bytes:bytes.length,
      sha256:createHash('sha256').update(bytes).digest('hex')};
    report.modern_downloads ||= [];report.modern_downloads.push(record);
    check('advanced-portable-download-'+filename,bytes.length>64&&bytes.length<=64*1024*1024,record);
    return {path,value:decode(bytes.toString('utf8'))};
  }

  async function runWaveFlowSection() {
    phase('advanced-wave-flow-water');
    const beforeWaveGeneration=(await current()).native.generation;
    await clickControl(/^New blank$/);
    await page.waitForFunction(before=>window.cybersand.workbench.ready&&
      window.cybersand.native.generation>before,beforeWaveGeneration,limit(120000));
    await setPaused(true);await clickControl(/^Water Lab/);
    await clickControl(/^Solvers & scenes$/);
    await option((await current()).controls.find(row=>row.options?.includes('Wave Flow · default')),
      'Wave Flow · default');
    const waveStaged=await snapshot('advanced-wave-staged-before-native-apply');
    await clickControl(/^Apply solver \/ tuning$/);
    await page.waitForFunction(generation=>window.cybersand.workbench.ready&&
      window.cybersand.native.generation>generation&&window.cybersand.wave_flow?.enabled===true&&
      window.cybersand.wave_flow.healthy===true,waveStaged.native.generation,limit(120000));
    const waveApplied=await snapshot('advanced-wave-native-law-applied');
    check('advanced-wave-native-law-acknowledged',waveApplied.wave_flow.enabled&&waveApplied.wave_flow.healthy&&
      waveApplied.wave_flow.version>0&&waveApplied.wave_flow.water_cells===0,
      {native:waveApplied.wave_flow});
    await capture('20-wave-native-configuration');await clickControl(/^Close Water Lab$/);
    await setPaused(true);
    const waterPicker=(await current()).controls.find(row=>row.options?.some(text=>/ · 3$/.test(text)));
    await option(waterPicker,waterPicker.options.find(text=>/ · 3$/.test(text)));
    const waterBefore=await snapshot('advanced-wave-before-water-brush');
    const waterCanvas=await page.locator('canvas').boundingBox();
    const [waterX,waterY,waterW,waterH]=waterBefore.world_view_rect;
    const waterPoint=(x,y)=>({x:waterCanvas.x+(waterX+waterW*x)*waterCanvas.width/waterBefore.viewport[0],
      y:waterCanvas.y+(waterY+waterH*y)*waterCanvas.height/waterBefore.viewport[1]});
    const waterA=waterPoint(.42,.30),waterB=waterPoint(.58,.36);
    await page.mouse.move(waterA.x,waterA.y);await page.mouse.down();
    await page.mouse.move(waterB.x,waterB.y,{steps:10});await page.mouse.up();
    await page.waitForFunction(({revision,actions,quantity})=>window.cybersand.native.simulation_revision>revision&&
      window.cybersand.workbench.paint_actions>actions&&window.cybersand.wave_flow?.water_cells>0&&
      Number(window.cybersand.wave_flow.water_quantity)>quantity,
      {revision:waterBefore.native.simulation_revision,actions:waterBefore.workbench.paint_actions,
        quantity:Number(waterBefore.wave_flow.water_quantity)},limit(90000));
    const waterPainted=await snapshot('advanced-wave-water-brush-native-quantity');
    check('advanced-wave-ordinary-pointer-adds-real-water',waterPainted.workbench.brush_material===3&&
      waterPainted.wave_flow.enabled&&waterPainted.wave_flow.water_cells>0,
      {before:waterBefore.wave_flow,painted:waterPainted.wave_flow});
    await capture('21-wave-painted-water');
    await setPaused(false);
    await page.waitForFunction(({tick,revision})=>window.cybersand.native.tick>tick+24&&
      window.cybersand.native.simulation_revision>revision&&window.cybersand.wave_flow?.ticks>24,
      {tick:waterPainted.native.tick,revision:waterPainted.native.simulation_revision},limit(120000));
    await setPaused(true);const waterMoved=await snapshot('advanced-wave-actual-water-progression');
    check('advanced-wave-native-water-progresses-and-conserves-quantity',
      waterMoved.wave_flow.enabled&&waterMoved.wave_flow.healthy&&!waterMoved.native.failed&&
      waterMoved.wave_flow.water_quantity===waterPainted.wave_flow.water_quantity&&
      waterMoved.wave_flow.rounds>waterPainted.wave_flow.rounds&&
      waterMoved.native.simulation_revision>waterPainted.native.simulation_revision,
      {painted:waterPainted.wave_flow,after:waterMoved.wave_flow,
        ticks:waterMoved.native.tick-waterPainted.native.tick,moves_last_tick:waterMoved.native.moves});
    await capture('22-wave-water-after-native-ticks');
    report.modern_features.push({feature:'Wave Flow Water in shared Workbench',status:'passed',
      scope:'Explicit ordinary Water Lab law selection and native Apply acknowledgement, real Water palette brush with increased native cells/quantity, actual Wave rounds and authoritative revision progression, conserved native Water quantity in a blank 512 World',
      water_quantity:waterMoved.wave_flow.water_quantity,water_cells:waterMoved.wave_flow.water_cells,
      ticks:waterMoved.native.tick-waterPainted.native.tick,rounds:waterMoved.wave_flow.rounds});

  }

  if(waveVisualOnly) {
    await setPaused(true);
    await runWaveFlowSection();
    // Reproduce at least the original 66 completed ticks, then compare camera
    // projections of the same paused authority. No extra tick or paint may
    // turn a missing-render failure into a different World state.
    if((await current()).native.tick<66) {
      await setPaused(false);
      await page.waitForFunction(()=>window.cybersand.native.tick>=66,null,limit(90000));
      await setPaused(true);
    }
    const free=await snapshot('wave-free-crop-before-overview');
    await page.mouse.move(2,2);await capture('wave-free-crop-paused');
    await option((await current()).controls.find(row=>row.options?.includes('Overview')),'Overview');
    const overview=await snapshot('wave-overview-same-paused-world');
    check('wave-overview-keeps-exact-paused-native-state',
      free.native.paused&&overview.native.paused&&overview.native.generation===free.native.generation&&
      overview.native.tick===free.native.tick&&overview.native.simulation_revision===free.native.simulation_revision&&
      overview.wave_flow.water_quantity===free.wave_flow.water_quantity,
      {before:free.native,after:overview.native,water_quantity:overview.wave_flow.water_quantity});
    await page.mouse.move(2,2);await capture('wave-full-world-paused');
    const png=PNG.sync.read(readFileSync(join(output,'wave-full-world-paused.png')));
    const canvas=await page.locator('canvas').boundingBox(),view=overview.world_view_rect,viewport=overview.viewport;
    const left=Math.max(0,Math.ceil(canvas.x+view[0]*canvas.width/viewport[0]));
    const top=Math.max(0,Math.ceil(canvas.y+view[1]*canvas.height/viewport[1]));
    const right=Math.min(png.width,Math.floor(canvas.x+(view[0]+view[2])*canvas.width/viewport[0]));
    const bottom=Math.min(png.height,Math.floor(canvas.y+(view[1]+view[3])*canvas.height/viewport[1]));
    let blue=0;const bounds=[png.width,png.height,-1,-1];
    for(let y=top;y<bottom;y++)for(let x=left;x<right;x++) {
      const i=(y*png.width+x)*4,r=png.data[i],g=png.data[i+1],b=png.data[i+2];
      if(b>60&&b-r>25&&b-g>12) {
        blue++;bounds[0]=Math.min(bounds[0],x);bounds[1]=Math.min(bounds[1],y);
        bounds[2]=Math.max(bounds[2],x);bounds[3]=Math.max(bounds[3],y);
      }
    }
    check('wave-full-world-displays-retained-water-pixels',blue>32,
      {water_colored_pixels:blue,pixel_bounds:bounds,world_crop:[left,top,right-left,bottom-top],
        rgb_test:'B>60, B-R>25, B-G>12; blank world contains only painted Water; pointer outside World',
        native_water_cells:overview.wave_flow.water_cells,native_water_quantity:overview.wave_flow.water_quantity});
    report.wave_visual={free_native:free.native,overview_native:overview.native,
      quantity:overview.wave_flow.water_quantity,blue_pixels:blue,pixel_bounds:bounds,
      scope:'Same paused World before and after ordinary Overview; visible Water pixels plus retained native authority'};
    await returnToLauncher({page,deadline,clickControl,report});
    await waitState(()=>window.cybersand.scene==='res://feature_launcher.tscn');
    phases.finish();
    return;
  }

  if(!cellularArtOnly){
  phase('advanced-gentek-composition');
  await setPaused(true);await clickControl(/^New from generator/);
  await waitState(()=>window.cybersand.controls.some(row=>row.text==='Architectural Generator…'&&!row.disabled));
  await option((await current()).controls.find(row=>row.options?.includes('512 × 512')),'512 × 512');
  await clickControl(/^Architectural Generator/);
  await waitState(()=>window.cybersand.controls.filter(row=>row.placeholder==='Find style…').length===5);
  const cards=(await current()).controls.filter(row=>row.options?.includes('Arched Viaduct'));
  check('advanced-gentek-catalogue-five-real-style-cards',cards.length===5&&
    cards.every(row=>row.options.includes('Megatruss Station')&&row.options.includes('Rib Vault')),
    {cards:cards.length,catalogue_count:cards[0]?.options.length});
  for(const [slot,name] of ['Arched Viaduct','Megatruss Station','Rib Vault'].entries())
    await option(cards[slot],name);
  await clickControl(/^Equal shares$/);
  const project=await download(/^Save…$/,'advanced-gentek-project.json');
  const styles=project.value.styles.filter(style=>style.enabled);
  check('advanced-gentek-authored-composition-is-explicit',styles.length===3&&
    styles.map(style=>style.preset.module).join(',')==='arcade,megatruss_station,rib_vault'&&
    Math.abs(styles.reduce((sum,style)=>sum+style.share,0)-100)<.00001&&
    project.value.extent.join(',')==='512,512',
    {extent:project.value.extent,styles:styles.map(style=>({id:style.preset.id,module:style.preset.module,share:style.share}))});
  await snapshot('advanced-gentek-composed-form');await capture('14-gentek-composition');
  // Both parent preview and nested form are visible; the nested confirmation
  // button is the last matching child in the observed scene traversal.
  await clickItem((await current()).controls.filter(row=>row.text==='Generate preview'&&!row.disabled).at(-1));
  await waitState(()=>!window.cybersand.controls.some(row=>row.placeholder==='Find style…')&&
    window.cybersand.controls.some(row=>row.text==='Install into workbench'&&!row.disabled));
  await snapshot('advanced-gentek-native-preview');await capture('15-gentek-native-preview');
  const generation=(await current()).native.generation;
  await clickControl(/^Install into workbench$/);
  await page.waitForFunction(before=>window.cybersand.workbench.ready&&
    window.cybersand.native.generation>before,generation,limit(120000));
  await setPaused(true);
  const installed=await snapshot('advanced-gentek-installed-native-world');
  const modules=installed.generated_map?.recipe?.modules?.map(module=>module.module)||[];
  check('advanced-gentek-three-native-modules-installed',installed.extent.join(',')==='512,512'&&
    installed.generated_map.sha256.length===64&&installed.generated_map.receipt_hashes.length>0&&
    ['arcade','megatruss_station','rib_vault'].every(module=>modules.includes(module)),
    {modules,provenance:installed.generated_map});
  await setPaused(false);const tick=(await current()).native.tick;
  await page.waitForFunction(before=>window.cybersand.native.tick>before+8,tick,limit(60000));
  await setPaused(true);await capture('16-gentek-installed-world');
  report.modern_features.push({feature:'Gentek composition',status:'passed',
    modules:['arcade','megatruss_station','rib_vault'],
    scope:'Three actual catalogue selections, explicit shares, portable project, native preview and source-qualified 512 installation followed by simulation; remaining catalogue entries are not individually browser-qualified'});

  phase('advanced-native-architecture');
  const oldGeneration=(await current()).native.generation;
  await clickControl(/^New blank$/);
  await page.waitForFunction(before=>window.cybersand.workbench.ready&&
    window.cybersand.native.generation>before,oldGeneration,limit(120000));
  await setPaused(true);await clickControl(/^Architecture…$/);
  await waitState(()=>window.cybersand.controls.some(row=>row.type==='Tab'&&row.text==='Construction'));
  await clickControl(/^Construction$/);
  await waitState(()=>window.cybersand.architecture?.stages?.length>0);
  const loaded=await snapshot('advanced-architecture-loaded-proposal');
  check('advanced-architecture-unexecuted-proposal',loaded.architecture.stages.every(stage=>
    stage.state==='proposed'&&!stage.native_result.result_sha256));
  await clickControl(/^Inspect \+ zero-write preview$/);
  await waitState(()=>window.cybersand.architecture?.has_current_preview&&!window.cybersand.architecture.busy);
  const preview=await snapshot('advanced-architecture-zero-write-preview');
  check('advanced-architecture-preview-preserves-native-source',
    preview.native.generation===loaded.native.generation&&
    preview.native.simulation_revision===loaded.native.simulation_revision&&
    preview.architecture.stages[preview.architecture.selected].host_budget.changed_cells>0);
  await capture('17-architecture-zero-write-preview');
  await clickControl(/^Approve stage$/);
  await waitState(()=>window.cybersand.architecture?.stages?.some(stage=>stage.state==='completed'&&
    stage.native_result.status==='completed'&&stage.native_result.result_sha256.length===64)&&
    !window.cybersand.architecture.busy);
  const built=await snapshot('advanced-architecture-verified-native-construction');
  const completed=built.architecture.stages.find(stage=>stage.state==='completed');
  check('advanced-architecture-actual-native-readback',completed.native_result.changed_cells>0&&
    completed.native_result.checked_cells>=completed.native_result.changed_cells&&
    completed.native_result.same_stage&&built.native.generation===loaded.native.generation&&
    built.native.simulation_revision>loaded.native.simulation_revision,
    {native_result:completed.native_result,stage:completed.id});
  await clickControl(/^Native result$/);await capture('18-architecture-native-readback');
  const session=await download(/^Save session/,'advanced-architecture-session.json');
  check('advanced-architecture-document-retains-native-receipt',session.value.plan_sha256?.length===64&&
    session.value.states[completed.id]==='completed'&&session.value.records.some(record=>
      record.status==='completed'&&record.result_sha256===completed.native_result.result_sha256));
  const beforeOpen=(await current()).native.simulation_revision;
  const fileChooser=page.waitForEvent('filechooser',limit(30000));
  await clickControl(/^Open session/);await (await fileChooser).setFiles(session.path);
  await waitState(()=>window.cybersand.architecture?.imported_history_bytes>0&&
    window.cybersand.architecture.records===0&&window.cybersand.architecture.stages.every(stage=>stage.state==='proposed'));
  const reopened=await snapshot('advanced-architecture-imported-history');
  check('advanced-architecture-import-does-not-promote-historical-execution',
    reopened.native.simulation_revision===beforeOpen&&!reopened.architecture.has_current_preview&&
    reopened.architecture.stages.every(stage=>!stage.native_result.result_sha256),
    {native_revision:reopened.native.simulation_revision,history_bytes:reopened.architecture.imported_history_bytes});
  await capture('19-architecture-imported-history');await clickControl(/^Close Architecture$/);
  report.modern_features.push({feature:'Architecture staged construction',status:'passed',
    stage:completed.id,native_result:completed.native_result,
    scope:'Actual zero-write native inspection, explicit stage approval, verified native changed cells/readback and portable session reopen with fresh approval required; one representative stage, not all plans'});

  await runWaveFlowSection();

  // The existing Configuration status already reads accepted actor commands.
  // Use that visible UI and published physical bodies; do not issue hidden
  // observation leases or invoke a controller through browser evaluation.
  phase('advanced-ambient-inhabitants');
  await clickControl(/^Configuration/);
  await waitState(()=>window.cybersand.controls.some(row=>row.type==='Tab'&&row.text==='Actors'));
  await clickControl(/^Actors$/);
  await option((await current()).controls.find(row=>row.options?.includes('Oil / Water preference garden')),
    'Oil / Water preference garden');
  const ambientGeneration=(await current()).native.generation;
  await clickControl(/^Load scene$/);
  await page.waitForFunction(before=>window.cybersand.workbench.ready&&
    window.cybersand.native.generation>before&&window.cybersand.extent[0]===1024,
    ambientGeneration,limit(120000));
  await clickControl(/^Close$/);await setPaused(true);
  const inspector=(await current()).controls.find(row=>row.options?.[0]==='Observer');
  check('advanced-ambient-three-authored-actors',inspector?.options.length===4,
    {instances:inspector?.options});
  await option(inspector,inspector.options[1]);
  await clickControl(/^Configuration/);await clickControl(/^Controllers$/);
  await waitState(()=>window.cybersand.controls.some(row=>row.options?.[row.selected]==='Procedural NPC / Ambient'));
  const handoffBefore=await snapshot('advanced-actor-before-live-controller-handoff');
  const controllerChoice=handoffBefore.controls.find(row=>row.options?.includes('Procedural NPC / Ambient'));
  check('advanced-actor-passive-handoff-available',controllerChoice.options.includes('Passive / Uncontrolled'));
  await option(controllerChoice,'Passive / Uncontrolled');
  await snapshot('advanced-actor-passive-controller-selected');
  await option(controllerChoice,'Procedural NPC / Ambient');
  const handoffAfter=await snapshot('advanced-actor-ambient-controller-restored');
  const bodyIds=state=>state.actors.workbench_bodies.map(body=>body.instance_id);
  check('advanced-actor-live-controller-handoff-preserves-native-bodies',
    handoffAfter.native.generation===handoffBefore.native.generation&&
    JSON.stringify(bodyIds(handoffAfter))===JSON.stringify(bodyIds(handoffBefore))&&
    handoffAfter.actors.workbench_display.session===handoffBefore.actors.workbench_display.session&&
    handoffAfter.actors.workbench_display.epoch===handoffBefore.actors.workbench_display.epoch,
    {generation:handoffAfter.native.generation,bodies:bodyIds(handoffAfter)});
  const ambientBefore=await snapshot('advanced-ambient-policy-before-play');
  const beforeStatus=ambientBefore.controls.find(row=>row.type==='Label'&&/Accepted \d+ \/ refused \d+/.test(row.text));
  const acceptedBefore=Number(beforeStatus?.text.match(/Accepted (\d+)/)?.[1]??0);
  check('advanced-ambient-native-physical-bodies-published',ambientBefore.actors?.workbench_bodies?.length===3);
  await clickControl(/^Close$/);await setPaused(false);
  const ambientTick=(await current()).native.tick;
  await page.waitForFunction(tick=>window.cybersand.native.tick>tick+48,ambientTick,limit(120000));
  await setPaused(true);
  const ambientMoved=await snapshot('advanced-ambient-native-progression');
  const displacement=largestPoseDisplacement(ambientBefore.actors.workbench_bodies,
    ambientMoved.actors.workbench_bodies,'instance_id');
  const ambientPresented=largestPoseDisplacement(ambientBefore.actors.workbench_presentation.poses,
    ambientMoved.actors.workbench_presentation.poses,'slot');
  check('advanced-ambient-actual-rapier-progression',displacement>.25&&ambientMoved.native.tick>ambientTick+48&&
    ambientMoved.actors.workbench_completed_sample>ambientBefore.actors.workbench_completed_sample&&
    ambientMoved.actors.workbench_presentation.valid&&ambientPresented>.25,
    {maximum_body_displacement:displacement,maximum_presented_displacement:ambientPresented,
      ticks:ambientMoved.native.tick-ambientTick,
      consumed_samples:ambientMoved.actors.workbench_completed_sample-ambientBefore.actors.workbench_completed_sample});
  await clickControl(/^Configuration/);await clickControl(/^Controllers$/);
  await page.waitForFunction(before=>window.cybersand.controls.some(row=>row.type==='Label'&&
    Number(row.text.match(/Accepted (\d+) \/ refused 0/)?.[1]??0)>before),acceptedBefore,limit(30000));
  const ambientAfter=await snapshot('advanced-ambient-admitted-policy-commands');
  const status=ambientAfter.controls.find(row=>row.type==='Label'&&/Accepted \d+ \/ refused \d+/.test(row.text));
  check('advanced-ambient-controller-remains-procedural',ambientAfter.controls.some(
    row=>row.options?.[row.selected]==='Procedural NPC / Ambient'),{status:status?.text});
  await capture('20-ambient-native-policy');await clickControl(/^Close$/);
  report.modern_features.push({feature:'Ambient inhabitants',status:'passed',
    scope:'Ordinary Oil/Water garden loading, three physical actors, explicit Ambient controller selection readback, accepted policy commands and actual Rapier progression; specific material preference behavior remains covered by separate native controls',
    controller_status:status?.text,maximum_body_displacement:displacement});
  }

  phase('advanced-local-art-native-authoring');
  await clickControl(/^Tools & settings$/);
  const priorArtGeneration=(await current()).native.generation;
  await clickControl(/^New blank$/);
  await page.waitForFunction(before=>window.cybersand.workbench.ready&&
    window.cybersand.native.generation>before,priorArtGeneration,limit(120000));
  await setPaused(true);await clickControl(/^Art batches$/);
  await waitState(()=>window.cybersand.controls.some(row=>row.options?.includes('Direct JSON')));
  const artMode=(await current()).controls.find(row=>row.options?.includes('Direct JSON'));
  check('advanced-art-browser-starts-with-local-json',artMode.options[artMode.selected]==='Direct JSON');
  // Both external model modes are disabled in the browser. Keyboard selection
  // exercises that visible capability boundary without sending a model request.
  await clickItem(artMode);await page.keyboard.press('ArrowDown');
  await page.keyboard.press('ArrowDown');await page.keyboard.press('Enter');
  await page.waitForFunction(path=>window.cybersand.controls.some(row=>
    row.path===path&&row.options[row.selected]==='Direct JSON'),artMode.path,limit(30000));
  const artBefore=await snapshot('advanced-art-before-direct-json');
  await clickControl(/^Draw$/);
  await page.waitForFunction(revision=>window.cybersand.native.simulation_revision>revision&&
    window.cybersand.controls.some(row=>row.type==='Label'&&
      /^Completed · \d+ checked · [1-9]\d* changed/.test(row.text)),
    artBefore.native.simulation_revision,limit(90000));
  const directArt=await snapshot('advanced-art-actual-native-direct-json');
  const directStatus=directArt.controls.find(row=>row.type==='Label'&&/^Completed · \d+ checked/.test(row.text));
  check('advanced-art-direct-json-changes-existing-native-world',
    directArt.native.generation===artBefore.native.generation&&
    directArt.native.simulation_revision>artBefore.native.simulation_revision&&
    /0 protected\/outside skipped · 0 refused/.test(directStatus.text),
    {status:directStatus.text,revision:directArt.native.simulation_revision});
  await capture('21-art-native-direct-json');

  await clickControl(/^Collaborate$/);await clickControl(/^Creative brief$/);
  await clickControl(/^Focus 256 × 256$/);
  await waitState(()=>window.cybersand.controls.some(row=>row.type==='Label'&&
    row.text.startsWith('Focus set to 256 × 256 native cells.')));
  const beforeProposal=await snapshot('advanced-art-bounded-native-focus');
  const examples=(await current()).controls.find(row=>row.options?.[0]==='Offline examples…');
  check('advanced-art-offline-native-examples-available',examples?.options.includes('Repair the relay hall'));
  // This action menu deliberately resets its selection after dispatch; its
  // acknowledgement is the actual proposal preview, not a retained menu index.
  phase('advanced-art-offline-context-and-preview');
  await clickItem(examples);
  for(let index=0;index<=examples.options.indexOf('Repair the relay hall');index++)
    await page.keyboard.press('ArrowDown');
  await page.keyboard.press('Enter');
  await waitState(()=>window.cybersand.controls.some(row=>row.type==='Label'&&row.text.startsWith('Preview ready:')));
  await snapshot('advanced-art-initial-offline-preview-ready');
  phase('advanced-art-explicit-preview-refresh');
  await clickControl(/^Proposal$/);await clickControl(/^Refresh preview$/);
  await waitState(()=>window.cybersand.controls.some(row=>row.text==='Approve next stage'&&!row.disabled));
  const artPreview=await snapshot('advanced-art-offline-zero-write-preview');
  check('advanced-art-offline-proposal-preview-does-not-write',
    artPreview.native.generation===beforeProposal.native.generation&&
    artPreview.native.simulation_revision===beforeProposal.native.simulation_revision);
  await capture('22-art-native-proposal-preview');
  phase('advanced-art-approved-stage-and-readback');
  await clickControl(/^Approve next stage$/);
  await page.waitForFunction(revision=>window.cybersand.native.simulation_revision>revision&&
    window.cybersand.controls.some(row=>row.type==='Label'&&
      /^(Stage verified\.|Construction verified\.)/.test(row.text)),
    artPreview.native.simulation_revision,limit(90000));
  const artVerified=await snapshot('advanced-art-approved-native-stage');
  check('advanced-art-approved-stage-preserves-native-owner',
    artVerified.native.generation===artBefore.native.generation&&!artVerified.native.failed);
  await capture('23-art-native-stage-verified');

  phase('advanced-art-original-traffic-download');
  await clickControl(/^Traffic…$/);await clickControl(/^Save full JSONL…$/);
  await waitState(()=>window.cybersand.controls.some(row=>row.text==='Download prepared JSONL'&&!row.disabled));
  const traffic=await download(/^Download prepared JSONL$/,'advanced-art-original-traffic.jsonl',
    value=>value.trim().split(/\r?\n/).map(line=>JSON.parse(line)));
  const directReceipt=traffic.value.find(event=>event.kind==='manual_result'&&
    event.data.native_terminal&&event.data.result.status==='completed')?.data.result;
  const verifiedReceipt=traffic.value.find(event=>event.kind==='collaboration_verified_result'&&
    event.data.verified===true)?.data;
  check('advanced-art-original-audit-confirms-native-direct-and-staged-work',
    directReceipt?.changed>0&&directReceipt.refused===0&&
    verifiedReceipt?.status==='completed'&&verifiedReceipt.changed>0&&
    /^[0-9a-f]{64}$/.test(verifiedReceipt.materials_sha256)&&
    verifiedReceipt.observed_source?.generation!==undefined,
    {direct:directReceipt,verified:verifiedReceipt});
  check('advanced-art-offline-route-sends-no-provider-request',
    traffic.value.every(event=>event.kind!=='request'),{events:traffic.value.length});
  report.modern_features.push({feature:'Local Art and offline collaboration',status:'passed',
    scope:'Actual Direct JSON native drawing; bounded 256 native context; deterministic host-authored proposal, zero-write preview, one explicit native stage approval with matching readback; original redacted audit download. No LLM request or creativity claim.',
    direct:directReceipt,verified:verifiedReceipt});
  await returnToLauncher({page,deadline,clickControl,report});
  await waitState(()=>window.cybersand.scene==='res://feature_launcher.tscn');
  phases.finish();
}

/** Optional expensive qualification for ordinary large Workbench worlds.
 * The generator, installation, material picker and brush are real UI paths.
 * Observed WASM capacity/RAF samples retain the host harness's honest scope;
 * these are software-browser envelopes, not hardware performance promises.
 */
export async function runWorldEnvelopeScenarios({page,report,deadline,
  clickControl:hostClickControl,setPaused,waitState,snapshot,capture,check,setPhase}) {
  const clickControl=acknowledgedControlClick(page,deadline,hostClickControl);
  const current=()=>page.evaluate(()=>window.cybersand);
  const limit=maximum=>({timeout:Math.min(deadline(),maximum)});
  report.world_envelopes ||= [];
  report.envelope_scenario={schema:'cybersand-ordinary-world-envelopes-v1',
    sha256:scenarioSourceSha256,
    scope:'Real GEN-007 Deepworks 1024 and native strata-natural 2048 previews, installation, pointer painting and simulation; read-only telemetry'};

  async function select(predicate,wanted,materialIdentity=false) {
    const {state,item}=await observedOption(page,deadline,predicate);
    if(materialIdentity) check('envelope-material-picker-source-identity',true,
      sourceBoundPickerReceipt(item,report.build_info));
    const index=item.options.findIndex(wanted);
    if(index<0)throw new Error('World envelope option is unavailable');
    const down=index+1,up=item.options.length-index;
    const nav=materialIdentity?materialPickerNavigation(item,index):
      {key:up<down?'ArrowUp':'ArrowDown',presses:Math.min(down,up),id:null};
    if(item.selected===index){
      if(materialIdentity)check('envelope-material-selected-native-id',item.selected_id===nav.id&&state.workbench.brush_material===nav.id);
      return;
    }
    const canvas=await page.locator('canvas').boundingBox(),[x,y,w,h]=item.rect;
    await page.mouse.click(canvas.x+(x+w/2)*canvas.width/state.viewport[0],
      canvas.y+(y+h/2)*canvas.height/state.viewport[1]);
    const frame=await page.evaluate(()=>window.cybersand.process_frames);
    await page.waitForFunction(before=>window.cybersand.process_frames>before,frame,limit(30000));
    // A mouse-opened Godot OptionButton has no keyboard-focused row. Down
    // starts at the first item; Up wraps to the last. Choose the nearer edge
    // through ordinary keys instead of draining hundreds of redundant events
    // while a large World renders. The exact selected-index ACK stays below.
    const {key,presses}=nav;
    const selectionStarted=performance.now();
    const selection={path:item.path,previous_index:item.selected,target_index:index,
      option_count:item.options.length,key,presses,status:'started'};
    report.envelope_option_selections ||= [];
    report.envelope_option_selections.push(selection);
    for(let at=0;at<presses;at++)await page.keyboard.press(key);
    await page.keyboard.press('Enter');
    await page.waitForFunction(({path,index})=>window.cybersand.controls.some(
      row=>row.path===path&&row.selected===index),{path:item.path,index},limit(30000));
    if(materialIdentity){
      await page.waitForFunction(({path,index,id})=>window.cybersand.controls.some(
        row=>row.path===path&&row.selected===index&&row.selected_id===id)&&
        window.cybersand.workbench.brush_material===id,{path:item.path,index,id:nav.id},limit(30000));
      selection.material_id=nav.id;
    }
    selection.elapsed_ms=performance.now()-selectionStarted;
    selection.status='acknowledged';
  }

  for(const side of [1024,2048]) {
    // Deepworks declares one finite 1024 semantic region. The admitted natural
    // profile samples global chunks and supports the full 2048 canvas without
    // enlarging an authored grammar or weakening its bounds fence.
    const profile=side===2048?'strata-natural':'gen007-deepworks';
    setPhase?.('ordinary-world-envelope-'+side);
    await setPaused(true);await clickControl(/^New from generator/);
    await waitState(()=>window.cybersand.controls.some(row=>row.text==='Generate preview'&&!row.disabled));
    await select(row=>row.options.includes('512 × 512'),text=>text===`${side} × ${side}`);
    await select(row=>row.options.includes(profile),text=>text===profile);
    const started=Date.now();
    await snapshot(`envelope-${side}-generator-form`);await clickControl(/^Generate preview$/);
    await page.waitForFunction(()=>window.cybersand.controls.some(row=>
      (row.text==='Install into workbench'&&!row.disabled)||
      (row.type==='Label'&&row.text.startsWith('Refused · '))),null,limit(600000));
    const refusal=(await current()).controls.find(row=>row.type==='Label'&&row.text.startsWith('Refused · '));
    if(refusal)throw new Error(`Native ${profile} ${side} preview refused: ${refusal.text}`);
    await snapshot(`envelope-${side}-verified-native-preview`);
    await capture(`envelope-${side}-preview`);
    const beforeInstall=await current(),generation=beforeInstall.native.generation;
    await clickControl(/^Install into workbench$/);
    await page.waitForFunction(({generation,side})=>window.cybersand.workbench.ready&&
      window.cybersand.native.generation>generation&&window.cybersand.extent[0]===side&&
      window.cybersand.extent[1]===side,{generation,side},limit(180000));
    await setPaused(true);
    // World replacement forces a new render publication and the shared owner
    // keeps its serial monotonic across replacements. Camera changes only
    // transform that existing full-canvas texture (shared_workbench._set_view);
    // a paused Overview selection must not demand another native publication.
    await page.waitForFunction(serial=>window.cybersand.last_uploaded_render_snapshot_serial>serial,
      beforeInstall.last_uploaded_render_snapshot_serial,limit(120000));
    await select(row=>row.options.includes('Overview'),text=>text==='Overview');
    const installed=await snapshot(`envelope-${side}-installed`);
    check(`ordinary-${side}-native-generator-installed`,installed.generated_map?.sha256?.length===64&&
      installed.generated_map.receipt_hashes.length>0&&!installed.native.failed,
      {extent:installed.extent,profile,sha256:installed.generated_map.sha256,
        generator_fingerprint:installed.generated_map.generator_fingerprint});
    await select(row=>row.options.some(text=>/ · 131$/.test(text)),text=>/ · 131$/.test(text),true);
    const before=await snapshot(`envelope-${side}-before-brush`),canvas=await page.locator('canvas').boundingBox();
    const [vx,vy,vw,vh]=before.world_view_rect,viewport=before.viewport;
    const point=(x,y)=>({x:canvas.x+(vx+vw*x)*canvas.width/viewport[0],
      y:canvas.y+(vy+vh*y)*canvas.height/viewport[1]});
    const a=point(.47,.46),b=point(.53,.49),brushStarted=Date.now();
    await page.mouse.move(a.x,a.y);await page.mouse.down();
    await page.mouse.move(b.x,b.y,{steps:8});await page.mouse.up();
    await page.waitForFunction(({generation,revision,actions})=>window.cybersand.native.generation===generation&&
      window.cybersand.native.simulation_revision>revision&&window.cybersand.workbench.paint_actions>actions,
      {generation:before.native.generation,revision:before.native.simulation_revision,
        actions:before.workbench.paint_actions},limit(120000));
    const painted=await snapshot(`envelope-${side}-actual-native-brush`);
    const brushAcknowledgementMs=Date.now()-brushStarted;
    check(`ordinary-${side}-pointer-paints-native-world`,painted.workbench.brush_material===131&&
      painted.native.simulation_revision>before.native.simulation_revision,
      {revision_before:before.native.simulation_revision,revision_after:painted.native.simulation_revision,
        brush_acknowledgement_ms:brushAcknowledgementMs,
        latency_scope:'Wall time through pointer gesture and telemetry acknowledgement; not a GPU scanout measurement'});
    await capture(`envelope-${side}-painted`);
    await setPaused(false);const tick=(await current()).native.tick;
    await page.waitForFunction(before=>window.cybersand.native.tick>before+16,tick,limit(180000));
    await setPaused(true);const progressed=await snapshot(`envelope-${side}-native-progression`);
    check(`ordinary-${side}-native-simulation-progresses`,progressed.native.tick>tick+16&&!progressed.native.failed);
    await capture(`envelope-${side}-running`);
    const browser=report.observations.at(-1)?.browser||{};
    report.world_envelopes.push({side,profile,status:'passed',total_ui_ms:Date.now()-started,
      brush_acknowledgement_ms:brushAcknowledgementMs,paint_actions:painted.workbench.paint_actions-before.workbench.paint_actions,
      ticks:progressed.native.tick-tick,wasm_linear_memory_bytes:browser.wasm_linear_memory_bytes,
      memory_scope:browser.memory_scope,frame_time_ms:browser.frame_time_ms,
      renderer:browser.renderer,source_sha256:installed.generated_map.sha256});
  }
}
