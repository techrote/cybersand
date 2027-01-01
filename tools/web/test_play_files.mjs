#!/usr/bin/env node
// Exercise the actual shipped Workbench by pointer, keyboard and browser file
// events. Read only the existing ?web_test=1 observations and IndexedDB rows.
import { chromium, firefox } from 'playwright';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve, join } from 'node:path';
import { createHash } from 'node:crypto';
import { parseArgs } from 'node:util';

const {values: args} = parseArgs({options: {
  url:{type:'string'}, output:{type:'string'}, browser:{type:'string',default:'chromium'},
  headed:{type:'boolean'}, screenshots:{type:'boolean'}, angle:{type:'string'}, fast:{type:'boolean'}
}});
const browserType = {chromium,firefox}[args.browser];
if (!browserType || !args.url || !args.output) throw Error('Specify --url URL --output DIR [--browser chromium|firefox]');
const url = new URL(args.url);
url.searchParams.set('web_test','1');
const dir = resolve(args.output);
mkdirSync(dir,{recursive:true});
const hash = bytes=>createHash('sha256').update(bytes).digest('hex');
const start = Date.now();
const report = {schema:'cybersand-authored-browser-v1',status:'running',browser:args.browser,
  host:process.platform,headless:!args.headed,viewport:{width:1280,height:800},
  harness_sha256:hash(readFileSync(new URL(import.meta.url))),checks:[],errors:[],actions:[]};
