import {pacingControl,waitForPacingControl} from './workbench_navigation.mjs';
import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {createHash} from 'node:crypto';

const sha256=bytes=>createHash('sha256').update(bytes).digest('hex');
const scenarioSourceSha256=sha256(readFileSync(new URL(import.meta.url)));

export function summary(values) {
  const sorted=values.filter(Number.isFinite).toSorted((a,b)=>a-b);
  if(!sorted.length)return {count:0};
  const percentile=p=>sorted[Math.max(0,Math.ceil(sorted.length*p)-1)];
  return {count:sorted.length,mean:sorted.reduce((a,b)=>a+b,0)/sorted.length,
    p50:percentile(.5),p95:percentile(.95),p99:percentile(.99),max:sorted.at(-1)};
}

// Run on the launcher BEFORE activating Workbench. Private native reference
// Worlds must retire before the independently scoped application measurement.
export async function collectReferencePerformance({page,report,output,deadline,check,setPhase,referenceBudgetMs=720000}) {
  setPhase?.('private-native-reference-performance');
  const started=performance.now();
  const remaining=()=>Math.min(deadline(),Math.max(1,referenceBudgetMs-(performance.now()-started)));
  report.web_reference_contract={maximum_wall_ms:referenceBudgetMs,native_row_maximum_ms:120000,
    deadline_scope:'Separate opt-in reference phase; the ordinary route deadline is neither reset nor enlarged'};
  report.web_reference_partial=[];
  let lastRows=0;
  for(;;) {
    if(performance.now()-started>referenceBudgetMs)throw new Error('Explicit private reference phase budget exhausted');
    const observed=await page.evaluate(()=>({result:window.cybersandPerformanceProbe||null,
      rows:window.cybersandPerformanceRows||[],progress:window.cybersandPerformanceProgress||null}));
    report.web_reference_progress=observed.progress;
    if(observed.rows.length!==lastRows||observed.result) {
      writeFileSync(join(output,'reference-performance-partial.json'),JSON.stringify({
        schema:'cybersand-web-reference-performance-partial-v1',rows:observed.rows,
        progress:observed.progress,result:observed.result},null,2)+'\n');
    }
    while(lastRows<observed.rows.length) {
      const row=observed.rows[lastRows++];
      report.web_reference_partial.push(row);
      check('native-reference-row-'+lastRows,row.ok===true,{requested:row.requested_workers,
        actual:row.actual_workers,side:row.side,ticks:row.ticks,native_ms:row.native_ms,
        maximum_workers_observed:row.maximum_workers_observed,level_hash:row.level_hash});
    }
    if(observed.result) {
      const result=observed.result;
      const bytes=Buffer.from(JSON.stringify(result,null,2)+'\n');
      const filename='reference-performance.json';
      writeFileSync(join(output,filename),bytes);
      report.web_reference_performance={...result,artifact:{file:filename,sha256:sha256(bytes),bytes:bytes.length},
        scenario_sha256:scenarioSourceSha256};
      check('native-reference-performance-completed',result.ok===true&&result.status==='complete',
        {status:result.status,error:result.error,rows:result.rows?.length});
      const counts=report.build_info.profile==='threaded'?[1,2,4,6,0]:[1];
      check('native-reference-profile-and-equal-work',JSON.stringify(result.requested_counts)===JSON.stringify(counts)&&
        result.rows.length===counts.length*2&&result.rows.every(row=>row.ticks===120&&row.warmup_ticks===10&&
          [480,960].includes(row.side)&&row.tick_samples.native_ms.length===120&&row.readback_consistent),
        {counts,rows:result.rows.length});
      check('native-reference-global-worker-setting-preserved',result.global_setting_unchanged===true);
      check('native-reference-bounded-terminal-parity',result.distinct_actual_counts.length<2?
        result.parity===null:result.parity===true,
        {actual_counts:result.distinct_actual_counts,parity:result.parity,
          scope:'Terminal authored-level hash of this reference fixture; not complete dynamic-state replay'});
      return result;
    }
    const sequence=observed.progress?.sequence??-1;
    await page.waitForFunction(previous=>!!window.cybersandPerformanceProbe||
      (window.cybersandPerformanceProgress?.sequence??-1)>previous,sequence,
      {timeout:Math.min(remaining(),180000),polling:250});
  }
}

