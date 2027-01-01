// Real tabs share the browser context and origin. Measure actual submissions,
// native steps, visible pixels and ownership. No mutation of application state.
// node tools/web/test_frame_contention.mjs chromium URL DIR bounded [swiftshader|d3d11] [map prefix] [width] [balanced|fast]
import assert from 'node:assert/strict';
import {mkdirSync, writeFileSync, readFileSync} from 'node:fs';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {chromium, firefox} from 'playwright';
import {PNG} from 'pngjs';

const [family,base,dir,mode='bounded',angle='',map='Stockworks',width='1366',route='balanced']=process.argv.slice(2);
const url = new URL(base);
assert(['127.0.0.1','localhost','[::1]'].includes(url.hostname) && dir);
assert(['stock','bounded'].includes(mode) && ['chromium','firefox'].includes(family));
url.searchParams.set('gpu',mode);
url.searchParams.set('web_test','1');
const viewport={width:Number(width),height:Math.round(Number(width)*9/16)};
mkdirSync(dir,{recursive:true});
const sha = b => createHash('sha256').update(b).digest('hex');
const epoch=Date.now();
const report={family,angle,mode,map,route,viewport,url:url.href,host:process.platform,
  started:new Date(epoch),harness_sha256:sha(readFileSync(new URL(import.meta.url))),
  steps:[],errors:[],passed:false};
const save=()=>writeFileSync(join(dir,'contention.json'),JSON.stringify(report,null,2)+'\n');
const browser=await ({chromium,firefox})[family].launch({headless:true,...(family==='chromium'
  ? {channel:'chromium',args:['--enable-webgl','--ignore-gpu-blocklist',
    ...(angle?['--use-angle='+angle]:[]),...(angle==='swiftshader'?['--enable-unsafe-swiftshader']:[])]}
  : {firefoxUserPrefs:{'webgl.force-enabled':true}})});
