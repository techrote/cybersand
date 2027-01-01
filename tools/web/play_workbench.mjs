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
assert.ok(['launcher','cableworks','deckwalker','industry','pressure','stockworks','matterworks'].includes(map));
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
report.viewport = {width:1280,height:800};
const page = await browser.newPage({viewport:report.viewport});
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
// The ordinary Breakable HUD counts has_body on the Structures publication.
// Reading it avoids asking the native owner for a new snapshot during a step.
function structures(s) {
  const status = s.controls.find(c=>c.type==='Label' && c.path.includes('/BreakableWorld/') && c.text.includes(' loose'));
  if (!status) return undefined;
  const counts = /^(\d+) loose\s+(\d+) broken/.exec(status.text);
  return counts ? {loose:Number(counts[1]),broken:Number(counts[2])} : undefined;
}
const frame = async (label, screenshot=true) => {
  const s = await read();
  const observed = {label,ms:Date.now()-started,frames:s.process_frames,fps:s.fps,feature:s.feature,
    native:s.native,extent:s.extent,structures:structures(s),gameplay:s.gameplay,mechanicalTick:s.actors?.physical_tick,pilot:pilot(s),
    accepted:s.actors?.accepted_commands,actorError:s.actors?.last_error,workbench:s.workbench,input:s.input_focus,
    capacity:await page.evaluate(() => window.CyberSandStartup?.snapshot().wasm_linear_capacity_bytes)};
  report.steps.push(observed);
  save();
  log(label,observed.frames,observed.fps,observed.native?.tick,observed.mechanicalTick,
      observed.pilot?.position,observed.structures && !observed.pilot ? observed.structures : observed.gameplay?.cable ?? observed.gameplay?.equipment,observed.workbench?.message);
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
async function matterworks() {
  await wait(()=>window.cybersand?.gameplay?.breakable && window.cybersand.gameplay.mechanical
    && window.cybersand.native.paused && window.cybersand.main_paused,undefined,60000);
  const ready = await frame('ready');
  assert.deepEqual(ready.extent,[2048,1024]);
  assert.deepEqual(structures(ready),{loose:0,broken:0});
  assert.ok(ready.capabilities.mechanical_structures);
  await page.keyboard.press('p');
  await wait(t=>window.cybersand.native.tick>t+8 || !window.cybersand.gameplay.breakable,ready.native.tick);
  const before = await frame('intact');
  assert.ok(before.gameplay.breakable && !before.native.failed && !before.main_paused,before.workbench.message);
  assert.deepEqual(structures(before),structures(ready),'Undisturbed supports should hold');
  const blast = async (x,y)=>{
    await aim(x,y);
    await page.mouse.down();
    await page.mouse.up();
  };
  // The orange hopper plate releases grains alone. The foundry flue is a
  // separate vertical support which releases a real body when severed.
  await blast(216,219);
  await wait(()=>window.cybersand.workbench.message.startsWith('Blast · '));
  const plate = await frame('hopper');
  assert.match(plate.workbench.message,/^Blast · [1-9]\d* cells/);
  assert.deepEqual(structures(plate),structures(ready),'Released grain is not a rigid body');
  await blast(1397,244);
  await wait(()=>window.cybersand.controls.some(c=>/^[1-9]\d* loose/.test(c.text)));
  const loose = await frame('flue');
  assert.ok(structures(loose)?.loose>0);
  await wait(()=>window.cybersand.controls.some(c=>/loose\s+[1-9]\d* broken/.test(c.text)));
  const broken = await frame('broken');
  assert.ok(structures(broken)?.broken>0 && broken.native.tick>plate.native.tick);
  assert.equal(broken.workbench.paint_actions,ready.workbench.paint_actions);
  await page.keyboard.press('p');
  await wait(()=>window.cybersand.main_paused && window.cybersand.native.paused);
  const paused = await frame('paused',false);
  await wait(n=>window.cybersand.process_frames>n+5,paused.process_frames);
  const frozen = await frame('frozen',false);
  assert.equal(frozen.native.tick,paused.native.tick);
  assert.equal(frozen.native.generation,ready.native.generation);
  assert.deepEqual(structures(frozen),structures(paused));
  assert.ok(!frozen.native.failed && frozen.gameplay.breakable);
}
async function play(launcher) {
  const picker = control(launcher,'BrowserMap');
  const index = picker.options.findIndex(o=>o.toLowerCase().startsWith(map));
  assert.notEqual(index,-1,'Missing packaged start');
  // Godot may open the popup with no keyboard focus on its current row.
  // Verify the highlighted start and its authored spawn before exercising it.
  for (let attempt=0;attempt<2 && index !== control(await read(),"BrowserMap").selected;attempt++) {
    await click('BrowserMap');
    await page.waitForTimeout(350);
    await page.keyboard.press('Home');
    for (let i=0;i<index+1-attempt;i++) await page.keyboard.press('ArrowDown');
    await page.keyboard.press('Enter');
    await page.waitForTimeout(600);
  }
  const confirmed = control(await read(),"BrowserMap");
  report.selected = confirmed.options[confirmed.selected];
  assert.equal(confirmed.selected,index,'Failed to select '+map+', got '+report.selected);
  log('Selected',report.selected);
  await click('Open map');
  if (map==='matterworks') return matterworks();
  if (map==='stockworks') {
    await wait(()=>{
      const s = window.cybersand;
      return s?.workbench?.ready && s.extent[0]===1536 && s.extent[1]===896 && s.native.paused && s.main_paused;
    },undefined,60000);
    const ready = await frame('ready');
    assert.ok(!ready.gameplay?.mechanical && !ready.gameplay?.breakable && !ready.native.failed);
    if (!ready.capabilities.rapier_available) {
      assert.ok(!picker.options.some(o=>o.startsWith('Cableworks') || o.startsWith('Deckwalker')));
      assert.equal(ready.native.worker_capacity,1);
    }
    await page.keyboard.press('p');
    await wait(t=>window.cybersand.native.tick>t+8,ready.native.tick,10000);
    const running = await frame('running');
    assert.ok(!running.native.failed && !running.native.paused);
    await page.keyboard.press('p');
    await wait(()=>window.cybersand.main_paused && window.cybersand.native.paused);
    const paused = await frame('paused',false);
    await wait(n=>window.cybersand.process_frames>n+5,paused.process_frames);
    const frozen = await frame('frozen',false);
    assert.equal(frozen.native.tick,paused.native.tick);
    assert.equal(frozen.native.generation,ready.native.generation);
    return;
  }
  await wait(()=>window.cybersand?.workbench?.ready && window.cybersand?.gameplay?.breakable,undefined,60000);
  await wait(()=>window.cybersand?.actors?.workbench_bodies?.length>0);
  const ready = await frame('ready');
  const startX = {cableworks:150,deckwalker:1310,industry:1178,pressure:1030}[map];
  assert.ok(Math.abs(pilot(ready)?.position?.[0]-startX)<3,'Verify authored spawn for '+map);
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
    // A reeled pilot can still be rising. The ground motor cannot walk until landing.
    await wait(()=>{
      const s = window.cybersand;
      const actor = s.actors.workbench_bodies.find(b=>b.instance_id===s.gameplay.pilot);
      return actor.position[1]>=220 && Math.abs(actor.linear_velocity[1])<4;
    });
  } else {
    const prior = idle.gameplay.equipment;
    await page.keyboard.press(',',{delay:90});
    await wait(index=>window.cybersand.gameplay.equipment.usable_index!==index,prior.usable_index);
    const switched = await frame('gear',false);
    assert.ok(switched.gameplay.equipment.equipment_epoch>prior.equipment_epoch);
    if (map==='deckwalker') {
      assert.equal(switched.gameplay.equipment.usable_id,'water_lance');
      const [px,py] = pilot(switched).position;
      await aim(px+38,py-18);
      await turns(8);
      await page.keyboard.down('m');
      await turns(9);
      await page.keyboard.up('m');
      await turns(4);
      const tool = await frame('water-lance');
      assert.ok(tool.gameplay.equipment.accepted_uses>prior.accepted_uses,'Water lance admitted');
    }
  }
  const before = await frame('before-move',false);
  await page.keyboard.down('d');
  if (map!=='cableworks') await page.keyboard.down('Space');
  await wait(({x,y,jump})=>{
    const s = window.cybersand;
    const body = s.actors.workbench_bodies.find(b=>b.instance_id===s.gameplay.pilot);
    return body.position[0]>x+1 && (!jump || body.position[1]<y-2);
  },{x:pilot(before).position[0],y:pilot(before).position[1],jump:map!=='cableworks'},4500);
  if (map!=='cableworks') await page.keyboard.up('Space');
  await page.keyboard.up('d');
  const moved = await frame('moved');
  assert.ok(pilot(moved).position[0]>pilot(before).position[0]+1,'Right input must move the physical body');
  assert.ok(moved.actors.accepted_commands > before.actors.accepted_commands);
  if (map!=='cableworks') assert.ok(pilot(moved).position[1]<pilot(before).position[1]-2,'Jump');
  if (map==='cableworks') {
    await click('Play view');
    await wait(()=>window.cybersand.controls.some(c=>c.text==='Workbench'));
    await click('Pad');
    await wait(()=>window.cybersand.controls.some(c=>c.path.includes('/WebPilotPad/') && c.text==='Left' && !c.disabled));
    const shown = await frame('pad');
    const [x,y,w,h] = control(shown,'Left').rect;
    await page.mouse.move(...await point(shown,x+w/2,y+h/2));
    await page.mouse.down();
    await wait(x=>window.cybersand.actors.workbench_bodies[0].position[0]<x-1,pilot(shown).position[0],4500);
    await page.mouse.up();
    const back = await frame('left');
    assert.ok(pilot(back).position[0]<pilot(shown).position[0]-1,'Pad moves left');
    assert.equal(back.workbench.paint_actions,shown.workbench.paint_actions,'Pad does not paint');
    await click('Pad');
    await wait(()=>!window.cybersand.controls.some(c=>c.path.includes('/WebPilotPad/')));
    await click('Workbench');
    await wait(()=>window.cybersand.controls.some(c=>c.text==='Play view'));
  }
  if (map==='pressure') {
    const runner = moved.gameplay.pilot;
    // A running jump can land on the launch envelope above Midge #3.
    // Walk left of the pad with the same pilot before requesting control.
    await turns(47);
    const nearPad = await frame('near-pad');
    if (pilot(nearPad).position[0]>=1050) {
      await page.keyboard.down('a');
      try {
        await wait(id=>window.cybersand.actors.workbench_bodies.find(b=>b.instance_id===id)?.position[0]<1040,runner,6500);
      } finally {
        await page.keyboard.up('a');
      }
      await turns(9);
    }
    const clear = await frame('clear-of-pad');
    assert.ok(clear.gameplay.pilot===runner && pilot(clear).position[0]<1050,'Runner clear of the pad');
    await page.keyboard.press('1');
    await wait(id=>window.cybersand?.gameplay?.pilot!==id,runner,5000);
    await turns(5);
    const handoff = await frame('flyer');
    assert.equal(pilot(handoff).model,'midge');
    await page.keyboard.down('w');
    await wait(y=>{
      const s = window.cybersand;
      return s.actors.workbench_bodies.find(b=>b.instance_id===s.gameplay.pilot).position[1]<y-2;
    },pilot(handoff).position[1],5000);
    await page.keyboard.up('w');
    const flight = await frame('flight');
    assert.ok(pilot(flight).position[1]<pilot(handoff).position[1]-2,'Flyer climbs');
    await page.keyboard.press('Backquote');
    await wait(id=>window.cybersand?.gameplay?.pilot===id,runner,5000);
    await turns(4);
    await frame('returned');
  }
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
  report.gpu = await page.evaluate(()=>{
    const gl = document.getElementById('canvas')?.getContext('webgl2');
    const extension = gl?.getExtension('WEBGL_debug_renderer_info');
    return extension ? gl.getParameter(extension.UNMASKED_RENDERER_WEBGL) : gl?.getParameter(gl.RENDERER);
  });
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