export async function runPerformanceScenario({page,report,output,deadline,clickControl,
  setPaused,snapshot,capture,check,setPhase,applicationBudgetMs=360000}) {
  const phaseStarted=performance.now();
  const remaining=()=>Math.min(deadline(),Math.max(1,applicationBudgetMs-(performance.now()-phaseStarted)));
  const limit=maximum=>({timeout:Math.min(remaining(),maximum)});
  const current=()=>page.evaluate(()=>window.cybersand);
  const original=await current();
  const originalBudget=original.max_physics_steps_per_frame;
  const originalPhysicsHz=original.physics_ticks_per_second;
  report.web_performance={schema:'cybersand-web-pacing-comparison-v1',scenario_sha256:scenarioSourceSha256,
    conditions:[],nominal_wall_window_ms:8000,maximum_phase_wall_ms:applicationBudgetMs,
    scope:'Ordinary browser Workbench; each condition imports the identical original authored start through the real chooser. Equal initial layout, different completed semantic work over a bounded wall window. These subsampled phase costs and observer-acknowledged controls are not GPU completion, physical display/input latency or owner hardware acceptance.'};
  await setPaused(true);
  const downloadPending=page.waitForEvent('download',limit(30000));
  await clickControl(/^Download start/);
  const download=await downloadPending;
  const startPath=join(output,'performance-authored-start.cybersand');
  await download.saveAs(startPath);
  const startBytes=readFileSync(startPath);
  report.web_performance.authored_start={file:'performance-authored-start.cybersand',
    sha256:sha256(startBytes),bytes:startBytes.length,suggested_filename:download.suggestedFilename()};
  check('performance-original-authored-start-retained',startBytes.length>64&&startBytes.length<64*1024*1024,
    report.web_performance.authored_start);

  async function pacing(steps) {
    const state=await current();
    if(state.max_physics_steps_per_frame===steps)return;
    const index=new Map([[2,0],[1,1],[8,2]]).get(steps);
    if(index===undefined)throw new Error('Unsupported Web pacing choice: '+steps);
    const shown=value=>!!pacingControl(value);
    const controlFrame=async pattern=>{
      const frame=(await current()).process_frames;
      await clickControl(pattern);
      await page.waitForFunction(previous=>window.cybersand.process_frames>previous,frame,limit(30000));
    };
    let tools=false,details=false;
    if(!shown(await current())){
      await controlFrame(/^Tools & settings$/);tools=true;
      if(!shown(await current())){await controlFrame(/^Details$/);details=true;}
    }
    try{
      await waitForPacingControl({page,deadline:remaining,afterSequence:state.observation_clock.sequence});
      // Current grouped Workbench control, selected via the ordinary popup.
      // Native step counts, authored bytes and timing predicates remain exact.
      const before=(await current()).input_focus.embedded_window_count;
      await clickControl(/^(?:Pacing ·|Responsive · 2 catch-up steps$|Input priority · 1 step$|Maximum ticks · 8 steps$)/);
      await page.waitForFunction(count=>window.cybersand.input_focus.embedded_window_count>count,before,limit(30000));
      // Pointer-opened Godot menus begin without a focused row.
      for(let i=0;i<=index;i++)await page.keyboard.press('ArrowDown');
      await page.keyboard.press('Enter');
      await page.waitForFunction(({expected,count})=>window.cybersand.max_physics_steps_per_frame===expected&&
        window.cybersand.input_focus.embedded_window_count===count,{expected:steps,count:before},limit(30000));
    }finally{
      if(details)await controlFrame(/^Details$/);
      if(tools)await controlFrame(/^Paint & save$/);
    }
  }

  for(const steps of [2,1,8]) {
    if(performance.now()-phaseStarted>applicationBudgetMs)throw new Error('Explicit rendered application performance phase budget exhausted');
    setPhase?.('performance-pacing-'+steps+'-restore');
    await setPaused(true);
    const before=await current();
    const chooserPending=page.waitForEvent('filechooser',limit(30000));
    await clickControl(/^Import start/);
    await (await chooserPending).setFiles(startPath);
    await page.waitForFunction(generation=>window.cybersand.workbench?.ready&&
      window.cybersand.native?.generation!==generation&&window.cybersand.main_paused&&
      !window.cybersand.native.failed,before.native.generation,limit(90000));
    await pacing(steps);
    const restored=await snapshot('performance-pacing-'+steps+'-restored');
    check('performance-pacing-'+steps+'-same-fixed-quanta',
      restored.physics_ticks_per_second===originalPhysicsHz&&restored.max_physics_steps_per_frame===steps,
      {physics_hz:restored.physics_ticks_per_second,budget:steps,extent:restored.extent});
    setPhase?.('performance-pacing-'+steps+'-running');
    const playRequest=performance.now();
    await setPaused(false);
    const playAcknowledgedMs=performance.now()-playRequest;
    const started=await snapshot('performance-pacing-'+steps+'-start');
    const samples=[started];
    let last=started;
    while(last.uptime_ms-started.uptime_ms<8000) {
      if(performance.now()-phaseStarted>applicationBudgetMs)throw new Error('Explicit rendered application performance phase budget exhausted');
      const sequence=last.observation_clock?.sequence;
      if(!Number.isFinite(sequence))throw new Error('Monotonic Web observation contract is missing');
      await page.waitForFunction(previous=>window.cybersand.observation_clock?.sequence>previous,
        sequence,limit(30000));
      last=await current();
      samples.push(last);
      if(samples.length>128)throw new Error('Performance observation exceeded its bounded sample capacity');
      if(last.native?.failed)throw new Error('Native failure during pacing measurement');
    }
    const ended=await snapshot('performance-pacing-'+steps+'-end');
    const pauseRequest=performance.now();
    await setPaused(true);
    const pauseAcknowledgedMs=performance.now()-pauseRequest;
    const wallMs=ended.uptime_ms-started.uptime_ms;
    const nativeTicks=ended.native.tick-started.native.tick;
    const callbackFrames=ended.process_frames-started.process_frames;
    const costs=samples.map(sample=>sample.host_costs||{});
    const native=samples.map(sample=>sample.native||{});
    const clocks=samples.map(sample=>sample.observation_clock||{});
    const condition={steps,initial_generation:restored.native.generation,wall_ms:wallMs,
      play_to_observer_acknowledgment_upper_bound_ms:playAcknowledgedMs,
      pause_to_observer_acknowledgment_upper_bound_ms:pauseAcknowledgedMs,
      native_ticks:nativeTicks,process_callbacks:callbackFrames,native_ticks_per_second:nativeTicks*1000/wallMs,
      process_callbacks_per_second:callbackFrames*1000/wallMs,
      native_tick_ms:summary(native.map(sample=>sample.tick_ms)),
      owner_turn_ms:summary(samples.map(sample=>sample.owner_status?.synchronous_turn_last_ms)),
      process_cpu_ms:summary(costs.map(sample=>sample.process_last_ms)),
      material_consumption_ms:summary(costs.map(sample=>sample.material_consumption_last_ms)),
      render_exchange_ms:summary(native.map(sample=>sample.render_exchange_ms)),
      snapshot_copy_ms:summary(native.map(sample=>sample.snapshot_copy_ms)),
      rapier_step_ms:summary(costs.map(sample=>sample.rapier_step_last_ms)),
      observer_completed_cost_ms:summary(clocks.map(sample=>sample.previous_sample_cost_ms)),
      observer_wall_interval_ms:summary(clocks.map(sample=>sample.sample_interval_ms)),
      latest_native_worker_participation:ended.native.worker_participation,
      samples};
    report.web_performance.conditions.push(condition);
    check('performance-pacing-'+steps+'-native-progress-and-lifetime',nativeTicks>0&&wallMs>=8000&&
      samples.every(sample=>sample.native.generation===started.native.generation&&!sample.native.failed),
      {native_ticks:nativeTicks,wall_ms:wallMs,process_callbacks:callbackFrames,
        native_ticks_per_second:condition.native_ticks_per_second,
        process_callbacks_per_second:condition.process_callbacks_per_second});
  }
  await pacing(originalBudget);
  await capture('performance-complete');
  const bytes=Buffer.from(JSON.stringify(report.web_performance,null,2)+'\n');
  writeFileSync(join(output,'application-performance.json'),bytes);
  report.web_performance.artifact={file:'application-performance.json',sha256:sha256(bytes),bytes:bytes.length};
  check('performance-original-pacing-restored',(await current()).max_physics_steps_per_frame===originalBudget,
    {budget:originalBudget});
}
