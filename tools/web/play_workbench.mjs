// Run against a locally served static build. All input goes through the page.
// node tools/web/play_workbench.mjs chromium http://127.0.0.1:8000 cableworks build/play-cw
import assert from 'node:assert/strict';
import {mkdirSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {chromium, firefox} from 'playwright';

const [engine, target, map, directory] = process.argv.slice(2);
assert.ok(['chromium','firefox'].includes(engine));
const url = new URL(target);
assert.ok(['127.0.0.1','localhost','[::1]'].includes(url.hostname));
url.searchParams.set('web_test','1');
assert.ok(['launcher','cableworks','deckwalker','industry','pressure'].includes(map));
mkdirSync(directory,{recursive:true});
const started = Date.now();
const report = {engine,url:String(url),map,started:new Date(started).toISOString(),steps:[],errors:[],ok:false};
const save = () => writeFileSync(join(directory,'play.json'), JSON.stringify(report,null,2));
const browser = await ({chromium,firefox})[engine].launch({
  headless:true,
  ...(engine === 'chromium'
    ? {channel:'chromium',args:['--enable-webgl','--ignore-gpu-blocklist',...(process.platform === 'win32' ? ['--use-angle=d3d11'] : [])]}
    : {firefoxUserPrefs:{'webgl.force-enabled':true}})
});
report.version = browser.version();
const page = await browser.newPage({viewport:{width:1280,height:800}});
const log = (...args) => console.log(Date.now()-started,...args);
page.on('pageerror',error => {if(report.errors.length < 32) report.errors.push(String(error));});
page.on('console',line => {
  if (line.type() === 'error' && report.errors.length < 32) {
    report.errors.push(line.text().slice(0,600));
    log('ERROR',report.errors.at(-1));
  }
});
const watchdog = setTimeout(() => {
  report.failure = 'Watchdog expired';
  save();
  process.exitCode = 2;
  void browser.close();
},100000);
const read = () => page.evaluate(() => window.cybersand);
const wait = (predicate, arg, timeout=15000) => page.waitForFunction(predicate,arg,{timeout,polling:100});
const pilot = s => s.actors?.workbench_bodies?.find(b => b.instance_id === s.gameplay?.pilot);
const frame = async (label, screenshot=true) => {
  const s = await read();
  const observed = {label,ms:Date.now()-started,frames:s.process_frames,fps:s.fps,feature:s.feature,
    native:s.native,gameplay:s.gameplay,mechanicalTick:s.actors?.physical_tick,pilot:pilot(s),
    accepted:s.actors?.accepted_commands,actorError:s.actors?.last_error,workbench:s.workbench,input:s.input_focus,
    capacity:await page.evaluate(() => window.CyberSandStartup?.snapshot().wasm_linear_capacity_bytes)};
  report.steps.push(observed);
  save();
  log(label,observed.frames,observed.fps,observed.native?.tick,observed.mechanicalTick,
      observed.pilot?.position,observed.gameplay?.cable,observed.workbench?.message);
  if (screenshot) await page.screenshot({path:join(directory,label+'.png'),timeout:10000});
  return s;
};
async function point(s,x,y) {
  const canvas = await page.locator('#canvas').boundingBox();
  const [w,h] = s.viewport;
  const scale = Math.min(canvas.width/w,canvas.height/h);
  return [canvas.x + (canvas.width-w*scale)/2+x*scale,canvas.y+(canvas.height-h*scale)/2+y*scale];
}
function control(s,label) {
  const row = s.controls.find(c => c.text === label || c.path.endsWith('/'+label));
  assert.ok(row && !row.disabled,'Missing enabled control '+label);
  return row;
}
async function click(label) {
  const s = await read();
  const [x,y,w,h] = control(s,label).rect;
  const pos = await point(s,x+w/2,y+h/2);
  await page.mouse.click(...pos);
}
async function turns(count) {
  const from = (await read()).actors.physical_tick;
  await wait(target => window.cybersand?.actors?.physical_tick >= target,from+count);
}
async function aim(x,y) {
  const s = await read();
  const [cx,cy,width,height] = s.gameplay.camera;
  const [left,top,w,h] = s.gameplay.content;
  const u = (x-Math.floor(cx))/width, v = (y-Math.floor(cy))/height;
  assert.ok(u>=0 && u<1 && v>=0 && v<1, 'Target outside camera');
  await page.mouse.move(...await point(s,left+u*w,top+v*h));
}
async function play(launcher) {
  const picker = control(launcher,'BrowserMap');
  const index = picker.options.findIndex(o=>o.toLowerCase().startsWith(map));
  assert.notEqual(index,-1,'Missing packaged start');
  if (index !== picker.selected) {
    await click('BrowserMap');
    await page.waitForTimeout(350);
    await page.keyboard.press('Home');
    for (let i=0;i<index;i++) await page.keyboard.press('ArrowDown');
    await page.keyboard.press('Enter');
    await wait(i=>window.cybersand.controls.find(c=>c.path.endsWith('/BrowserMap'))?.selected===i,index);
  }
  await click('Open map');
  await wait(()=>window.cybersand?.workbench?.ready && window.cybersand?.gameplay?.breakable,undefined,60000);
  const ready = await frame('ready');
  assert.ok(ready.main_paused && ready.native.paused && ready.gameplay.mechanical);
  assert.ok(pilot(ready) && !ready.native.failed);
  const generation = ready.native.generation;
  await page.keyboard.press('p');
  await turns(6);
  const idle = await frame('running');
  assert.ok(!idle.main_paused && idle.native.tick>ready.native.tick);
  if (map==='cableworks') {
    await aim(48,217);
    await turns(3);
    const clear = await frame('no-anchor',false);
    assert.equal(clear.gameplay.cable.catch_distance,0,'Air cannot be a hook');
    await aim(150,158);
    await wait(()=>window.cybersand.gameplay.cable.catch_distance>0);
    await page.keyboard.down('Space');
    await page.keyboard.down('x');
    await wait(()=>window.cybersand.gameplay.cable.length>0);
    const cast = await frame('rope');
    assert.ok(cast.gameplay.cable.length <= 112);
    await page.keyboard.up('x');
    await page.keyboard.up('Space');
    await wait(()=>window.cybersand.gameplay.cable.length===0);
  } else {
    const prior = idle.gameplay.equipment;
    await page.keyboard.press(',');
    await wait(index=>window.cybersand.gameplay.equipment.usable_index!==index,prior.usable_index);
    const switched = await frame('gear',false);
    assert.ok(switched.gameplay.equipment.equipment_epoch>prior.equipment_epoch);
  }
  const before = await frame('before-move',false);
  await page.keyboard.down('d');
  await turns(15);
  await page.keyboard.up('d');
  const moved = await frame('moved');
  assert.ok(pilot(moved).position[0]>pilot(before).position[0]+1,'Right input must move the physical body');
  assert.ok(moved.actors.accepted_commands > before.actors.accepted_commands);
  await page.keyboard.press('p');
  await wait(()=>window.cybersand.main_paused && window.cybersand.native.paused);
  const paused = await frame('paused',false);
  await page.keyboard.down('a');
  await wait(n=>window.cybersand.process_frames>n+5,paused.process_frames);
  await page.keyboard.up('a');
  const frozen = await frame('frozen',false);
  assert.equal(frozen.native.generation,generation);
  assert.equal(frozen.native.tick,paused.native.tick);
  assert.equal(frozen.actors.physical_tick,paused.actors.physical_tick);
  assert.deepEqual(pilot(frozen).position,pilot(paused).position);
  assert.ok(!frozen.native.failed && !frozen.actors.last_error);
}
try {
  const response = await page.request.get(new URL('build-info.json',url).href);
  if (response.ok()) {
    const build = await response.json();
    report.build = Object.fromEntries(['source_commit','source_tree','application_inputs_sha256','has_local_changes','profile','native_sha256','godot','rapier_sha256'].map(key=>[key,build[key]]));
  }
  await page.goto(String(url));
  await wait(()=>window.CyberSandStartup?.snapshot().terminal,undefined,60000);
  const start = await frame('launcher');
  report.capabilities = start.capabilities;
  report.renderer = start.presentation_route;
  assert.equal(start.feature,'launcher');
  control(start,'BrowserWorkers');
  control(start,'BrowserPresentationRoute');
  if (map!=='launcher') await play(start);
  assert.deepEqual(report.errors,[]);
  report.ok=true;
} catch(error) {
  report.failure = String(error);
  log(report.failure);
  process.exitCode=1;
  save();
  if(!page.isClosed()) {
    await frame('failure').catch(()=>{});
    await read().then(s=>writeFileSync(join(directory,'failure-state.json'),JSON.stringify(s,null,2))).catch(()=>{});
  }
} finally {
  clearTimeout(watchdog);
  save();
  await browser.close();
}
