// node tools/web/test_play_strata.mjs chromium http://127.0.0.1:8731/ build/strata-compat
// Drive the shipped controls. The opt-in observation bridge is read-only.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import {resolve, join} from 'node:path';
import {chromium, firefox} from 'playwright';
import {PNG} from 'pngjs';

const [family, base, directory, route = 'balanced'] = process.argv.slice(2);
assert(['chromium', 'firefox'].includes(family) && ['balanced','fast','reference','angle'].includes(route) && directory,
  'Expected browser, evaluator URL, new result directory, optional balanced, fast, angle or reference');
const url = new URL(base);
assert(['127.0.0.1','localhost','[::1]'].includes(url.hostname),'Use a local evaluator');
url.searchParams.set('web_test', '1');
const out = resolve(directory);
mkdirSync(out, {recursive:true});
const started = Date.now();
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const report = {family, host:process.platform, url:url.href, route, started:new Date(started),
  harness_sha256:hash(readFileSync(new URL(import.meta.url))), steps:[], errors:[], passed:false};
function record(event, extra = {}) {
  const step = {event, ms:Date.now()-started, ...extra};
  report.steps.push(step);
  writeFileSync(join(out,'strata.json'), JSON.stringify(report,null,2));
  console.log(step.ms, event);
}

const browser = await ({chromium,firefox})[family].launch({headless:true, ...(family === 'chromium'
  ? {channel:'chromium', args:['--enable-webgl','--ignore-gpu-blocklist',
      ...(process.env.CYBERSAND_WEB_SOFTWARE_GL==='1'
        ? ['--use-angle=swiftshader','--enable-unsafe-swiftshader']
        : process.platform === 'win32' ? ['--use-angle=d3d11'] : [])]}
  : {firefoxUserPrefs:{'webgl.force-enabled':true}})});
