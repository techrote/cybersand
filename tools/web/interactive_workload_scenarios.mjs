import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {summary} from './performance_scenarios.mjs';
import {parseMaterialHeader} from './material_catalogue_identity.mjs';
import {downloadWithClick,fileChooserWithClick} from './download_click_diagnostics.mjs';

const sha256=bytes=>createHash('sha256').update(bytes).digest('hex');
const sourceSha256=sha256(readFileSync(new URL(import.meta.url)));
const ROOT_KEYS=new Set(['version','extent','actors','next_id','selected','edits','response',
  'liquid_policy','normalize','rule_radius','source','material','brush','fire']);
const MATERIAL_NAMES=['Sand','Water','Fire','Wood','Ice','Oil','Salt','PackedEarth',
  'ReinforcedConcrete','BroadOak','MeadowGrass'];
const CAMERA_OPTIONS=['Free camera','Follow selected','Overview'];
const cameraControl=state=>state.controls?.find(item=>!item.disabled&&
  JSON.stringify(item.options)===JSON.stringify(CAMERA_OPTIONS));

export function nativeMaterialIds(header) {
  const expected=parseMaterialHeader(header),ids={};
  const body=header.replace(/\/\*[\s\S]*?\*\//g,'').replace(/\/\/[^\n]*/g,'')
    .match(/enum class Material\s*:\s*std::uint8_t\s*\{([\s\S]*?)\};/)?.[1];
  if(!body)throw new Error('Native material enumeration is unavailable');
  for(const row of body.matchAll(/([A-Za-z_]\w*)\s*=\s*(\d+)\s*(?:,|$)/g))
    if(MATERIAL_NAMES.includes(row[1]))ids[row[1]]=Number(row[2]);
  if(MATERIAL_NAMES.some(name=>!Number.isInteger(ids[name])||!expected.validIds.includes(ids[name])))
    throw new Error('A required named native material is unavailable; no numeric substitute is allowed');
  return {slots:expected.slots,ids};
}

// Original Setup-v2 files go through the ordinary chooser and native validation.
// These are small rendered workloads, with no private World or direct bridge call.
export function workloadFixtures(template,M) {
  if(template?.version!==2||!Array.isArray(template.liquid_policy)||
    !Array.isArray(template.actors)||template.actors.length||
    Object.keys(template).some(key=>!ROOT_KEYS.has(key)))
    throw new Error('Interactive workloads require a plain actor-free Setup-v2 downloaded start.');
  const floor=[0,488,512,8,M.ReinforcedConcrete];
  const specimens=[
    {name:'empty',edits:[],description:'Empty 512-square native World.'},
    {name:'sparse',edits:[floor,[220,32,16,16,M.Sand],[276,80,24,24,M.Water]],
      description:'832 initially active Sand/Water cells over a fixed floor.'},
    {name:'mixed-materials',edits:[floor,[40,320,72,64,M.Water],[136,220,48,48,M.Sand],
      [208,352,48,32,M.Oil],[280,384,48,16,M.Wood],[296,368,16,8,M.Fire],
      [352,320,24,24,M.Ice],[400,352,24,24,M.Salt]],
      description:'Bounded Water, Sand, Oil, Wood, Fire, Ice and Salt regions.'},
    {name:'water-granular',edits:[floor,[8,64,8,424,M.ReinforcedConcrete],
      [496,64,8,424,M.ReinforcedConcrete],[24,256,96,160,M.Water],
      [160,304,80,80,M.Sand],[304,432,96,16,M.ReinforcedConcrete]],
      description:'15,360 Water cells interacting with a 6,400-cell Sand bank; not a liquid stress population.'},
    {name:'living-habitat',edits:[floor,[24,440,464,48,M.PackedEarth],
      [128,439,1,1,M.BroadOak],[384,439,1,1,M.MeadowGrass]],
      description:'Small Packed Earth habitat with Broad Oak and Meadow Grass; bounded early growth, not mature-forest evidence.'}
  ];
  return specimens.map(specimen=>{
    const setup=JSON.parse(JSON.stringify(template));
    Object.assign(setup,{extent:[512,512],actors:[],next_id:1,selected:0,
      edits:specimen.edits,source:[],material:M.Sand,brush:8,fire:false});
    return {...specimen,setup};
  });
}

export async function runInteractiveWorkloads({page,report,output,deadline,
  clickControl,setPaused,snapshot,capture,check,setPhase}) {
  const limit=maximum=>({timeout:Math.min(deadline(),maximum)});
  const current=()=>page.evaluate(()=>window.cybersand);
  // The historical sealed package has its own committed application source.
  // The same-checkout gate remains unchanged for ordinary cases.
  const matchedSource=process.env.CYBERSAND_WEB_MATCHED_SOURCE;
  const sourceRoot=new URL('../../',import.meta.url);
  if(matchedSource){
    if(!/^[0-9a-f]{40}$/.test(matchedSource)||matchedSource!==report.build_info.source_commit)
      throw new Error('Explicit matched source must equal the verified application commit');
    const tree=execFileSync('git',['rev-parse',matchedSource+'^{tree}'],{cwd:sourceRoot,encoding:'utf8'}).trim();
    if(tree!==report.build_info.source_tree)throw new Error('Matched source tree differs from verified application tree');
  }
  const readSource=path=>matchedSource
    ?execFileSync('git',['show',matchedSource+':'+path],{cwd:sourceRoot,maxBuffer:8*1024*1024})
    :readFileSync(new URL('../../'+path,import.meta.url));
  const headerPath='native/include/cybersand/material.hpp';
  const header=readSource(headerPath);
  const headerHash=sha256(header),materials=nativeMaterialIds(header.toString('utf8'));
  check('workloads-material-source-matches-native-runtime',
    report.build_info.water_runtime?.native_inputs?.[headerPath]===headerHash,
    {header_sha256:headerHash,slots:materials.slots,named_ids:materials.ids});
  const cameraSourcePath='godot/scripts/shared_workbench.gd';
  const cameraSourceHash=sha256(readSource(cameraSourcePath));
  const geometrySourcePath='godot/scripts/main.gd';
  const geometrySourceHash=sha256(readSource(geometrySourcePath));
  // The wrapper copies this manifest only after verifying the immutable export.
  const application=JSON.parse(readFileSync(join(output,'served-application-source.json'),'utf8'));
  check('workloads-camera-source-matches-served-application',
    application.inputs?.['scripts/shared_workbench.gd']===cameraSourceHash&&
    application.inputs?.['scripts/main.gd']===geometrySourceHash,
    {inputs:[{path:cameraSourcePath,sha256:cameraSourceHash},{path:geometrySourcePath,sha256:geometrySourceHash}],
      scope:'Source-bound Overview action: set_camera(2) requests origin zero and the authored extent. Actual ordinary UI acknowledgement and native retention follow for every fixture.'});
  const evidence={schema:'cybersand-interactive-workloads-v1',scenario_sha256:sourceSha256,
    material_source:{header_sha256:headerHash,slots:materials.slots,named_ids:materials.ids},
    nominal_observation_ms:8000,conditions:[],restored:false,
    sampling_scope:'Native/owner/CPU phase costs are last-completed subsamples at observer cadence, not every tick; overlapping phases must not be summed. RAF has its own sample count/window. WASM bytes are allocated linear capacity, not process RSS.',
    camera_policy:{mode:'Overview',index:2,source_commit:report.build_info.source_commit,source_tree:report.build_info.source_tree,source_binding:matchedSource?'explicit committed application blobs':'same-checkout files',source_path:cameraSourcePath,source_sha256:cameraSourceHash,
      geometry_source_path:geometrySourcePath,geometry_source_sha256:geometrySourceHash,
      scope:'Explicit ordinary camera selection after every import. Earlier default-camera attempts remain separate; their largely offscreen populations do not qualify full-fixture presentation.'},
    scope:'Real rendered Workbench, ordinary authored-file imports, fixed 512-square extent, explicit full-extent Overview camera and inherited Water configuration. Native ticks, browser RAF and process callbacks are separate rates. Hosted software rendering is not owner hardware acceptance; no GPU completion or physical input-to-display latency claim.'};
  report.interactive_workloads=evidence;
  await setPaused(true);
  const downloadClick=await clickControl.prepare(/^Download start/);
  const download=await downloadWithClick({page,report,options:limit(30000),click:downloadClick,label:'workloads-original-start.cybersand'});
  const originalPath=join(output,'workloads-original-start.cybersand');
  await download.saveAs(originalPath);
  const originalBytes=readFileSync(originalPath);
  const template=JSON.parse(originalBytes.toString('utf8'));
  const fixtures=workloadFixtures(template,materials.ids);
  const original=await current();
  evidence.authored_original={file:'workloads-original-start.cybersand',
    bytes:originalBytes.length,sha256:sha256(originalBytes)};
  evidence.original_pacing={physics_hz:original.physics_ticks_per_second,
    max_physics_steps_per_frame:original.max_physics_steps_per_frame};
  evidence.water_policy_sha256=sha256(Buffer.from(JSON.stringify(template.liquid_policy)));

  async function importFile(path,expectedExtent) {
    await setPaused(true);
    const before=await current();
    const click=await clickControl.prepare(/^Import start/);
    const chooser=await fileChooserWithClick({page,report,options:limit(30000),click,label:path});
    await chooser.setFiles(path);
    await page.waitForFunction(({generation,extent})=>window.cybersand.workbench?.ready&&
      window.cybersand.native?.generation>generation&&window.cybersand.main_paused&&
      window.cybersand.native.paused&&!window.cybersand.native.failed&&
      JSON.stringify(window.cybersand.extent)===JSON.stringify(extent),
      {generation:before.native.generation,extent:expectedExtent},limit(90000));
    return current();
  }

  async function frameOverview(condition) {
    const before=await current(),control=cameraControl(before);
    if(!control)throw new Error('The ordinary Workbench camera selector is unavailable');
    const count=before.input_focus?.embedded_window_count??0,started=performance.now();
    if(control.selected!==2){
      await clickControl(/^(Free camera|Follow selected|Overview)$/);
      await page.waitForFunction(previous=>(window.cybersand.input_focus?.embedded_window_count??0)>previous,
        count,limit(30000));
      // A pointer-opened Godot PopupMenu starts unfocused. It has no Home action.
      for(let step=0;step<3;step++)await page.keyboard.press('ArrowDown');
      await page.keyboard.press('Enter');
    }
    await page.waitForFunction(({path,sequence,count})=>{
      const state=window.cybersand;
      return state.observation_clock?.sequence>sequence&&state.workbench?.ready&&
        state.main_paused&&state.native?.paused&&!state.native.failed&&
        (state.input_focus?.embedded_window_count??0)===count&&
        state.controls?.some(item=>item.path===path&&item.selected===2&&item.text==='Overview');
    },{path:control.path,sequence:before.observation_clock.sequence,count},limit(30000));
    const after=await current(),outer=after.world_view_rect;
    if(!Array.isArray(outer)||outer.length!==4||!outer.every(Number.isFinite)||outer[2]<=0||outer[3]<=0)
      throw new Error('The observed camera TextureRect geometry is unavailable or malformed');
    const scale=Math.min(outer[2]/512,outer[3]/512);
    const content=[outer[0]+(outer[2]-512*scale)/2,outer[1]+(outer[3]-512*scale)/2,512*scale,512*scale];
    condition.camera_framing={mode:'Overview',selected:cameraControl(after)?.selected,
      observation_sequence_before:before.observation_clock.sequence,
      observation_sequence_after:after.observation_clock.sequence,
      elapsed_ms:performance.now()-started,outer_texture_rect:outer,
      source_derived_aspect_fitted_content_rect:content,
      owner_before:{generation:before.native.generation,tick:before.native.tick,simulation_revision:before.native.simulation_revision},
      owner_after:{generation:after.native.generation,tick:after.native.tick,simulation_revision:after.native.simulation_revision},
      scope:'Actual visible option acknowledgement and unchanged paused native owner. Content geometry is derived from the source-bound Overview action; world_view_rect itself is the outer TextureRect, not the aspect-fitted content.'};
    check('workload-'+condition.name+'-overview-retains-native-owner',
      ['generation','tick','simulation_revision'].every(key=>before.native[key]===after.native[key])&&
      JSON.stringify(after.extent)==='[512,512]'&&cameraControl(after)?.selected===2,
      condition.camera_framing);
  }

  try {
    for(const fixture of fixtures) {
      const condition={name:fixture.name,description:fixture.description,status:'running'};
      evidence.conditions.push(condition);
      setPhase?.('workload-'+fixture.name+'-import');
      const filename='workload-'+fixture.name+'.cybersand',path=join(output,filename);
      const bytes=Buffer.from(JSON.stringify(fixture.setup)+'\n');
      writeFileSync(path,bytes);
      condition.fixture={file:filename,bytes:bytes.length,sha256:sha256(bytes),
        rectangles:fixture.edits.length,extent:[512,512]};
      const prepareStarted=performance.now();
      const prepared=await importFile(path,[512,512]);
      condition.import_to_observed_ready_ms=performance.now()-prepareStarted;
      check('workload-'+fixture.name+'-source-and-pacing-preserved',
        prepared.physics_ticks_per_second===original.physics_ticks_per_second&&
        prepared.max_physics_steps_per_frame===original.max_physics_steps_per_frame,
        {physics_hz:prepared.physics_ticks_per_second,budget:prepared.max_physics_steps_per_frame});
      await frameOverview(condition);
      await snapshot('workload-'+fixture.name+'-prepared');
      setPhase?.('workload-'+fixture.name+'-running');
      await page.evaluate(()=>{window.__cybersandBrowser.raf=[];});
      const playRequest=performance.now();
      await setPaused(false);
      condition.play_to_observer_ack_upper_bound_ms=performance.now()-playRequest;
      const started=await snapshot('workload-'+fixture.name+'-start');
      const samples=[started];
      let last=started;
      while(last.uptime_ms-started.uptime_ms<8000) {
        const sequence=last.observation_clock?.sequence;
        if(!Number.isInteger(sequence))throw new Error('Monotonic browser observation sequence is unavailable');
        await page.waitForFunction(previous=>window.cybersand.observation_clock?.sequence>previous,
          sequence,limit(30000));
        last=await current();
        samples.push(last);
        if(samples.length>128)throw new Error('Interactive workload observer exceeded its bounded sample capacity');
        if(last.native?.failed)throw new Error('Native World failed during interactive workload '+fixture.name);
      }
      const ended=await snapshot('workload-'+fixture.name+'-end');
      const endObservation=report.observations.at(-1);
      const pauseRequest=performance.now();
      await setPaused(true);
      condition.pause_to_observer_ack_upper_bound_ms=performance.now()-pauseRequest;
      const wallMs=ended.uptime_ms-started.uptime_ms;
      const nativeTicks=ended.native.tick-started.native.tick;
      const processCallbacks=ended.process_frames-started.process_frames;
      const intervals=endObservation.browser.raf_intervals_ms;
      const costs=samples.map(value=>value.host_costs||{});
      Object.assign(condition,{
        wall_ms:wallMs,native_ticks:nativeTicks,process_callbacks:processCallbacks,
        native_ticks_per_second:nativeTicks*1000/wallMs,
        process_callbacks_per_second:processCallbacks*1000/wallMs,
        browser_raf_samples:intervals.length,browser_raf_window_ms:intervals.reduce((a,b)=>a+b,0),
        browser_raf_per_second:intervals.length?1000*intervals.length/intervals.reduce((a,b)=>a+b,0):null,
        browser_frame_time_ms:endObservation.browser.frame_time_ms,
        native_tick_ms:summary(samples.map(value=>value.native.tick_ms)),
        owner_turn_ms:summary(samples.map(value=>value.owner_status?.synchronous_turn_last_ms)),
        process_cpu_ms:summary(costs.map(value=>value.process_last_ms)),
        material_consumption_ms:summary(costs.map(value=>value.material_consumption_last_ms)),
        render_exchange_ms:summary(samples.map(value=>value.native.render_exchange_ms)),
        snapshot_copy_ms:summary(samples.map(value=>value.native.snapshot_copy_ms)),
        observer_cost_ms:summary(samples.map(value=>value.observation_clock?.previous_sample_cost_ms)),
        wasm_linear_memory_bytes:endObservation.browser.wasm_linear_memory_bytes,
        javascript_heap:endObservation.browser.memory,pthread_pool:endObservation.browser.pthread_pool,
        renderer:endObservation.browser.renderer,
        native_worker_participation:ended.native.worker_participation,samples
      });
      const ownerElapsed=ended.owner_status.synchronous_turn_total_ms-started.owner_status.synchronous_turn_total_ms;
      const ownerTurns=ended.owner_status.synchronous_turns-started.owner_status.synchronous_turns;
      condition.whole_window_elapsed_counters={owner_turn_elapsed_ms:ownerElapsed,owner_turn_count:ownerTurns,
        owner_elapsed_ms_per_turn:ownerTurns?ownerElapsed/ownerTurns:null,
        main_process_elapsed_ms:ended.host_costs.process_total_ms-started.host_costs.process_total_ms,
        completed_observer_elapsed_ms:ended.observation_clock.total_completed_sample_cost_ms-started.observation_clock.total_completed_sample_cost_ms,
        scope:'Cumulative elapsed-counter differences over the same start/end window, retaining turns omitted by last-turn subsampling. Not CPU utilization, GPU time, or an additive wall-time partition.'};
      const flowSamples=samples.filter(value=>value.wave_flow?.completed_tick===value.native?.tick&&
        Number.isInteger(value.wave_flow?.workers_observed));
      condition.native_task_claimants_via_wave_status={bound_samples:flowSamples.length,total_samples:samples.length,
        observed_counts:[...new Set(flowSamples.map(value=>value.wave_flow.workers_observed))].sort((a,b)=>a-b),
        scope:'Maximum number of distinct actual task claimants in any one material or Wave dispatch of the completed native tick, exposed through Wave Flow status and bound to the matching snapshot tick. Not Wave-Flow-only participation, worker efficiency, simultaneous concurrency, or allocated browser Worker count.'};
      check('workload-'+fixture.name+'-overview-kept-during-observation',
        samples.every(value=>cameraControl(value)?.selected===2)&&cameraControl(ended)?.selected===2);
      check('workload-'+fixture.name+'-actual-native-progress',nativeTicks>0&&wallMs>=8000&&
        samples.every(value=>value.native.generation===started.native.generation&&!value.native.failed),
        {native_ticks:nativeTicks,wall_ms:wallMs,process_callbacks:processCallbacks});
      await capture('workload-'+fixture.name+'-completed');
      condition.status='passed';
    }
  } catch(error) {
    evidence.failure=error.stack||String(error);
    const active=evidence.conditions.find(value=>value.status==='running');
    if(active){active.status='failed';active.failure=evidence.failure;}
    throw error;
  } finally {
    try {
      setPhase?.('workload-original-restore');
      const restored=await importFile(originalPath,template.extent);
      evidence.restored=JSON.stringify(restored.extent)===JSON.stringify(template.extent)&&
        restored.main_paused&&restored.native.paused&&!restored.native.failed;
      check('workloads-original-authored-start-restored',evidence.restored,
        {extent:restored.extent,generation:restored.native.generation});
    } catch(error) {
      evidence.restore_failure=error.stack||String(error);
      if(!evidence.failure)throw error;
    }
  }
  check('workloads-all-five-rendered-conditions-completed',
    evidence.conditions.length===5&&evidence.conditions.every(value=>value.status==='passed'));
  const resultBytes=Buffer.from(JSON.stringify(evidence,null,2)+'\n');
  writeFileSync(join(output,'interactive-workloads.json'),resultBytes);
  evidence.artifact={file:'interactive-workloads.json',bytes:resultBytes.length,sha256:sha256(resultBytes)};
}
