#!/usr/bin/env node
import {mkdirSync, writeFileSync, readFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {createHash} from 'node:crypto';
import {performance} from 'node:perf_hooks';
import {chromium, firefox} from 'playwright';
import {PNG} from 'pngjs';

const args = new Map();
for (let i=2;i<process.argv.length;i+=2) args.set(process.argv[i],process.argv[i+1]);
const output = resolve(args.get('--output'));
const browserName = args.get('--browser');
const url = new URL(args.get('--url'));
const timeout = Number(args.get('--timeout-ms') || 300000);
const observeOnly = args.get('--observe-only') === 'true';
const scenario = args.get('--scenario') || 'workbench';
mkdirSync(output,{recursive:true});
const started = performance.now();
const report = {schema:'cybersand-browser-qualification-v1',status:'running',browser:browserName,
  host:{platform:process.platform,arch:process.arch,node:process.version},headless:args.get('--headed')!=='true',
  qualification_scope:observeOnly?'diagnostic-launcher-only':scenario==='persistence'?'ordinary-persistent-areas':'ordinary-modern-workbench',
  checks:[],observations:[],console:[],page_errors:[],request_failures:[],screenshots:[],build_info:null};
let browser, context, page, phase='startup';
const deadline = () => Math.max(1,timeout-(performance.now()-started));
const save = () => writeFileSync(output+'/report.json',JSON.stringify(report,null,2)+'\n');
const check = (name,ok,detail={}) => { report.checks.push({...detail,name,ok:!!ok}); save(); if(!ok) throw new Error(name); };
const snapshot = async label => {
  const observed = await page.evaluate(()=>{
    const canvas=document.querySelector('canvas'),gl=canvas?.getContext('webgl2');
    const debug=gl?.getExtension('WEBGL_debug_renderer_info');
    let wasmBytes=null;try{wasmBytes=engine?.rtenv?.HEAPU8?.buffer?.byteLength??null;}catch{}
    return {state:window.cybersand||null,browser:{
      raf_intervals_ms:window.__cybersandBrowser.raf.slice(),
      workers_created:window.__cybersandBrowser.workers_created,
      workers_active:window.__cybersandBrowser.workers_active,
      worker_errors:window.__cybersandBrowser.worker_errors.slice(),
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
  report.observations.push({label,elapsed_ms:performance.now()-started,...observed});save();return observed.state;
};
const capture = async label => {
  const file = output+'/'+label+'.png';
  const data = await page.screenshot({path:file,timeout:Math.min(deadline(),60000)});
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
const waitState = async predicate => page.waitForFunction(predicate,null,{timeout:Math.min(deadline(),90000),polling:250});
const clickControl = async pattern => {
  let state = await page.evaluate(()=>window.cybersand);
  let control = state.controls?.find(item=>pattern.test(item.text)&&!item.disabled);
  if(!control) throw new Error('Visible enabled control not found: '+pattern);
  let canvas = await page.locator('canvas').boundingBox();
  // The first recovery export used the explicit 1280x800 staged viewport.
  // Current exports report the actual logical viewport to survive stretch/DPI.
  let viewport = state.viewport || [1280,800];
  for(let attempt=0;attempt<12&&(control.rect[1]<0||control.rect[1]+control.rect[3]>viewport[1]);attempt++){
    await page.mouse.move(canvas.x+canvas.width*0.80,canvas.y+canvas.height*0.65);
    await page.mouse.wheel(0,control.rect[1]<0?-520:520);
    await page.waitForTimeout(650);
    state=await page.evaluate(()=>window.cybersand);viewport=state.viewport||[1280,800];
    control=state.controls?.find(item=>pattern.test(item.text)&&!item.disabled);
    if(!control)throw new Error('Control disappeared while scrolling: '+pattern);
  }
  const [x,y,w,h]=control.rect;
  if(y+h<0||y>viewport[1]) throw new Error('Control is outside current scroll viewport: '+control.text);
  await page.mouse.click(canvas.x+(x+w/2)*canvas.width/viewport[0],canvas.y+(y+h/2)*canvas.height/viewport[1]);
  return control;
};
const setPaused = async wanted => {
  const state=await page.evaluate(()=>window.cybersand);
  if(state.main_paused!==wanted)await clickControl(/Play \/ Pause/);
  // Controls and native publications cross a frame boundary. Require a fresh
  // observation of BOTH owners, so a stale paused snapshot cannot acknowledge
  // a Play/Pause click before the real input has been processed.
  await page.waitForFunction(({wanted,frame})=>window.cybersand.process_frames>frame&&
    window.cybersand.main_paused===wanted&&window.cybersand.native.paused===wanted,
    {wanted,frame:state.process_frames},{timeout:Math.min(deadline(),60000)});
};

try {
  report.build_info = await fetch(new URL('build-info.json',url)).then(r=>{if(!r.ok)throw new Error('Missing build-info');return r.json();});
  const launch={headless:report.headless,timeout:60000};
  if(args.get('--executable'))launch.executablePath=args.get('--executable');
  if(browserName==='chromium')launch.args=['--no-sandbox','--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-dev-shm-usage'];
  else launch.firefoxUserPrefs={'webgl.force-enabled':true,'webgl.disabled':false,'gfx.webrender.software':true};
  report.launch_options=launch;
  browser=await ({chromium,firefox}[browserName]).launch(launch);
  report.browser_version=browser.version();
  context=await browser.newContext({viewport:{width:1600,height:1000},deviceScaleFactor:1,acceptDownloads:true});
  page=await context.newPage();
  page.on('console',message=>{report.console.push({type:message.type(),text:message.text(),phase,elapsed_ms:performance.now()-started});if(message.type()==='error')save();});
  page.on('pageerror',error=>{report.page_errors.push({text:error.stack||String(error),elapsed_ms:performance.now()-started});save();});
  page.on('requestfailed',request=>report.request_failures.push({url:request.url(),failure:request.failure()}));
  await page.addInitScript(()=>{
    window.__cybersandBrowser={raf:[],workers_created:0,workers_active:0,worker_errors:[],memory_samples:[]};
    const OriginalWorker=window.Worker;
    window.Worker=class extends OriginalWorker{
      constructor(...args){super(...args);window.__cybersandBrowser.workers_created++;window.__cybersandBrowser.workers_active++;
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
  });
  url.searchParams.set('web_test','1');
  if(args.get('--render-quality'))url.searchParams.set('render_quality',args.get('--render-quality'));
  if(args.get('--residency-probe')==='true')url.searchParams.set('web_residency_test','1');
  if(args.get('--memory-probe')==='true')url.searchParams.set('web_memory_test','1');
  const cold=performance.now();
  await page.goto(url.toString(),{waitUntil:'load',timeout:Math.min(deadline(),90000)});
  await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn') && window.cybersand.process_frames>4);
  report.cold_launcher_ms=performance.now()-cold;
  const launcher=await snapshot('cold-launcher');
  check('real-browser-native-extension-available',launcher.capabilities.native_available);
  check('cross-origin-isolated',launcher.capabilities.cross_origin_isolated);
  const launcherImage=await capture('01-launcher');
  check('launcher-visible-rendered-pixels',launcherImage.colors>=20&&launcherImage.lit_fraction>0.01,launcherImage);
  await waitState(()=>window.cybersandNativeProbe?.terminal===true);
  report.native_probe=await page.evaluate(()=>window.cybersandNativeProbe);
  check('real-wasm-authority-parity-rejection-lifecycle',report.native_probe.ok,{failures:report.native_probe.failures});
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
  else if(scenario==='persistence') {
    phase='ordinary-persistence';
    await clickControl(/^Persistent areas/);
    await waitState(()=>window.cybersand?.persistent_areas&&(!window.cybersand.persistent_areas.busy||window.cybersand.persistent_areas.quarantined));
    const opened=await snapshot('persistent-open');
    check('three-native-areas-opened-from-durable-profile',opened.persistent_areas.ready&&!opened.persistent_areas.quarantined,{status:opened.persistent_areas});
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
    await page.reload({waitUntil:'load',timeout:Math.min(deadline(),90000)});
    await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn')&&window.cybersand.process_frames>4);
    phase='persistent-reopen';
    await waitState(()=>window.cybersandNativeProbe?.terminal===true);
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
    phase='ordinary-workbench';
    const launchAt=performance.now();
    const clicked=await clickControl(/Development workbench|Shared Workbench/i);
    await waitState(()=>window.cybersand?.native&&window.cybersand.scene?.endsWith('main.tscn')&&
      (window.cybersand.workbench?window.cybersand.workbench.ready:window.cybersand.native.generation>=2));
    report.launcher_to_workbench_ms=performance.now()-launchAt;
    let workbench=await snapshot('workbench-open');
    check('shared-modern-workbench-opened',workbench.feature==='shared_workbench'||workbench.scene.endsWith('main.tscn'),{clicked});
    check('authoritative-native-backend',/native/i.test(workbench.native.backend),{backend:workbench.native.backend});
    check('native-startup-not-failed',!workbench.native.failed&&(!workbench.worker_start_error),{native:workbench.native,start_error:workbench.worker_start_error});
    check('profile-worker-policy',report.build_info.profile==='threaded'?workbench.native.worker_capacity>=1:workbench.native.worker_capacity===1,{actual:workbench.native.worker_capacity});
    await setPaused(true);
    const image=await capture('02-workbench-paused');
    check('workbench-visible-rendered-pixels',image.colors>=20&&image.lit_fraction>0.01,image);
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
    await capture('03-painted');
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
    check('native-ticks-actually-progress',progressed.native.tick>running.native.tick+8&&!progressed.native.failed,{ticks:progressed.native.tick-running.native.tick});
    await capture('04-running');
    await setPaused(true);
    const beforeImport=await snapshot('before-authored-import');
    const choosePending=page.waitForEvent('filechooser',{timeout:Math.min(deadline(),30000)});
    await clickControl(/^Import start/);
    const chooser=await choosePending;await chooser.setFiles(authoredPath);
    await page.waitForFunction(generation=>window.cybersand?.workbench?.ready&&window.cybersand.native.generation>generation,
      beforeImport.native.generation,{timeout:Math.min(deadline(),90000)});
    const imported=await snapshot('after-authored-import');
    check('ordinary-file-chooser-restores-authored-start',imported.native.generation>beforeImport.native.generation&&!imported.native.failed,
      {generation:imported.native.generation,extent:imported.extent,message:imported.workbench.message});
    await capture('05-imported-start');
    if(scenario==='tools'){
      phase='ordinary-generation';
      await clickControl(/^New from generator/);
      await waitState(()=>window.cybersand.controls.some(item=>item.text==='Generate preview'&&!item.disabled));
      const form=await snapshot('generator-dialog');
      const extent=form.controls.find(item=>item.options?.includes('512 × 512'));
      if(extent&&extent.text!=='512 × 512'){
        await clickControl(new RegExp('^'+extent.text+'$'));
        await page.keyboard.press('Home');await page.keyboard.press('Enter');
      }
      await clickControl(/^Generate preview$/);
      await waitState(()=>window.cybersand.controls.some(item=>item.text==='Install into workbench'&&!item.disabled));
      await snapshot('verified-native-generator-preview');await capture('07-generator-preview');
      const prior=await page.evaluate(()=>window.cybersand.native.generation);
      await clickControl(/^Install into workbench$/);
      await page.waitForFunction(generation=>window.cybersand.workbench.ready&&window.cybersand.native.generation>generation,
        prior,{timeout:Math.min(deadline(),120000)});
      await setPaused(true);
      const generated=await snapshot('generated-native-world-installed');
      check('ordinary-native-generator-installs-verified-plane',generated.generated_map?.sha256?.length===64&&
        generated.extent[0]===512&&generated.extent[1]===512,{provenance:generated.generated_map});
      await capture('08-generated-world');
      await setPaused(false);
      const generatorTick=await page.evaluate(()=>window.cybersand.native.tick);
      await page.waitForFunction(tick=>window.cybersand.native.tick>tick+8,generatorTick,{timeout:Math.min(deadline(),60000)});
      await setPaused(true);await snapshot('generated-world-native-progression');
      phase='ordinary-strata';
      await clickControl(/^Strata Theatre/);
      await waitState(()=>window.cybersand.controls.some(item=>item.text==='Scenes'&&item.type==='Tab'));
      await clickControl(/^Scenes$/);
      await waitState(()=>window.cybersand.controls.some(item=>item.text==='Load selected example…'&&!item.disabled));
      const beforeStrata=await page.evaluate(()=>window.cybersand.native.generation);
      await clickControl(/^Load selected example/);
      await page.waitForFunction(generation=>window.cybersand.workbench.ready&&window.cybersand.native.generation>generation,
        beforeStrata,{timeout:Math.min(deadline(),120000)});
      await clickControl(/^Fit loaded scene$/);
      const strata=await snapshot('strata-native-example-installed');
      check('ordinary-strata-example-admitted',strata.native.generation>beforeStrata&&!strata.native.failed&&
        strata.extent[0]===1024&&strata.extent[1]===768,{extent:strata.extent,actors:strata.actors});
      await capture('09-strata-example');
      await page.keyboard.press('Escape');
      await setPaused(false);
      const strataTick=await page.evaluate(()=>window.cybersand.native.tick);
      await page.waitForFunction(tick=>window.cybersand.native.tick>tick+8,strataTick,{timeout:Math.min(deadline(),60000)});
      await setPaused(true);await snapshot('strata-native-progression');await capture('10-strata-progressed');
    }
    await page.keyboard.press('F2');
    await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn') && window.cybersand.uptime_ms>500);
    await snapshot('returned-launcher');
    await capture('06-returned-launcher');
    check('normal-navigation-session-closed',true);
    const warm=performance.now();
    phase='intentional-reload';
    await page.reload({waitUntil:'load',timeout:Math.min(deadline(),90000)});
    await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn') && window.cybersand.process_frames>4);
    report.warm_launcher_ms=performance.now()-warm;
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
  report.browser_observation=await page.evaluate(()=>({user_agent:navigator.userAgent,cross_origin_isolated:crossOriginIsolated,
    secure_context:isSecureContext,hardware_concurrency:navigator.hardwareConcurrency,memory:performance.memory?{
      used_js_heap:performance.memory.usedJSHeapSize,total_js_heap:performance.memory.totalJSHeapSize}:null,
    instrumentation:window.__cybersandBrowser}));
} catch(error){
  report.status='failed';report.failure=error.stack||String(error);
  if(page){try{await snapshot('failure');await capture('failure');}catch(captureError){report.failure_capture=String(captureError);}}
} finally {
  report.elapsed_ms=performance.now()-started;save();
  if(browser)await browser.close();
}
console.log(JSON.stringify({status:report.status,browser:browserName,checks:report.checks.map(x=>({name:x.name,ok:x.ok})),
  report:output+'/report.json',failure:report.failure},null,2));
process.exitCode=report.status==='passed'||report.status==='diagnostic-only'?0:1;
