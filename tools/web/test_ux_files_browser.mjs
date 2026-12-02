#!/usr/bin/env node
// Actual browser transport + the unchanged persistent-storage JS primitive.
// The surrounding application observer/callback is a labelled fixture, not Godot.
import {chromium, firefox} from 'playwright';
import {createServer} from 'node:http';
import {readFileSync, writeFileSync, mkdirSync, mkdtempSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join, resolve} from 'node:path';
import {createHash} from 'node:crypto';
import {performance} from 'node:perf_hooks';
import {installAcknowledgementProbe} from './persistence_adversarial_scenarios.mjs';
const args = new Map();
for (let i = 2; i < process.argv.length; i += 2) args.set(process.argv[i], process.argv[i + 1]);
const browserName = args.get('--browser') || 'chromium';
if (!['chromium', 'firefox'].includes(browserName)) throw new Error('Expected chromium or firefox.');
const preserve = args.has('--output');
const output = preserve ? resolve(args.get('--output')) : mkdtempSync(join(tmpdir(), 'cybersand-files-ux-'));
mkdirSync(output, {recursive: true});
const sha = value => createHash('sha256').update(value).digest('hex');
const source = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const platform = source('../../godot/scripts/web_platform.gd');
const persistent = source('../../godot/scripts/web_persistent_storage.gd');
const extract = (text, constant) => {
  const result = text.match(new RegExp(`const ${constant}\\s*:?=\\s*"""([\\s\\S]*?)"""`));
  if (!result) throw new Error(`Missing original ${constant} bridge.`);
  return result[1];
};
const platformJS = extract(platform, 'BRIDGE_SCRIPT');
const persistentJS = extract(persistent, 'JAVASCRIPT');
const moduleBytes = source('ux_files.mjs'), styleBytes = source('ux_files.css');
const html = `<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Files UX browser fixture — no Godot</title><link rel="stylesheet" href="ux_files.css">
<style>body{margin:0;background:#0c1c23;color:#eaf4f5;font:16px system-ui}main{padding:1rem;max-width:52rem}canvas{width:100%;height:120px;background:#26434c}button{font:inherit;padding:.5rem}#imports{display:flex;gap:1rem;flex-wrap:wrap}</style>
</head><body><main><h1>Files UX browser fixture — no Godot</h1><canvas width="512" height="128" tabindex="0"></canvas>
<div id="imports"><button id="import-json">Choose JSON import</button><button id="import-checkpoint">Choose checkpoint import</button><button id="fixture-download">Download fixture</button><button id="fixture-reload">Reload this fixture</button></div>
<section id="files"></section><p id="result" role="status"></p></main>
<script>${platformJS}</script><script>${persistentJS}</script>
<script>
window.transportImports=[]; window.transportFailures=[];
window.CyberSandPlatform.bind((name,bytes)=>{window.transportImports.push({name,bytes:Array.from(new Uint8Array(bytes))});document.querySelector('#result').textContent='Transport received; fixture does not validate this document.';},
  reason=>{window.transportFailures.push(reason);document.querySelector('#result').textContent=reason;},()=>{});
window.cybersand={capabilities:JSON.parse(window.CyberSandPlatform.capabilities()),main_paused:true};
window.publishProfile=p=>window.CyberSandPlatform.publish(JSON.stringify({...window.cybersand,persistent_areas:p}));
document.querySelector('#import-json').onclick=()=>window.CyberSandPlatform.chooseFile('.json',1024);
document.querySelector('#import-checkpoint').onclick=()=>window.CyberSandPlatform.chooseFile('.cyspbackup',64*1024*1024);
document.querySelector('#fixture-reload').onclick=()=>window.location.reload();
document.querySelector('#fixture-download').onclick=()=>{
 const blob=new Blob(['original-fixture-bytes'],{type:'application/octet-stream'}),url=URL.createObjectURL(blob);
 const a=document.createElement('a');a.href=url;a.download='fixture.json';a.click();
 window.CyberSandPlatform.downloadRequested('fixture.json',blob.size);setTimeout(()=>URL.revokeObjectURL(url),1000);
};
const replies=new Map();let token=0;
window.fixtureStore={id:null,bind(id){this.id=id;window.CyberSandPersistent.bind(id,(t,text)=>{const done=replies.get(t);if(done){replies.delete(t);done(JSON.parse(text));}});},
 async open(key){const t=++token,p=new Promise(r=>replies.set(t,r));window.CyberSandPersistent.open(this.id,t,key);return p;},
 begin(){return window.CyberSandPersistent.begin(this.id);},
 stage(name,text){return window.CyberSandPersistent.stage(this.id,name,btoa(text));},
 async commit(){const t=++token,p=new Promise(r=>replies.set(t,r));window.CyberSandPersistent.commit(this.id,t);return p;},
 read(name){const b=window.CyberSandPersistent.readBuffer(this.id,name);return b?new TextDecoder().decode(b):null;},
 close(){window.CyberSandPersistent.close(this.id);}};
</script><script type="module">import {mountFilesLab} from './ux_files.mjs';
window.filesFixture=mountFilesLab({win:window,doc:document,canvas:document.querySelector('canvas'),host:document.querySelector('#files')});
</script></body></html>`;
const assets = new Map([['/', ['text/html', html]], ['/ux_files.mjs', ['text/javascript', moduleBytes]], ['/ux_files.css', ['text/css', styleBytes]]]);
const report = {schema: 'cybersand-web-ux-files-browser-v1', browser: browserName, status: 'running',
  scope: 'Real Chromium/Firefox DOM, file chooser, explicit staged import, simulated DataTransfer drop, downloads, reload dialogs, Web Locks and IndexedDB using exact extracted source bridges. Observer and application callback are fixtures; no Godot/native format validation, simulation, physical OS drag or owner-device acceptance.',
  sources: {'ux_files.mjs':sha(moduleBytes), 'ux_files.css':sha(styleBytes), 'web_platform.gd':sha(platform), 'web_persistent_storage.gd':sha(persistent), 'test_ux_files_browser.mjs':sha(source('test_ux_files_browser.mjs')),
    'persistence_adversarial_scenarios.mjs':sha(source('persistence_adversarial_scenarios.mjs'))},
  host: {platform:process.platform, arch:process.arch, node:process.version}, checks: [], errors: []};
