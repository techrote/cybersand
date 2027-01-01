// First save the desktop reference with test_web_native_probe.gd -- <absolute JSON path>.
// node tools/web/test_play_native.mjs chromium http://127.0.0.1:8000/ build/native-spot.json build/native-compat
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {chromium, firefox} from 'playwright';

// Use test_web_material_corpus.gd and append "growth" for the four larger habitats.
const [family, base, reference, out, mode = 'spot'] = process.argv.slice(2);
assert(['spot','growth'].includes(mode));
const growth = mode === 'growth';
const script = growth ? 'scripts/web_material_corpus.gd' : 'scripts/web_native_probe.gd';
assert(['chromium','firefox'].includes(family) && reference && out,
  'Expected browser, evaluator URL, desktop reference JSON and output directory');
const url = new URL(base);
assert(['127.0.0.1','localhost','[::1]'].includes(url.hostname),'Use a local evaluator');
url.searchParams.set('web_test','1');
url.searchParams.set(growth ? 'web_material_corpus_test' : 'web_native_test','1');
if (!growth) url.searchParams.set('web_native_scope','spot');
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const bytes = readFileSync(reference);
const desktop = JSON.parse(bytes);
assert(desktop.ok && desktop.terminal);
if (growth) {
  assert.equal(desktop.schema,'cybersand-web-material-corpus-v1');
  assert.equal(desktop.landscapes.length,4);
} else {
  assert.equal(desktop.schema,'cybersand-web-native-spot-v1');
  assert(desktop.repeat_equal && desktop.web === false);
  assert.equal(desktop.samples.length,2);
}
assert.equal(desktop.probe_sha256,sha(readFileSync(new URL('../../godot/'+script,import.meta.url))),
  'Regenerate the desktop reference for this probe revision');
mkdirSync(out,{recursive:true});
const started = Date.now();
const report = {family, url:url.href, started:new Date(started), desktop, reference_sha256:sha(bytes),
  harness_sha256:sha(readFileSync(new URL(import.meta.url))), errors:[], phases:[], passed:false};
function save() {
  report.elapsed_ms = Date.now()-started;
  writeFileSync(join(out,growth ? 'growth.json' : 'native.json'),JSON.stringify(report,null,2)+'\n');
}
const browser = await ({chromium,firefox})[family].launch({headless:true,...(family === 'chromium'
  ? {channel:'chromium',args:['--enable-webgl','--ignore-gpu-blocklist',
      ...(process.env.CYBERSAND_WEB_SOFTWARE_GL==='1'
        ? ['--use-angle=swiftshader','--enable-unsafe-swiftshader']
        : process.platform === 'win32' ? ['--use-angle=d3d11'] : [])]}
  : {firefoxUserPrefs:{'webgl.force-enabled':true}})});
report.browser = browser.version();
const watchdog = setTimeout(() => {
  report.failure = 'Native '+mode+' watchdog expired';
  save();
  process.exitCode = 1;
  void browser.close();
},growth ? 440000 : 120000);
try {
  const page = await browser.newPage({viewport:{width:1366,height:768}});
  page.on('pageerror',e => {
    if (report.errors.length<20) report.errors.push(String(e).slice(0,500));
  });
  page.on('console',message => {
    const text = message.text();
    if (report.errors.length<20 && /SCRIPT ERROR|RuntimeError|Aborted\(/i.test(text))
      report.errors.push(text.slice(0,500));
    if (report.phases.length<12 && text.includes('WEB_NATIVE_PHASE')) {
      report.phases.push({ms:Date.now()-started,text:text.slice(0,500)});
      save();
    }
  });
  const json = async path => {
    const target = new URL(path,base);
    assert.equal(target.origin,url.origin);
    const response = await page.request.get(target.href);
    assert(response.ok(),'Missing build provenance '+path);
    return response.json();
  };
  const info = await json('build-info.json');
  report.build = {commit:info.source_commit,tree:info.source_tree,local_changes:info.has_local_changes,
    profile:info.profile,inputs_sha256:info.application_inputs_sha256,native_sha256:info.water_runtime.sha256};
  const manifest = await json(info.application_source_manifest);
  assert.equal(manifest.inputs_sha256,report.build.inputs_sha256);
  assert.equal(manifest.inputs[script],desktop.probe_sha256,
    'Desktop and Web fixture sources differ');
  await page.goto(url.href);
  const key = growth ? 'cybersandMaterialCorpus' : 'cybersandNativeProbe';
  await page.waitForFunction(k => window[k]?.terminal,key,{timeout:growth ? 400000 : 90000,polling:250});
  const web = report.web = await page.evaluate(k => window[k],key);
  assert.equal(web.schema,desktop.schema);
  assert(web.ok,JSON.stringify(web.failures));
  if (growth) {
    // Compare completed physical state. Timings, pools and memory capacities vary.
    const evidence = specimen => ({
      paint:specimen.paint.progression,
      start:specimen.paint.saved_start_sha256,
      samples:specimen.spot.samples,
      landscapes:specimen.landscapes.map(({extent,damage_tick,removed_oak_cells,native_render_bytes,checkpoints}) =>
        ({extent,damage_tick,removed_oak_cells,native_render_bytes,
          checkpoints:checkpoints.map(({physical_hash,material_sha256,census}) =>
            ({physical_hash,material_sha256,census}))}))
    });
    assert.deepEqual(evidence(web),evidence(desktop),'Desktop and Web habitat histories differ');
  } else {
    assert(web.web);
    assert.equal(web.threaded,info.profile === 'threaded');
    assert.deepEqual(web.samples,desktop.samples,
      'Ordered native samples differ between desktop and Web. See native.json for both records.');
  }
  assert.deepEqual(report.errors,[]);
  report.passed = true;
  console.log('Desktop and Web native',mode,'samples match',family,info.profile);
} catch (error) {
  report.failure = String(error);
  console.error(error);
  process.exitCode = 1;
} finally {
  clearTimeout(watchdog);
  save();
  await browser.close();
}
