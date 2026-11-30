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
mkdirSync(output,{recursive:true});
const started = performance.now();
const report = {schema:'cybersand-browser-qualification-v1',status:'running',browser:browserName,
  host:{platform:process.platform,arch:process.arch,node:process.version},headless:args.get('--headed')!=='true',
  qualification_scope:observeOnly?'diagnostic-launcher-only':'ordinary-modern-workbench',
  checks:[],observations:[],console:[],page_errors:[],request_failures:[],screenshots:[],build_info:null};
let browser, context, page;
const deadline = () => Math.max(1,timeout-(performance.now()-started));
const save = () => writeFileSync(output+'/report.json',JSON.stringify(report,null,2)+'\n');
const check = (name,ok,detail={}) => { report.checks.push({name,ok:!!ok,...detail}); save(); if(!ok) throw new Error(name); };
const snapshot = async label => {
  const state = await page.evaluate(()=>window.cybersand || null);
  report.observations.push({label,elapsed_ms:performance.now()-started,state}); save(); return state;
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
  const state = await page.evaluate(()=>window.cybersand);
  const control = state.controls?.find(item=>pattern.test(item.text)&&!item.disabled);
  if(!control) throw new Error('Visible enabled control not found: '+pattern);
  const canvas = await page.locator('canvas').boundingBox();
  // The first recovery export used the explicit 1280x800 staged viewport.
  // Current exports report the actual logical viewport to survive stretch/DPI.
  const viewport = state.viewport || [1280,800];
  const [x,y,w,h]=control.rect;
  if(y+h<0||y>viewport[1]) throw new Error('Control is outside current scroll viewport: '+control.text);
  await page.mouse.click(canvas.x+(x+w/2)*canvas.width/viewport[0],canvas.y+(y+h/2)*canvas.height/viewport[1]);
  return control;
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
  page.on('console',message=>{report.console.push({type:message.type(),text:message.text(),elapsed_ms:performance.now()-started});if(message.type()==='error')save();});
  page.on('pageerror',error=>{report.page_errors.push({text:error.stack||String(error),elapsed_ms:performance.now()-started});save();});
  page.on('requestfailed',request=>report.request_failures.push({url:request.url(),failure:request.failure()}));
  await page.addInitScript(()=>{
    window.__cybersandBrowser={raf:[],workers_created:0,workers_active:0,worker_errors:[]};
    const OriginalWorker=window.Worker;
    window.Worker=class extends OriginalWorker{
      constructor(...args){super(...args);window.__cybersandBrowser.workers_created++;window.__cybersandBrowser.workers_active++;
        this.__counted=true;this.addEventListener('error',event=>window.__cybersandBrowser.worker_errors.push(event.message));}
      terminate(){if(this.__counted){window.__cybersandBrowser.workers_active--;this.__counted=false;}return super.terminate();}
    };
    let previous;
    const sample=now=>{if(previous!==undefined){const rows=window.__cybersandBrowser.raf;rows.push(now-previous);if(rows.length>1800)rows.shift();}previous=now;requestAnimationFrame(sample);};
    requestAnimationFrame(sample);
  });
  url.searchParams.set('web_test','1');
  const cold=performance.now();
  await page.goto(url.toString(),{waitUntil:'load',timeout:Math.min(deadline(),90000)});
  await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn') && window.cybersand.process_frames>4);
  report.cold_launcher_ms=performance.now()-cold;
  const launcher=await snapshot('cold-launcher');
  check('real-browser-native-extension-available',launcher.capabilities.native_available);
  check('cross-origin-isolated',launcher.capabilities.cross_origin_isolated);
  const launcherImage=await capture('01-launcher');
  check('launcher-visible-rendered-pixels',launcherImage.colors>=20&&launcherImage.lit_fraction>0.01,launcherImage);
  if(observeOnly){report.status='diagnostic-only';}
  else {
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
    if(!workbench.native.paused){await clickControl(/Play \/ Pause/);await waitState(()=>window.cybersand?.native?.paused);}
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
    await clickControl(/Play \/ Pause/);
    await waitState(()=>window.cybersand?.native?.paused===false);
    const running=await snapshot('running-start');
    await page.waitForFunction(tick=>(window.cybersand?.native?.tick??-1)>tick+8,running.native.tick,{timeout:Math.min(deadline(),60000)});
    await page.waitForTimeout(Math.min(5000,deadline()));
    const progressed=await snapshot('running-progression');
    check('native-ticks-actually-progress',progressed.native.tick>running.native.tick+8&&!progressed.native.failed,{ticks:progressed.native.tick-running.native.tick});
    await capture('04-running');
    await clickControl(/Play \/ Pause/);
    await waitState(()=>window.cybersand?.native?.paused===true);
    await page.keyboard.press('F2');
    await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn') && window.cybersand.uptime_ms>500);
    await snapshot('returned-launcher');
    await capture('05-returned-launcher');
    check('normal-navigation-session-closed',true);
    const warm=performance.now();
    await page.reload({waitUntil:'load',timeout:Math.min(deadline(),90000)});
    await waitState(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn') && window.cybersand.process_frames>4);
    report.warm_launcher_ms=performance.now()-warm;
    await snapshot('warm-launcher');
    check('no-browser-runtime-exceptions',report.page_errors.length===0,{count:report.page_errors.length});
    const errors=report.console.filter(item=>item.type==='error'&&!/favicon\.ico.*404/.test(item.text));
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