const started = performance.now();
const save = () => writeFileSync(join(output, 'report.json'), JSON.stringify(report, null, 2) + '\n');
const check = (name, passed, detail={}) => {report.checks.push({name, passed:!!passed, ...detail});save();if(!passed)throw new Error(name);};
const server = createServer((req,res)=>{
  const path = new URL(req.url,'http://localhost').pathname;
  if(path==='/favicon.ico'){res.writeHead(204).end();return;}
  const asset=assets.get(path);if(!asset){res.writeHead(404).end();return;}
  res.writeHead(200, {'Content-Type':asset[0], 'Cache-Control':'no-store'}).end(asset[1]);
});
await new Promise(resolve => server.listen(0,'127.0.0.1',resolve));
const origin = `http://127.0.0.1:${server.address().port}/`;
let browser, page;
try {
  browser = await ({chromium, firefox}[browserName]).launch({headless:args.get('--headed') !== 'true'});
  report.browser_version = browser.version();
  const context = await browser.newContext({viewport:{width:1100,height:900}, acceptDownloads:true});
  page = await context.newPage();
  const errors = p => {p.on('pageerror',e=>report.errors.push(String(e)));};
  errors(page);
  const ready = async p => {await p.waitForFunction(()=>window.CyberSandUXFiles);await p.evaluate(async()=>{await CyberSandPlatform.refreshStorage();CyberSandPlatform.publish(JSON.stringify({...window.cybersand,capabilities:JSON.parse(CyberSandPlatform.capabilities())}));});};
  const open = async p => {await p.goto(origin);await ready(p);};
  const snap = p => p.evaluate(()=>window.CyberSandUXFiles.snapshot());
  const drop = async (p,files) => p.evaluate(files=>{
    const dt=new DataTransfer();for(const f of files)dt.items.add(new File([f.bytes],f.name,{type:f.type||'application/json'}));
    const target=document.querySelector('canvas');
    const over=new DragEvent('dragover',{dataTransfer:dt,bubbles:true,cancelable:true});target.dispatchEvent(over);
    const event=new DragEvent('drop',{dataTransfer:dt,bubbles:true,cancelable:true});target.dispatchEvent(event);
    return {over:over.defaultPrevented,drop:event.defaultPrevented};
  },files);
  await open(page);
  check('no-persistent-save-inferred-at-start', (await snap(page)).recovery.code === 'session');
  const mutationCount = await page.evaluate(async () => {
    let changes = 0;
    const observer = new MutationObserver(records => { changes += records.length; });
    observer.observe(document.querySelector('#files'), {subtree: true, attributes: true, childList: true, characterData: true});
    const json = JSON.stringify(window.cybersand);
    for (let i = 0; i < 100; i++) CyberSandPlatform.publish(json);
    await Promise.resolve(); observer.disconnect(); return changes;
  });
  check('unchanged-observations-do-not-mutate-DOM', mutationCount === 0, {observations: 100, mutations: mutationCount});
  const dropped=await drop(page,[{name:'ambiguous.json',bytes:'{"opaque":"original bytes"}'}]);
  check('file-drop-prevents-navigation-and-stages-only',dropped.over&&dropped.drop&&
    (await snap(page)).staged&&await page.evaluate(()=>transportImports.length===0&&CyberSandPlatform.pending===null));
  await page.locator('#import-checkpoint').click();
  check('wrong-selected-import-refuses-before-reading', await page.locator('[data-file-confirm]').isDisabled()&&
    await page.locator('.cyux-file-confirm-detail').textContent().then(t=>t.includes('.cyspbackup')));
  await page.keyboard.press('Escape');
  check('escape-cancels-owner-and-keeps-staged-file', (await snap(page)).staged&&!(await snap(page)).import_pending&&
    await page.evaluate(()=>CyberSandPlatform.pending===null&&transportFailures.length===1));
  await page.locator('#import-json').click();
  check('json-is-not-imported-until-explicit-confirmation',await page.evaluate(()=>transportImports.length===0));
  await page.locator('[data-file-confirm]').click();
  await page.waitForFunction(()=>transportImports.length===1);
  check('selected-import-receives-original-unparsed-bytes',await page.evaluate(()=>
    transportImports[0].name==='ambiguous.json'&&new TextDecoder().decode(new Uint8Array(transportImports[0].bytes))==='{"opaque":"original bytes"}'));
  check('staged-file-consumed-once-and-dialog-retires', !(await snap(page)).staged&&!(await snap(page)).import_pending);
  const nativePicker=page.waitForEvent('filechooser');
  await page.locator('#import-json').click();
  await (await nativePicker).setFiles({name:'normal.json',mimeType:'application/json',buffer:Buffer.from('broken JSON still belongs to the existing validator')});
  await page.waitForFunction(()=>transportImports.length===2);
  check('ordinary-chooser-unchanged-and-corrupt-bytes-not-reinterpreted',await page.evaluate(()=>
    new TextDecoder().decode(new Uint8Array(transportImports[1].bytes))==='broken JSON still belongs to the existing validator'));
  await drop(page,[{name:'too-large-for-import.json',bytes:'x'.repeat(1025)}]);
  await page.locator('#import-json').click();
  check('selected-import-smaller-byte-bound-enforced', await page.locator('[data-file-confirm]').isDisabled());
  await page.locator('[data-file-cancel]').click();
  await page.locator('[data-file-clear]').click();
  await drop(page,[{name:'a.json',bytes:'a'},{name:'b.json',bytes:'b'}]);
  check('multiple-files-refused-without-staging',!(await snap(page)).staged&&
    (await page.locator('.cyux-files-transfer').textContent()).includes('exactly one'));
  await drop(page,[{name:'not-a-document.exe',bytes:'opaque'}]);
  check('unsupported-type-refused-clearly',!(await snap(page)).staged&&
    (await page.locator('.cyux-files-transfer').textContent()).includes('Stage a'));
  await drop(page,[{name:'empty.json',bytes:''}]);
  check('empty-file-refused-before-transfer',!(await snap(page)).staged&&
    (await page.locator('.cyux-files-transfer').textContent()).includes('empty'));
  await drop(page,[{name:'literal<img>.json',bytes:'{}'}]);
  check('file-names-are-text-not-markup', await page.locator('.cyux-files-staged img').count()===0&&
    (await page.locator('.cyux-files-staged').textContent()).includes('literal<img>'));
  await page.locator('[data-file-clear]').click();

  // Hold a real File read at the boundary; cancel and open a different owner
  // before releasing it. No late bytes or failure may enter the new request.
  await page.evaluate(()=>{window.originalArrayBuffer=File.prototype.arrayBuffer;File.prototype.arrayBuffer=function(){
    if(this.name==='slow.json')return new Promise(resolve=>{window.releaseSlowRead=()=>resolve(new TextEncoder().encode('late').buffer);});
    return window.originalArrayBuffer.call(this);
  };});
  await drop(page,[{name:'slow.json',bytes:'{}'}]);
  await page.locator('#import-json').click();await page.locator('[data-file-confirm]').click();
  await page.waitForFunction(()=>window.releaseSlowRead);
  await page.locator('[data-file-cancel]').click();
  const nextPicker=page.waitForEvent('filechooser');await page.locator('#import-json').click();
  const chooser=await nextPicker;
  await page.evaluate(async()=>{window.releaseSlowRead();await Promise.resolve();await Promise.resolve();});
  check('cancelled-late-read-cannot-enter-new-owner',await page.evaluate(()=>transportImports.length===2&&CyberSandPlatform.pending!==null));
  await chooser.setFiles({name:'next.json',mimeType:'application/json',buffer:Buffer.from('next owner')});
  await page.waitForFunction(()=>transportImports.length===3);
  check('new-owner-survives-old-read-completion',await page.evaluate(()=>transportImports[2].name==='next.json'));
  await page.evaluate(()=>{File.prototype.arrayBuffer=window.originalArrayBuffer;});

  const pendingDownload=page.waitForEvent('download');await page.locator('#fixture-download').click();
  const download=await pendingDownload;await download.saveAs(join(output,'original-download.json'));
  const downloaded=readFileSync(join(output,'original-download.json'));
  check('original-download-bytes-collected-by-browser',downloaded.toString()==='original-fixture-bytes',{sha256:sha(downloaded),bytes:downloaded.length});
  check('download-status-remains-a-request', (await page.locator('.cyux-files-transfer').textContent()).includes('cannot confirm a completed file')&&
    (await snap(page)).downloads_requested===1);

  await page.evaluate(()=>publishProfile({ready:true,durable_generation:1,areas:{a:{dirty:true}}}));
  check('dirty-profile-attaches-scoped-leave-warning',(await snap(page)).leave_warning_attached&&(await snap(page)).recovery.code==='unsaved');
  await page.locator('canvas').click();
  const reloadState=await page.evaluate(()=>({marker:window.fixtureReloadMarker=Math.random(),
    activation:{isActive:navigator.userActivation.isActive,hasBeenActive:navigator.userActivation.hasBeenActive}}));
  report.reload_warning={trigger:'Trusted fixture button calling window.location.reload()',activation:reloadState.activation,
    scope:'A real page-initiated reload warning; browser chrome and automation reload are distinct routes.'};
  check('reload-warning-has-sticky-user-activation',reloadState.activation.hasBeenActive,report.reload_warning);
  // Pinned Playwright Firefox Page.reload invokes Browser:Reload. A minimal
  // activated-page probe showed that command bypassing beforeunload entirely,
  // while a trusted button calling location.reload reached the original handler.
  // Keep this strict real-dialog gate; ordinary page.reload is exercised below.
  const dialogPending=page.waitForEvent('dialog');
  const reload=page.locator('#fixture-reload').click({timeout:10000}).catch(error=>({error:String(error)}));
  const leaveDialog=await dialogPending;
  check('real-browser-reload-warning',leaveDialog.type()==='beforeunload');
  await leaveDialog.dismiss();const reloadResult=await reload;
  check('dismissed-reload-retains-current-page',!reloadResult?.error&&(await snap(page)).recovery.code==='unsaved'&&
    await page.evaluate(marker=>window.fixtureReloadMarker===marker,reloadState.marker),{reload_error:reloadResult?.error||null});
  await page.evaluate(()=>publishProfile({ready:true,durable_generation:2,areas:{}}));
  check('acknowledgement-removes-leave-listener',!(await snap(page)).leave_warning_attached);
  await page.reload();await ready(page);
  check('normal-reload-has-no-invented-profile-or-save',(await snap(page)).recovery.code==='session');

  const firstOpen=await page.evaluate(async()=>{fixtureStore.bind('first');return await fixtureStore.open('ux-files-original-profile');});
  check('actual-storage-open-under-exclusive-lock',firstOpen.ok&&firstOpen.generation===0, {generation:firstOpen.generation});
  const commit=await page.evaluate(async()=>{
    fixtureStore.begin();fixtureStore.stage('manifest.json','acknowledged-original');
    publishProfile({ready:true,busy:true,durable_generation:0,areas:{}});
    const value=await fixtureStore.commit();
    publishProfile({ready:true,busy:false,durable_generation:value.generation,areas:{}});
    return value;
  });
  check('actual-atomic-storage-acknowledgement',commit.ok&&commit.generation===1&&
    (await snap(page)).recovery.code==='acknowledged',{durability:commit.durability});
  const other=await context.newPage();errors(other);await open(other);
  const refused=await other.evaluate(async()=>{
    fixtureStore.bind('second');const value=await fixtureStore.open('ux-files-original-profile');
    publishProfile({ready:false,quarantined:true,message:value.error,areas:{}});return value;
  });
  check('actual-second-tab-lock-refusal-explained',!refused.ok&&(await snap(other)).recovery.code==='locked', {error:refused.error});
  check('lock-refusal-offers-safe-release-and-retry', (await other.locator('.cyux-files-recovery').textContent()).includes('Save & Menu'));
  await page.evaluate(()=>fixtureStore.close());
  const secondOpen=await other.evaluate(async()=>{fixtureStore.close();fixtureStore.bind('third');return await fixtureStore.open('ux-files-original-profile');});
  check('owner-release-allows-explicit-retry',secondOpen.ok&&secondOpen.generation===1&&
    await other.evaluate(()=>fixtureStore.read('manifest.json')==='acknowledged-original'));
  await other.evaluate(()=>{fixtureStore.begin();fixtureStore.stage('manifest.json','unacknowledged-stage');fixtureStore.close();});
  await other.reload();await ready(other);
  const reopened=await other.evaluate(async()=>{fixtureStore.bind('after-reload');return await fixtureStore.open('ux-files-original-profile');});
  check('reload-before-publication-retains-original-atomic-generation',reopened.ok&&reopened.generation===1&&
    await other.evaluate(()=>fixtureStore.read('manifest.json')==='acknowledged-original'));
  await other.evaluate(()=>fixtureStore.close());await other.close();
  await page.evaluate(()=>publishProfile({ready:false,publication_uncertain:true,durable_generation:1,areas:{}}));
  check('missing-acknowledgement-does-not-become-a-save', (await snap(page)).recovery.code==='uncertain'&&(await snap(page)).leave_warning_attached);
  await page.evaluate(()=>publishProfile({ready:false,quarantined:true,message:'Persistent manifest runtime identity is incompatible',areas:{}}));
  check('incompatible-profile-gives-matching-evaluator-advice',(await snap(page)).recovery.code==='incompatible');
  await page.evaluate(()=>CyberSandPlatform.publish(JSON.stringify({capabilities:{secure_context:true,indexed_db:false,web_locks:true}})));
  check('unavailable-storage-has-clear-refusal',(await snap(page)).recovery.code==='unavailable');

  // A mismatched inbox file must not strand the user in that format. Choosing
  // another file keeps the original request and its unmodified accept/limit.
  const transferCount=await page.evaluate(()=>transportImports.length);
  await drop(page,[{name:'keep-for-later.json',bytes:'{"staged":"unchanged"}'}]);
  await page.locator('#import-checkpoint').click();
  const fallbackRequest=await page.evaluate(()=>CyberSandPlatform.pending.id);
  check('mismatched-file-offers-explicit-alternative-picker',
    await page.locator('[data-file-confirm]').isDisabled()&&
    await page.locator('[data-file-other]').isEnabled());
  const alternativePicker=page.waitForEvent('filechooser');
  await page.locator('[data-file-other]').click();
  const alternative=await alternativePicker;
  const fallbackPending=await page.evaluate(()=>({id:CyberSandPlatform.pending.id,
    accept:CyberSandPlatform.pending.element.accept,transfer:CyberSandUXFiles.snapshot().transfer}));
  check('alternative-picker-retains-selected-importer-and-owner',
    fallbackPending.id===fallbackRequest&&fallbackPending.accept==='.cyspbackup'&&
    fallbackPending.transfer.request_id===fallbackRequest&&fallbackPending.transfer.phase==='choosing');
  await alternative.setFiles({name:'chosen.cyspbackup',mimeType:'application/octet-stream',
    buffer:Buffer.from('original checkpoint transport fixture; no native validation')});
  await page.waitForFunction(count=>transportImports.length===count+1,transferCount);
  check('alternative-file-delivered-without-consuming-staged-document',
    (await snap(page)).staged&&(await snap(page)).transfer.source==='chooser'&&
    (await snap(page)).transfer.phase==='delivered'&&
    await page.evaluate(()=>transportImports.at(-1).name==='chosen.cyspbackup'&&
      new TextDecoder().decode(new Uint8Array(transportImports.at(-1).bytes))===
        'original checkpoint transport fixture; no native validation'));
  await page.locator('[data-file-clear]').click();

  await page.evaluate(()=>{
    window.transportOriginalRead=File.prototype.arrayBuffer;
    File.prototype.arrayBuffer=function(){
      if(this.name==='late-native.json')return new Promise((resolve,reject)=>{
        window.rejectLateNativeRead=()=>reject(new Error('old cancelled read failed'));
      });
      if(this.name==='unreadable.json')return Promise.reject(new DOMException('Selected file is no longer readable.','NotReadableError'));
      if(this.name==='expanded-read.json')return Promise.resolve(new ArrayBuffer(2048));
      if(this.name==='pagehide.json')return new Promise(resolve=>{
        window.releasePagehideRead=()=>resolve(new TextEncoder().encode('discarded after pagehide').buffer);
      });
      return window.transportOriginalRead.call(this);
    };
  });
  const slowPicker=page.waitForEvent('filechooser');
  await page.locator('#import-json').click();
  await (await slowPicker).setFiles({name:'late-native.json',mimeType:'application/json',buffer:Buffer.from('{}')});
  await page.waitForFunction(()=>window.rejectLateNativeRead);
  check('ordinary-chooser-read-has-owned-cancel-and-bounded-status',
    (await snap(page)).transfer.phase==='reading'&&(await snap(page)).transfer.pending&&
    await page.locator('[data-file-cancel-pending]').isVisible()&&
    await page.locator('[data-file-choose]').isDisabled());
  await drop(page,[{name:'cannot-replace-reading.json',bytes:'{}'}]);
  check('staging-cannot-replace-an-active-ordinary-request',
    !(await snap(page)).staged&&(await snap(page)).transfer.phase==='reading'&&
    (await page.locator('.cyux-files-transfer').textContent()).includes('Finish or cancel'));
  await page.locator('[data-file-cancel-pending]').click();
  check('inbox-cancel-retires-only-current-transfer',
    (await snap(page)).transfer.phase==='cancelled'&&!(await snap(page)).transfer.pending&&
    await page.evaluate(()=>CyberSandPlatform.pending===null)&&
    (await page.locator('.cyux-files-transfer').textContent()).includes('No file was sent'));
  const replacementPicker=page.waitForEvent('filechooser');
  await page.locator('#import-json').click();
  const replacementChooser=await replacementPicker;
  const replacementId=await page.evaluate(()=>CyberSandPlatform.pending.id);
  await page.evaluate(async()=>{window.rejectLateNativeRead();await Promise.resolve();await Promise.resolve();});
  check('old-read-failure-cannot-overwrite-new-transfer-feedback',
    (await snap(page)).transfer.request_id===replacementId&&(await snap(page)).transfer.phase==='choosing'&&
    await page.evaluate(count=>transportImports.length===count+1&&
      !transportFailures.at(-1).includes('old cancelled'),transferCount));
  await replacementChooser.setFiles({name:'replacement.json',mimeType:'application/json',buffer:Buffer.from('replacement owner bytes')});
  await page.waitForFunction(count=>transportImports.length===count+2,transferCount);
  check('replacement-owner-receives-its-original-bytes',
    (await snap(page)).transfer.request_id===replacementId&&(await snap(page)).transfer.phase==='delivered'&&
    await page.evaluate(()=>new TextDecoder().decode(new Uint8Array(transportImports.at(-1).bytes))==='replacement owner bytes'));

  for(const [name,diagnostic] of [['unreadable.json','NotReadableError'],['expanded-read.json','import limit']]){
    await drop(page,[{name,bytes:'{}'}]);
    await page.locator('#import-json').click();await page.locator('[data-file-confirm]').click();
    await page.waitForFunction(()=>CyberSandUXFiles.snapshot().transfer.phase==='failed');
    check(name+'-failure-is-visible-without-claiming-validation',
      !(await snap(page)).transfer.pending&&!(await snap(page)).import_pending&&
      await page.evaluate(count=>transportImports.length===count+2&&CyberSandPlatform.pending===null,transferCount)&&
      (await page.locator('.cyux-files-transfer').textContent()).includes('No file was sent')&&
      (await page.locator('.cyux-files-transfer-diagnostics p').textContent()).includes(diagnostic));
  }

  await drop(page,[{name:'message.json',bytes:'not parsed by this fixture'}]);
  await page.locator('#import-json').click();await page.locator('[data-file-confirm]').click();
  await page.waitForFunction(count=>transportImports.length===count+3,transferCount);
  await page.evaluate(()=>CyberSandPlatform.publish(JSON.stringify({...window.cybersand,
    workbench:{message:'Import refused: <fixture status only; no native validator>'}})));
  check('application-message-is-observed-text-and-delivery-is-not-validation',
    (await snap(page)).transfer.phase==='delivered'&&(await snap(page)).application_message_observed&&
    (await page.locator('.cyux-files-workbench-message').textContent())===
      'Workbench: Import refused: <fixture status only; no native validator>'&&
    await page.locator('.cyux-files-workbench-message > *').count()===0&&
    !JSON.stringify(await snap(page)).includes('message.json')&&
    !('validated' in (await snap(page)).transfer));
  const settledMutations=await page.evaluate(async()=>{
    let changes=0;const observer=new MutationObserver(records=>{changes+=records.length;});
    observer.observe(document.querySelector('#files'),{subtree:true,attributes:true,childList:true,characterData:true});
    const json=JSON.stringify(window.cybersand);
    for(let i=0;i<100;i++)CyberSandPlatform.publish(json);
    await Promise.resolve();observer.disconnect();return changes;
  });
  check('unchanged-application-messages-do-not-mutate-DOM',settledMutations===0,
    {observations:100,mutations:settledMutations});

  await page.evaluate(()=>publishProfile({ready:true,durable_generation:3,areas:{a:{dirty:true}}}));
  await drop(page,[{name:'pagehide.json',bytes:'{}'}]);
  await page.locator('#import-json').click();await page.locator('[data-file-confirm]').click();
  await page.waitForFunction(()=>window.releasePagehideRead);
  await page.evaluate(()=>window.dispatchEvent(new PageTransitionEvent('pagehide',{persisted:true})));
  check('pagehide-retires-owned-read-and-clears-staged-reference',
    (await snap(page)).transfer.phase==='cancelled'&&!(await snap(page)).leave_warning_attached&&
    !(await snap(page)).staged&&!(await snap(page)).import_pending&&
    await page.evaluate(()=>CyberSandPlatform.pending===null),
    {event_kind:'Synthetic persisted pagehide; not proof of browser bfcache entry'});
  await page.evaluate(async()=>{
    window.releasePagehideRead();await Promise.resolve();await Promise.resolve();
    window.dispatchEvent(new PageTransitionEvent('pageshow',{persisted:true}));
    File.prototype.arrayBuffer=window.transportOriginalRead;
  });
  check('pageshow-recovers-warning-without-reviving-old-file-read',
    (await snap(page)).leave_warning_attached&&!(await snap(page)).staged&&
    (await snap(page)).transfer.phase==='cancelled'&&
    await page.evaluate(count=>transportImports.length===count+3,transferCount)&&
    (await page.locator('.cyux-files-transfer').textContent()).includes('inbox was cleared'),
    {event_kind:'Synthetic persisted pageshow; actual reload gates remain separate'});
  await page.evaluate(()=>publishProfile({ready:true,durable_generation:4,areas:{}}));

  // Qualify the test-only ACK boundary itself before relying on it with Godot.
  // These deliberately incomplete envelopes contain fixture strings, not native
  // worlds, and are never passed to an application importer or validator.
  await page.evaluate(installAcknowledgementProbe);
  const probeOpened=await page.evaluate(async()=>{
    fixtureStore.bind('ack-probe-fixture');
    return await fixtureStore.open('ux-ack-probe-synthetic-envelopes');
  });
  check('ack-probe-fixture-opens-original-store',probeOpened.ok&&probeOpened.generation===0);
  const seedAck=await page.evaluate(async()=>{
    const hex=bytes=>Array.from(bytes,byte=>byte.toString(16).padStart(2,'0')).join('');
    const hash=async bytes=>new Uint8Array(await crypto.subtle.digest('SHA-256',bytes));
    const encode=async(magic,metadata,native=new Uint8Array())=>{
      const bytes=new Uint8Array(52+metadata.length+native.length),view=new DataView(bytes.buffer);
      bytes.set(new TextEncoder().encode(magic));view.setUint32(8,1,true);
      view.setUint32(12,metadata.length,true);view.setUint32(16,native.length,true);
      bytes.set(metadata,52);bytes.set(native,52+metadata.length);
      bytes.set(await hash(bytes.subarray(52)),20);return bytes;
    };
    window.stageProbeRevision=async revision=>{
      if(!fixtureStore.begin())throw new Error('Original fixture store refused staging.');
      const areas={};
      for(const id of ['a','b','c']){
        const payload=new TextEncoder().encode('fixture payload only '+id+' revision '+revision);
        const bytes=await encode('CYSAREA',new TextEncoder().encode('fixture metadata only'),payload);
        const name='area-'+id+'.cypa';
        areas[id]={blob:name,sha256:hex(await hash(bytes)),native_sha256:hex(await hash(payload)),
          physical_hash:revision.toString(16).padStart(16,'0'),completed_tick:revision};
        if(!CyberSandPersistent.stage(fixtureStore.id,name,btoa(String.fromCharCode(...bytes))))throw new Error('Fixture area staging failed.');
      }
      const metadata={revision,session_id:'fixture-not-native',compatibility:'fixture-only',active_area:'a',areas};
      const current=await encode('CYSPROF',new TextEncoder().encode(JSON.stringify(metadata)));
      if(!CyberSandPersistent.stage(fixtureStore.id,'current.cypm',btoa(String.fromCharCode(...current))))throw new Error('Fixture manifest staging failed.');
    };
    await stageProbeRevision(1);return await fixtureStore.commit();
  });
  await page.evaluate(async()=>{
    window.__cyuxAckProbe.armed_revision=1;window.fixtureAckDelivered=false;
    await stageProbeRevision(2);
    window.fixtureHeldCommit=fixtureStore.commit().then(value=>{window.fixtureAckDelivered=true;return value;});
  });
  await page.waitForFunction(()=>__cyuxAckProbe.completed||__cyuxAckProbe.error);
  const heldProbe=await page.evaluate(()=>({held:__cyuxAckProbe.held,error:__cyuxAckProbe.error,
    received:__cyuxAckProbe.received,forwarded:__cyuxAckProbe.forwarded,
    app_callback_delivered:fixtureAckDelivered,capture:__cyuxAckProbe.capture}));
  report.ack_probe_fixture={scope:'Test instrumentation over real original browser storage with synthetic envelopes; no Godot/native validator or native recovery claim.',seed:seedAck,held:heldProbe};
  check('ack-probe-holds-original-completion-without-inventing-app-ack',
    seedAck.ok&&seedAck.generation===1&&heldProbe.held&&!heldProbe.error&&
    !heldProbe.app_callback_delivered&&heldProbe.received-heldProbe.forwarded===1&&
    heldProbe.capture?.receipt?.generation===2&&heldProbe.capture.manifest.revision===2,
    {probe:heldProbe});
  check('ack-probe-readonly-inspection-matches-original-committed-bytes',
    heldProbe.capture.current.payload_checksum===heldProbe.capture.current.envelope_checksum&&
    Object.values(heldProbe.capture.areas).every(area=>area.envelope_sha256===area.manifest_envelope_sha256&&
      area.native_payload_sha256===area.record.native_sha256&&area.payload_checksum===area.envelope_checksum));
  await page.reload();await ready(page);
  const reopenedProbe=await page.evaluate(async()=>{
    fixtureStore.bind('ack-probe-reloaded');
    const result=await fixtureStore.open('ux-ack-probe-synthetic-envelopes');
    const bytes=CyberSandPersistent.readBuffer(fixtureStore.id,'current.cypm');
    const digest=bytes?Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),value=>value.toString(16).padStart(2,'0')).join(''):'';
    return {result,current_sha256:digest,old_probe_present:!!window.__cyuxAckProbe};
  });
  check('ack-probe-fixture-reload-retains-commit-without-delivered-callback',
    reopenedProbe.result.ok&&reopenedProbe.result.generation===2&&!reopenedProbe.old_probe_present&&
    reopenedProbe.current_sha256===heldProbe.capture.current.sha256,{reopened:reopenedProbe});
  await page.evaluate(()=>fixtureStore.close());

  await page.setViewportSize({width:360,height:740});
  await drop(page,[{name:'small.json',bytes:'{}'}]);await page.locator('#import-json').click();
  const rect=await page.locator('.cyux-files-confirm').boundingBox();
  check('small-window-confirmation-remains-reachable',rect.x>=0&&rect.y>=0&&rect.x+rect.width<=360&&rect.y+rect.height<=740,{rect});
  await page.screenshot({path:join(output,'files-small-window.png')});
  await page.locator('[data-file-cancel]').click();
  await page.evaluate(()=>filesFixture.destroy());
  check('teardown-releases-hooks-and-listeners',await page.evaluate(()=>!window.CyberSandUXFiles&&!document.querySelector('.cyux-files-confirm')&&CyberSandPlatform.pending===null));
  check('no-page-errors',report.errors.length===0,{errors:report.errors});
  report.status='passed';
} catch(error) {
  report.status='failed';report.failure=error.stack||String(error);
  if(page)try{await page.screenshot({path:join(output,'failure.png'),timeout:10000});}catch{}
} finally {
  report.elapsed_ms=performance.now()-started;save();
  if(browser)await browser.close();await new Promise(resolve=>server.close(resolve));
}
console.log(JSON.stringify({status:report.status,browser:browserName,checks:report.checks.length,report:join(output,'report.json'),failure:report.failure},null,2));
if(report.status==='passed'&&!preserve)rmSync(output,{recursive:true});
process.exitCode=report.status==='passed'?0:1;
