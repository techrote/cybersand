#!/usr/bin/env node
import {pacingControl,waitForPacingControl} from './workbench_navigation.mjs';
// A controlled presentation experiment. No application/native bridge mutation.
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {resolve,join} from 'node:path';
import {createHash} from 'node:crypto';
import {isDeepStrictEqual} from 'node:util';
import {createRequire} from 'node:module';
import {chromium} from 'playwright';
import {PRESENTATIONS,selectPresentation,requireMainPresentation} from './presentation_selection.mjs';
import {ordinaryBrowserEntryReady} from './browser_entry_readiness.mjs';

const require=createRequire(import.meta.url),args=new Map();
for(let index=2;index<process.argv.length;index+=2)args.set(process.argv[index],process.argv[index+1]);
const output=resolve(args.get('--output')),url=new URL(args.get('--url'));
const timeout=Number(args.get('--timeout-ms')||480000),started=performance.now();
const driver=args.get('--driver'),headed=args.get('--headed')==='true',effects=args.get('--effects')||'auto';
const presentation=args.get('--presentation')||'reference';
if(!PRESENTATIONS.includes(presentation))throw new Error('Unknown presentation contract');
if(!['swiftshader','mesa-gl'].includes(driver)||!['none','auto','required'].includes(effects))throw new Error('Unknown diagnostic condition');
mkdirSync(output,{recursive:true});
const expected=JSON.parse(readFileSync(join(output,'served-build-info.json'),'utf8'));
const sha256=bytes=>createHash('sha256').update(bytes).digest('hex');
const report={schema:'cybersand-browser-render-diagnostic-v1',status:'running',qualification_pass:false,
  application_scope:'Sealed source-matched application. Presentation-only experiment; original smoke qualification is unchanged.',
  measurement_scope:'Observer and Main/native phase costs are subsamples, not GPU completion. RAF, process callbacks and native ticks have separate clocks. Workbench screenshots are deferred until every measurement and resize has finished, so capture cleanup cannot overlap a later viewport arm. Driver comparisons across hosted runners are not matched physical hardware.',
  driver_requested:driver,headed,effects_requested:effects,presentation_requested:presentation,harness_sha256:sha256(readFileSync(new URL(import.meta.url))),
  presentation_selector_sha256:sha256(readFileSync(new URL('presentation_selection.mjs',import.meta.url))),
  entry_readiness_sha256:sha256(readFileSync(new URL('browser_entry_readiness.mjs',import.meta.url))),
  workbench_navigation_sha256:sha256(readFileSync(new URL('workbench_navigation.mjs',import.meta.url))),
  playwright_version:require('playwright/package.json').version,build_info:null,conditions:[],console:[],page_errors:[],request_failures:[],actions:[],screenshots:[]};
const save=()=>writeFileSync(join(output,'report.json'),JSON.stringify(report,null,2)+'\n');
const remaining=()=>Math.max(1,timeout-(performance.now()-started));
async function bounded(promise,label,maximum=60000){
  let timer;
  try{return await Promise.race([promise,new Promise((_,reject)=>{timer=setTimeout(()=>reject(new Error(label+' exceeded its diagnostic budget')),Math.min(maximum,remaining()));})]);}
  finally{clearTimeout(timer);}
}
let browser,page,fixture,originalEffects,viewportChanged=false;
let closing=false,phase='startup',unsettledCapture=false;
const state=()=>bounded(page.evaluate(()=>window.cybersand),'read observer');
function stamp(value){return {generation:value.native?.generation,tick:value.native?.tick,
  simulation_revision:value.native?.simulation_revision,extent:value.extent,paint_actions:value.workbench?.paint_actions};}
