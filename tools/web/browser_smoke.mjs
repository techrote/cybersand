#!/usr/bin/env node
import {mkdirSync, writeFileSync, readFileSync, appendFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {createHash} from 'node:crypto';
import {performance} from 'node:perf_hooks';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {chromium, firefox} from 'playwright';
import {PNG} from 'pngjs';
import {runModernFeatureScenarios,runAdvancedFeatureScenarios,runWorldEnvelopeScenarios,runMaterialAuditionScenario,runEngineCaptureScenario,runWaveVisualScenario} from './modern_feature_scenarios.mjs';
import {runPersistenceAdversarialScenarios} from './persistence_adversarial_scenarios.mjs';
import {runPersistentBackupScenarios} from './persistent_backup_scenarios.mjs';
import {runLauncherFeatureScenarios} from './launcher_feature_scenarios.mjs';
import {runBrowserShellScenario} from './browser_shell_scenario.mjs';
import {collectReferencePerformance,runPerformanceScenario} from './performance_scenarios.mjs';
import {runMaterialCatalogueScenario} from './material_catalogue_scenario.mjs';
import {runInteractiveWorkloads} from './interactive_workload_scenarios.mjs';
import {PRESENTATIONS,selectPresentation,requireMainPresentation} from './presentation_selection.mjs';
import {returnToLauncher} from './workbench_navigation.mjs';
import {runCellularArtScenario,runCellularGeneratorScenario,runCellularMaterialsScenario} from './cellular_feature_scenarios.mjs';
import {runCellularStrataScenario} from './cellular_strata_scenario.mjs';

import {installStrataWebGlCpuTiming} from './strata_webgl_cpu_timing.mjs';

const args = new Map();
for (let i=2;i<process.argv.length;i+=2) args.set(process.argv[i],process.argv[i+1]);
const output = resolve(args.get('--output'));
const browserName = args.get('--browser');
const chromiumGraphics = args.get('--chromium-graphics') || 'swiftshader';
if(!['swiftshader','platform-default'].includes(chromiumGraphics))throw new Error('Unknown Chromium graphics mode: '+chromiumGraphics);
if(browserName!=='chromium'&&chromiumGraphics!=='swiftshader')throw new Error('A Chromium graphics mode requires Chromium');
const url = new URL(args.get('--url'));
const timeout = Number(args.get('--timeout-ms') || 300000);
const observeOnly = args.get('--observe-only') === 'true';
const scenario = args.get('--scenario') || 'workbench';
const presentation = args.get('--presentation') || 'reference';
if(!PRESENTATIONS.includes(presentation))throw new Error('Unknown presentation contract: '+presentation);
const withoutIsolation = args.get('--without-isolation') === 'true';
const expectIsolationRefusal = args.get('--expect-isolation-refusal') === 'true';
const skipCoreInteraction = args.get('--skip-core-interaction') === 'true';
const nativeProbeRequested = scenario!=='material-corpus' && scenario!=='performance' && scenario!=='catalogue' && scenario!=='workloads' && !expectIsolationRefusal && args.get('--skip-native-probe') !== 'true';
mkdirSync(output,{recursive:true});
const started = performance.now();
const report = {schema:'cybersand-browser-qualification-v1',status:'running',browser:browserName,
  host:{platform:process.platform,arch:process.arch,node:process.version},headless:args.get('--headed')!=='true',
  qualification_scope:expectIsolationRefusal?'threaded-required-isolation-refusal':observeOnly?'diagnostic-launcher-only':scenario==='persistence'?'ordinary-persistent-areas':scenario==='persistence-adversarial'?'ordinary-two-tab-profile-exclusion-and-transfer':scenario==='persistent-backup'?'ordinary-native-checkpoint-download-independent-restore':scenario==='browser-shell'?'ordinary-browser-controls-focus-fullscreen-files':scenario==='catalogue'?'ordinary-source-bound-material-popup-and-keyboard':scenario==='material-corpus'?'isolated-expanded-material-and-botanical-envelopes':scenario==='performance'?'isolated-native-reference-and-ordinary-pacing-comparison':scenario==='workloads'?'ordinary-rendered-empty-sparse-mixed-water-and-early-living-workloads':scenario==='tools'?'ordinary-generators-materials-strata':scenario==='materials'?'ordinary-material-audition-only':scenario==='engine-capture'?'ordinary-native-physical-engine-capture-download':scenario==='wave-visual'?'ordinary-wave-same-state-camera-visual-discrimination':scenario==='advanced-tools'?'ordinary-architecture-composition':scenario==='envelopes'?'ordinary-1024-2048-world-envelopes':scenario==='goblin'?'isolated-goblin-control-campaign':scenario==='launcher-features'?'ordinary-launcher-native-gameplay-and-exploration':'ordinary-modern-workbench',
  checks:[],observations:[],console:[],page_errors:[],browser_process_events:[],request_failures:[],http_non_success_responses:[],screenshots:[],build_info:null};
report.presentation_requested=presentation;
report.chromium_graphics_requested=browserName==='chromium'?chromiumGraphics:null;
report.graphics_observation_scope='Actual WebGL renderer/vendor are read back in observations[].browser; a requested mode does not establish a backend or hardware acceleration.';
report.native_probe_requested=nativeProbeRequested;
report.native_probe_pacing=args.get('--native-probe-pacing')||'bounded';
if(!['single','bounded'].includes(report.native_probe_pacing))throw new Error('Unknown native probe pacing');
report.native_probe_phases={count:0,last:null,invalid:0,dropped:0,publication:null};
report.requested_isolation_headers=!withoutIsolation;
report.observation_note=args.get('--observation-note')||null;
report.core_interaction={omitted:skipCoreInteraction,reason:skipCoreInteraction?'Explicit feature-debugging omission; no basic brush/file roundtrip pass is claimed':null};
if(skipCoreInteraction)report.qualification_scope+='; basic interaction explicitly omitted';
report.harness_sources=Object.fromEntries(['browser_smoke.mjs','strata_webgl_cpu_timing.mjs','modern_feature_scenarios.mjs','download_click_diagnostics.mjs','material_catalogue_identity.mjs','persistence_adversarial_scenarios.mjs','persistent_backup_scenarios.mjs','launcher_feature_scenarios.mjs','browser_shell_scenario.mjs','performance_scenarios.mjs','material_catalogue_scenario.mjs','interactive_workload_scenarios.mjs','presentation_selection.mjs','workbench_navigation.mjs','cellular_feature_scenarios.mjs','cellular_strata_scenario.mjs'].map(name=>{
  const bytes=readFileSync(new URL(name,import.meta.url));
  writeFileSync(output+'/harness-'+name,bytes);
  return [name,createHash('sha256').update(bytes).digest('hex')];
}));
report.cold_startup_scope=scenario==='material-corpus'||nativeProbeRequested||args.get('--residency-probe')==='true'||args.get('--memory-probe')==='true'
  ?'Observer plus explicitly requested private qualification probes; not ordinary owner startup'
  :'Read-only observer, with no private qualification Worlds';
let closingBrowser=false;
let browser, context, page, phase='startup';
const deadline = () => Math.max(1,timeout-(performance.now()-started));
const save = () => writeFileSync(output+'/report.json',JSON.stringify(report,null,2)+'\n');
const check = (name,ok,detail={}) => { report.checks.push({...detail,name,ok:!!ok}); save(); if(!ok) throw new Error(name); };
const snapshot = async (label,observedPage=page) => {
  const observed = await observedPage.evaluate(()=>{
    const canvas=document.querySelector('canvas'),gl=window.cybersand?canvas?.getContext('webgl2'):null;
    const debug=gl?.getExtension('WEBGL_debug_renderer_info');
    let wasmBytes=null,pthreadPool=null;
    try{
      wasmBytes=engine?.rtenv?.HEAPU8?.buffer?.byteLength??null;
      const pool=engine?.rtenv?.PThread;
      if(pool)pthreadPool={running:pool.runningWorkers?.length??null,unused:pool.unusedWorkers?.length??null,
        finished:pool.finishedThreads?.size??null,pthreads:Object.keys(pool.pthreads||{}).length};
    }catch{}
    return {state:window.cybersand||null,...(window.__cybersandStrataGlTiming?{webgl_cpu_timing:window.__cybersandStrataGlTiming}:{}),browser:{
      raf_intervals_ms:window.__cybersandBrowser.raf.slice(),
      workers_created:window.__cybersandBrowser.workers_created,
      workers_active:window.__cybersandBrowser.workers_active,
      worker_errors:window.__cybersandBrowser.worker_errors.slice(),
      worker_create_events:window.__cybersandBrowser.worker_create_events.slice(),
      worker_count_scope:'created-minus-explicit-terminate is separate from PThread running/unused metadata',
      pthread_pool:pthreadPool,
      memory:performance.memory?{used_js_heap:performance.memory.usedJSHeapSize,total_js_heap:performance.memory.totalJSHeapSize}:null,
      wasm_linear_memory_bytes:wasmBytes,
      memory_scope:'WASM allocated linear capacity and JavaScript heap; neither is native live allocation or process RSS',
      memory_samples:window.__cybersandBrowser.memory_samples.slice(),
      canvas_pixels:canvas?[canvas.width,canvas.height]:null,
      renderer:debug?gl.getParameter(debug.UNMASKED_RENDERER_WEBGL):null,
      vendor:debug?gl.getParameter(debug.UNMASKED_VENDOR_WEBGL):null}};
  });
  const sorted=observed.browser.raf_intervals_ms.toSorted((a,b)=>a-b);
  if(sorted.length)observed.browser.frame_time_ms={samples:sorted.length,
    median:sorted[Math.floor((sorted.length-1)*0.5)],p95:sorted[Math.floor((sorted.length-1)*0.95)],
    p99:sorted[Math.floor((sorted.length-1)*0.99)],maximum:sorted.at(-1)};
  report.observations.push({label,elapsed_ms:performance.now()-started,...observed});save();
  if(observed.state?.native){
    report.presentation_applications||=[];
    report.presentation_applications.push({label,...requireMainPresentation(observed.state,presentation)});save();
  }
  return observed.state;
};
const capture = async (label,observedPage=page) => {
  const file = output+'/'+label+'.png';
  const data = await observedPage.screenshot({path:file,timeout:Math.min(deadline(),60000)});
  const png = PNG.sync.read(data);
  const colors = new Set(); let lit=0;
  for(let i=0;i<png.data.length;i+=4*13){
    const r=png.data[i],g=png.data[i+1],b=png.data[i+2];
    colors.add(((r>>3)<<10)|((g>>3)<<5)|(b>>3));
    if(Math.max(r,g,b)>40) lit++;
  }
  const result={label,file:label+'.png',width:png.width,height:png.height,
    sha256:createHash('sha256').update(data).digest('hex'),colors:colors.size,
    lit_fraction:lit/Math.ceil(png.data.length/(4*13))};
  report.screenshots.push(result);save();return result;
};
const compareWorldPixels = (beforeName,afterName,view,canvas,viewport) => {
  const before=PNG.sync.read(readFileSync(output+'/'+beforeName+'.png'));
  const after=PNG.sync.read(readFileSync(output+'/'+afterName+'.png'));
  if(before.width!==after.width||before.height!==after.height)throw new Error('World witness dimensions changed');
  const left=Math.max(0,Math.ceil(canvas.x+view[0]*canvas.width/viewport[0]));
  const top=Math.max(0,Math.ceil(canvas.y+view[1]*canvas.height/viewport[1]));
  const right=Math.min(after.width,Math.floor(canvas.x+(view[0]+view[2])*canvas.width/viewport[0]));
  const bottom=Math.min(after.height,Math.floor(canvas.y+(view[1]+view[3])*canvas.height/viewport[1]));
  let changed=0;const oldHash=createHash('sha256'),newHash=createHash('sha256');
  for(let y=top;y<bottom;y++){
    const start=(y*after.width+left)*4,end=(y*after.width+right)*4;
    oldHash.update(before.data.subarray(start,end));newHash.update(after.data.subarray(start,end));
    for(let x=left;x<right;x++){
      const offset=(y*after.width+x)*4;
      if(Math.max(...[0,1,2].map(channel=>Math.abs(before.data[offset+channel]-after.data[offset+channel])))>=32)changed++;
    }
  }
  return {rect_pixels:[left,top,right-left,bottom-top],changed_pixels:changed,
    rgb_channel_difference_threshold:32,before_sha256:oldHash.digest('hex'),after_sha256:newHash.digest('hex'),
    scope:'Paused ordinary World region before and after real native paint; pointer moved outside World before capture. Pixel evidence, not a GPU timing fence.'};
};
const waitState = async (predicate,observedPage=page) => observedPage.waitForFunction(predicate,null,{timeout:Math.min(deadline(),90000),polling:250});
const intersectRects = (a,b) => {
  const left=Math.max(a[0],b[0]),top=Math.max(a[1],b[1]);
  return [left,top,Math.max(0,Math.min(a[0]+a[2],b[0]+b[2])-left),Math.max(0,Math.min(a[1]+a[3],b[1]+b[3])-top)];
};
const clickControl = async (pattern,observedPage=page) => {
  // Canvas UI has no DOM locator auto-wait. Allow the real input handler and
  // bounded observer to publish newly opened panels before resolving a target.
  await observedPage.waitForFunction(({source,flags})=>window.cybersand?.controls?.some(item=>
    new RegExp(source,flags).test(item.text)&&!item.disabled&&item.rect?.[2]>0&&item.rect?.[3]>0),
    {source:pattern.source,flags:pattern.flags},{timeout:Math.min(deadline(),20000),polling:250});
  let state = await observedPage.evaluate(()=>window.cybersand);
  let control = state.controls?.find(item=>pattern.test(item.text)&&!item.disabled);
  if(!control) throw new Error('Visible enabled control not found: '+pattern);
  let canvas = await observedPage.locator('canvas').boundingBox();
  // The first recovery export used the explicit 1280x800 staged viewport.
  // Current exports report the actual logical viewport to survive stretch/DPI.
  let viewport = state.viewport || [1280,800];
  // Browser wheel units are not Godot scroll pixels. Large fixed wheel steps
  // can jump a whole page and oscillate across a short target indefinitely.
  // Start with bounded input, then learn the observed displacement per wheel
  // unit. This still uses the ordinary wheel path and read-only control bounds.
  let wheelScaleX=2,wheelScaleY=2;
  for(let attempt=0;attempt<16;attempt++){
    const bounds=control.clip_rect||[0,0,...viewport],cx=control.rect[0]+control.rect[2]/2,cy=control.rect[1]+control.rect[3]/2;
    if(cx>bounds[0]&&cx<bounds[0]+bounds[2]&&cy>bounds[1]&&cy<bounds[1]+bounds[3])break;
    const scroll=intersectRects(control.scroll_rect||bounds,bounds);
    if(scroll[2]<=0||scroll[3]<=0)throw new Error('Control has no visible scroll surface: '+control.text);
    await observedPage.mouse.move(canvas.x+(scroll[0]+scroll[2]*.85)*canvas.width/viewport[0],
      canvas.y+(scroll[1]+scroll[3]/2)*canvas.height/viewport[1]);
    const delta=(center,start,size,scale)=>center>start&&center<start+size?0:
      Math.sign(center-(start+size/2))*Math.min(80,Math.max(8,size*.3),
        Math.max(8,Math.abs(center-(start+size/2))/scale));
    const dx=delta(cx,bounds[0],bounds[2],wheelScaleX),dy=delta(cy,bounds[1],bounds[3],wheelScaleY);
    const beforeRect=[...control.rect];
    await observedPage.mouse.wheel(dx,dy);
    const inputFrame=await observedPage.evaluate(()=>window.cybersand.process_frames);
    await observedPage.waitForFunction(frame=>window.cybersand.process_frames>frame,inputFrame,
      {timeout:Math.min(deadline(),15000)});
    state=await observedPage.evaluate(()=>window.cybersand);viewport=state.viewport||[1280,800];
    control=state.controls?.find(item=>pattern.test(item.text)&&!item.disabled);
    if(!control)throw new Error('Control disappeared while scrolling: '+pattern);
    const movedX=beforeRect[0]-control.rect[0],movedY=beforeRect[1]-control.rect[1];
    if(dx&&movedX/dx>.05)wheelScaleX=Math.min(100,movedX/dx);
    if(dy&&movedY/dy>.05)wheelScaleY=Math.min(100,movedY/dy);
    report.control_scroll_actions||=[];
    report.control_scroll_actions.push({text:control.text,delta:[dx,dy],before_rect:beforeRect,
      after_rect:control.rect,clip_rect:control.clip_rect});
  }
  const [x,y,w,h]=intersectRects(control.rect,control.clip_rect||[0,0,...viewport]);
  if(w<=0||h<=0) throw new Error('Control is clipped outside its actual visible viewport: '+control.text);
  await observedPage.mouse.click(canvas.x+(x+w/2)*canvas.width/viewport[0],canvas.y+(y+h/2)*canvas.height/viewport[1]);
  return control;
};
const selectLauncherPresentation = async (label,selectedPage=page) => selectPresentation({
  page:selectedPage,requested:presentation,deadline,report,save,label,
  clickControl:pattern=>clickControl(pattern,selectedPage),
});
const setPaused = async (wanted,observedPage=page) => {
  const state=await observedPage.evaluate(()=>window.cybersand);
  if(state.main_paused!==wanted)await clickControl(/Play \/ Pause/,observedPage);
  // Controls and native publications cross a frame boundary. Require a fresh
  // observation of BOTH owners, so a stale paused snapshot cannot acknowledge
  // a Play/Pause click before the real input has been processed.
  await observedPage.waitForFunction(({wanted,frame})=>window.cybersand.process_frames>frame&&
    window.cybersand.main_paused===wanted&&window.cybersand.native.paused===wanted,
    {wanted,frame:state.process_frames},{timeout:Math.min(deadline(),60000)});
};

try {
  const identityResponse=await fetch(new URL('build-info.json',url));
  if(!identityResponse.ok)throw new Error('Missing build-info');
  report.served_response_headers=Object.fromEntries(identityResponse.headers);
  report.build_info=await identityResponse.json();
  const isolationHeaders={'cross-origin-opener-policy':'same-origin','cross-origin-embedder-policy':'require-corp',
    'cross-origin-resource-policy':'same-origin'};
  check('server-isolation-header-contract',Object.entries(isolationHeaders).every(([name,value])=>
    withoutIsolation?!identityResponse.headers.has(name):identityResponse.headers.get(name)===value),
    {requested_isolation:!withoutIsolation,headers:report.served_response_headers});
  if(expectIsolationRefusal&&(!withoutIsolation||report.build_info.profile!=='threaded'))throw new Error('Expected isolation refusal requires a threaded export without isolation headers');
  const launch={headless:report.headless,timeout:60000};
  if(args.get('--executable'))launch.executablePath=args.get('--executable');
  if(browserName==='chromium'){
    if(chromiumGraphics==='swiftshader')launch.args=['--no-sandbox','--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-dev-shm-usage'];
    else{
      // Let Chromium select its platform backend. Keep its sandbox enabled;
      // do not waive GPU blocklists or force software/hardware rendering.
      launch.chromiumSandbox=true;
    }
  }
  else launch.firefoxUserPrefs={'webgl.force-enabled':true,'webgl.disabled':false,'gfx.webrender.software':true};
  report.launch_options=launch;
  browser=await ({chromium,firefox}[browserName]).launch(launch);
  report.browser_version=browser.version();
  if(browserName==='chromium'){
    const diagnosticSession=await browser.newBrowserCDPSession();
    diagnosticSession.on('Target.targetCrashed',event=>{report.browser_process_events.push({event:'cdp-target-crashed',...event,phase,elapsed_ms:performance.now()-started});save();});
    await diagnosticSession.send('Target.setDiscoverTargets',{discover:true});
  }
  browser.on('disconnected',()=>{if(!closingBrowser){report.browser_process_events.push({event:'browser-disconnected',phase,elapsed_ms:performance.now()-started});save();}});
  context=await browser.newContext({viewport:{width:1600,height:1000},deviceScaleFactor:1,acceptDownloads:true});
  // Response metadata is diagnostic only. Observe every page in this context,
  // including same-origin contenders, without consuming bodies or changing gates.
  report.http_response_scope='Non-2xx HTTP responses from the browser context; elapsed_ms is relative to this report start, separate from contender scenario clocks. Missing entries do not prove successful transport when the browser supplied no response.';
  context.on('response',response=>{
    const status=response.status();
    if(status>=200&&status<300)return;
    const request=response.request();
    let owner='unattributed',frameError=null;
    try{owner=request.frame().page()===page?'primary':'contender';}
    catch(error){frameError=String(error);}
    report.http_non_success_responses.push({url:response.url(),status,status_text:response.statusText(),
      content_type:response.headers()['content-type']??null,method:request.method(),
      resource_type:request.resourceType(),page:owner,frame_error:frameError,
      phase,elapsed_ms:performance.now()-started});
    save();
  });
  page=await context.newPage();
  for(const event of ['crash','close'])page.on(event,()=>{if(!closingBrowser){
    report.browser_process_events.push({event:'page-'+event,phase,elapsed_ms:performance.now()-started});save();
    // A dead renderer cannot satisfy another observer wait. Close only the
    // already-crashed page so the existing failure path records it promptly.
    if(event==='crash')page.close().catch(()=>{});
  }});
  page.on('console',message=>{
    const line=message.text(), elapsed_ms=performance.now()-started;
    report.console.push({type:message.type(),text:line,phase,elapsed_ms});
    const prefix='WEB_NATIVE_PHASE ', publication='WEB_NATIVE_PUBLICATION ';
    if(nativeProbeRequested&&line.startsWith(prefix)){
      const trace=report.native_probe_phases;
      try{
        const value=JSON.parse(line.slice(prefix.length));
        if(value.schema!=='cybersand-web-native-phase-v1'||!Number.isInteger(value.sequence)||
           value.sequence!==trace.count+1||!Number.isInteger(value.completed)||value.completed<0||
           !Number.isFinite(value.elapsed_usec)||value.elapsed_usec<0||
           (trace.last&&value.elapsed_usec<trace.last.elapsed_usec))throw new Error('phase sequence/clock/identity');
        trace.count++;trace.last=value;
        if(trace.count<=512)appendFileSync(output+'/native-probe-phases.jsonl',JSON.stringify({host_elapsed_ms:elapsed_ms,...value})+'\n');
        else trace.dropped++;
      }catch{trace.invalid++;}
    }else if(nativeProbeRequested&&line.startsWith(publication)){
      try{report.native_probe_phases.publication=JSON.parse(line.slice(publication.length));}catch{report.native_probe_phases.invalid++;}
    }
    if(message.type()==='error')save();
  });
  page.on('pageerror',error=>{report.page_errors.push({text:error.stack||String(error),elapsed_ms:performance.now()-started});save();});
  page.on('requestfailed',request=>report.request_failures.push({url:request.url(),failure:request.failure()}));
  await context.addInitScript(()=>{
    window.__cybersandBrowser={raf:[],workers_created:0,workers_active:0,worker_errors:[],worker_create_events:[],memory_samples:[],worker_constructor_attempts:0,worker_constructor_exceptions:0,worker_constructor_events:[]};
    const OriginalWorker=window.Worker;
    window.Worker=class extends OriginalWorker{
      constructor(...args){
        const observer=window.__cybersandBrowser;
        observer.worker_constructor_attempts++;
        const event={time_ms:performance.now(),outcome:'attempted'};
        if(observer.worker_constructor_events.length<64)observer.worker_constructor_events.push(event);
        try {super(...args);} catch(error){
          observer.worker_constructor_exceptions++;
          event.outcome='exception';
          event.error=String(error).slice(0,320);
          throw error;
        }
        event.outcome='constructed';
        window.__cybersandBrowser.workers_created++;window.__cybersandBrowser.workers_active++;
        window.__cybersandBrowser.worker_create_events.push({time_ms:performance.now(),name:args[1]?.name??'',
          native_probe_terminal:window.cybersandNativeProbe?.terminal??false,
          residency_probe_terminal:window.cybersandResidencyProbe?.terminal??false,memory_probe_terminal:window.cybersandMemoryProbe?.terminal??false});
        this.__counted=true;this.addEventListener('error',event=>window.__cybersandBrowser.worker_errors.push(event.message));}
      terminate(){if(this.__counted){window.__cybersandBrowser.workers_active--;this.__counted=false;}return super.terminate();}
    };
    let previous;
    const sample=now=>{if(previous!==undefined){const rows=window.__cybersandBrowser.raf;rows.push(now-previous);if(rows.length>1800)rows.shift();}previous=now;requestAnimationFrame(sample);};
    requestAnimationFrame(sample);
    setInterval(()=>{
      let bytes=null;try{bytes=engine?.rtenv?.HEAPU8?.buffer?.byteLength??null;}catch{}
      const rows=window.__cybersandBrowser.memory_samples;
      rows.push({time_ms:performance.now(),wasm_linear_memory_bytes:bytes,scene:window.cybersand?.scene??null,
        extent:window.cybersand?.extent??null,generation:window.cybersand?.native?.generation??null});
      if(rows.length>1200)rows.shift();
    },500);
    addEventListener('pointerup',event=>{
      if(event.target instanceof HTMLCanvasElement)window.__cybersandBrowser.last_canvas_pointer_up_ms=performance.now();
    },true);
  });
  if(process.env.CYBERSAND_WEB_STRATA_GL_CPU_TIMING==='1'){
    if(scenario!=='cellular-strata'||report.build_info.profile!=='compat')throw new Error('WebGL CPU timing is a separate compatibility STRATA diagnostic only');
    report.webgl_cpu_timing_scope='Instrumented main-thread WebGL2 synchronous API wall times; no GPU fences or additional GL queries. Instrumentation overhead is not an ordinary qualification or hardware benchmark.';
    await installStrataWebGlCpuTiming(context);
  }
  url.searchParams.set('web_test','1');
  if(scenario==='performance')url.searchParams.set('web_performance_test','1');
  if(scenario==='material-corpus')url.searchParams.set('web_material_corpus_test','1');
  if(scenario==='goblin')url.pathname=new URL('goblin.html',url).pathname;
  if(nativeProbeRequested){url.searchParams.set('web_native_test','1');url.searchParams.set('web_native_pacing',report.native_probe_pacing);}
  if(args.get('--render-quality'))url.searchParams.set('render_quality',args.get('--render-quality'));
  if(args.get('--residency-probe')==='true')url.searchParams.set('web_residency_test','1');
  if(args.get('--memory-probe')==='true')url.searchParams.set('web_memory_test','1');
  const cold=performance.now();
  await page.goto(url.toString(),{waitUntil:'load',timeout:Math.min(deadline(),90000)});
  if(expectIsolationRefusal){
    phase='expected-isolation-refusal';
    report.presentation_selection={requested:presentation,status:'not-initialized',scope:'Required isolation refusal occurs before any application or presentation UI; the requested presentation is untested in this case.'};
    await page.waitForFunction(()=>{
      const notice=document.querySelector('#status-notice');
      return notice&&notice.getBoundingClientRect().height>0&&/SharedArrayBuffer|Cross Origin Isolation|cross.origin.isolat/i.test(notice.textContent);
    },null,{timeout:Math.min(deadline(),30000)});
    report.startup_refusal=await page.evaluate(()=>({notice:document.querySelector('#status-notice').textContent,
      cross_origin_isolated:crossOriginIsolated,shared_array_buffer:typeof SharedArrayBuffer!=='undefined',
      application_started:!!window.cybersand,workers_created:window.__cybersandBrowser.workers_created}));
    check('threaded-required-isolation-refused-before-application',
      report.startup_refusal.cross_origin_isolated===false&&!report.startup_refusal.application_started&&
      report.startup_refusal.workers_created===0,{refusal:report.startup_refusal});
    await capture('01-threaded-isolation-required');
    check('no-unhandled-browser-exception-on-expected-refusal',report.page_errors.length===0,{errors:report.page_errors});
    report.status='expected-refusal';
  }else{
  if(scenario==='goblin')await waitState(()=>window.cybersand?.scene?.endsWith('goblin.tscn')&&window.cybersand.process_frames>4);
  else await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn') && window.cybersand.process_frames>4);
  report[scenario==='goblin'?'cold_goblin_ms':'cold_launcher_ms']=performance.now()-cold;
  const launcher=await snapshot(scenario==='goblin'?'cold-goblin':'cold-launcher');
  check('real-browser-native-extension-available',launcher.capabilities.native_available);
  check(withoutIsolation?'compatibility-works-without-isolation-headers':'cross-origin-isolated',
    launcher.capabilities.cross_origin_isolated===!withoutIsolation);
  if(scenario==='performance')report.cold_startup_scope='Includes isolated native reference startup; not a normal product cold-load comparison';
  if(scenario==='goblin'){
    if(presentation!=='reference')throw new Error('The isolated Goblin route does not expose Workbench presentation selection');
    report.presentation_selection={requested:presentation,status:'not-applicable',scope:'Isolated Goblin route; no Workbench presentation selection.'};
  }else{
    await selectLauncherPresentation('initial-launcher');
    await snapshot('launcher-presentation-selected');
  }
  const launcherImage=await capture('01-launcher');
  check(scenario==='goblin'?'isolated-goblin-visible-rendered-pixels':'launcher-visible-rendered-pixels',launcherImage.colors>=20&&launcherImage.lit_fraction>0.01,launcherImage);
  if(nativeProbeRequested){
    phase='native-probe';
    await waitState(()=>window.cybersandNativeProbe?.terminal===true);
    report.native_probe=await page.evaluate(()=>window.cybersandNativeProbe);
    check('real-wasm-authority-parity-rejection-lifecycle',report.native_probe.ok,{failures:report.native_probe.failures});
    if(report.native_probe.phase_trace){
      const trace=report.native_probe_phases;
      check('native-probe-phase-custody',trace.invalid===0&&trace.dropped===0&&trace.count===report.native_probe.phase_trace.sequence&&trace.last?.phase==='terminal-report-ready',{trace});
      check('native-probe-material-pacing-identity',report.native_probe.material_sample?.pacing?.batch===(report.native_probe_pacing==='single'?1:4),{pacing:report.native_probe.material_sample?.pacing});
    }
    phase='startup';
  }else report.native_probe={omitted:true,reason:args.get('--skip-native-probe')==='true'?'Explicit --skip-native-probe; this run makes no private-probe pass claim':'The selected independent route requests no private native probe; no private-probe pass is claimed'};
  if(args.get('--residency-probe')==='true'){
    await waitState(()=>window.cybersandResidencyProbe?.terminal===true);
    report.residency_probe=await page.evaluate(()=>window.cybersandResidencyProbe);
    check('real-wasm-prefetch-cancellation-residency-lifecycle',report.residency_probe.ok,{failures:report.residency_probe.failures});
    await snapshot('resident-owner-lifecycle-completed');
  }
  if(args.get('--memory-probe')==='true'){
    await waitState(()=>window.cybersandMemoryProbe?.terminal===true);
    report.memory_probe=await page.evaluate(()=>window.cybersandMemoryProbe);
    check('real-wasm-512-1024-2048-native-and-render-envelopes',report.memory_probe.ok,{failures:report.memory_probe.failures});
    await snapshot('native-world-envelope-completed');
  }
  if(observeOnly){report.status='diagnostic-only';}
  else if(scenario==='material-corpus') {
    phase='isolated-material-corpus';
    report.core_interaction={omitted:true,reason:'Private native corpus; ordinary Workbench routes remain separate and unchanged'};
    await page.waitForFunction(()=>window.cybersandMaterialCorpus?.terminal===true,null,{timeout:Math.min(deadline(),1000000),polling:250});
    report.material_corpus=await page.evaluate(()=>window.cybersandMaterialCorpus);
    save();
    check('expanded-material-and-botanical-native-corpus',report.material_corpus.ok,{failures:report.material_corpus.failures});
    check('material-corpus-no-browser-runtime-exceptions',report.page_errors.length===0,{errors:report.page_errors});
    const errors=report.console.filter(item=>item.type==='error'&&!/favicon\.ico.*404/.test(item.text));
    check('material-corpus-no-engine-browser-console-errors',errors.length===0,{errors});
    await snapshot('material-corpus-retired');
    report.status='passed';
  }
  else if(scenario==='launcher-features') {
    report.core_interaction={omitted:true,reason:'Separate launcher gameplay campaign; no ordinary Workbench brush/file roundtrip claim'};
    await runLauncherFeatureScenarios({page,report,output,deadline,
      clickControl,waitState,snapshot,capture,check,setPhase:value=>{phase=value;}});
    check('launcher-features-no-browser-runtime-exceptions',report.page_errors.length===0,{errors:report.page_errors});
    const errors=report.console.filter(item=>item.type==='error'&&!/favicon\.ico.*404/.test(item.text));
    check('launcher-features-no-engine-browser-console-errors',errors.length===0,{errors});
    report.status='passed';
  }
  else if(scenario==='goblin') {
    phase='isolated-goblin-campaign';
    report.goblin_bootstrap=await page.evaluate(()=>window.CyberSandGoblinBootstrap);
    check('goblin-exclusive-disposable-filesystem-admitted',launcher.capabilities.isolated_developer_scope===true&&
      launcher.goblin?.launch?.ok===true&&launcher.goblin.launch.profile.persistent===false&&
      launcher.goblin.launch.launch.policy==='CONTROL'&&launcher.goblin.launch.launch.budget===16,
      {launch:launcher.goblin?.launch,bootstrap:report.goblin_bootstrap});
    await clickControl(/^Start$/);
    await waitState(()=>window.cybersand.goblin.running||window.cybersand.goblin.state!=='idle');
    await snapshot('goblin-control-started');
    await page.waitForFunction(()=>window.cybersand.goblin.running===false&&window.cybersand.goblin.state!=='idle',null,
      {timeout:Math.min(deadline(),240000)});
    const finished=await snapshot('goblin-control-terminal');
    check('goblin-control-budget-completed',finished.goblin.termination==='budget_complete'&&
      finished.goblin.attempted===16&&finished.goblin.error==='',{goblin:finished.goblin});
    await capture('02-goblin-completed');
    const pending=page.waitForEvent('download',{timeout:Math.min(deadline(),30000)});
    await clickControl(/^Download current transcript$/);
    const download=await pending,transcriptPath=output+'/goblin-transcript.json';
    await download.saveAs(transcriptPath);
    const bytes=readFileSync(transcriptPath),tape=JSON.parse(bytes.toString('utf8'));
    report.goblin_transcript={file:'goblin-transcript.json',bytes:bytes.length,
      sha256:createHash('sha256').update(bytes).digest('hex'),header:tape.header,summary:tape.summary};
    check('goblin-original-browser-transcript-downloaded',tape.header?.evidence_kind==='browser_web'&&
      tape.header.provenance.source_commit===report.build_info.source_commit&&bytes.length<32*1024*1024,
      report.goblin_transcript);
    const verified=spawnSync(process.env.CYBERSAND_BROWSER_PYTHON||'python',[
      fileURLToPath(new URL('../gip014/verify_transcript.py',import.meta.url)),transcriptPath],
      {encoding:'utf8',timeout:60000,maxBuffer:8*1024*1024});
    writeFileSync(output+'/goblin-transcript-verification.txt',(verified.stdout||'')+(verified.stderr||''));
    check('goblin-independent-original-transcript-verifier',verified.status===0,{status:verified.status,error:verified.error?.message});
    report.goblin_storage_observation=await page.evaluate(async()=>({
      databases:typeof indexedDB.databases==='function'?(await indexedDB.databases()).map(database=>database.name):null,
      isolated:window.CyberSandGoblinBootstrap?.isolated_memfs===true}));
    check('goblin-no-persistent-area-database-opened',report.goblin_storage_observation.databases===null||
      !report.goblin_storage_observation.databases.includes('cybersand-native-profiles-v1'),report.goblin_storage_observation);
    phase='intentional-reload';
    await page.keyboard.press('F2');
    await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn')&&window.cybersand.process_frames>4);
    const product=await snapshot('goblin-exit-fresh-product-page');
    check('goblin-exit-recreates-normal-product-page',product.capabilities.isolated_developer_scope===false);
    const isTeardown=item=>browserName==='firefox'&&item.phase==='intentional-reload'&&
      item.text==='[JavaScript Error: "InvalidStateError: Navigated away from page"]';
    report.navigation_teardown_messages=report.console.filter(isTeardown);
    const errors=report.console.filter(item=>item.type==='error'&&!/favicon\.ico.*404/.test(item.text)&&!isTeardown(item));
    check('no-browser-runtime-exceptions',report.page_errors.length===0,{count:report.page_errors.length});
    check('no-engine-browser-console-errors',errors.length===0,{errors});
    report.status='passed';
  }
  else if(scenario==='persistence-adversarial'||scenario==='persistence-runtime-refusal'||scenario==='persistence-runtime-retirement-diagnostic') {
    const orderlyRetirementDiagnostic=scenario==='persistence-runtime-retirement-diagnostic';
    const runtimeRefusalPolicy=scenario!=='persistence-adversarial';
    if(runtimeRefusalPolicy){
      report.qualification_scope=orderlyRetirementDiagnostic?'Diagnostic direct Engine.requestQuit after acknowledged save, not an ordinary product action or original immediate transfer pass':'Firefox Threaded single-runtime refusal and durable native owner transfer; not simultaneous two-VM execution';
      check('runtime-refusal-policy-target',browserName==='firefox'&&report.build_info.profile==='threaded');
    }
    page=await runPersistenceAdversarialScenarios({page,context,url,report,output,deadline,runtimeRefusalPolicy,orderlyRetirementDiagnostic,
      clickControl,setPaused,waitState,snapshot,capture,check,selectLauncherPresentation,setPhase:value=>{phase=value;}});
    check('no-browser-runtime-exceptions',report.page_errors.length===0,{count:report.page_errors.length});
    const errors=report.console.filter(item=>item.type==='error'&&!/favicon\.ico.*404/.test(item.text)&&item.expected_refusal!==true);
    check('no-engine-browser-console-errors',errors.length===0,{errors});
    report.status='passed';
  }
  else if(scenario==='persistent-backup') {
    report.core_interaction={omitted:true,reason:'Separate evolved native checkpoint transport campaign; no ordinary Workbench authored-start roundtrip claim'};
    await runPersistentBackupScenarios({page,report,output,deadline,
      clickControl,setPaused,snapshot,capture,check,selectLauncherPresentation,setPhase:value=>{phase=value;}});
    check('no-browser-runtime-exceptions',report.page_errors.length===0,{count:report.page_errors.length});
    const isTeardown=item=>browserName==='firefox'&&item.phase==='intentional-reload'&&
      item.text==='[JavaScript Error: "InvalidStateError: Navigated away from page"]';
    report.navigation_teardown_messages=report.console.filter(isTeardown);
    const errors=report.console.filter(item=>item.type==='error'&&!/favicon\.ico.*404/.test(item.text)&&!isTeardown(item));
    check('no-engine-browser-console-errors',errors.length===0,{errors});
    report.status='passed';
  }
  else if(scenario==='persistence') {
    phase='ordinary-persistence';
    await clickControl(/^Persistent areas/);
    await waitState(()=>window.cybersand?.persistent_areas&&(!window.cybersand.persistent_areas.busy||window.cybersand.persistent_areas.quarantined));
    const opened=await snapshot('persistent-open');
    check('three-native-areas-opened-from-durable-profile',opened.persistent_areas.ready&&!opened.persistent_areas.quarantined,{status:opened.persistent_areas});
    check('persistent-profile-is-separated-by-runtime',opened.persistent_areas.browser_profile===report.build_info.profile&&
      opened.persistent_areas.profile.endsWith('-web-'+report.build_info.profile),
      {browser_profile:opened.persistent_areas.browser_profile,profile:opened.persistent_areas.profile});
    await setPaused(true);
    await capture('02-persistent-open');
    const initial=await snapshot('persistent-before-brush');
    const canvas=await page.locator('canvas').boundingBox(),view=initial.world_view_rect,viewport=initial.viewport;
    check('persistent-canvas-visible',view&&view[2]>100&&view[3]>100,{view});
    const x=canvas.x+(view[0]+view[2]*0.53)*canvas.width/viewport[0];
    const y=canvas.y+(view[1]+view[3]*0.42)*canvas.height/viewport[1];
    await page.mouse.move(x,y);await page.mouse.down();await page.mouse.move(x+45,y+9,{steps:5});await page.mouse.up();
    await page.waitForFunction(revision=>window.cybersand.native.simulation_revision>revision,initial.native.simulation_revision,{timeout:Math.min(deadline(),60000)});
    await snapshot('persistent-painted');await capture('03-persistent-painted');
    await setPaused(false);
    const playing=await snapshot('persistent-running');
    await page.waitForFunction(tick=>window.cybersand.native.tick>tick+8,playing.native.tick,{timeout:Math.min(deadline(),60000)});
    await setPaused(true);
    const progressed=await snapshot('persistent-progressed');
    check('persistent-native-game-time-progresses',progressed.native.tick>playing.native.tick+8,{ticks:progressed.native.tick-playing.native.tick});
    await clickControl(/^Save all areas$/);
    await page.waitForFunction(revision=>window.cybersand.persistent_areas.ready&&!window.cybersand.persistent_areas.busy&&
      window.cybersand.persistent_areas.durable_generation>revision,initial.persistent_areas.durable_generation,{timeout:Math.min(deadline(),120000)});
    const saved=await snapshot('persistent-durable-save');
    check('native-profile-acknowledges-durable-generation',saved.persistent_areas.durable_generation>initial.persistent_areas.durable_generation,{status:saved.persistent_areas});
    await clickControl(/^B ·/);
    await waitState(()=>window.cybersand.persistent_areas.ready&&!window.cybersand.persistent_areas.busy&&window.cybersand.persistent_areas.active_area==='b');
    await snapshot('persistent-travel-b');await capture('04-persistent-area-b');
    await clickControl(/^A ·/);
    await waitState(()=>window.cybersand.persistent_areas.ready&&!window.cybersand.persistent_areas.busy&&window.cybersand.persistent_areas.active_area==='a');
    const returned=await snapshot('persistent-return-a');
    check('resident-area-travel-retains-authoritative-time',returned.persistent_areas.accounted_tick>=saved.persistent_areas.accounted_tick,{before:saved.persistent_areas.accounted_tick,after:returned.persistent_areas.accounted_tick});
    const retainedRecords=returned.persistent_manifest.areas;
    await clickControl(/^Save & Menu$/);
    await waitState(()=>window.cybersand.scene?.endsWith('feature_launcher.tscn'));
    await snapshot('persistent-owner-closed');
    phase='intentional-reload';
    const reopenUrl=new URL(page.url());
    for(const key of ['web_native_test','web_residency_test','web_memory_test','web_performance_test'])reopenUrl.searchParams.delete(key);
    await page.goto(reopenUrl.toString(),{waitUntil:'load',timeout:Math.min(deadline(),90000)});
    await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn')&&window.cybersand.process_frames>4);
    phase='persistent-reopen';
    await selectLauncherPresentation('persistent-fresh-vm-reopen');
    await clickControl(/^Persistent areas/);
    await waitState(()=>window.cybersand?.persistent_areas&&(!window.cybersand.persistent_areas.busy||window.cybersand.persistent_areas.quarantined));
    const restored=await snapshot('persistent-restored-after-page-reload');
    check('fresh-wasm-session-restores-native-profile',restored.persistent_areas.ready&&!restored.persistent_areas.quarantined&&
      restored.persistent_areas.session_id===saved.persistent_areas.session_id&&
      restored.persistent_areas.durable_generation>=saved.persistent_areas.durable_generation&&
      restored.persistent_areas.accounted_tick>=saved.persistent_areas.accounted_tick,{status:restored.persistent_areas});
    for(const area of ['a','b','c']){
      const before=retainedRecords[area],after=restored.persistent_manifest.areas[area];
      check('restored-native-checkpoint-identity-'+area,before.native_sha256===after.native_sha256&&
        before.physical_hash===after.physical_hash&&before.completed_tick===after.completed_tick,
        {before,after});
    }
    await capture('05-persistent-restored');
    await clickControl(/^Save & Menu$/);await waitState(()=>window.cybersand.scene?.endsWith('feature_launcher.tscn'));
    check('no-browser-runtime-exceptions',report.page_errors.length===0,{count:report.page_errors.length});
    const isTeardown=item=>browserName==='firefox'&&item.phase==='intentional-reload'&&
      item.text==='[JavaScript Error: "InvalidStateError: Navigated away from page"]';
    report.navigation_teardown_messages=report.console.filter(isTeardown);
    const errors=report.console.filter(item=>item.type==='error'&&!/favicon\.ico.*404/.test(item.text)&&!isTeardown(item));
    check('no-engine-browser-console-errors',errors.length===0,{errors});
    report.status='passed';
  }
  else {
    if(scenario==='performance')await collectReferencePerformance({page,report,output,deadline,check,setPhase:value=>{phase=value;}});
    phase='ordinary-workbench';
    const launchAt=performance.now();
    const clicked=await clickControl(/Development workbench|Shared Workbench/i);
    await waitState(()=>window.cybersand?.native&&window.cybersand.scene?.endsWith('main.tscn')&&
      (window.cybersand.workbench?window.cybersand.workbench.ready:window.cybersand.native.generation>=2));
    report.launcher_to_workbench_ms=performance.now()-launchAt;
    let workbench=await snapshot('workbench-open');
    report.presentation_application=requireMainPresentation(workbench,presentation);save();
    check('shared-modern-workbench-opened',workbench.feature==='shared_workbench'||workbench.scene.endsWith('main.tscn'),{clicked});
    check('authoritative-native-backend',/native/i.test(workbench.native.backend),{backend:workbench.native.backend});
    check('native-startup-not-failed',!workbench.native.failed&&(!workbench.worker_start_error),{native:workbench.native,start_error:workbench.worker_start_error});
    check('profile-worker-policy',report.build_info.profile==='threaded'?workbench.native.worker_capacity>=1:workbench.native.worker_capacity===1,{actual:workbench.native.worker_capacity});
    await setPaused(true);
    const image=await capture('02-workbench-paused');
    check('workbench-visible-rendered-pixels',image.colors>=20&&image.lit_fraction>0.01,image);
    if(!skipCoreInteraction){
    const clickBefore=await snapshot('before-single-brush-click');
    const clickCanvas=await page.locator('canvas').boundingBox(),clickView=clickBefore.world_view_rect;
    const clickX=clickCanvas.x+(clickView[0]+clickView[2]*0.66)*clickCanvas.width/clickBefore.viewport[0];
    const clickY=clickCanvas.y+(clickView[1]+clickView[3]*0.55)*clickCanvas.height/clickBefore.viewport[1];
    await page.mouse.click(clickX,clickY,{delay:40});
    await page.waitForFunction(({revision,generation})=>window.cybersand.native.generation===generation&&
      window.cybersand.native.simulation_revision>revision&&
      window.cybersand.last_uploaded_revision>=window.cybersand.native.simulation_revision,
      {revision:clickBefore.native.simulation_revision,generation:clickBefore.native.generation},
      {timeout:Math.min(deadline(),60000)});
    const clickPresented=await page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(()=>resolve({
      released_ms:window.__cybersandBrowser.last_canvas_pointer_up_ms,observed_ms:performance.now(),
      native_revision:window.cybersand.native.simulation_revision,submitted_revision:window.cybersand.last_uploaded_revision,
      submitted_serial:window.cybersand.last_uploaded_render_snapshot_serial})))));
    report.single_brush_click={...clickPresented,
      release_to_submission_and_two_raf_upper_bound_ms:clickPresented.observed_ms-clickPresented.released_ms,
      scope:'Real pointer release through native revision and CPU render submission, then two browser RAF callbacks; 500 ms state sampling, not a GPU fence or physical display measurement'};
    check('single-click-native-and-render-submission-observed',Number.isFinite(report.single_brush_click.release_to_submission_and_two_raf_upper_bound_ms)&&
      clickPresented.submitted_revision>clickBefore.native.simulation_revision,report.single_brush_click);
    const before=await snapshot('before-brush');
    const canvas=await page.locator('canvas').boundingBox();
    const brushAt=performance.now();
    await page.mouse.move(canvas.x+canvas.width*0.51,canvas.y+canvas.height*0.40);
    await page.mouse.down();
    await page.mouse.move(canvas.x+canvas.width*0.60,canvas.y+canvas.height*0.42,{steps:12});
    await page.mouse.up();
    await page.waitForFunction(revision=>(window.cybersand?.native?.simulation_revision??-1)>revision,before.native.simulation_revision,{timeout:Math.min(deadline(),30000)});
    report.brush_to_observed_revision_upper_bound_ms=performance.now()-brushAt;
    const painted=await snapshot('after-real-pointer-brush');
    check('real-pointer-changed-native-authority',painted.native.simulation_revision>before.native.simulation_revision);
    await page.mouse.move(5,5);
    await page.waitForFunction(frame=>window.cybersand.process_frames>frame,painted.process_frames,
      {timeout:Math.min(deadline(),15000)});
    await capture('03-painted');
    report.world_paint_pixels=compareWorldPixels('02-workbench-paused','03-painted',
      intersectRects(clickBefore.world_view_rect,painted.world_view_rect),canvas,painted.viewport);
    check('native-paint-visible-in-world-pixels',report.world_paint_pixels.changed_pixels>=64,report.world_paint_pixels);
    const downloadPending=page.waitForEvent('download',{timeout:Math.min(deadline(),30000)});
    await clickControl(/^Download start/);
    const download=await downloadPending;
    const authoredPath=output+'/authored-start.cybersand';
    await download.saveAs(authoredPath);
    const authoredBytes=readFileSync(authoredPath);
    report.authored_start={file:'authored-start.cybersand',name:download.suggestedFilename(),bytes:authoredBytes.length,
      sha256:createHash('sha256').update(authoredBytes).digest('hex')};
    check('ordinary-authored-start-download',authoredBytes.length>64&&authoredBytes.length<64*1024*1024,report.authored_start);
    await setPaused(false);
    await page.evaluate(()=>{window.__cybersandBrowser.raf=[];});
    const running=await snapshot('running-start');
    await page.waitForFunction(tick=>(window.cybersand?.native?.tick??-1)>tick+8,running.native.tick,{timeout:Math.min(deadline(),60000)});
    await page.waitForTimeout(Math.min(5000,deadline()));
    const progressed=await snapshot('running-progression');
    const sampleMs=progressed.uptime_ms-running.uptime_ms;
    const runningObservation=report.observations.findLast(row=>row.label==='running-start');
    const progressedObservation=report.observations.at(-1);
    const intervals=progressedObservation.browser.raf_intervals_ms;
    report.running_measurement={scope:'Ordinary painted World, fixed native quanta; read-only observer snapshots are sampled approximately every 500ms. Process/RAF rates are observed host scheduling rates, not hardware scanout.',
      sampled_uptime_delta_ms:sampleMs,wall_observation_delta_ms:progressedObservation.elapsed_ms-runningObservation.elapsed_ms,
      native_tick_delta:progressed.native.tick-running.native.tick,
      mean_native_ticks_per_second:sampleMs>0?(progressed.native.tick-running.native.tick)*1000/sampleMs:null,
      process_frame_delta:progressed.process_frames-running.process_frames,
      mean_process_frames_per_second:sampleMs>0?(progressed.process_frames-running.process_frames)*1000/sampleMs:null,
      browser_raf_samples:intervals.length,browser_raf_per_second:intervals.length?1000*intervals.length/intervals.reduce((total,value)=>total+value,0):null,
      final_native_turn_ms:progressed.native.tick_ms,final_observer_native_tps:progressed.native.ticks_per_second,
      renderer:progressedObservation.browser.renderer,frame_time_ms:progressedObservation.browser.frame_time_ms,
      wasm_linear_memory_bytes:progressedObservation.browser.wasm_linear_memory_bytes,pthread_pool:progressedObservation.browser.pthread_pool};
    check('native-ticks-actually-progress',progressed.native.tick>running.native.tick+8&&!progressed.native.failed,{ticks:progressed.native.tick-running.native.tick});
    await capture('04-running');
    await setPaused(true);
    const beforeImport=await snapshot('before-authored-import');
    phase='ordinary-malformed-authored-import';
    const malformed=JSON.parse(authoredBytes.toString('utf8'));
    malformed.version=-1; // Valid JSON, deliberately invalid original Setup-v2 schema.
    const malformedPath=output+'/malformed-authored-start.cybersand';
    const malformedBytes=Buffer.from(JSON.stringify(malformed));
    writeFileSync(malformedPath,malformedBytes);
    const malformedChooserPending=page.waitForEvent('filechooser',{timeout:Math.min(deadline(),30000)});
    await clickControl(/^Import start/);
    await (await malformedChooserPending).setFiles(malformedPath);
    await page.waitForFunction(frame=>window.cybersand.process_frames>frame&&
      /Import refused:/.test(window.cybersand.workbench?.message||''),beforeImport.process_frames,
      {timeout:Math.min(deadline(),30000)});
    const refusedImport=await snapshot('malformed-authored-import-refused');
    check('ordinary-malformed-import-preserves-live-owner',
      ['generation','tick','simulation_revision','render_revision'].every(key=>refusedImport.native[key]===beforeImport.native[key])&&
      JSON.stringify(refusedImport.extent)===JSON.stringify(beforeImport.extent)&&
      refusedImport.native.paused===true&&!refusedImport.native.failed&&refusedImport.workbench.ready,
      {before:beforeImport.native,after:refusedImport.native,extent:refusedImport.extent,refusal:refusedImport.workbench.message});
    await capture('04b-malformed-import-refused');
    const retainedDownloadPending=page.waitForEvent('download',{timeout:Math.min(deadline(),30000)});
    await clickControl(/^Download start/);
    const retainedPath=output+'/authored-start-after-refusal.cybersand';
    await (await retainedDownloadPending).saveAs(retainedPath);
    const retainedBytes=readFileSync(retainedPath);
    report.malformed_authored_import={file:'malformed-authored-start.cybersand',bytes:malformedBytes.length,
      sha256:createHash('sha256').update(malformedBytes).digest('hex'),refusal:refusedImport.workbench.message,
      retained_authored_sha256:createHash('sha256').update(retainedBytes).digest('hex'),
      scope:'Real browser chooser and original-format validator; published native generation/tick/revisions/extent retained plus byte-identical authored re-download. No full evolved-World hash claim.'};
    check('ordinary-malformed-import-retains-original-authored-bytes',retainedBytes.equals(authoredBytes),report.malformed_authored_import);
    phase='ordinary-valid-authored-import';
    const choosePending=page.waitForEvent('filechooser',{timeout:Math.min(deadline(),30000)});
    await clickControl(/^Import start/);
    const chooser=await choosePending;await chooser.setFiles(authoredPath);
    await page.waitForFunction(generation=>window.cybersand?.workbench?.ready&&window.cybersand.native.generation>generation,
      beforeImport.native.generation,{timeout:Math.min(deadline(),90000)});
    const imported=await snapshot('after-authored-import');
    check('ordinary-file-chooser-restores-authored-start',imported.native.generation>beforeImport.native.generation&&!imported.native.failed,
      {generation:imported.native.generation,extent:imported.extent,message:imported.workbench.message});
    await capture('05-imported-start');
    }
    if(scenario==='browser-shell')await runBrowserShellScenario({page,report,output,deadline,
      clickControl,setPaused,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='catalogue')await runMaterialCatalogueScenario({page,report,deadline,
      clickControl,setPaused,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='workloads')await runInteractiveWorkloads({page,report,output,deadline,
      clickControl,setPaused,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='performance')await runPerformanceScenario({page,report,output,deadline,
      clickControl,setPaused,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='cellular-strata')await runCellularStrataScenario({page,report,output,deadline,
      clickControl,setPaused,waitState,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='cellular-art')await runCellularArtScenario({page,report,output,deadline,
      clickControl,setPaused,waitState,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='cellular-generator')await runCellularGeneratorScenario({page,report,output,deadline,
      clickControl,setPaused,waitState,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='cellular-materials')await runCellularMaterialsScenario({page,report,output,deadline,
      clickControl,setPaused,waitState,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='tools')await runModernFeatureScenarios({page,report,output,deadline,
      clickControl,setPaused,waitState,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='materials')await runMaterialAuditionScenario({page,report,output,deadline,
      clickControl,setPaused,waitState,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='engine-capture')await runEngineCaptureScenario({page,report,output,deadline,
      clickControl,setPaused,waitState,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='wave-visual')await runWaveVisualScenario({page,report,output,deadline,
      clickControl,setPaused,waitState,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='advanced-tools')await runAdvancedFeatureScenarios({page,report,output,deadline,
      clickControl,setPaused,waitState,snapshot,capture,check,setPhase:value=>{phase=value;}});
    if(scenario==='envelopes')await runWorldEnvelopeScenarios({page,report,output,deadline,
      clickControl,setPaused,waitState,snapshot,capture,check,setPhase:value=>{phase=value;}});
    await returnToLauncher({page,deadline,clickControl,report,label:'ordinary-workbench-final-return'});
    await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn') && window.cybersand.uptime_ms>500);
    await snapshot('returned-launcher');
    await capture('06-returned-launcher');
    check('normal-navigation-session-closed',true);
    const warm=performance.now();
    phase='intentional-reload';
    const warmUrl=new URL(page.url());
    for(const key of ['web_native_test','web_residency_test','web_memory_test','web_performance_test'])warmUrl.searchParams.delete(key);
    await page.goto(warmUrl.toString(),{waitUntil:'load',timeout:Math.min(deadline(),90000)});
    await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn') && window.cybersand.process_frames>4);
    report.warm_launcher_ms=performance.now()-warm;
    report.warm_startup_scope='Read-only observer, with no private qualification Worlds';
    await snapshot('warm-launcher');
    phase='warm-launcher';
    const reloadedIdentity=await page.evaluate(()=>fetch('build-info.json').then(response=>response.json()));
    check('warm-reload-source-identity-retained',JSON.stringify(reloadedIdentity)===JSON.stringify(report.build_info));
    check('no-browser-runtime-exceptions',report.page_errors.length===0,{count:report.page_errors.length});
    // Firefox reports old-document callbacks rejected by deliberate navigation.
    // Preserve those messages with their phase; only this exact teardown text
    // is excluded. Any page exception, engine error or same text while playing fails.
    const isTeardown=item=>browserName==='firefox'&&item.phase==='intentional-reload'&&
      item.text==='[JavaScript Error: "InvalidStateError: Navigated away from page"]';
    report.navigation_teardown_messages=report.console.filter(isTeardown);
    const errors=report.console.filter(item=>item.type==='error'&&!/favicon\.ico.*404/.test(item.text)&&!isTeardown(item));
    check('no-engine-browser-console-errors',errors.length===0,{errors});
    report.status='passed';
  }
  }
  report.browser_observation=await page.evaluate(()=>({user_agent:navigator.userAgent,cross_origin_isolated:crossOriginIsolated,
    secure_context:isSecureContext,hardware_concurrency:navigator.hardwareConcurrency,memory:performance.memory?{
      used_js_heap:performance.memory.usedJSHeapSize,total_js_heap:performance.memory.totalJSHeapSize}:null,
    instrumentation:window.__cybersandBrowser}));
} catch(error){
  report.status='failed';report.failure=error.stack||String(error);
  // A renderer/evaluation stall must not leave the last on-disk report running.
  // Preserve the original error and click/event phases before fallible capture.
  save();
  if(page){try{if(scenario==='material-corpus')report.material_corpus_progress=await page.evaluate(()=>window.cybersandMaterialCorpusProgress??null);await snapshot('failure');await capture('failure');}catch(captureError){report.failure_capture=String(captureError);}}
} finally {
  report.elapsed_ms=performance.now()-started;save();
  closingBrowser=true;
  if(browser)await browser.close();
}
console.log(JSON.stringify({status:report.status,browser:browserName,checks:report.checks.map(x=>({name:x.name,ok:x.ok})),
  report:output+'/report.json',failure:report.failure},null,2));
process.exitCode=['passed','diagnostic-only','expected-refusal'].includes(report.status)?0:1;
