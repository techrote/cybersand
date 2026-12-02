#!/usr/bin/env node
// Real browser APIs with a synthetic application fixture. No Godot/WASM claim.
import {chromium, firefox} from 'playwright';
import {readFileSync, writeFileSync, mkdirSync, mkdtempSync, rmSync} from 'node:fs';
import {createServer} from 'node:http';
import {tmpdir} from 'node:os';
import {join, resolve} from 'node:path';
import {createHash} from 'node:crypto';
import {performance} from 'node:perf_hooks';

const args = new Map();
for (let i = 2; i < process.argv.length; i += 2) args.set(process.argv[i], process.argv[i + 1]);
const browserName = args.get('--browser') || 'chromium';
if (!['chromium', 'firefox'].includes(browserName)) throw new Error('Expected --browser chromium or firefox');
const preserve = args.has('--output');
const output = preserve ? resolve(args.get('--output')) : mkdtempSync(join(tmpdir(), 'cybersand-ux-share-'));
mkdirSync(output, {recursive: true});
const started = performance.now();
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const script = readFileSync(new URL('ux_offline_share.mjs', import.meta.url));
const html = `<!doctype html><html lang="en"><head><meta name="viewport" content="width=device-width, initial-scale=1">
<title>CyberSand offline/share — synthetic browser fixture</title>
<style>body{font:16px system-ui;background:#101c24;color:#e5eff5;margin:24px;max-width:680px}button,input{font:inherit;padding:10px;box-sizing:border-box;margin:4px 0}input{width:100%}details{margin:14px 0}button{border:1px solid #8aa2ad;border-radius:4px;background:#233b48;color:inherit}p{line-height:1.45}label{display:block}</style>
</head><body><h1>Offline/share synthetic fixture</h1><main id="host"></main>
<script type="module">
import {mountOfflineShareLab} from '/ux_offline_share.mjs';
window.CyberSandBrowserIdentity = {schema:'synthetic-browser-fixture',profile:'compat'};
const state = {view:'standard',scale:'fit',touch:'off',privateProfile:'fixture-private-name'};
const applied = [];
const controls = {refusal:null};
const mounted = mountOfflineShareLab({win:window,doc:document,host:document.querySelector('#host'),
getSettings:()=>({...state}),applySettings:settings=>{
if(controls.refusal)return {ok:false,error:controls.refusal};
applied.push(settings);Object.assign(state,settings);return {ok:true,settings:{...state}}}});
window.uxShareFixture = {state,applied,controls,snapshot:mounted.snapshot,destroy:mounted.destroy};
</script></body></html>`;
// Deliberate stale-cache control on a disposable test origin. It touches only
// a synthetic sentinel file and never imports or executes application bytes.
const worker = `self.addEventListener('install',event=>event.waitUntil(self.skipWaiting()));
self.addEventListener('activate',event=>event.waitUntil(self.clients.claim()));
self.addEventListener('fetch',event=>{if(new URL(event.request.url).pathname==='/app/identity-sentinel.wasm')event.respondWith(new Response('old-fixture-runtime',{headers:{'Content-Type':'application/wasm'}}));});`;
const assets = new Map([
  ['/app/', ['text/html; charset=utf-8', html]],
  ['/ux_offline_share.mjs', ['text/javascript', script]],
  ['/fixture-cache-worker.js', ['text/javascript', worker]],
  ['/app/identity-sentinel.wasm', ['application/wasm', 'current-fixture-runtime']],
]);
const report = {schema:'cybersand-web-ux-offline-share-dom-v1',status:'running',browser:browserName,
  host:{platform:process.platform,arch:process.arch,node:process.version},module_sha256:sha(script),
  harness_sha256:sha(readFileSync(new URL(import.meta.url))),
  scope:'Actual Chromium/Firefox DOM, download, clipboard attempt, reload, HTTP connectivity and service-worker lifecycle with synthetic application/identity bytes. No Godot, native simulation, actual browser profile durability, genuine PWA or owner-device acceptance.',
  checks:[],page_errors:[],console_errors:[],page_crashes:[]};