const record = () => writeFileSync(join(dir,'report.json'),JSON.stringify(report,null,2)+'\n');
const log = label => {
  const ms=Date.now()-start;
  console.log(ms,label);
  report.actions.push({ms,label});
  record();
};
const check = (label,ok,detail={})=>{
  report.checks.push({label,ok:!!ok,detail});
  if (!ok) throw Error(label+' '+JSON.stringify(detail));
  log(label);
};
let browser,page;
const budget=async(promise,ms,label)=>{
  let timer;
  try {
    return await Promise.race([promise,new Promise((_,reject)=>{
      timer=setTimeout(()=>reject(new Error('Expired '+label+' after '+ms+' ms')),ms);
    })]);
  } finally {clearTimeout(timer);}
};
const snapshot=async(label)=>{
  const state=await page.evaluate(()=>({c:window.cybersand,a:window.CyberSandStartup?.snapshot()}));
  writeFileSync(join(dir,label+'.json'),JSON.stringify(state,null,2)+'\n');
  if(args.screenshots) await page.screenshot({path:join(dir,label+'.png'),timeout:15000});
  return state.c;
};
const wait=async(label,condition,argument,timeout=30000)=>{
  log('Wait for '+label);
  await budget(page.waitForFunction(condition,argument,{timeout}),timeout+1000,label);
};
const controls=()=>page.evaluate(()=>window.cybersand?.controls||[]);
const find=async id=>(await controls()).find(c=>c.text===id||c.path.endsWith('/'+id));
const point=async([x,y])=>page.evaluate(([x,y])=>{
  const [vw,vh]=cybersand.viewport;
  const canvas=document.querySelector('#canvas'),box=canvas.getBoundingClientRect();
  // The root's canvas_items stretch keeps aspect. Its centered black bars
  // belong to the backing canvas, not to the Godot logical viewport.
  const scale=Math.min(canvas.width/vw,canvas.height/vh);
  return [box.left+box.width*(0.5+(x-vw/2)*scale/canvas.width),
          box.top+box.height*(0.5+(y-vh/2)*scale/canvas.height)];
},[x,y]);
async function target(id) {
  for(let attempt=0;attempt<8;attempt++){
    const row=await find(id);
    if (!row||row.disabled) throw Error('Unavailable control '+id);
    const [x,y,w,h]=row.rect,[cx,cy,cw,ch]=row.clip_rect;
    const top=Math.max(y,cy),bottom=Math.min(y+h,cy+ch);
    const left=Math.max(x,cx),right=Math.min(x+w,cx+cw);
    if(bottom-top>=Math.min(h,15)&&right-left>=Math.min(w,25))
      return point([(left+right)/2,(top+bottom)/2]);
    if(!row.scroll_rect) break;
    const [sx,sy,sw,sh]=row.scroll_rect;
    const pos=await point([sx+sw*0.72,sy+sh*0.5]);
    await page.mouse.move(...pos);
    await page.mouse.wheel(0,y<cy?-100:100);
    await wait('shelf scroll',({id,y})=>cybersand.controls.some(r=>r.text===id&&r.rect[1]!==y),{id,y},3000);
  }
  throw Error('Clipped control '+id);
}
async function click(id) {
  const pos=await target(id);
  log('Click '+id);
  await page.mouse.click(...pos);
}
async function open() {
  await wait('launcher',()=>window.CyberSandStartup?.snapshot().terminal,undefined,90000);
  const launch=await page.evaluate(()=>({startup:CyberSandStartup.snapshot(),capabilities:cybersand.capabilities,
    renderer:cybersand.controls.find(c=>c.text?.includes('Rapier'))?.text}));
  report.launch=launch;
  if(!report.initial)report.initial=launch;
  check('Exclusive writable userfs',launch.startup.userfs==='exclusive'&&launch.capabilities.userfs_persistent);
  check('Native launcher',launch.startup.phase==='ready'&&launch.capabilities.native_available);
  if(args.fast) {
    await click('BrowserPresentationRoute');
    await page.keyboard.press('End');
    await page.keyboard.press('Enter');
    await wait('alternate presentation',()=>cybersand.controls.some(c=>c.path.endsWith('/BrowserPresentationRoute')&&c.selected>0));
  }
  await click('New Workbench');
  await wait('settled Workbench',()=>window.cybersand?.workbench?.ready&&cybersand.native?.generation>0&&cybersand.main_paused,undefined,60000);
  log('Workbench ready');
  const c=await snapshot('workbench-'+report.checks.length);
  check('Native paused World',!c.native.failed&&c.last_uploaded_world_generation===c.native.generation,
    {generation:c.native.generation,extent:c.extent,material:c.workbench.brush_material});
  return c;
}
async function shelf() {
  if(await find('▸ Controls')) {
    await click('▸ Controls');
    await wait('open shelf',()=>cybersand.controls.some(c=>c.text==='Paint & save'));
  }
  if(!await find('Download start…')&&await find('Paint & save')) await click('Paint & save');
  await wait('file controls',()=>cybersand.controls.some(c=>c.text==='Download start…'));
}
async function backup(name) {
  const pos=await target('Download start…');
  log('Download '+name);
  const [file]=await Promise.all([
    page.waitForEvent('download',{timeout:30000}),page.mouse.click(...pos)
  ]);
  const path=join(dir,name+'.cybersand');
  await file.saveAs(path);
  const bytes=readFileSync(path);
  check('Backup '+name,bytes.length>0,{filename:file.suggestedFilename(),size:bytes.length,sha256:hash(bytes)});
  return {bytes,document:JSON.parse(bytes),filename:file.suggestedFilename()};
}
async function choose(bytes,filename) {
  const pos=await target('Import start…');
  log('Choose '+filename);
  const [chooser]=await Promise.all([
    page.waitForEvent('filechooser',{timeout:30000}),page.mouse.click(...pos)
  ]);
  await chooser.setFiles({name:filename,mimeType:'application/octet-stream',buffer:bytes});
}
async function verified(name='my-canvas',bytes) {
  await wait('exact browser save '+name,name=>cybersand.controls.some(c=>
    c.path.endsWith('/BrowserStartStatus')&&c.text==='Verified · '+name),name);
  if(!bytes)return;
  const row=await page.evaluate(async name=>{
    const db=await new Promise((resolve,reject)=>{
      const request=indexedDB.open('/userfs');
      request.onupgradeneeded=()=>request.transaction.abort();
      request.onsuccess=()=>resolve(request.result);
      request.onerror=()=>reject(request.error);
    });
    try {
      const saved=await new Promise((resolve,reject)=>{
        const tx=db.transaction('FILE_DATA','readonly');
        const file=tx.objectStore('FILE_DATA').get('/userfs/workbench/setup-'+name+'.json');
        tx.oncomplete=()=>resolve(file.result?.contents);
        tx.onabort=()=>reject(tx.error);
      });
      const digest=new Uint8Array(await crypto.subtle.digest('SHA-256',saved));
      return {size:saved.byteLength,sha256:Array.from(digest,n=>n.toString(16).padStart(2,'0')).join('')};
    } finally {db.close();}
  },name);
  check('IndexedDB matches downloaded '+name,row.size===bytes.length&&row.sha256===hash(bytes),row);
}
async function exercise() {
  const launch={headless:!args.headed};
  if(args.browser==='chromium') {
    launch.channel='chromium';
    launch.args=['--enable-webgl','--ignore-gpu-blocklist'];
    if(args.angle) launch.args.push('--use-angle='+args.angle);
  } else launch.firefoxUserPrefs={'webgl.force-enabled':true};
  report.launchOptions=launch;
  browser=await browserType.launch(launch);
  report.version=browser.version();
  page=await browser.newPage({viewport:report.viewport,acceptDownloads:true});
  page.on('filechooser',()=>{}); // Subscribe before navigation, including Firefox.
  page.on('pageerror',error=>report.errors.push(String(error).slice(0,500)));
  page.on('console',msg=>{
    if(msg.type()==='error'&&report.errors.length<20)report.errors.push(msg.text().slice(0,500));
  });
  await page.goto(url.href);
  const c=await open();
  const [x,y,w,h]=c.world_view_rect;
  const mark=await point([x+w*0.49,y+h*0.37]);
  log('Paint '+mark);
  await page.mouse.click(...mark);
  await wait('acknowledged paint',before=>cybersand.workbench?.paint_actions>before&&cybersand.workbench.ready,c.workbench.paint_actions);
  const painted=await snapshot('painted');
  report.presentation=painted.presentation_route;
  check('Native revision advanced',painted.native.simulation_revision>c.native.simulation_revision,
    {before:c.native.simulation_revision,after:painted.native.simulation_revision,actions:painted.workbench.paint_actions});
  await shelf();
  await click('Save start [Ctrl+S]');
  await verified();
  const original=await backup('painted');
  check('Saved current paint encoding and actual stroke',original.document.paint_version===2&&
    original.document.edits.some(row=>row.at(-1)===painted.workbench.brush_material),{edits:original.document.edits.length});
  await verified('my-canvas',original.bytes);
  await snapshot('saved');
  log('Reload');
  await page.reload();
  const fresh=await open();
  await shelf();
  await click('Load start');
  await wait('reopened native map',old=>cybersand.workbench?.ready&&cybersand.native.generation!==old,fresh.native.generation);
  const reopened=await backup('reopened');
  check('Fresh browser reload retained exact authoring',original.bytes.equals(reopened.bytes));
  const before=await page.evaluate(()=>cybersand.native.generation);
  await choose(original.bytes.subarray(0,12),'broken.cybersand');
  await wait('corrupt import refused',()=>cybersand.workbench?.message.includes('Import refused'));
  check('Refusal retained native World',await page.evaluate(old=>cybersand.native.generation===old&&cybersand.workbench.ready,before));
  await choose(original.bytes,original.filename);
  await wait('confirmation',()=>cybersand.controls.some(c=>c.text==='Replace and open'));
  check('Import awaits confirmation',await page.evaluate(old=>cybersand.native.generation===old,before));
  await snapshot('offer');
  await click('Replace and open');
  await wait('new native owner',old=>cybersand.workbench?.ready&&cybersand.native.generation!==old,before);
  const imported=await backup('imported');
  check('Independent file name and identical authored start',imported.filename!==original.filename&&original.bytes.equals(imported.bytes));
  await verified('import-my-canvas',imported.bytes);
  await snapshot('imported');
  check('No browser errors',!report.errors.length,{errors:report.errors});
}
try {
  await budget(exercise(),360000,'complete authored route');
  report.status='passed';
} catch(error) {
  report.status='failed';
  report.failure=String(error.stack||error);
  console.error(report.failure);
  if(page)await budget(snapshot('failure'),8000,'failure screenshot').catch(()=>{});
  process.exitCode=1;
} finally {
  report.elapsed_ms=Date.now()-start;
  record();
  if(browser)await budget(browser.close(),8000,'browser close').catch(()=>{process.exit(1);});
}
