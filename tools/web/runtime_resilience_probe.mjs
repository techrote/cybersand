#!/usr/bin/env node
// Real sealed application, real browser; request fault injection only in the
// explicitly named negative case. No engine or application state is mocked.
import {chromium,firefox} from 'playwright';
import {mkdirSync,writeFileSync,readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {resolve} from 'node:path';
import {performance} from 'node:perf_hooks';
const args=new Map();
for(let i=2;i<process.argv.length;i+=2) args.set(process.argv[i],process.argv[i+1]);
const output=resolve(args.get('--output'));
const url=new URL(args.get('--url')), name=args.get('--browser');
const graphics=args.get('--chromium-graphics')||'swiftshader';
const budget=Number(args.get('--timeout-ms')||1200000), begun=performance.now();
const report={schema:'cybersand-browser-runtime-resilience-v1',status:'running',browser:name,
  headless:args.get('--headed')!=='true',presentation_requested:args.get('--presentation')||'reference',
  chromium_graphics_requested:name==='chromium'?graphics:null,
  qualification_scope:'Ordinary launcher, browser runtime admission and failure recovery; no Workbench/persistence pass or original simultaneous-VM pass inferred.',
  checks:[],observations:[],page_errors:[],requests:[],screenshots:[]};
mkdirSync(output,{recursive:true});
const source=readFileSync(new URL(import.meta.url));
report.harness_sha256=createHash('sha256').update(source).digest('hex');
writeFileSync(output+'/harness-runtime_resilience_probe.mjs',source);
const save=()=>writeFileSync(output+'/report.json',JSON.stringify(report,null,2)+'\n');
const remaining=(cap)=>Math.max(1,Math.min(cap,budget-(performance.now()-begun)));
const check=(label,ok,detail={})=>{report.checks.push({name:label,ok:!!ok,...detail});save();if(!ok)throw Error(label);};
let browser, current;
const makeContext=()=>browser.newContext({viewport:{width:1600,height:1000},deviceScaleFactor:1,acceptDownloads:true,serviceWorkers:'block'});
const newPage=async(context,label)=>{
  const page=await context.newPage();
  page.on('request',r=>{if(report.requests.length<1024)report.requests.push({label,path:new URL(r.url()).pathname,kind:r.resourceType()});});
  page.on('pageerror',e=>{if(report.page_errors.length<100)report.page_errors.push({label,error:String(e)});});
  page.on('worker',w=>{if(report.requests.length<1024)report.requests.push({label,path:new URL(w.url()).pathname,kind:'worker-observed'});});
  return page;
};
const navigate=async(page)=>{current=page;await page.bringToFront();await page.goto(url.toString(),{waitUntil:'domcontentloaded',timeout:remaining(90000)});};
const snapshot=async(page,label)=>{
  const state=await page.evaluate(()=>({
    startup:window.CyberSandStartup?.snapshot()||null,
    scene:window.cybersand?.scene||null,frames:window.cybersand?.process_frames||0,
    native_available:window.cybersand?.capabilities?.native_available??null,
    test_mode:window.cybersand?.test_mode??null,
    panel_visible:!!document.querySelector('#cybersand-startup')&&getComputedStyle(document.querySelector('#cybersand-startup')).display!=='none'
  }));
  report.observations.push({label,elapsed_ms:performance.now()-begun,...state});save();return state;
};
const waitTerminal=async(page,label)=>{
  await page.waitForFunction(()=>window.CyberSandStartup?.snapshot().terminal===true,null,{polling:250,timeout:remaining(210000)});
  return snapshot(page,label);
};
const requireReady=async(page,label)=>{
  const s=await waitTerminal(page,label);
  check(label,s.startup.phase==='ready'&&s.startup.engine_invoked&&s.startup.engine_start_promise_resolved&&
    s.native_available===true&&s.frames>4&&s.test_mode===false&&s.scene?.endsWith('feature_launcher.tscn')&&!s.panel_visible&&
    s.startup.source_commit===report.build_info.source_commit&&s.startup.source_tree===report.build_info.source_tree&&
    s.startup.native_sha256===report.build_info.water_runtime.sha256,{state:s});
  return s;
};
const capture=async(page,label)=>{
  const file=label+'.png';await page.screenshot({path:output+'/'+file,timeout:remaining(15000)});
  report.screenshots.push(file);save();
};
try{
  const response=await fetch(new URL('build-info.json',url));
  if(!response.ok)throw Error('build-info response '+response.status);
  report.build_info=await response.json();save();
  const guarded=name==='firefox'&&report.build_info.profile==='threaded';
  const options={headless:args.get('--headed')!=='true',timeout:60000};
  if(args.get('--executable'))options.executablePath=args.get('--executable');
  if(name==='chromium'&&graphics==='swiftshader')options.args=['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'];
  // Same requested graphics configuration as the successful Firefox
  // Workbench harness. Actual WebGL2 admission and readiness remain mandatory.
  if(name==='firefox') options.firefoxUserPrefs={'webgl.force-enabled':true,'webgl.disabled':false,'gfx.webrender.software':true};
  report.launch_options=options;save();
  browser=await (name==='firefox'?firefox:chromium).launch(options);
  report.browser_version=browser.version();
  const ownerContext=await makeContext();
  let owner=await newPage(ownerContext,'owner');
  await navigate(owner);
  const first=await requireReady(owner,'ordinary-cold-launcher');
  await capture(owner,'01-ordinary-ready');
  if(guarded){
    check('owner-acquired-runtime-lease',first.startup.admitted);
    const contender=await newPage(ownerContext,'same-origin-contender');
    await navigate(contender);
    const denied=await waitTerminal(contender,'contender-terminal');
    check('contender-refused-before-engine',denied.startup.phase==='busy'&&!denied.startup.engine_invoked&&!denied.startup.admitted&&denied.panel_visible&&!denied.scene);
    check('contender-no-observed-wasm-or-worker',!report.requests.some(r=>r.label==='same-origin-contender'&&(/\.wasm$/.test(r.path)||r.kind==='worker-observed')));
    await capture(contender,'02-contender-refused');
    await owner.bringToFront();
    await owner.waitForFunction(frames=>window.cybersand?.process_frames>frames+2,first.frames,{polling:250,timeout:remaining(30000)});
    check('existing-owner-still-progresses',true);
    // An independent browser context may enter the engine while this lease is
    // live. Hold its first WASM request to avoid a second heavy VM in this probe.
    const independent=await makeContext(), separate=await newPage(independent,'independent-profile');
    let independentRoute=null;
    await separate.route(u=>u.pathname.endsWith('/index.wasm'),route=>{independentRoute=route;});
    await navigate(separate);
    await separate.waitForFunction(()=>window.CyberSandStartup?.snapshot().engine_invoked===true,null,{polling:250,timeout:remaining(30000)});
    const admitted=await snapshot(separate,'independent-profile-admission');
    check('independent-storage-partition-not-blocked',admitted.startup.admitted&&admitted.startup.phase!=='busy',
      {scope:'Engine admission only; no concurrent two-VM readiness claim.'});
    if(independentRoute)await independentRoute.abort().catch(()=>{});
    await independent.close();
    await owner.close();
    current=contender;
    await contender.bringToFront();
    await Promise.all([contender.waitForNavigation({waitUntil:'domcontentloaded',timeout:remaining(90000)}),
      contender.getByRole('button',{name:'Reload this evaluator'}).click({timeout:remaining(10000)})]);
    await requireReady(contender,'transfer-after-owner-document-closed');
    owner=contender;
  }
  // No authored edits are present in this ordinary-launcher probe.
  current=owner;
  await owner.reload({waitUntil:'domcontentloaded',timeout:remaining(90000)});
  await requireReady(owner,'same-tab-reload');
  await owner.close();
  // Browser route deliberately holds an actual engine WASM response. The
  // production watchdog duration is unchanged; no synthetic clock advance.
  const fault=await newPage(ownerContext,'withheld-engine-wasm');
  let routeHeld=null;
  const target=u=>u.pathname.endsWith('/index.wasm');
  await fault.route(target,route=>{routeHeld=route;});
  await navigate(fault);
  const timed=await waitTerminal(fault,'actual-withheld-wasm-terminal');
  check('real-engine-request-withheld',routeHeld!==null);
  check('watchdog-terminal-not-ready',timed.startup.phase==='timeout'&&timed.startup.engine_invoked&&
    timed.startup.elapsed_ms>=timed.startup.timeout_ms&&timed.panel_visible&&!timed.scene,{state:timed});
  await capture(fault,'03-watchdog-terminal');
  await routeHeld.abort().catch(()=>{});
  await fault.unroute(target);
  await fault.waitForTimeout(1000);
  const late=await snapshot(fault,'post-fault-release');
  check('late-engine-error-cannot-reclassify-terminal',late.startup.phase==='timeout'&&late.startup.terminal);
  await Promise.all([fault.waitForNavigation({waitUntil:'domcontentloaded',timeout:remaining(90000)}),
    fault.getByRole('button',{name:'Reload this evaluator'}).click({timeout:remaining(10000)})]);
  await requireReady(fault,'explicit-recovery-after-watchdog');
  await capture(fault,'04-recovered-ready');
  await ownerContext.close();
  const independent=await makeContext(), fresh=await newPage(independent,'fresh-independent-profile');
  await navigate(fresh);
  await requireReady(fresh,'fresh-independent-profile-ready');
  await independent.close();
  report.status='passed';
}catch(error){
  report.status='failed';report.failure=String(error?.stack||error);
  try{if(current&&!current.isClosed()){await snapshot(current,'failure');await capture(current,'failure');}}catch{}
}finally{
  report.elapsed_ms=performance.now()-begun;save();
  if(browser)await browser.close().catch(()=>{});
}
console.log(JSON.stringify({status:report.status,checks:report.checks.length,failure:report.failure||null}));
process.exitCode=report.status==='passed'?0:1;