const save = () => writeFileSync(join(output,'report.json'),JSON.stringify(report,null,2)+'\n');
const check = (name,ok,detail={}) => {
  report.checks.push({name,ok:!!ok,...detail}); save();
  if(!ok) throw new Error(name);
};
const holdViewReads = target => target.evaluate(() => {
  window.heldViewReads = [];
  window.originalViewFileReader = window.FileReader;
  window.FileReader = class {
    constructor() { this.readyState=0;this.result=null;window.heldViewReads.push(this); }
    readAsArrayBuffer(file) {
      this.readyState=1;
      const callback=this.onload;
      // Deliberately deliver the captured callback even after abort/detach, to
      // qualify the generation fence. File bytes still come from a real File.
      this.deliver=async()=>{this.result=await file.arrayBuffer();this.readyState=2;callback?.({target:this});};
    }
    abort() { this.readyState=2;this.aborted=true; }
  };
});
const server = createServer((request,response) => {
  const pathname = new URL(request.url,'http://localhost').pathname;
  if(pathname==='/favicon.ico'){response.writeHead(204).end();return;}
  const asset=assets.get(pathname);
  if(!asset){response.writeHead(404).end();return;}
  response.writeHead(200,{'Content-Type':asset[0],'Cache-Control':'no-store'}).end(asset[1]);
});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
let browser,page;
try {
  browser=await ({chromium,firefox}[browserName]).launch({headless:args.get('--headed')!=='true'});
  report.browser_version=browser.version();
  const context=await browser.newContext({viewport:{width:1000,height:900},acceptDownloads:true});
  const origin=`http://127.0.0.1:${server.address().port}`;
  const requests=[];
  context.on('request',request=>requests.push(request.url()));
  await context.route('**/*',route=>new URL(route.request().url()).origin===origin ? route.continue() : route.abort());
  const newObservedPage=async label=>{
    const target=await context.newPage();
    target.on('pageerror',error=>report.page_errors.push(String(error)));
    target.on('console',message=>{if(message.type()==='error')report.console_errors.push(message.text());});
    target.on('crash',()=>report.page_crashes.push(label));
    return target;
  };
  page=await newObservedPage('sharing-and-offline-reload');
  const secretURL=`${origin}/app/?web_ux=1&profile=fixture-private-name&token=fixture-secret#private-world`;
  await page.goto(secretURL,{waitUntil:'load'});
  await page.waitForFunction(()=>window.uxShareFixture);
  check('no-service-worker-installed-by-module',await page.evaluate(async()=>(await navigator.serviceWorker.getRegistrations()).length===0 && !navigator.serviceWorker.controller));
  check('local-server-requirement-visible',await page.locator('#cybersand-ux-offline-heading').textContent()==='Local preview · keep its server running');
  await page.locator('#cybersand-ux-make-link').click();
  const link=await page.locator('#cybersand-ux-share-link').inputValue();
  check('prepared-link-exact-private-state-free-allowlist',link===`${origin}/app/?web_ux=1&ux_link=1&ux_view=standard&ux_scale=fit`);
  check('preparing-link-does-not-navigate-or-rewrite-current-url',page.url()===secretURL);
  check('local-link-limitation-explained',(await page.locator('#cybersand-ux-link-detail').textContent()).includes('same computer'));
  await page.locator('#cybersand-ux-copy-link').click();
  await page.waitForFunction(()=>/copied|selected/.test(document.querySelector('#cybersand-ux-share-status').textContent));
  check('copy-result-or-manual-fallback-visible',true,{message:await page.locator('#cybersand-ux-share-status').textContent()});
  const downloadPending=page.waitForEvent('download');
  await page.locator('#cybersand-ux-view-download').click();
  const download=await downloadPending;
  const downloadedPath=join(output,'view-settings-original.cyview.json');
  await download.saveAs(downloadedPath);
  const bytes=readFileSync(downloadedPath);
  const value=JSON.parse(bytes.toString('utf8'));
  report.download={file:'view-settings-original.cyview.json',sha256:sha(bytes),bytes:bytes.length};
  check('download-original-contains-only-view-schema-and-scale',JSON.stringify(value)===JSON.stringify({schema:'cybersand-web-view-v1',view:'standard',scale:'fit'}));
  check('download-language-does-not-claim-durable-world-save',(await page.locator('#cybersand-ux-share-status').textContent()).includes('download requested'));
  check('snapshot-does-not-include-private-url-or-profile',!/(fixture-private|fixture-secret|private-world)/.test(await page.evaluate(()=>JSON.stringify(window.uxShareFixture.snapshot()))));
  // Presentation files have their own explicit picker, separate from the
  // synthetic/native design inbox. An ordinary file read never applies itself.
  await page.evaluate(()=>Object.assign(window.uxShareFixture.state,{view:'focus',scale:'readable',touch:'paint'}));
  const chooserPending=page.waitForEvent('filechooser');
  await page.locator('#cybersand-ux-view-load').click();
  await (await chooserPending).setFiles(downloadedPath);
  await page.waitForFunction(()=>window.uxShareFixture.snapshot().document_import.status==='ready');
  check('original-downloaded-view-file-previews-without-applying',await page.evaluate(()=>
    window.uxShareFixture.state.view==='focus'&&window.uxShareFixture.state.scale==='readable'&&
    window.uxShareFixture.applied.length===0&&
    window.uxShareFixture.snapshot().document_import.settings.view==='standard'));
  await page.locator('#cybersand-ux-view-apply').click();
  check('view-file-apply-round-trips-only-view-and-scale',await page.evaluate(()=>
    window.uxShareFixture.state.view==='standard'&&window.uxShareFixture.state.scale==='fit'&&
    window.uxShareFixture.state.touch==='paint'&&window.uxShareFixture.state.privateProfile==='fixture-private-name'&&
    window.uxShareFixture.snapshot().document_import.status==='applied'));
  const stageView=async(text,name='fixture-view.cyview.json')=>{
    await page.locator('#cybersand-ux-view-file').setInputFiles({name,mimeType:'application/json',buffer:Buffer.from(text)});
  };
  const invalidDocuments=[
    {name:'private-field-document',reason:'fields',text:'{"schema":"cybersand-web-view-v1","view":"focus","scale":"fit","profile":"fixture-private-document"}'},
    {name:'duplicate-decoded-key-document',reason:'duplicate-field',text:'{"schema":"cybersand-web-view-v1","view":"standard","v\\u0069ew":"focus","scale":"fit"}'},
    {name:'invalid-utf8-document',reason:'utf8',text:Buffer.from([0xc3,0x28])},
  ];
  for(const item of invalidDocuments){
    await stageView(item.text,'fixture-private-filename.cyview.json');
    await page.waitForFunction(reason=>window.uxShareFixture.snapshot().document_import.reason===reason,item.reason);
    check(item.name+'-refuses-without-apply-or-private-filename',await page.evaluate(()=>
      window.uxShareFixture.applied.length===1&&window.uxShareFixture.state.view==='standard'&&
      window.uxShareFixture.state.scale==='fit'&&!/fixture-private-(document|filename)/.test(JSON.stringify(window.uxShareFixture.snapshot()))));
  }
  await page.evaluate(()=>{
    window.viewReadCalls=0;window.originalReadViewBuffer=FileReader.prototype.readAsArrayBuffer;
    FileReader.prototype.readAsArrayBuffer=function(...args){window.viewReadCalls++;return window.originalReadViewBuffer.apply(this,args);};
  });
  await stageView('x'.repeat(4097));
  await page.waitForFunction(()=>window.uxShareFixture.snapshot().document_import.reason==='size');
  check('oversized-view-file-refused-before-reading-bytes',await page.evaluate(()=>window.viewReadCalls===0));
  await page.evaluate(()=>{FileReader.prototype.readAsArrayBuffer=window.originalReadViewBuffer;});
  await stageView(JSON.stringify({schema:'cybersand-web-view-v1',view:'exhibition',scale:'readable'}));
  await page.waitForFunction(()=>window.uxShareFixture.snapshot().document_import.status==='ready');
  await page.evaluate(()=>{window.uxShareFixture.controls.refusal='Readable display needs a scroll viewport from the browser shell.';});
  await page.locator('#cybersand-ux-view-apply').click();
  check('display-provider-refusal-preserves-preview-and-existing-settings',await page.evaluate(()=>
    window.uxShareFixture.snapshot().document_import.status==='apply-refused'&&
    !document.querySelector('#cybersand-ux-view-preview').hidden&&
    document.querySelector('#cybersand-ux-view-import-status').textContent.includes('needs a scroll viewport')&&
    window.uxShareFixture.state.view==='standard'&&window.uxShareFixture.state.scale==='fit'&&window.uxShareFixture.applied.length===1));
  await page.evaluate(()=>{window.uxShareFixture.controls.refusal=null;});
  await page.locator('#cybersand-ux-view-apply').click();
  check('readable-view-document-applies-after-explicit-provider-acceptance',await page.evaluate(()=>
    window.uxShareFixture.state.view==='exhibition'&&window.uxShareFixture.state.scale==='readable'&&
    window.uxShareFixture.state.touch==='paint'&&window.uxShareFixture.applied.length===2));
  await stageView(JSON.stringify({schema:'cybersand-web-view-v1',view:'focus',scale:'integer'}));
  await page.waitForFunction(()=>window.uxShareFixture.snapshot().document_import.status==='ready');
  await page.locator('#cybersand-ux-view-cancel').click();
  check('cancelled-view-preview-does-not-apply',await page.evaluate(()=>
    window.uxShareFixture.snapshot().document_import.status==='cancelled'&&
    document.querySelector('#cybersand-ux-view-preview').hidden&&window.uxShareFixture.applied.length===2));
  await holdViewReads(page);
  await stageView(JSON.stringify({schema:'cybersand-web-view-v1',view:'focus',scale:'fit'}));
  await page.waitForFunction(()=>window.uxShareFixture.snapshot().document_import.status==='reading');
  await page.locator('#cybersand-ux-view-cancel').click();
  await page.evaluate(()=>window.heldViewReads[0].deliver());
  check('cancel-aborts-owned-read-and-ignores-late-callback',await page.evaluate(()=>
    window.heldViewReads[0].aborted&&window.uxShareFixture.snapshot().document_import.status==='cancelled'&&
    window.uxShareFixture.applied.length===2),{provider:'held FileReader fixture with real browser File bytes'});
  await stageView(JSON.stringify({schema:'cybersand-web-view-v1',view:'standard',scale:'fit'}));
  await stageView(JSON.stringify({schema:'cybersand-web-view-v1',view:'focus',scale:'integer'}));
  await page.evaluate(()=>window.heldViewReads[1].deliver());
  check('superseded-file-read-cannot-replace-new-pending-view',await page.evaluate(()=>
    window.heldViewReads[1].aborted&&window.uxShareFixture.snapshot().document_import.status==='reading'&&
    window.uxShareFixture.snapshot().document_import.settings===null));
  await page.evaluate(()=>window.heldViewReads[2].deliver());
  check('latest-view-file-alone-becomes-applicable',await page.evaluate(()=>
    window.uxShareFixture.snapshot().document_import.status==='ready'&&
    window.uxShareFixture.snapshot().document_import.settings.view==='focus'&&
    window.uxShareFixture.snapshot().document_import.settings.scale==='integer'));
  await page.locator('#cybersand-ux-view-cancel').click();
  await page.evaluate(()=>{window.FileReader=window.originalViewFileReader;});
  await page.setViewportSize({width:360,height:740});
  const rect=await page.locator('#cybersand-ux-share-link').boundingBox();
  check('share-address-fits-narrow-window',rect.x>=0&&rect.x+rect.width<=360,{rect});
  await page.screenshot({path:join(output,'share-360.png'),fullPage:true});
  await page.goto(`${origin}/app/?web_ux=1&ux_link=1&ux_view=exhibition&ux_scale=integer`);
  await page.waitForFunction(()=>window.uxShareFixture);
  check('shared-view-applies-once-without-touch-or-profile',await page.evaluate(()=>
    window.uxShareFixture.applied.length===1 && window.uxShareFixture.state.view==='exhibition' &&
    window.uxShareFixture.state.scale==='integer' && window.uxShareFixture.state.touch==='off' &&
    window.uxShareFixture.state.privateProfile==='fixture-private-name'));
  await page.reload();
  await page.waitForFunction(()=>window.uxShareFixture);
  check('local-package-reloads-with-non-loopback-requests-blocked',requests.every(url=>new URL(url).origin===origin));
  await page.goto(`${origin}/app/?web_ux=1&ux_link=2&ux_view=exhibition&ux_scale=integer`);
  await page.waitForFunction(()=>window.uxShareFixture);
  check('unknown-link-version-refuses-without-partial-apply',await page.evaluate(()=>
    window.uxShareFixture.applied.length===0 && window.uxShareFixture.state.view==='standard' &&
    document.querySelector('#cybersand-ux-share-status').textContent.includes('unknown or incomplete')));
  // This deliberately blocks loopback as well: it represents a stopped/unreachable
  // local server, not merely disconnecting the computer from the Internet.
  await context.setOffline(true);
  let reloadRefused=false;
  try {await page.reload({timeout:10000});} catch(error) {
    reloadRefused=true;
    report.offline_reload_rejection={page:'sharing-and-offline-reload',message:String(error),
      scope:'Expected failed navigation while the browser context blocks the local server; separate from the cache-controller scenario.'};
  }
  check('no-cache-does-not-promise-reload-when-local-server-unreachable',
    reloadRefused&&!page.isClosed()&&report.page_crashes.length===0,
    {rejection:report.offline_reload_rejection});
  // Firefox may still be committing its internal network-error document after
  // reload rejects. The following independent service-worker case needs a fresh
  // page, not a second navigation racing that failed document's lifecycle.
  await page.close();
  await context.setOffline(false);
  page=await newObservedPage('cache-controller');
  report.cache_controller_scope={page:'cache-controller',fresh_page:true,same_browser_context:true,
    same_origin:true,previous_page_closed:true,
    scope:'Independent service-worker identity fixture; no claim of recovering the failed navigation page.'};
  await page.goto(`${origin}/app/?web_ux=1`);
  await page.waitForFunction(()=>window.uxShareFixture);
  const clean=await page.evaluate(async()=>await(await fetch('/app/identity-sentinel.wasm')).text());
  check('controlled-fixture-starts-with-current-sentinel',clean==='current-fixture-runtime');
  await page.evaluate(async()=>{
    await navigator.serviceWorker.register('/fixture-cache-worker.js',{scope:'/app/',updateViaCache:'none'});
    await navigator.serviceWorker.ready;
  });
  await page.waitForFunction(()=>navigator.serviceWorker.controller &&
    document.querySelector('.cybersand-ux-offline-share').dataset.offlineStatus==='controller-unverified');
  const stale=await page.evaluate(async()=>await(await fetch('/app/identity-sentinel.wasm')).text());
  check('real-stale-worker-control-is-visible-and-not-mislabelled-safe',stale==='old-fixture-runtime');
  check('worker-warning-opens-without-auto-clearing-site-data',await page.locator('#cybersand-ux-offline-details').evaluate(element=>element.open));
  await holdViewReads(page);
  await page.locator('#cybersand-ux-view-file').setInputFiles({name:'fixture-view.cyview.json',mimeType:'application/json',
    buffer:Buffer.from(JSON.stringify({schema:'cybersand-web-view-v1',view:'focus',scale:'fit'}))});
  await page.waitForFunction(()=>window.uxShareFixture.snapshot().document_import.status==='reading');
  await page.evaluate(()=>window.uxShareFixture.destroy());
  await page.evaluate(()=>window.heldViewReads[0].deliver());
  check('destroy-aborts-owned-view-read-and-rejects-late-result',await page.evaluate(()=>
    window.heldViewReads[0].aborted&&window.uxShareFixture.snapshot().document_import.status==='destroyed'&&
    window.uxShareFixture.applied.length===0));
  check('destroy-removes-controls-but-does-not-unregister-host-worker',await page.evaluate(async()=>
    !document.querySelector('.cybersand-ux-offline-share') && (await navigator.serviceWorker.getRegistrations()).length===1));
  check('no-application-script-errors',report.page_errors.length===0&&report.page_crashes.length===0,
    {errors:report.page_errors,crashed_pages:report.page_crashes});
  check('no-console-errors',report.console_errors.length===0,{errors:report.console_errors});
  report.status='passed';
} catch(error) {
  report.status='failed';report.failure=error.stack||String(error);
  if(page)try{await page.screenshot({path:join(output,'failure.png'),timeout:10000,fullPage:true});}catch{}
} finally {
  report.elapsed_ms=performance.now()-started;save();
  if(browser)await browser.close();
  await new Promise(resolve=>server.close(resolve));
}
console.log(JSON.stringify({status:report.status,browser:browserName,checks:report.checks.length,
  scope:report.scope,report:join(output,'report.json'),failure:report.failure},null,2));
if(report.status==='passed'&&!preserve)rmSync(output,{recursive:true});
process.exitCode=report.status==='passed'?0:1;