function sameOwner(value){
  return value.main_paused===true&&value.native?.paused===true&&!value.native?.failed&&
    isDeepStrictEqual(stamp(value),fixture);
}
async function waitState(predicate,value,maximum=60000){
  return bounded(page.waitForFunction(predicate,value,{timeout:Math.min(maximum,remaining()),polling:250}),'observer predicate',maximum+1000);
}
async function clickVisible(pattern){
  const current=await state(),control=current.controls?.find(item=>pattern.test(item.text)&&!item.disabled);
  if(!control)throw new Error('Ordinary visible control is unavailable: '+pattern);
  const viewport=current.viewport,clip=control.clip_rect||[0,0,...viewport],rect=control.rect;
  const left=Math.max(rect[0],clip[0]),top=Math.max(rect[1],clip[1]);
  const width=Math.min(rect[0]+rect[2],clip[0]+clip[2])-left;
  const height=Math.min(rect[1]+rect[3],clip[1]+clip[3])-top;
  if(width<=0||height<=0)throw new Error('Ordinary control is outside its visible viewport: '+control.text);
  const canvas=await bounded(page.locator('canvas').boundingBox(),'canvas bounds');
  await bounded(page.mouse.click(canvas.x+(left+width/2)*canvas.width/viewport[0],
    canvas.y+(top+height/2)*canvas.height/viewport[1]),'ordinary control click');
  report.actions.push({kind:'ordinary-canvas-control',text:control.text,path:control.path,phase,elapsed_ms:performance.now()-started});save();
  return current;
}
async function snapshot(){
  return bounded(page.evaluate(()=>{
    const canvas=document.querySelector('canvas');let memory=null,pool=null;
    try{memory=engine?.rtenv?.HEAPU8?.buffer?.byteLength??null;const p=engine?.rtenv?.PThread;
      if(p)pool={running:p.runningWorkers?.length??null,unused:p.unusedWorkers?.length??null,pthreads:Object.keys(p.pthreads||{}).length};}catch{}
    return {state:window.cybersand,browser:{raf:window.__cybersandRenderDiagnostic.raf.slice(),
      raf_started_ms:window.__cybersandRenderDiagnostic.started_ms,observed_ms:performance.now(),
      canvas_pixels:canvas?[canvas.width,canvas.height]:null,canvas_css:canvas?{width:canvas.getBoundingClientRect().width,height:canvas.getBoundingClientRect().height}:null,
      window_pixels:[innerWidth,innerHeight],device_pixel_ratio:devicePixelRatio,wasm_linear_memory_bytes:memory,pthread_pool:pool,
      javascript_heap:performance.memory?{used:performance.memory.usedJSHeapSize,total:performance.memory.totalJSHeapSize}:null}};
  }),'presentation snapshot');
}
async function capture(label){
  const began=performance.now();let settled=false;
  try{const file=label+'.png';
    const operation=page.screenshot({path:join(output,file),timeout:Math.min(15000,remaining())})
      .finally(()=>{settled=true;});
    const bytes=await bounded(operation,'diagnostic screenshot',16000);
    report.screenshots.push({label,file,sha256:sha256(bytes),elapsed_ms:performance.now()-began,status:'captured'});
  }catch(error){unsettledCapture=!settled;
    report.screenshots.push({label,status:'unavailable',elapsed_ms:performance.now()-began,
      operation_settled:settled,error:String(error)});}
  save();
  if(unsettledCapture)throw new Error('Screenshot operation did not settle; subsequent measurements and viewport mutations are refused');
}
function viewportMatches(sample,wanted){
  return isDeepStrictEqual(sample.browser.window_pixels,wanted)&&
    isDeepStrictEqual(sample.browser.canvas_pixels,wanted)&&
    isDeepStrictEqual(sample.state.viewport,wanted)&&sample.browser.device_pixel_ratio===1;
}
async function resizeViewport(width,height,maximum=30000){
  if(unsettledCapture)throw new Error('Cannot resize while screenshot cleanup is unresolved');
  const before=await state();viewportChanged=true;
  await bounded(page.setViewportSize({width,height}),'resize browser viewport',maximum);
  report.actions.push({kind:'browser-viewport',pixels:[width,height],phase,elapsed_ms:performance.now()-started});save();
  await waitState(({sequence,width,height})=>{
    const canvas=document.querySelector('canvas'),view=window.cybersand?.viewport;
    return window.cybersand?.observation_clock?.sequence>sequence&&innerWidth===width&&innerHeight===height&&
      canvas?.width===width&&canvas?.height===height&&view?.[0]===width&&view?.[1]===height&&devicePixelRatio===1;
  },{sequence:before.observation_clock.sequence,width,height},maximum);
  const observed=await snapshot();
  if(!sameOwner(observed.state)||!viewportMatches(observed,[width,height]))
    throw new Error('Requested viewport or unchanged native fixture was not observed after resize');
  viewportChanged=width!==1600||height!==1000;
}
async function condition(name,requestedViewport){
  phase=name;
  const item={name,status:'running',requested_viewport:requestedViewport,nominal_window_ms:8000};
  report.conditions.push(item);save();
  try{
    await bounded(page.evaluate(()=>{window.__cybersandRenderDiagnostic.raf=[];window.__cybersandRenderDiagnostic.last=null;
      window.__cybersandRenderDiagnostic.started_ms=performance.now();}),'reset diagnostic RAF window');
    const first=await snapshot(),samples=[first];let last=first;
    if(!sameOwner(first.state))throw new Error('Paused native fixture changed before presentation condition');
    if(!viewportMatches(first,requestedViewport))throw new Error('Requested viewport was not observed before presentation condition');
    while(samples.length<3||last.state.uptime_ms-first.state.uptime_ms<8000){
      await waitState(sequence=>window.cybersand?.observation_clock?.sequence>sequence,last.state.observation_clock.sequence,30000);
      last=await snapshot();samples.push(last);
      if(!sameOwner(last.state))throw new Error('Paused native fixture changed during presentation condition');
      if(!viewportMatches(last,requestedViewport))throw new Error('Observed viewport changed during presentation condition');
      if(samples.length>64)throw new Error('Diagnostic observation capacity exceeded');
    }
    const duration=last.state.uptime_ms-first.state.uptime_ms,callbacks=last.state.process_frames-first.state.process_frames;
    const nativeTicks=last.state.native.tick-first.state.native.tick,raf=last.browser.raf;
    Object.assign(item,{status:'measured',samples,wall_ms:duration,process_callbacks:callbacks,
      process_callbacks_per_second:callbacks*1000/duration,native_ticks:nativeTicks,native_ticks_per_second:nativeTicks*1000/duration,
      raf_sample_count:raf.length,raf_window_ms:raf.reduce((sum,value)=>sum+value,0),
      raf_callbacks_per_second:raf.length?1000*raf.length/raf.reduce((sum,value)=>sum+value,0):null,
      actual_canvas_pixels:last.browser.canvas_pixels,actual_window_pixels:last.browser.window_pixels,
      viewport_request_applied:samples.every(sample=>viewportMatches(sample,requestedViewport)),
      backing_canvas_changed_from_baseline:report.conditions[0]?.actual_canvas_pixels?
        !isDeepStrictEqual(last.browser.canvas_pixels,report.conditions[0].actual_canvas_pixels):false,
      effect_state:{glow:last.state.glow_enabled,vapour:last.state.vapour_trail_enabled},
      palette_shader:last.state.palette_shader,fixture_unchanged:true});
    item.screenshot_scope='No capture during or between measurement arms; final restored baseline capture is separate.';
    save();
  }catch(error){item.status='incomplete';item.error=String(error);save();throw error;}
}
let effectDetailsOpened=false;
async function controlFrame(pattern){
  const before=await clickVisible(pattern);
  await waitState(sequence=>window.cybersand?.observation_clock?.sequence>sequence,
    before.observation_clock.sequence,30000);
  if(!sameOwner(await state()))throw new Error('Control navigation changed the native fixture');
}
async function openEffectControls(){
  const before=await state();
  await controlFrame(/^Tools & settings$/);
  await waitState(()=>window.cybersand?.controls?.some(item=>item.text==='Details'&&!item.disabled),null,30000);
  const current=await state();
  if(!pacingControl(current)){
    await controlFrame(/^Details$/);effectDetailsOpened=true;
  }
  await waitForPacingControl({page,deadline:remaining,afterSequence:before.observation_clock.sequence});
}
async function closeEffectControls(){
  if(effectDetailsOpened){await controlFrame(/^Details$/);effectDetailsOpened=false;}
  await controlFrame(/^Paint & save$/);
}
async function setEffects(glow,vapour){
  await openEffectControls();
  try{
  for(const [key,wanted,label] of [['glow_enabled',glow,/^Glow$/],['vapour_trail_enabled',vapour,/^Vapour trails$/]]){
    const before=await state();if(!sameOwner(before))throw new Error('Fixture changed before effect control');
    if(before[key]===wanted)continue;
    await clickVisible(label);
    await waitState(({key,wanted,sequence})=>window.cybersand?.[key]===wanted&&window.cybersand.observation_clock?.sequence>sequence,
      {key,wanted,sequence:before.observation_clock.sequence},60000);
    if(!sameOwner(await state()))throw new Error('Effect control changed native fixture');
  }
  }finally{await closeEffectControls();}
}
try{
  if(report.playwright_version!=='1.56.1')throw new Error('This diagnostic requires the pinned Playwright1.56.1 package');
  const response=await fetch(new URL('build-info.json',url));report.build_info=await response.json();
  if(!response.ok||!isDeepStrictEqual(report.build_info,expected))throw new Error('Served application identity differs from the independently verified package');
  const requiredHeaders={'cross-origin-opener-policy':'same-origin','cross-origin-embedder-policy':'require-corp','cross-origin-resource-policy':'same-origin'};
  report.served_headers=Object.fromEntries(response.headers);
  if(!Object.entries(requiredHeaders).every(([key,value])=>response.headers.get(key)===value))throw new Error('Required hosting headers are absent');
  const launch={headless:!headed,timeout:60000,args:driver==='swiftshader'
    ?['--no-sandbox','--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-dev-shm-usage']
    :['--no-sandbox','--use-gl=angle','--use-angle=gl','--disable-dev-shm-usage'],
    env:driver==='mesa-gl'?{...process.env,LIBGL_ALWAYS_SOFTWARE:'1'}:undefined};
  report.launch_options={...launch,env:driver==='mesa-gl'?{LIBGL_ALWAYS_SOFTWARE:'1'}:undefined};save();
  browser=await bounded(chromium.launch(launch),'browser launch');report.browser_version=browser.version();
  const context=await browser.newContext({viewport:{width:1600,height:1000},deviceScaleFactor:1,acceptDownloads:true});
  page=await context.newPage();page.setDefaultTimeout(30000);
  page.on('console',message=>{report.console.push({type:message.type(),text:message.text(),phase,elapsed_ms:performance.now()-started});save();});
  page.on('pageerror',error=>{report.page_errors.push({text:String(error),phase});save();});
  page.on('requestfailed',request=>{report.request_failures.push({url:request.url(),failure:request.failure(),phase});save();});
  page.on('crash',()=>{if(!closing){report.browser_crashed=true;save();}});
  await context.addInitScript(()=>{
    window.__cybersandRenderDiagnostic={raf:[],last:null,started_ms:performance.now()};
    const sample=now=>{const r=window.__cybersandRenderDiagnostic;
      if(r.last!==null){r.raf.push(now-r.last);if(r.raf.length>1024)r.raf.shift();}r.last=now;requestAnimationFrame(sample);};
    requestAnimationFrame(sample);
  });
  url.searchParams.set('web_test','1');
  await bounded(page.goto(url.toString(),{waitUntil:'load',timeout:90000}),'load application',91000);
  await waitState(ordinaryBrowserEntryReady,'feature_launcher.tscn',90000);
  report.cold_launcher_ms=performance.now()-started;
  report.rendering=await bounded(page.evaluate(()=>{
    const canvas=document.querySelector('canvas'),gl=canvas?.getContext('webgl2'),ext=gl?.getExtension('WEBGL_debug_renderer_info');
    return {renderer:ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):null,vendor:ext?gl.getParameter(ext.UNMASKED_VENDOR_WEBGL):null,
      webgl_version:gl?.getParameter(gl.VERSION),godot_driver:window.cybersand.rendering_driver};
  }),'actual renderer metadata');
  report.requested_driver_observed=driver==='swiftshader'?/SwiftShader/i.test(report.rendering.renderer||'')
    :/llvmpipe|softpipe/i.test(report.rendering.renderer||'')&&!/SwiftShader/i.test(report.rendering.renderer||'');
  if(!report.requested_driver_observed)throw new Error('Requested software driver was not observed; no replacement driver comparison is allowed');
  await bounded(selectPresentation({page,requested:presentation,deadline:remaining,clickControl:clickVisible,report,save}),'ordinary presentation selection',60000);
  await capture('00-launcher');
  await clickVisible(/Development workbench|Shared Workbench/i);
  await waitState(()=>window.cybersand?.workbench?.ready&&window.cybersand.native?.backend==='native-phased',null,90000);
  let initial=await state();
  if(!initial.main_paused){await clickVisible(/Play \/ Pause/);await waitState(()=>window.cybersand?.main_paused&&window.cybersand.native?.paused,null,60000);initial=await state();}
  fixture=stamp(initial);originalEffects={glow:initial.glow_enabled,vapour:initial.vapour_trail_enabled};
  report.presentation_application=requireMainPresentation(initial,presentation);
  if(!sameOwner(initial)||!isDeepStrictEqual(initial.extent,[512,512])||initial.native.tick!==0||initial.workbench.paint_actions!==0||initial.native.active_blocks!==0)
    throw new Error('Ordinary route did not produce the requested paused empty 512-square fixture');
  report.fixture={...fixture,source:'Ordinary Development Workbench blank start, no private native probes or direct native calls',original_effects:originalEffects};save();
  await condition('01-original-1600x1000',[1600,1000]);
  let effectsAvailable=false;
  if(effects!=='none'){
    await openEffectControls();
    try{
      const controls=(await state()).controls||[];
      effectsAvailable=[/^Glow$/,/^Vapour trails$/].every(pattern=>controls.some(item=>pattern.test(item.text)&&!item.disabled));
    }finally{await closeEffectControls();}
  }
  report.effects_controls={available:effectsAvailable,navigation:effects==='none'?'not-requested':'Tools & settings / Details, then restored Paint & save',
    scope:effectsAvailable?'Actual ordinary Web Workbench checkboxes; all measured conditions restore the baseline Paint & save panel':'No ordinary effect controls observed in this sealed source after applicable tab/Details navigation; no hidden mutation was attempted.'};save();
  if(effects==='required'&&!effectsAvailable)throw new Error('Requested effect experiment lacks actual ordinary controls in this source');
  if(effects!=='none'&&effectsAvailable){
    try{
      for(const [label,glow,vapour] of [['02-effects-on-on',true,true],['03-effects-off-on',false,true],['04-effects-off-off',false,false],['05-effects-on-off',true,false]]){
        if(glow===originalEffects.glow&&vapour===originalEffects.vapour){
          report.effects_baseline_arm={name:label,condition:'01-original-1600x1000'};save();continue;
        }
        phase=label+'-control';await setEffects(glow,vapour);await condition(label,[1600,1000]);
      }
    }finally{phase='effects-restore';await setEffects(originalEffects.glow,originalEffects.vapour);report.effects_restored=true;save();}
    await condition('06-effects-restored',[1600,1000]);
  }
  for(const [label,width,height] of [['07-viewport-1280x800',1280,800],['08-viewport-800x600',800,600],['09-viewport-restored',1600,1000]]){
    phase=label+'-resize';await resizeViewport(width,height);
    await condition(label,[width,height]);
  }
  report.viewport_restored=!viewportChanged&&report.conditions.at(-1).viewport_request_applied&&
    isDeepStrictEqual(report.conditions.at(-1).actual_canvas_pixels,report.conditions[0].actual_canvas_pixels);
  // Retain an ordinary authored fixture when possible. Failure here does not
  // erase the preceding presentation measurements or become a transport pass.
  phase='ordinary-authored-fixture-download';
  try{
    const downloadPending=page.waitForEvent('download',{timeout:Math.min(30000,remaining())})
      .then(value=>({value}),error=>({error}));
    await clickVisible(/^Download start/);
    const downloaded=await bounded(downloadPending,'ordinary authored fixture download',31000);
    if(downloaded.error)throw downloaded.error;
    const fixturePath=join(output,'original-authored-start.cybersand');await downloaded.value.saveAs(fixturePath);
    const fixtureBytes=readFileSync(fixturePath),authored=JSON.parse(fixtureBytes.toString('utf8'));
    if(!isDeepStrictEqual(authored.extent,[512,512])||authored.edits?.length!==0||authored.actors?.length!==0||!sameOwner(await state()))
      throw new Error('Downloaded authored start was not the same empty paused 512 fixture');
    report.authored_fixture={status:'retained',file:'original-authored-start.cybersand',sha256:sha256(fixtureBytes),bytes:fixtureBytes.length};
  }catch(error){report.authored_fixture={status:'unavailable',error:String(error)};}
  phase='final-restored-baseline-capture';await capture('10-final-restored-baseline');
  report.status='completed';
}catch(error){report.status=report.conditions.length?'partial':'failed';report.failure=error.stack||String(error);}
finally{
  if(page&&viewportChanged&&!unsettledCapture&&remaining()>1000){
    try{
      phase='failure-viewport-restoration';await resizeViewport(1600,1000,10000);
      const restored=await snapshot();report.viewport_restored=viewportMatches(restored,[1600,1000]);
      report.failure_restoration={fixture_unchanged:fixture?sameOwner(restored.state):null,canvas_pixels:restored.browser.canvas_pixels};
    }catch(error){report.viewport_restoration_error=String(error);}
  }
  closing=true;report.elapsed_ms=performance.now()-started;save();
  try{if(browser)await bounded(browser.close(),'retire diagnostic browser',10000);}catch(error){report.retirement_error=String(error);save();}
}
console.log(JSON.stringify({schema:report.schema,status:report.status,qualification_pass:false,
  application_source:report.build_info?.source_commit,driver:report.rendering,presentation_requested:presentation,conditions:report.conditions.map(({name,status,wall_ms,process_callbacks_per_second,raf_callbacks_per_second,native_ticks,actual_canvas_pixels,effect_state,error})=>
    ({name,status,wall_ms,process_callbacks_per_second,raf_callbacks_per_second,native_ticks,actual_canvas_pixels,effect_state,error})),failure:report.failure},null,2));
process.exit(report.status==='completed'?0:1);
