#!/usr/bin/env node
// Historical-package startup experiment. Do not edit generated runtime or change
// worker policy. Same-browser does not imply same content process.
import {firefox} from '../web/node_modules/playwright/index.mjs';
import {monitorContenderLaunch} from '../web/contender_launch_diagnostics.mjs';
import {mkdirSync, readFileSync, writeFileSync, openSync, closeSync, existsSync} from 'node:fs';
import {spawn, spawnSync} from 'node:child_process';
import {resolve} from 'node:path';
import {performance} from 'node:perf_hooks';
const [cell,compat,threaded,outArg]=process.argv.slice(2);
const cells={
  'alone-threaded':[null,'threaded','alone'],
  'threaded-threaded-same':['threaded','threaded','same'],
  'threaded-threaded-separate':['threaded','threaded','separate'],
  'compat-threaded-same':['compat','threaded','same'],
  'threaded-compat-same':['threaded','compat','same'],
};
if(process.platform!=='win32'||!cells[cell]||!outArg)throw Error('Windows-only named experiment required');
const [ownerProfile,contenderProfile,placement]=cells[cell];
const out=resolve(outArg);mkdirSync(out,{recursive:true});
const t0=performance.now(),servers=[],browsers=[],urls={};
const report={schema:'web005-firefox-process-boundary-v1',cell,ownerProfile,contenderProfile,placement,
  source:'2c3fefa21f1aa89136345b124afae6afa4ca45e3',tree:'3f6dde192b1a17d39b564750ded9858cd494ac7e',
  browser:'firefox',headless:false,launches:[],processes:[],warnings:[],cleanup:[],status:'running',
  scope:'Original package bytes; hosted process-placement experiment, not owner acceptance or allocation accounting'};
