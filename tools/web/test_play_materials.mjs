// node tools/web/test_play_materials.mjs chromium http://localhost:8000/ NEW_RESULT_DIR balanced
// Windows 1366x768 Compatibility. The named profile buttons lie outside the
// bounded control snapshot. Use their displayed coordinates, then require
// the downloaded bytes, native revisions and visible active/draft readbacks.
// Drive the shipped controls. The opt-in observation bridge is read-only.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import {resolve, join} from 'node:path';
import {chromium, firefox} from 'playwright';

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
  writeFileSync(join(out,'report.json'), JSON.stringify(report,null,2));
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
}, 160000);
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
try {
  const metadata = await page.request.get(new URL('build-info.json',base).href);
  assert(metadata.ok(), 'Missing evaluator provenance');
  const info = await metadata.json();
  assert.equal(info.profile, 'compat', 'Use the single-worker Compatibility evaluator');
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

  const pause=(n=550)=>page.waitForTimeout(n);
  const hit=async p=>{await control(p);await pause()};
  const click=async(x,y)=>{await page.mouse.click(x,y);await pause()};
  const key=async p=>{await page.keyboard.press(p);await pause()};

  const waitLabel=async t=>wait(t=>window.cybersand.controls.some(c=>c.path.includes('MaterialsLabPanel')&&c.text.includes(t)),t,12000);
  const textInput=async str=>{await page.keyboard.press('Control+a');await page.keyboard.type(str,{delay:80});await pause(500)};
  await hit(/^Tools & settings$/); await hit(/^Materials Lab/); await pause(1500);await waitLabel('Try this material');
  await snapshot('lab');

  {
    // Prepare, run and compare the isolated lava/Water pair.
    await click(90,407);
    await waitLabel('008 / lava');
    await snapshot('lava');
    await click(509,203);
    await pause(900);
    await waitLabel('Materials Lab / 8 + 23');
    await snapshot('pair');

    await click(592,292);for(let i=0;i<4;i++)await page.keyboard.press('ArrowDown');
    await key('Enter');
    await click(1147,347);for(let i=0;i<2;i++)await page.keyboard.press('ArrowDown');
    await key('Enter');
    await waitLabel('Water Amount-based flow');
    await snapshot('requested');
    await hit(/^Prepare experiment$/);
    await waitLabel('Prepared: Materials Laboratory / lava-water');
    await snapshot('prepared')

    await click(475,380);
    await waitLabel('Native tick 1 / 120');
    await snapshot('single-step');
    await hit(/^Run set number of steps$/);
    await snapshot('running');
    await wait(()=>window.cybersand.controls.some(c=>c.text.includes('Native tick 120 / 120')),null,42000);
    await snapshot('finished');
    await hit(/^Repeat and check result/);
    await snapshot('replaying');

    await wait(()=>window.cybersand.controls.some(c=>c.text.startsWith('Reference matches')||c.text.startsWith('Reference completed with')),null,30000);
    await snapshot('reference');const [dl]=await Promise.all([page.waitForEvent('download',{timeout:11000}),control(/^Save experiment/)]);
    await dl.saveAs(join(out,'lava-water.json'));
    await pause();
    await snapshot('saved')

    await click(90,343);
    await hit(/^Prepare experiment$/);
    await waitLabel('cloner 384');
    await snapshot('different');const [file]=await Promise.all([page.waitForEvent('filechooser',{timeout:12000}),control(/^Open experiment/)]);
    await file.setFiles(join(out,'lava-water.json'));
    await pause(1200);
    await waitLabel('Browser test case loaded');
    await snapshot('reopened');

    await hit(/^Run set number of steps$/); await wait(()=>window.cybersand.controls.some(c=>c.text.includes('Native tick 120 / 120')),null,36000);
    await snapshot('rerun');
  }

  {
    // Exercise real Workbench changes separately from the isolated experiment.
    await hit(/^Current scene$/);
    await waitLabel('Active: 2600');
    await snapshot('current')

    await click(580,464);
    await textInput('2666');
    await key('Enter');
    await waitLabel('Draft edited.');
    await snapshot('draft');
    await hit(/^Apply draft$/);
    await pause(1400);
    await waitLabel('Configuration activated at revision 1');
    await snapshot('applied');
    await hit(/^Refresh active values$/);
    await snapshot('refreshed')

    await page.mouse.move(948,577);
    await page.mouse.wheel(0,13000);
    await pause(900);
    await snapshot('profile')

    // Scroll to the bottom before handling the profile name and file controls.
    await click(484,446);
    await textInput('Lava 2666');
    await snapshot('named');

    const [dl]=await Promise.all([page.waitForEvent('download',{timeout:9000}),page.mouse.click(385,515)]);
    assert.equal(dl.suggestedFilename(),'material-audition-profile.json');
    await dl.saveAs(join(out,'density.json'));
    await pause();
    await page.mouse.move(948,577);
    await page.mouse.wheel(0,-13000);
    await pause(900);
    await snapshot('exported');
    await hit(/^Revert configuration$/);
    await pause(870);
    await waitLabel('Configuration activated at revision 2');
    await snapshot('reverted')

    await hit(/^Use active as draft$/);
    await snapshot('cleared');
    await page.mouse.move(948,577);
    await page.mouse.wheel(0,13000);
    await pause(900);
    await snapshot('loadpanel');const [file]=await Promise.all([page.waitForEvent('filechooser',{timeout:9000}),page.mouse.click(524,515)]);
    await file.setFiles(join(out,'density.json'));
    await pause(920);
    await page.mouse.move(948,577);
    await page.mouse.wheel(0,-13000);
    await pause(900);
    await waitLabel('Named profile loaded as a draft');
    await snapshot('loaded')

    await hit(/^Apply draft$/);
    await pause(800);
    await waitLabel('Configuration activated at revision 3');
    await snapshot('reactivated');
    await hit(/^Reset to accepted defaults$/);
    await pause(800);
    await waitLabel('Configuration activated at revision 4');
    await snapshot('reset');
    await click(352,44);
    await wait(()=>!window.cybersand.controls.some(c=>c.path.includes('MaterialsLabPanel')),null,12000);
    await snapshot('returned')
  }

  const data=n=>JSON.parse(readFileSync(join(out,n+'.json')));
  const labels=n=>data(n).controls.filter(c=>c.path.includes('MaterialsLabPanel')).map(c=>c.text);
  const summary=n=>labels(n).find(t=>t.startsWith('Prepared: '));
  const complete=summary('finished');
  assert(summary('requested').includes('8 + 23'));
  assert(summary('prepared').includes('Native tick 0 / 120'));
  assert(summary('prepared').includes('lava 384') && summary('prepared').includes('water 6424'));
  assert(summary('single-step').includes('Native tick 1 / 120'));
  for(const expected of ['lava-water','Native tick 120 / 120','steam 178','lava 187','stone 3','lava-crust 194','water 6260'])assert(complete.includes(expected),expected);
  assert(labels('reference').some(t=>t.startsWith('Reference matches the recorded native content and Water quantity.')));
  assert(summary('different').includes('cloner 384'));
  assert.equal(summary('reopened'),summary('prepared'));
  assert.equal(summary('rerun'),complete);
  const pair=data('lava-water');
  assert.equal(pair.definition.id,'materials/lava-water');
  assert.equal(pair.workers,1);assert.equal(pair.water_family,'freemass_v1');
  assert.equal(pair.native_sha256,report.build.native_sha256);
  for(const n of ['lab','prepared','finished','reference','different','reopened','rerun']){
    assert(data(n).native.paused && !data(n).native.failed);
    for(const key of ['generation','tick','simulation_revision'])assert.equal(data(n).native[key],edit.native[key]);
  }
  const profile=data('density').payload;
  assert.deepEqual(profile.profile.materials,[{material_id:8,density:2666}]);assert.equal(profile.name,'Lava 2666');
  const revisions={current:[0,2600,2600],draft:[0,2600,2666],applied:[1,2666,2666],refreshed:[1,2666,2666],reverted:[2,2600,2600],cleared:[2,2600,2600],loaded:[2,2600,2666],reactivated:[3,2666,2666],reset:[4,2600,2600]};
  const identity=n=>labels(n).find(t=>t.startsWith('Active profile:'));
  const world=identity('current').split('World ')[1];
  for(const [n,[rev,active,draft]] of Object.entries(revisions)){
    assert(identity(n).includes('revision '+rev+' · World '+world),n);
    assert(labels(n).includes('Active: '+active)&&labels(n).includes(String(draft)),n);
  }
  assert(labels('loaded').some(t=>t.startsWith('Named profile loaded as a draft')));
  assert(!labels('returned').length);
  assert.equal(report.errors.length,0);
  const stagingPathVisible=['exported','reverted','loaded'].some(n=>labels(n).some(t=>t.startsWith('/tmp/cybersand-browser-import')||t==='Last saved / exported location'));
  record('validated',{complete,definitionHash:pair.definition_hash,world,revisions,stagingPathVisible,
    downloadSHA:hash(readFileSync(join(out,'lava-water.json'))),profileSHA:hash(readFileSync(join(out,'density.json')))});
  assert.equal(stagingPathVisible,false,'Browser staging path exposed');
  assert(labels('exported').some(t=>t.includes('material-audition-profile.json')));
  report.passed=true;
} catch(err){record('failure',{error:err.stack});await snapshot('failure');process.exitCode=1}
finally {clearTimeout(watchdog);record('done');await browser.close()}