report.version=browser.version();
const context=await browser.newContext({viewport});
const watchdog=setTimeout(()=>{report.failure='240 s watchdog';save();process.exitCode=2;void browser.close();},240000);
async function sample(page,label,capture=false) {
  const s=await page.evaluate(()=>{
    const a=window.CyberSandStartup.snapshot(), c=window.cybersand;
    return {time:performance.now(),visible:document.visibilityState,phase:a.phase,
      userfs:a.userfs,leases:a.handovers,invoked:a.engine_invoked,queue:a.frame_queue,linear:a.wasm_linear_capacity_bytes,
      pool:a.pthread_metadata,process:c?.process_frames,tick:c?.native?.tick,workers:c?.native?.native_workers,
      failed:c?.native?.failed,paused:c?.native?.paused,profile:a.profile,commit:a.source_commit};
  });
  if(capture){
    const start=Date.now();
    const bytes=await page.screenshot({path:join(dir,label+'.png'),timeout:15000});
    s.capture_ms=Date.now()-start;
    const png=PNG.sync.read(bytes), colours=new Set();
    for(let i=0;i<png.data.length;i+=4*37) colours.add(png.data.readUInt32BE(i));
    s.colours=colours.size;
    s.capture_sha256=sha(bytes);
    assert(s.colours>32,'Empty or nearly uniform canvas');
  }
  report.steps.push({label,ms:Date.now()-epoch,...s});
  console.log(Date.now()-epoch,label,s.phase,s.userfs,s.process,s.tick,s.queue?.deferred,s.linear);
  save();
  return s;
}
async function open(label) {
  const page=await context.newPage();
  page.on('pageerror',e=>{if(report.errors.length<12)report.errors.push(e.message.slice(0,512));});
  const start=Date.now();
  await page.goto(url.href,{timeout:30000});
  await page.waitForFunction(()=>window.CyberSandStartup?.snapshot().terminal,null,{timeout:75000});
  report[label+'_ms']=Date.now()-start;
  const state=await sample(page,label,true);
  return {page,state};
}
async function click(page,id) {
  const [x,y]=await page.evaluate(id=>{
    const c=window.cybersand, r=c.controls.find(i=>i.text===id||i.path.endsWith('/'+id));
    if(!r||r.disabled)throw Error('Missing '+id);
    const [x,y,w,h]=r.rect,[vw,vh]=c.viewport;
    const b=document.querySelector('#canvas').getBoundingClientRect();
    const k=Math.min(b.width/vw,b.height/vh);
    return [b.x+b.width/2+(x+(w-vw)/2)*k,b.y+b.height/2+(y+(h-vh)/2)*k];
  },id);
  await page.mouse.click(x,y);
}
function rates(a,b) {
  const seconds=(b.time-a.time)/1000;
  return {seconds,submissions_per_s:(b.queue.submitted-a.queue.submitted)/seconds,
    native_ticks_per_s:(b.tick-a.tick)/seconds,process_per_s:(b.process-a.process)/seconds};
}
try {
  const {page,state}=await open('launcher');
  assert.equal(state.phase,'ready');
  assert.equal(state.userfs,'exclusive');
  assert.equal(state.queue.mode,mode);
  report.graphics=await page.evaluate(()=>{
    const gl=document.querySelector('#canvas').getContext('webgl2');
    const debug=gl.getExtension('WEBGL_debug_renderer_info');
    return debug ? gl.getParameter(debug.UNMASKED_RENDERER_WEBGL) : 'unavailable';
  });
  assert(['balanced','fast'].includes(route));
  if (route==='fast') {
    const windows=await page.evaluate(()=>cybersand.input_focus.embedded_window_count);
    await click(page,'BrowserPresentationRoute');
    await page.waitForFunction(n=>cybersand.input_focus.embedded_window_count>n,windows);
    for(let i=0;i<4;i++) await page.keyboard.press('ArrowDown');
    await page.keyboard.press('Enter');
    await page.waitForFunction(()=>cybersand.controls.find(r=>r.path.endsWith('/BrowserPresentationRoute'))?.selected===3);
  }
  const row=await page.evaluate(()=>cybersand.controls.find(r=>r.path.endsWith('/BrowserMap')));
  const index=row.options.findIndex(o=>o.startsWith(map));
  assert(index>=0,'Unavailable map');
  const selected=()=>page.evaluate(()=>cybersand.controls.find(r=>r.path.endsWith('/BrowserMap')).selected);
  for(let attempt=0;attempt<2 && index!==await selected();attempt++) {
    await click(page,'BrowserMap');
    await page.waitForTimeout(350);
    await page.keyboard.press('Home');
    for(let i=0;i<index+1-attempt;i++) await page.keyboard.press('ArrowDown');
    await page.keyboard.press('Enter');
    await page.waitForTimeout(650);
  }
  assert.equal(await selected(),index,'Map selection failed');
  await click(page,'Open map');
  await page.waitForFunction(()=>cybersand?.workbench?.ready,null,{timeout:60000});
  assert.equal(await page.evaluate(()=>cybersand.presentation_route.selected_contract),'web-'+route);
  await sample(page,'map',true);
  await page.waitForTimeout(800);
  await page.keyboard.press('p');
  await page.waitForFunction(()=>cybersand?.native?.tick>5,null,{timeout:20000});
  const a=await sample(page,'running');
  await page.waitForTimeout(6000);
  const b=await sample(page,'solo');
  report.solo=rates(a,b);
  const other=await open('second');
  const guarded=family==='firefox'&&state.profile==='threaded';
  assert.equal(other.state.phase,guarded?'busy':'ready');
  if(guarded)assert(!other.state.invoked);
  else assert.equal(other.state.userfs,'transient');
  const c=await sample(page,'shared',true);
  report.during_startup=rates(b,c);
  assert(c.tick>b.tick && !c.failed && c.queue.submitted>b.queue.submitted);
  assert.equal(c.queue.mode,mode);
  if(mode==='bounded')assert(c.queue.retired>0 && c.queue.peak<=2);
  await page.close();
  await other.page.reload();
  await other.page.waitForFunction(()=>window.CyberSandStartup?.snapshot().terminal,null,{timeout:75000});
  const next=await sample(other.page,'transfer',true);
  assert.equal(next.phase,'ready');
  assert.equal(next.userfs,'exclusive');
  assert.equal(next.commit,state.commit);
  assert.deepEqual(report.errors,[]);
  report.passed=true;
  console.log(report.graphics,report.solo,report.during_startup);
} catch(e) {report.failure=String(e);throw e;}
finally {clearTimeout(watchdog);save();await browser.close();}