const save=()=>writeFileSync(resolve(out,'report.json'),JSON.stringify(report,null,2)+'\n');
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
async function bounded(p,ms){let timer;try{return await Promise.race([p,new Promise((_,rej)=>{timer=setTimeout(()=>rej(Error('observer deadline')),ms)})]);}finally{clearTimeout(timer);}}
function processSample(label){
  const start=performance.now();
  const cmd="$ErrorActionPreference='Stop'; $rows=@(Get-CimInstance Win32_Process -Filter \"Name='firefox.exe'\" | ForEach-Object { $p=Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue; [pscustomobject]@{pid=[int]$_.ProcessId; parent=[int]$_.ParentProcessId; working_set_bytes=$p.WorkingSet64; private_bytes=$p.PrivateMemorySize64; virtual_bytes=$p.VirtualMemorySize64; threads=$p.Threads.Count} }); ConvertTo-Json -InputObject $rows -Compress";
  const p=spawnSync('powershell.exe',['-NoProfile','-NonInteractive','-Command',cmd],{encoding:'utf8',timeout:8000,windowsHide:true});
  let rows=null;try{if(p.status===0)rows=JSON.parse(p.stdout.trim());}catch{}
  report.processes.push({label,elapsed_ms:start-t0,sample_ms:performance.now()-start,rows,error:rows===null?String(p.error||p.stderr||'missing sample').slice(0,400):null,
    scope:'All Firefox processes on runner; process tree, not page-to-PID mapping or executable memory'});
  save();
}
async function serve(profile,dir){
  const root=resolve(dir),ready=resolve(out,profile+'-ready.json'),fd=openSync(resolve(out,profile+'-preview.log'),'w');
  if(existsSync(ready))throw Error('Output directory must be fresh');
  const info=JSON.parse(readFileSync(resolve(root,'build-info.json'),'utf8'));
  if(info.source_commit!==report.source||info.profile!==profile)throw Error('Wrong package identity '+profile);
  const child=spawn('python',['-B',resolve(root,'serve_web.py'),'--port','0','--ready-file',ready],{cwd:root,stdio:['ignore',fd,fd],windowsHide:true});closeSync(fd);
  servers.push(child);let failure=null;child.on('error',e=>failure=e);
  const end=performance.now()+30000;
  while(!existsSync(ready)){if(failure||child.exitCode!==null||performance.now()>end)throw Error('Preview refused '+profile);await sleep(100);}
  const u=new URL(JSON.parse(readFileSync(ready,'utf8')).url);u.searchParams.set('web_test','1');urls[profile]=u.href;
}
async function browser(){
  const b=await firefox.launch({headless:false,timeout:60000,firefoxUserPrefs:{'webgl.force-enabled':true,'webgl.disabled':false,'gfx.webrender.software':true}});
  browsers.push(b);return b;
}
async function observe(page){
  return bounded(page.evaluate(()=>{
    let r=null;try{r=typeof engine==='undefined'?null:engine?.rtenv;}catch{}
    const s=window.cybersand,p=r?.PThread;
    return {scene:s?.scene??null,frames:s?.process_frames??null,native:s?.native??null,
      persistent_ready:s?.persistent_areas?.ready??null,isolated:crossOriginIsolated,
      wasm_linear_capacity:r?.HEAPU8?.buffer?.byteLength??null,
      pthread_metadata:p?{running:p.runningWorkers?.length??null,unused:p.unusedWorkers?.length??null}:null};
  }),3000);
}
async function launch(ctx,profile,label){
  const page=await ctx.newPage(),rec={label,profile,status:'running',elapsed_ms:null,diagnostics:{},workers:{created:0,closed:0}};
  report.launches.push(rec);const monitor=monitorContenderLaunch(page,rec.diagnostics,{limit:256});
  page.on('worker',w=>{rec.workers.created++;w.on('close',()=>rec.workers.closed++);});
  const warning=(type,message)=>{if(report.warnings.length<256)report.warnings.push({label,type,message:String(message).slice(0,1200),elapsed_ms:performance.now()-t0});};
  page.on('console',m=>{if(['warning','error'].includes(m.type()))warning(m.type(),m.text());});
  page.on('pageerror',e=>warning('pageerror',e.stack||e.message));
  const began=performance.now(),remaining=()=>Math.max(1,Math.ceil(120000-(performance.now()-began)));
  try{
    monitor.mark('navigation-attempt');
    await page.goto(urls[profile],{waitUntil:'domcontentloaded',timeout:remaining()});
    monitor.mark('navigation-returned');
    await page.waitForFunction(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn')&&window.cybersand.process_frames>4,null,{timeout:remaining(),polling:250});
    rec.status='launcher-ready';
  }catch(e){rec.status='launcher-failed';rec.error=String(e).slice(0,1600);}
  rec.elapsed_ms=performance.now()-began;
  await monitor.finish(rec.status);
  try{rec.snapshot=await observe(page);}catch(e){rec.snapshot_error=String(e);}
  processSample(label+'-terminal');save();return {page,rec};
}
async function click(page,source){
  await page.bringToFront();
  await page.waitForFunction(src=>window.cybersand?.controls?.some(c=>c.text.startsWith(src)&&!c.disabled&&c.rect?.[2]>0&&c.rect?.[3]>0),source,{timeout:20000,polling:250});
  const state=await page.evaluate(()=>window.cybersand),c=state.controls.find(x=>x.text.startsWith(source)&&!x.disabled);
  const canvas=await page.locator('canvas').boundingBox(),v=state.viewport||[1280,800],r=c.rect,b=c.clip_rect||[0,0,...v];
  const left=Math.max(r[0],b[0]),top=Math.max(r[1],b[1]),right=Math.min(r[0]+r[2],b[0]+b[2]),bottom=Math.min(r[1]+r[3],b[1]+b[3]);
  if(!canvas||right<=left||bottom<=top)throw Error('Owner control not visible: '+source);
  await page.mouse.click(canvas.x+(left+right)/2*canvas.width/v[0],canvas.y+(top+bottom)/2*canvas.height/v[1]);
}
async function closePage(page,label){try{await bounded(page.close(),15000);report.cleanup.push({label,status:'closed'});}catch(e){report.cleanup.push({label,status:'failed',error:String(e)});}save();}
async function closeBrowser(b,label){try{await bounded(b.close(),20000);report.cleanup.push({label,status:'closed'});}catch(e){report.cleanup.push({label,status:'failed',error:String(e)});}save();}
try{
  save();processSample('before-browser');
  await serve('compat',compat);await serve('threaded',threaded);
  const b=await browser(),ctx=await b.newContext({viewport:{width:1280,height:800}});
  report.browser_version=b.version();let owner=null;
  if(ownerProfile){
    owner=await launch(ctx,ownerProfile,'owner');
    if(owner.rec.status!=='launcher-ready')throw Error('Owner failed; contender condition not established');
    await click(owner.page,'Persistent areas');
    await owner.page.waitForFunction(()=>window.cybersand?.persistent_areas?.ready&&!window.cybersand.persistent_areas.busy&&window.cybersand.native?.tick>8&&!window.cybersand.native?.failed,null,{timeout:120000,polling:250});
    if(!(await observe(owner.page)).native?.paused)await click(owner.page,'Play / Pause');
    await owner.page.waitForFunction(()=>window.cybersand?.native?.paused&&!window.cybersand.native.failed,null,{timeout:20000,polling:250});
    report.owner_resident=await observe(owner.page);
    processSample('owner-native-paused');
  }
  const cb=placement==='separate'?await browser():b;
  const cc=placement==='separate'?await cb.newContext({viewport:{width:1280,height:800}}):ctx;
  const contender=await launch(cc,contenderProfile,'contender');
  if(owner){try{report.owner_after_contender=await observe(owner.page);}catch(e){report.owner_after_error=String(e);}}
  await closePage(contender.page,'contender-page');processSample('after-contender-page-close');
  if(cb!==b)await closeBrowser(cb,'contender-browser');
  if(owner)await closePage(owner.page,'owner-page');
  await closeBrowser(b,'owner-browser');processSample('after-all-browser-close');
  // Predeclared replacement, regardless of initial outcome; never converts a failed launch into a pass.
  const replacement=await browser(),rc=await replacement.newContext({viewport:{width:1280,height:800}});
  const again=await launch(rc,contenderProfile,'replacement-after-retirement');
  await closePage(again.page,'replacement-page');await closeBrowser(replacement,'replacement-browser');
  processSample('after-replacement-retirement');
  report.status=contender.rec.status==='launcher-ready'&&again.rec.status==='launcher-ready'&&report.cleanup.every(c=>c.status==='closed')?'passed':'failed';
}catch(e){report.status='failed';report.error=String(e.stack||e).slice(0,4000);}
finally{
  for(const b of browsers)if(b.isConnected())await closeBrowser(b,'finally-browser');
  for(const s of servers)if(s.exitCode===null)s.kill();
  report.elapsed_ms=performance.now()-t0;save();
}
process.exitCode=report.status==='passed'?0:1;