report.browser = browser.version();
const page = await browser.newPage({viewport:{width:1366, height:768}, acceptDownloads:true});
const watchdog = setTimeout(() => {
  record('wall-time limit');
  process.exitCode = 1;
  void browser.close();
}, 240000);
page.on('pageerror', error => {
  if (report.errors.length < 20) report.errors.push(error.message.slice(0,500));
});
page.on('console', message => {
  const text = message.text();
  if (report.errors.length < 20 && /SCRIPT ERROR|SHADER ERROR|RuntimeError|Aborted\(/i.test(text))
    report.errors.push(text.slice(0,500));
});
const current = () => page.evaluate(() => window.cybersand);
async function wait(predicate, value, timeout = 30000) {
  await page.waitForFunction(predicate, value, {timeout});
}
async function advance() {
  const frame = (await current()).process_frames;
  await wait(n => window.cybersand.process_frames > n, frame);
}
async function snapshot(label) {
  const s = await current();
  writeFileSync(join(out,label+'.json'), JSON.stringify(s,null,2));
  const image = await page.screenshot({path:join(out,label+'.png'), timeout:15000});
  record(label,{frame:s.process_frames, native:s.native, image_sha256:hash(image),
    wasm_capacity:await page.evaluate(() => window.CyberSandStartup?.snapshot().wasm_linear_capacity_bytes)});
  return s;
}
async function transform(state) {
  const box = await page.locator('canvas').boundingBox();
  assert(box && box.width > 0 && box.height > 0);
  const [w,h] = state.viewport;
  // Godot fits the launcher inside a letterbox. The Workbench can claim
  // window reflow. Resample both sizes after every scene or layout change.
  const scale = Math.min(box.width/w, box.height/h);
  return (x,y) => [box.x+(box.width-w*scale)/2+x*scale, box.y+(box.height-h*scale)/2+y*scale];
}
async function control(pattern) {
  const s = await current();
  const item = s.controls.find(c => !c.disabled && pattern.test(c.text));
  assert(item, 'Missing enabled control '+pattern);
  const [x,y,w,h] = item.rect;
  const [cx,cy,cw,ch] = item.clip_rect ?? [0,0,...s.viewport];
  const x0 = Math.max(x,cx), y0 = Math.max(y,cy), x1 = Math.min(x+w,cx+cw), y1 = Math.min(y+h,cy+ch);
  assert(x1 > x0 && y1 > y0, 'Clipped control '+pattern);
  const pointer = (await transform(s))((x0+x1)/2,(y0+y1)/2);
  record('click '+item.text,{pointer});
  await page.mouse.click(...pointer);
}
async function option(pattern) {
  const s = await current();
  const item = s.controls.find(c => c.options?.some(name => pattern.test(name)));
  assert(item, 'Missing option '+pattern);
  const index = item.options.findIndex(name => pattern.test(name));
  if (item.selected === index) return;
  const [x,y,w,h] = item.rect;
  record('choose '+item.options[index]);
  await page.mouse.click(...(await transform(s))(x+w/2,y+h/2));
  await wait(n => window.cybersand.input_focus.embedded_window_count > n, s.input_focus.embedded_window_count);
  // In a pointer-opened Godot popup the first ArrowDown focuses row zero.
  for (let i=0; i<=index; ++i) await page.keyboard.press('ArrowDown');
  await page.keyboard.press('Enter');
  await wait(({path,index}) => window.cybersand.controls.some(c => c.path===path && c.selected===index),
    {path:item.path,index});
}
function editedPlane(s) {
  return s.strata.planes.find(p => p.id === 'scripted');
}
function stablePlay(prior, after) {
  assert(after.main_paused && after.native.paused && !after.native.failed);
  for (const field of ['tick','generation','simulation_revision'])
    assert.equal(after.native[field],prior.native[field], 'Play '+field+' changed during rear editing');
}
function boundPalettes(s) {
  const contract = s.strata.palette_contract;
  assert.deepEqual(Object.keys(contract.planes).sort(), ['background','effects','scripted']);
  for (const [id, plane] of Object.entries(contract.planes)) {
    assert(plane.bound_now && plane.palette.source_bound, 'Unbound palette on '+id);
    if (route === 'balanced' || route === 'fast') {
      assert.equal(plane.palette.variant, 'web-'+route);
      // Enabling STRATA adds opacity to Play alone. Rear layers should use
      // the original shader that rendered the initial empty Workbench.
      assert.equal(plane.palette.variant_sha256, report.palette.variant_sha256);
    }
  }
}
function pixelDelta(before, after, [x,y]) {
  const load = name => PNG.sync.read(readFileSync(join(out,name+'.png')));
  const a = load(before), b = load(after);
  assert(a.width===b.width && a.height===b.height);
  let changed = 0;
  for (let j=Math.round(y)-25; j<=Math.round(y)+25; ++j) {
    for (let i=Math.round(x)-32; i<=Math.round(x)+32; ++i) {
      const offset = (j*a.width+i)*4;
      if ([0,1,2].some(c => Math.abs(a.data[offset+c]-b.data[offset+c]) > 10)) ++changed;
    }
  }
  return changed;
}

try {
  const metadata = await page.request.get(new URL('build-info.json',base).href);
  assert(metadata.ok(), 'Missing evaluator provenance');
  const info = await metadata.json();
  report.build = {commit:info.source_commit, tree:info.source_tree, local_changes:info.has_local_changes,
    inputs_sha256:info.application_inputs_sha256, profile:info.profile, native_sha256:info.water_runtime?.sha256};
  await page.goto(url.href);
  await wait(() => window.CyberSandStartup?.snapshot().terminal && window.cybersand?.controls?.length, null, 70000);
  const launcher = await snapshot('launcher');
  assert.equal(launcher.feature,'launcher');
  await option(({balanced:/^Balanced/i, fast:/^Fast · flat/i, angle:/desktop ANGLE/i, reference:/^Reference/i})[route]);
  await control(/^New Workbench$/);
  await wait(() => window.cybersand?.workbench?.ready && window.cybersand.native?.paused, null, 60000);
  await advance();
  const edit = await snapshot('workbench');
  assert.equal(edit.presentation_route.selected_contract, ({balanced:'web-balanced',fast:'web-fast',angle:'desktop-angle-experimental',reference:'reference'})[route]);
  assert(edit.presentation_route.request_accepted && edit.palette_shader.source_bound);
  if (route === 'balanced' || route === 'fast') assert.equal(edit.palette_shader.variant,'web-'+route);
  report.graphics = edit.presentation_route.actual_graphics;
  report.palette = edit.palette_shader;
  if (!edit.controls.some(c => c.text === 'Tools & settings')) {
    await page.keyboard.press('Control+F1');
    await wait(() => window.cybersand.controls.some(c => c.text === 'Tools & settings'));
  }
  await control(/^Tools & settings$/);
  await wait(() => window.cybersand.controls.some(c => /^Strata Theatre/.test(c.text)));
  await control(/^Strata Theatre/);
  await wait(() => window.cybersand.controls.some(c => c.text === 'Layered presentation'));
  await control(/^Layered presentation$/);
  await wait(() => window.cybersand.strata?.enabled && window.cybersand.strata?.owner?.native_world_count===3);
  await option(/^Rear architecture$/);
  await wait(() => window.cybersand.strata?.active === 'scripted');
  const panel = await snapshot('layers');
  stablePlay(edit,panel);
  boundPalettes(panel);
  const owner = panel.strata.owner;
  assert.equal(owner.owns_play_world,false);
  assert.deepEqual(Object.keys(owner.layers).sort(),['background','effects','scripted']);
  assert(Object.values(owner.layers).every(l => l.ready && !l.failed && l.native_tick===0));
  const [left,top,width] = panel.controls.find(c => c.text === 'STRATA THEATRE').clip_rect;
  await page.mouse.click(...(await transform(panel))(left+width-10,top-16));
  await wait(() => !window.cybersand.controls.some(c => c.text==='STRATA THEATRE'));
  await control(/^Paint & save$/);
  await wait(() => window.cybersand.controls.some(c => /^Download start/.test(c.text)));
  await page.mouse.move(3,3);
  await advance();
  const before = await snapshot('before');
  assert(before.workbench.brush_material > 0, 'Expected nonempty native material');
  const [x,y,w,h] = before.world_view_rect;
  const point = await transform(before);
  const middle = point(x+w*.5,y+h*.5);
  await page.mouse.move(...point(x+w*.46,y+h*.5));
  await page.mouse.down();
  try {
    await page.mouse.move(...point(x+w*.54,y+h*.5),{steps:8});
  } finally {
    await page.mouse.up();
  }
  await page.mouse.move(3,3);
  await wait(r => window.cybersand.strata.owner.layers.scripted.native_revision > r,
    before.strata.owner.layers.scripted.native_revision);
  await advance();
  const painted = await snapshot('painted');
  stablePlay(before,painted);
  boundPalettes(painted);
  assert(painted.strata.last_edit_receipt.ok && painted.strata.last_edit_receipt.changed>0);
  assert(editedPlane(painted).revision > editedPlane(before).revision && editedPlane(painted).rectangles>0);
  for (const layer of ['background','effects'])
    assert.equal(painted.strata.owner.layers[layer].native_revision,owner.layers[layer].native_revision);
  const changed = pixelDelta('before','painted',middle);
  assert(changed>8, 'No visible change at stroke');
  record('isolated rear edit',{changed, receipt:painted.strata.last_edit_receipt});
  await page.keyboard.press('Control+z');
  await wait(() => window.cybersand.strata.owner.layers.scripted.redo > 0);
  await advance();
  const undone = await snapshot('undo');
  stablePlay(before,undone);
  assert.equal(editedPlane(undone).rectangles,editedPlane(before).rectangles);
  assert(pixelDelta('painted','undo',middle)>8, 'Undo left stroke visible');
  assert.equal(pixelDelta('before','undo',middle),0, 'Undo left unexpected pixels');
  await page.keyboard.press('Control+y');
  await wait(r => window.cybersand.strata.planes.find(p => p.id==='scripted').rectangles===r, editedPlane(painted).rectangles);
  await advance();
  const replayed = await snapshot('redo');
  stablePlay(before,replayed);
  assert(pixelDelta('undo','redo',middle)>8, 'Redo did not repaint');
  assert.equal(pixelDelta('painted','redo',middle),0, 'Redo changed the stroke');
  const [download] = await Promise.all([page.waitForEvent('download',{timeout:30000}),control(/^Download start/)]);
  const path = join(out,'rear.cybersand');
  await download.saveAs(path);
  const bytes = readFileSync(path);
  assert.equal(bytes.subarray(0,8).toString('ascii'),'CYSSTRAT');
  const manifestSize = bytes.readUInt32LE(12);
  assert.equal(bytes.length,52+manifestSize+bytes.readUInt32LE(16));
  assert.equal(hash(bytes.subarray(52)),bytes.subarray(20,52).toString('hex'));
  const manifest = JSON.parse(bytes.subarray(52,52+manifestSize));
  assert.equal(manifest.format,'cybersand-strata-workbench');
  assert.deepEqual(manifest.scene.planes.map(p => p.id),['play','scripted','effects','background']);
  assert.equal(manifest.scene.presentation.active,'scripted');
  assert(manifest.scene.planes[1].rectangles.some(r => (r.at(-1)&65535) === before.workbench.brush_material));
  record('authored layer backup',{sha256:hash(bytes), bytes:bytes.length, version:manifest.version});
  await page.keyboard.press('Control+z');
  await wait(() => window.cybersand.strata.owner.layers.scripted.redo>0);
  const [chooser] = await Promise.all([page.waitForEvent('filechooser',{timeout:30000}),control(/^Import start/)]);
  await chooser.setFiles(path);
  await wait(() => window.cybersand.controls.some(c => c.text==='Replace and open'));
  const review = await snapshot('review');
  stablePlay(replayed,review);
  assert.equal(editedPlane(review).rectangles,editedPlane(before).rectangles,'Import altered the scene before confirmation');
  await control(/^Replace and open$/);
  await wait(g => window.cybersand?.workbench?.ready && window.cybersand.native?.generation>g &&
    window.cybersand.strata?.ready && window.cybersand.strata.active==='scripted',review.native.generation,60000);
  await page.mouse.move(3,3);
  await advance();
  const restored = await snapshot('reopened');
  assert(restored.main_paused && !restored.native.failed && restored.strata.owner.native_world_count===3);
  assert.deepEqual(restored.strata.planes,replayed.strata.planes);
  boundPalettes(restored);
  assert.equal(pixelDelta('redo','reopened',middle),0, 'Reopened layer did not restore the sampled pixels');
  assert.equal(report.errors.length,0,report.errors.join('\n'));
  report.passed = true;
  record('pass');
} catch (error) {
  report.failure = String(error);
  record('failed');
  console.error(error);
  process.exitCode = 1;
  let timeout;
  await Promise.race([snapshot('failure').catch(() => {}),
    new Promise(resolve => { timeout = setTimeout(resolve,5000); })]);
  clearTimeout(timeout);
} finally {
  clearTimeout(watchdog);
  await browser.close();
}
