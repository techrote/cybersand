// Usage: node tools/web/test_runtime_lifetime.mjs chromium URL DIR memory|play|shell|unsupported|loss|handover
import {chromium, firefox} from 'playwright';
import {mkdirSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import assert from 'node:assert/strict';
const [family,base,dir,task='play'] = process.argv.slice(2);
const url=new URL(base);
assert(['127.0.0.1','localhost','[::1]'].includes(url.hostname));
assert(['memory','play','shell','unsupported','loss','handover'].includes(task));
if (['memory','play'].includes(task)) url.searchParams.set('web_test','1');
if (task==='memory') url.searchParams.set('web_memory_test','1');
mkdirSync(dir,{recursive:true});
const browser=await ({chromium,firefox})[family].launch({headless:true,...(family==='chromium'
  ? {channel:'chromium',args:['--enable-webgl','--ignore-gpu-blocklist',
    ...(process.env.CYBERSAND_WEB_SOFTWARE_GL==='1'
      ? ['--use-angle=swiftshader','--enable-unsafe-swiftshader']
      : process.platform==='win32'?['--use-angle=d3d11']:[])]}
  : {firefoxUserPrefs:{'webgl.force-enabled':true}})});
const context=await browser.newContext({viewport:{width:1280,height:800}});
const page=await context.newPage();
const t=Date.now();
const report={task,url:url.href,family,version:browser.version(),steps:[],errors:[],passed:false};
const save=()=>writeFileSync(join(dir,'lifetime.json'),JSON.stringify(report,null,2)+'\n');
page.on('pageerror',e=>{if(report.errors.length<15)report.errors.push(e.message.slice(0,400));});
page.on('console',m=>{
  if(/SCRIPT ERROR|RuntimeError|Aborted\(|^ERROR:/.test(m.text()) && report.errors.length<15)
    report.errors.push(m.text().slice(0,400));
});
const watch=setTimeout(()=>{report.failure='210s total watchdog';save();process.exitCode=2;void browser.close();},210000);
async function sample(label,capture=true){
  const state=await page.evaluate(()=>{
    const s=window.CyberSandStartup?.snapshot(),c=window.cybersand;
    return {phase:s?.phase,invoked:s?.engine_invoked,commit:s?.source_commit,profile:s?.profile,
      scene:c?.scene,tick:c?.native?.tick,paused:c?.native?.paused,pool:s?.pthread_metadata,
      capacity:s?.wasm_linear_capacity_bytes,userfs:s?.userfs,handovers:s?.handovers,frame_queue:s?.frame_queue,
      browser:window.CyberSandBrowser?.snapshot(),workbench:c?.workbench?.message};
  });
  console.log(Date.now()-t,label,state.phase,state.tick,state.capacity,state.pool);
  report.steps.push({label,ms:Date.now()-t,...state});save();
  if(capture)await page.screenshot({path:join(dir,label+'.png'),timeout:15000});
  return state;
}
async function wait(fn,arg=null,timeout=20000){
  await page.waitForFunction(fn,arg,{timeout});
}
async function click(text){
  await wait(text=>window.cybersand?.controls?.some(r=>r.text===text&&!r.disabled),text,8000);
  const [x,y]=await page.evaluate(text=>{
    const [x,y,w,h]=window.cybersand.controls.find(r=>r.text===text&&!r.disabled).rect;
    const [vw,vh]=window.cybersand.viewport;
    const b=document.querySelector('#canvas').getBoundingClientRect(),k=Math.min(b.width/vw,b.height/vh);
    return [b.x+b.width/2+(x+(w-vw)/2)*k,b.y+b.height/2+(y+(h-vh)/2)*k];
  },text);
  await page.mouse.click(x,y);
}
try {
  let owner;
  if(task==='handover'){
    // A real browser lock delayed past navigation simulates a departing
    // renderer. No access to Engine state or the mounted file system.
    owner=await page.context().newPage();
    await owner.goto(new URL('build-info.json',url).href);
    await owner.evaluate(()=>new Promise((resolve,reject)=>{
      navigator.locks.request('cybersand.userfs.v1',{mode:'exclusive'},()=>
        new Promise(release=>{window.releaseMount=release;resolve(true);})).catch(reject);
    }));
  }
  await page.goto(url.href);
  await wait(()=>window.CyberSandStartup?.snapshot().terminal,null,70000);
  const initial=await sample('initial');
  if(task==='unsupported') {
    assert.equal(initial.phase,'unsupported');
    assert(!initial.invoked);
    assert(await page.getByRole('button',{name:'Reload this evaluator'}).isVisible());
  } else if(task==='handover'){
    assert.equal(initial.userfs,'transient');
    assert.deepEqual(initial.handovers,[]);
    await page.reload();
    await wait(()=>window.CyberSandStartup?.snapshot().terminal,null,70000);
    const blocked=await sample('owner-still-live');
    assert.equal(blocked.phase,'ready');
    assert.equal(blocked.userfs,'transient');
    assert.equal(blocked.handovers.at(-1).granted,false);
    assert(await owner.evaluate(async()=>{
      const locks=await navigator.locks.query();
      return !locks.pending.length && locks.held.some(l=>l.name==='cybersand.userfs.v1');
    }));
    await Promise.all([page.reload(),(async()=>{
      await owner.waitForFunction(async()=> (await navigator.locks.query()).pending
        .some(l=>l.name==='cybersand.userfs.v1'),null,{timeout:8000,polling:20});
      await owner.waitForTimeout(175);
      await owner.evaluate(()=>window.releaseMount());
    })()]);
    await wait(()=>window.CyberSandStartup?.snapshot().terminal,null,70000);
    const transferred=await sample('owner-retired');
    assert.equal(transferred.phase,'ready');
    assert.equal(transferred.userfs,'exclusive');
    assert.equal(transferred.handovers.at(-1).granted,true);
    assert.deepEqual(report.errors,[]);
  } else {
    assert.equal(initial.phase,'ready');
    assert.equal(initial.userfs,'exclusive');
    if(task==='loss') {
      await page.evaluate(()=>document.querySelector('#canvas').getContext('webgl2')
        .getExtension('WEBGL_lose_context').loseContext());
      await wait(()=>window.CyberSandStartup.snapshot().phase==='lost');
      await sample('lost');
      assert(await page.getByRole('button',{name:'Reload this evaluator'}).isVisible());
      await Promise.all([page.waitForNavigation(),page.getByRole('button',{name:'Reload this evaluator'}).click()]);
      await wait(()=>window.CyberSandStartup?.snapshot().terminal,null,70000);
      const recovered=await sample('recovered');
      assert.equal(recovered.phase,'ready');
      assert.equal(recovered.userfs,'exclusive');
    } else if(task==='memory') {
      await wait(()=>window.cybersandMemoryProbe?.terminal,null,90000);
      const probe=report.probe=await page.evaluate(()=>window.cybersandMemoryProbe);
      await sample('retired');
      assert(probe.ok,JSON.stringify(probe.failures));
      assert.equal(probe.samples.length,6);
      assert.deepEqual(probe.samples.map(s=>s.extent),[[512,512],[1024,1024],[2048,1024],
        [512,512],[1024,1024],[2048,1024]]);
    } else if(task==='shell'){
      const tools=page.locator('#cybersand-browser-tools');
      await tools.locator(':scope > summary').click();
      const panel=page.locator('#cybersand-browser-panel');
      await panel.waitFor({state:'visible'});
      await page.locator('#cybersand-browser-fullscreen').click();
      await wait(()=>!!document.fullscreenElement);
      await page.locator('#cybersand-browser-fullscreen').click();
      await wait(()=>!document.fullscreenElement);
      await page.setViewportSize({width:1024,height:640});
      await page.waitForTimeout(800);
      await sample('tools');
      const rect=await panel.boundingBox();
      assert(rect.x>=0 && rect.y>=0 && rect.x+rect.width<=1024 && rect.y+rect.height<=640);
      await page.locator('#cybersand-browser-filter').selectOption('crisp');
      await page.keyboard.press('Escape');
      await wait(()=>!document.querySelector('#cybersand-browser-tools').open);
      assert(await page.evaluate(()=>document.activeElement===document.querySelector('#canvas')));
      await sample('focused');
    } else {
      for (let i=0;i<3;i++){
        await click('Open map');
        await wait(()=>window.cybersand?.workbench?.ready&&window.cybersand.gameplay?.mechanical,null,60000);
        await page.keyboard.press('p');
        await wait(()=>cybersand?.native?.tick>=15);
        const active=await sample('live-'+i,i===0);
        assert(active.tick>=15);
        await page.keyboard.press('p');
        await wait(()=>cybersand.native.paused);
        await page.keyboard.press('F2');
        await click('Return without saving');
        await wait(()=>cybersand?.scene?.endsWith('feature_launcher.tscn'));
        await page.waitForTimeout(900);
        const back=await sample('back-'+i,i===2);
        if(initial.pool)assert.deepEqual(back.pool,initial.pool);
      }
      await page.reload();
      await wait(()=>window.CyberSandStartup?.snapshot().terminal,null,70000);
      const reloaded=await sample('reloaded');
      assert.equal(reloaded.phase,'ready');
      assert.equal(reloaded.userfs,'exclusive');
      assert.equal(reloaded.commit,initial.commit);
      assert.deepEqual(reloaded.pool,initial.pool);
    }
    assert.deepEqual(report.errors,[]);
  }
  report.passed=true;
} catch(e) {report.failure=String(e);await sample('failure').catch(()=>{});throw e;}
finally {clearTimeout(watch);save();await browser.close();}
