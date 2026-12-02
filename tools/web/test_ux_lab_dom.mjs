#!/usr/bin/env node
// Actual Python-generated shell/modules; Engine is a labelled startup sink.
// These browser receipts never claim Godot, WASM or native World execution.
import {chromium, firefox} from 'playwright';
import {readFileSync, writeFileSync, mkdirSync, mkdtempSync, rmSync, readdirSync} from 'node:fs';
import {createServer} from 'node:http';
import {tmpdir} from 'node:os';
import {join, resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
import {spawnSync, execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {performance} from 'node:perf_hooks';

const args = new Map();
for (let i = 2; i < process.argv.length; i += 2) args.set(process.argv[i], process.argv[i + 1]);
const browserName = args.get('--browser') || 'chromium';
if (!['chromium', 'firefox'].includes(browserName)) throw new Error('Expected --browser chromium or firefox.');
const preserve = args.has('--output');
const output = preserve ? resolve(args.get('--output')) : mkdtempSync(join(tmpdir(), 'cybersand-ux-integrated-'));
const generated = join(output, 'generated-shell');
mkdirSync(generated, {recursive: true});
const root = fileURLToPath(new URL('../../', import.meta.url));
const local = name => readFileSync(new URL(name, import.meta.url));
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const platformSource = local('../../godot/scripts/web_platform.gd');
const platformMatch = platformSource.toString('utf8').match(/const BRIDGE_SCRIPT\s*:?=\s*"""([\s\S]*?)"""/);
if (!platformMatch) throw new Error('Cannot find the exact Web platform bridge.');
const sourceFiles = ['browser_shell.py', 'browser_shell.mjs', 'browser_shell.css',
  'ux_lab.mjs', 'ux_lab.css', 'ux_display_input.mjs', 'ux_display_input.css',
  'ux_files.mjs', 'ux_files.css', 'ux_offline_share.mjs', 'test_ux_lab_dom.mjs'];
const sources = Object.fromEntries(sourceFiles.map(name => [name, sha(local(name))]));
sources['godot/scripts/web_platform.gd'] = sha(platformSource);
const git = (...parts) => execFileSync('git', parts, {cwd: root, encoding: 'utf8'}).trim();
const identity = {profile: 'compat', source_commit: git('rev-parse', 'HEAD'),
  source_tree: git('rev-parse', 'HEAD^{tree}'), has_local_changes: git('status', '--porcelain').length > 0,
  source_identity_kind: 'generated-shell-fixture-with-source-hashes-no-native-payload',
  application_inputs_sha256: sha(JSON.stringify(sources)),
  water_runtime: {sha256: sha('synthetic fixture: no native runtime is loaded')},
  godot: 'synthetic Engine startup sink; no Godot/WASM execution'};
const fixtureHTML = `<!doctype html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>CyberSand generated shell fixture — no native simulation</title>
<style>html,body{margin:0;height:100%;overflow:hidden;background:#07141c;color:#e4f2f4;font:14px system-ui}
#canvas{display:block;width:100vw;height:100vh;outline:none}#fixture-status{position:fixed;z-index:50;bottom:8px;left:10px;max-width:55%;font-size:11px;pointer-events:none;color:#b6d5dd;background:#07141ccc;padding:4px}</style>
</head><body><canvas id="canvas" width="1280" height="800" tabindex="0" aria-label="Synthetic generated-shell fixture"></canvas>
<p id="fixture-status">Generated shell fixture · no native simulation</p>
<script>${platformMatch[1]}</script>
<script>
window.fixtureSettingEvents=[];
document.addEventListener('cybersand-ux-settings-change',event=>fixtureSettingEvents.push({...event.detail}));
window.fixtureImports=[];window.fixtureFailures=[];
CyberSandPlatform.bind((name,bytes)=>fixtureImports.push({name,size:bytes.byteLength}),message=>fixtureFailures.push(String(message)),()=>{});
window.fixturePublish=(profile=null,storageAvailable=true,storageProtected=false)=>{
  const caps=JSON.parse(CyberSandPlatform.capabilities());
  caps.native_available=true;caps.storage={available:storageAvailable,persisted:storageProtected};
  const state={schema:'cybersand-web-observation-v1',uptime_ms:1000,process_frames:10,fps:10,main_paused:true,extent:[512,512],capabilities:caps};
  if(profile!==null)state.persistent_areas=profile;
  CyberSandPlatform.publish(JSON.stringify(state));
};
class Engine {
  constructor(config){window.engineFixture={config:JSON.parse(JSON.stringify(config)),backing:[document.getElementById('canvas').width,document.getElementById('canvas').height],start_calls:0,result:'constructed',scope:'Engine stub only; no native runtime'};}
  startGame(){engineFixture.start_calls++;return Promise.resolve();}
}
const GODOT_CONFIG={canvasResizePolicy:2,args:[],executable:'fixture-no-runtime'};
const engine = new Engine(GODOT_CONFIG);
engine.startGame().then(()=>{engineFixture.result='started';}).catch(error=>{engineFixture.result='refused';engineFixture.error=String(error.message||error);});
const ctx=document.getElementById('canvas').getContext('2d');
for(let y=0;y<800;y+=16)for(let x=0;x<1280;x+=16){ctx.fillStyle=((x+y)/16)%2?'#123441':'#1b4c5e';ctx.fillRect(x,y,16,16)}
ctx.fillStyle='#d2ede9';ctx.font='25px system-ui';ctx.fillText('Browser presentation fixture',50,70);ctx.font='17px system-ui';ctx.fillText('No Godot / WASM / World execution',50,105);
</script></body></html>`;
writeFileSync(join(generated, 'index.html'), fixtureHTML);
writeFileSync(join(generated, 'fixture-identity.json'), JSON.stringify(identity, null, 2) + '\n');
const installer = `import importlib.util, json, pathlib, sys
spec = importlib.util.spec_from_file_location("browser_shell", sys.argv[1])
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
target = pathlib.Path(sys.argv[2])
identity = json.loads((target / "fixture-identity.json").read_text())
receipt = module.install_browser_shell(target, identity)
(target / "installer-receipt.json").write_text(json.dumps(receipt, indent=2) + "\\n")
`;
const report = {schema: 'cybersand-web-ux-generated-shell-dom-v1', status: 'running', browser: browserName,
  scope: 'Real browser against actual browser_shell.install_browser_shell output and source modules/bridge. Engine startup is a stub; observer states and drops are explicit fixtures. No Godot/WASM/native validation, production offline-cache qualification or owner-device acceptance.',
  sources, fixture_identity: identity, host: {platform: process.platform, arch: process.arch, node: process.version},
  checks: [], page_errors: [], console_errors: []};
const started = performance.now();
const save = () => writeFileSync(join(output, 'report.json'), JSON.stringify(report, null, 2) + '\n');
const check = (name, ok, detail = {}) => {report.checks.push({name, ok: !!ok, ...detail});save();if (!ok) throw new Error(name);};
let browser, server, page;
try {
  const installed = spawnSync(process.env.CODEX_PRIMARY_RUNTIME_PYTHON || 'python3', ['-c', installer,
    fileURLToPath(new URL('browser_shell.py', import.meta.url)), generated], {encoding:'utf8', cwd:root, timeout:30000});
  if (installed.status !== 0) throw new Error(`Generated shell installer failed: ${installed.error || installed.stderr}`);
  const receipt = JSON.parse(readFileSync(join(generated, 'installer-receipt.json'), 'utf8'));
  report.installer_receipt = receipt;
  const assets = new Map(readdirSync(generated).filter(name=>!name.endsWith('.json')).map(name=>[name, readFileSync(join(generated,name))]));
  report.generated_html_sha256 = sha(assets.get('index.html'));
  check('actual-installer-source-custody',Object.entries(receipt.ux_lab.inputs).every(([name,digest])=>sources[name]===digest&&sha(assets.get(name))===digest)
    &&receipt.ux_lab.reference_size[0]===1280&&receipt.ux_lab.reference_size[1]===800);
  const worker = `self.addEventListener('install',event=>self.skipWaiting());self.addEventListener('activate',event=>event.waitUntil(self.clients.claim()));`;
  server = createServer((request,response)=>{
    const path = new URL(request.url,'http://localhost').pathname;
    if(path==='/favicon.ico'){response.writeHead(204).end();return;}
    if(path==='/controlled/sw.js'){response.writeHead(200,{'Content-Type':'text/javascript; charset=utf-8','Cache-Control':'no-store'}).end(worker);return;}
    if(path==='/controlled/setup.html'){response.writeHead(200,{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store'}).end('<!doctype html><meta charset="utf-8"><title>Local test worker setup</title><p>Isolated test origin</p>');return;}
    const name=path==='/'?'index.html':path.startsWith('/controlled/')?path.slice('/controlled/'.length):path.slice(1);
    const asset=assets.get(name);
    if(!asset){response.writeHead(404).end();return;}
    const mime=name.endsWith('.html')?'text/html':name.endsWith('.css')?'text/css':'text/javascript';
    response.writeHead(200,{'Content-Type':`${mime}; charset=utf-8`,'Cache-Control':'no-store'}).end(asset);
  });
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  const origin=`http://127.0.0.1:${server.address().port}`;
  browser=await({chromium,firefox}[browserName]).launch({headless:args.get('--headed')!=='true'});
  report.browser_version=browser.version();
  const context=await browser.newContext({viewport:{width:1600,height:1000},acceptDownloads:true});
  page=await context.newPage();page.setDefaultTimeout(15000);
  const requests=[];
  page.on('request',request=>requests.push(new URL(request.url()).pathname));
  const errors=p=>{p.on('pageerror',error=>report.page_errors.push(String(error)));p.on('console',message=>{if(message.type()==='error')report.console_errors.push(message.text());});};
  errors(page);
  await page.goto(origin+'/');await page.waitForFunction(()=>window.CyberSandBrowser&&window.engineFixture?.result==='started');
  check('default-route-retains-original-policy-and-controls',await page.evaluate(()=>engineFixture.config.canvasResizePolicy===2&&engineFixture.start_calls===1&&
    !window.CyberSandUXBootstrap&&!window.CyberSandUX&&!window.CyberSandUXFiles&&!document.getElementById('cybersand-ux-lab')&&!!document.getElementById('cybersand-browser-tools')));
  check('default-route-does-not-fetch-ux-modules-or-styles',!requests.some(path=>/\/ux_/.test(path)),{requests:[...requests]});
  // A separate context owns the controlled clock. The Engine remains the same
  // labelled fixture; these checks qualify notice lifecycle, not native speed.
  const startupContext=await browser.newContext({viewport:{width:1600,height:1000}});
  try {
    const startupPage=await startupContext.newPage();
    errors(startupPage);
    await startupPage.clock.install();
    const loadPending=async()=>{
      await startupPage.goto(origin+'/?web_ux=1');
      await startupPage.waitForFunction(()=>window.CyberSandUX?.snapshot().sharing);
    };
    await loadPending();
    await startupPage.clock.fastForward(31000);
    check('delayed-startup-is-informational-without-a-forced-dialog',
      await startupPage.locator('#cybersand-ux-notice').isVisible()&&await startupPage.evaluate(()=>
        CyberSandUX.snapshot().startup_delayed&&CyberSandUX.snapshot().launch==='loading'&&
        !CyberSandUX.snapshot().panel_open&&/has not reported.*startup message.*About/.test(document.getElementById('cybersand-ux-notice').textContent)),
      {scope:'Controlled browser clock and explicit no-runtime startup fixture'});
    await startupPage.evaluate(()=>fixturePublish());
    check('observed-ready-retires-the-owned-startup-notice',await startupPage.evaluate(()=>
      !CyberSandUX.snapshot().startup_delayed&&CyberSandUX.snapshot().launch==='ready'&&
      document.getElementById('cybersand-ux-notice').textContent===''));
    await loadPending();
    await startupPage.evaluate(()=>fixturePublish());
    await startupPage.clock.fastForward(31000);
    check('early-ready-cancels-the-pending-startup-deadline',await startupPage.evaluate(()=>
      !CyberSandUX.snapshot().startup_delayed&&CyberSandUX.snapshot().launch==='ready'&&
      document.getElementById('cybersand-ux-notice').textContent===''));
    await loadPending();
    await startupPage.evaluate(()=>document.getElementById('cybersand-ux-lab').dispatchEvent(new CustomEvent('cybersand-ux-download-requested')));
    await startupPage.clock.fastForward(31000);
    await startupPage.evaluate(()=>fixturePublish());
    check('startup-deadline-and-ready-preserve-a-separate-download-notice',await startupPage.evaluate(()=>
      /Download requested/.test(document.getElementById('cybersand-ux-notice').textContent)&&
      !CyberSandUX.snapshot().startup_delayed&&CyberSandUX.snapshot().launch==='ready'));
    await loadPending();
    await startupPage.evaluate(()=>{
      document.getElementById('cybersand-ux-lab').dispatchEvent(new CustomEvent('cybersand-ux-download-requested'));
      CyberSandPlatform.publish(JSON.stringify({capabilities:{native_available:false}}));
    });
    await startupPage.clock.fastForward(31000);
    check('observed-native-refusal-keeps-priority-over-a-download-notice',await startupPage.evaluate(()=>
      !CyberSandUX.snapshot().startup_delayed&&CyberSandUX.snapshot().launch==='refused'&&CyberSandUX.snapshot().panel_open&&
      /Re-extract the complete matching evaluator/.test(document.getElementById('cybersand-ux-notice').textContent)&&
      !/Download requested/.test(document.getElementById('cybersand-ux-notice').textContent)));
    await loadPending();
    await startupPage.evaluate(()=>{window.retiredUX=CyberSandUX;retiredUX.destroy();});
    await startupPage.clock.fastForward(31000);
    check('destroy-cancels-a-pending-startup-notice',await startupPage.evaluate(()=>
      !window.CyberSandUX&&!document.getElementById('cybersand-ux-lab')&&!retiredUX.snapshot().startup_delayed));
  } finally {await startupContext.close();}
  await page.goto(origin+'/?web_ux=1');
  await page.waitForFunction(()=>window.CyberSandUX?.snapshot().display&&window.CyberSandUX?.snapshot().files&&window.CyberSandUX?.snapshot().sharing);
  check('generated-opt-in-config-precedes-engine',await page.evaluate(()=>engineFixture.config.canvasResizePolicy===0&&engineFixture.start_calls===1&&
    JSON.stringify(engineFixture.backing)==='[1280,800]'&&CyberSandUX.snapshot().display.geometry_owned));
  check('all-real-modules-mounted-without-error',await page.evaluate(()=>!document.getElementById('cybersand-ux-lab').dataset.experimentError&&
    !!document.getElementById('cybersand-ux-display-input')&&!!document.querySelector('.cyux-files-drop')&&!!document.getElementById('cybersand-ux-share-title')));
  check('initial-launch-and-profile-are-honest',await page.evaluate(()=>CyberSandUX.snapshot().launch==='loading'&&
    document.getElementById('cybersand-ux-profile').textContent==='Compatibility'&&document.getElementById('cybersand-ux-storage').textContent==='Storage: checking'));
  await page.evaluate(()=>fixturePublish());
  check('ready-observation-updates-launch-without-save-claim',await page.evaluate(()=>CyberSandUX.snapshot().launch==='ready'&&
    document.getElementById('cybersand-ux-launch-heading').textContent==='CyberSand is ready'&&CyberSandUXFiles.snapshot().recovery.code==='session'));
  await page.evaluate(()=>CyberSandPlatform.publish(JSON.stringify({...window.cybersand,scene:'res://feature_launcher.tscn'})));
  check('launcher-guidance-names-the-existing-feature-choices',await page.evaluate(()=>
    document.getElementById('cybersand-ux-launch-heading').textContent==='Choose a feature'&&
    /Choose a specimen, or open Development workbench/.test(document.getElementById('cybersand-ux-launch-detail').textContent)));
  await page.evaluate(()=>CyberSandPlatform.publish(JSON.stringify({...window.cybersand,scene:'res://main.tscn',workbench:{ready:true}})));
  check('workbench-guidance-follows-the-loaded-context',await page.evaluate(()=>
    document.getElementById('cybersand-ux-launch-heading').textContent==='Workbench is ready'&&
    /current tool.*portable authored start/.test(document.getElementById('cybersand-ux-launch-detail').textContent)));
  await page.evaluate(()=>fixturePublish({ready:false,message:'Profile is open in another browser tab.'}));
  check('persistent-guidance-defers-to-observed-profile-state',await page.evaluate(()=>
    document.getElementById('cybersand-ux-launch-heading').textContent==='Persistent areas'&&
    /Check Files.*Save & Menu/.test(document.getElementById('cybersand-ux-launch-detail').textContent)&&
    CyberSandUXFiles.snapshot().recovery.code==='locked'));
  await page.evaluate(()=>fixturePublish(null,true,true));
  check('topbar-protected-storage-does-not-claim-profile-save',await page.evaluate(()=>CyberSandUXFiles.snapshot().recovery.code==='session'&&
    document.getElementById('cybersand-ux-storage').textContent==='Storage: protected'));
  await page.evaluate(()=>fixturePublish(null,false));
  check('unavailable-storage-explains-download-option',await page.evaluate(()=>document.getElementById('cybersand-ux-storage').textContent==='Storage: unavailable'&&
    CyberSandUXFiles.snapshot().recovery.code==='unavailable'));
  await page.evaluate(()=>fixturePublish({session_id:'synthetic-private-profile',ready:false,message:'Profile is open in another browser tab.'}));
  check('two-tab-refusal-is-understandable',await page.evaluate(()=>CyberSandUXFiles.snapshot().recovery.code==='locked'&&
    document.querySelector('.cyux-files-recovery').textContent.includes('Save & Menu')),{scope:'Synthetic owner refusal; real Web Locks covered by files lane'});
  check('locked-profile-visible-in-desktop-topbar',await page.locator('#cybersand-ux-storage').isVisible()&&await page.evaluate(()=>
    document.getElementById('cybersand-ux-panel').hidden&&document.getElementById('cybersand-ux-storage').textContent==='Profile: open in another tab'));
  const acknowledged={session_id:'synthetic-private-profile',ready:true,durable_generation:7,areas:{sample:{dirty:false}}};
  await page.evaluate(profile=>fixturePublish({...profile,areas:{sample:{dirty:true}}}),acknowledged);
  check('dirty-profile-visible-in-desktop-topbar',await page.locator('#cybersand-ux-storage').isVisible()&&await page.evaluate(()=>
    CyberSandUXFiles.snapshot().recovery.code==='unsaved'&&document.getElementById('cybersand-ux-panel').hidden&&
    document.getElementById('cybersand-ux-storage').textContent==='Profile: unsaved changes'));
  await page.evaluate(profile=>fixturePublish(profile),acknowledged);
  check('acknowledged-state-does-not-claim-download-completion',await page.evaluate(()=>CyberSandUXFiles.snapshot().recovery.code==='acknowledged'&&
    !CyberSandUXFiles.snapshot().leave_warning_attached&&document.querySelector('.cyux-files-recovery').textContent.includes('downloaded checkpoint')));
  check('acknowledged-profile-visible-in-desktop-topbar',await page.locator('#cybersand-ux-storage').isVisible()&&await page.evaluate(()=>
    document.getElementById('cybersand-ux-panel').hidden&&document.getElementById('cybersand-ux-storage').textContent==='Profile: save acknowledged'));
  const churn=await page.evaluate(async()=>{
    let mutations=0;const observer=new MutationObserver(records=>mutations+=records.length);
    observer.observe(document.getElementById('cybersand-ux-lab'),{subtree:true,attributes:true,childList:true,characterData:true});
    const before=CyberSandUX.snapshot();
    for(let i=0;i<60;i++)CyberSandPlatform.publish(JSON.stringify({...window.cybersand,uptime_ms:1000+i}));
    await new Promise(resolve=>queueMicrotask(resolve));observer.disconnect();
    return{mutations,renders:CyberSandUX.snapshot().semantic_renders-before.semantic_renders,observations:CyberSandUX.snapshot().observations-before.observations};
  });
  check('repeated-semantic-observations-do-not-churn-dom',churn.mutations===0&&churn.renders===0&&churn.observations===60,churn);
  const panel=page.locator('#cybersand-ux-panel');
  const openPanel=async(section='display')=>{
    if(!(await panel.isVisible()))await page.locator('#cybersand-ux-open').click();
    await page.locator('#cybersand-ux-tab-'+section).click();
  };
  await openPanel();
  const fullscreen=page.locator('#cybersand-ux-fullscreen');
  if(await fullscreen.isEnabled()){
    await fullscreen.click();await page.waitForFunction(()=>!!document.fullscreenElement);
    check('generated-shell-fullscreen-enter',await fullscreen.textContent()==='Exit fullscreen');
    await fullscreen.click();await page.waitForFunction(()=>!document.fullscreenElement);
    check('generated-shell-fullscreen-exit',await fullscreen.textContent()==='Fullscreen');
  }else check('fullscreen-unavailable-is-explicit',await fullscreen.textContent()==='Fullscreen unavailable');
  for(const size of [{width:1600,height:1000},{width:1920,height:1080},{width:360,height:740}]){
    await page.setViewportSize(size);await openPanel();
    await page.waitForFunction(({width,height})=>{
      const s=CyberSandUX.snapshot(),v=document.getElementById('cybersand-ux-viewport').getBoundingClientRect();
      return innerWidth===width&&innerHeight===height&&s.ui.viewport.width===v.width&&
        s.ui.layout_mode===(width>=1664&&height>=620?'docked':'dialog');
    },size);
    for(const scale of ['fit','integer']){
      await page.locator('#cybersand-ux-scale').selectOption(scale);
      const geometry=await page.evaluate(()=>{const c=document.querySelector('canvas'),r=c.getBoundingClientRect(),p=document.getElementById('cybersand-ux-panel').getBoundingClientRect();return{buffer:[c.width,c.height],canvas:r.toJSON(),panel:p.toJSON(),viewport:[innerWidth,innerHeight],scroll:document.documentElement.scrollWidth,layout:CyberSandUX.snapshot().display.layout,ui:CyberSandUX.snapshot().ui};});
      check(`integrated-layout-${size.width}-${scale}`,JSON.stringify(geometry.buffer)==='[1280,800]'&&geometry.canvas.left>=0&&geometry.canvas.top>=47&&
        geometry.canvas.right<=size.width+1&&geometry.canvas.bottom<=size.height+1&&geometry.panel.left>=0&&geometry.panel.right<=size.width&&geometry.panel.bottom<=size.height&&geometry.scroll<=size.width,geometry);
      if(size.width===1920&&scale==='integer'){
        check('owner-window-supports-one-whole-pixel-scale',geometry.layout.device_scale===1&&!geometry.layout.fallback);
        check('wide-tools-dock-reserves-visible-canvas-space',geometry.ui.layout_mode==='docked'&&geometry.canvas.right<geometry.panel.left&&geometry.ui.viewport.right<=geometry.panel.left,geometry);
      }
    }
    if(size.width===360)check('small-window-keeps-profile-storage-and-fullscreen-visible',
      await page.locator('#cybersand-ux-profile').isVisible()&&await page.locator('#cybersand-ux-storage').isVisible()&&
      await page.locator('#cybersand-ux-fullscreen').isVisible());
    await page.screenshot({path:join(output,`integrated-panel-${size.width}.png`)});
  }
  await openPanel('about');
  check('narrow-tools-are-named-dialog-with-inert-canvas',await page.evaluate(()=>{
    const r=document.getElementById('cybersand-ux-lab'),v=document.getElementById('cybersand-ux-viewport');
    return r.getAttribute('role')==='dialog'&&r.getAttribute('aria-modal')==='true'&&
      r.getAttribute('aria-labelledby')==='cybersand-ux-title'&&v.inert;
  }));
  const diagnostics=page.locator('#cybersand-ux-diagnostics');
  await diagnostics.focus();
  await diagnostics.evaluate(button=>button.addEventListener('keydown',event=>event.stopPropagation(),{once:true}));
  await page.keyboard.press('Tab');
  check('dialog-tab-wrap-survives-child-key-ownership',await page.evaluate(()=>document.activeElement.id==='cybersand-ux-storage'));
  await page.keyboard.press('Shift+Tab');
  check('dialog-reverse-tab-wrap-keeps-controls-reachable',await page.evaluate(()=>document.activeElement.id==='cybersand-ux-diagnostics'));
  await page.locator('#cybersand-ux-tab-display').focus();await page.keyboard.press('ArrowRight');
  check('tab-arrow-selects-only-files-section',await page.evaluate(()=>
    document.activeElement.id==='cybersand-ux-tab-files'&&CyberSandUX.snapshot().ui.active_section==='files'&&
    [...document.querySelectorAll('#cybersand-ux-lab [role="tabpanel"]')].filter(p=>!p.hidden).length===1));
  await page.keyboard.press('End');
  check('tab-end-selects-about',await page.evaluate(()=>document.activeElement.id==='cybersand-ux-tab-about'));
  await page.keyboard.press('Home');
  check('tab-home-returns-to-display',await page.evaluate(()=>document.activeElement.id==='cybersand-ux-tab-display'));
  const backdropTop=await page.locator('#cybersand-ux-backdrop').evaluate(node=>node.getBoundingClientRect().top);
  await page.mouse.click(4,backdropTop+10);
  check('backdrop-closes-dialog-and-restores-canvas-focus',await page.evaluate(()=>
    document.getElementById('cybersand-ux-panel').hidden&&!document.getElementById('cybersand-ux-viewport').inert&&
    document.activeElement===document.querySelector('canvas')&&window.cybersand.main_paused));
  await page.locator('#cybersand-ux-storage').click();
  check('profile-badge-opens-file-recovery-section',await page.locator('#cybersand-ux-pane-files').isVisible());
  await openPanel('about');await diagnostics.click();
  check('runtime-diagnostics-remain-accessible-through-about',await page.evaluate(()=>
    document.getElementById('cybersand-ux-panel').hidden&&document.getElementById('cybersand-browser-tools').open&&
    document.activeElement===document.querySelector('#cybersand-browser-tools summary')));
  await page.setViewportSize({width:1600,height:1000});
  await page.locator('#cybersand-ux-focus').click();
  check('focus-button-closes-panels-without-running-simulation',await page.evaluate(()=>document.activeElement===document.querySelector('canvas')&&
    document.getElementById('cybersand-ux-panel').hidden&&!document.getElementById('cybersand-browser-tools').open&&window.cybersand.main_paused));
  await openPanel();await page.locator('#cybersand-ux-scale').focus();await page.keyboard.press('Escape');
  check('escape-from-display-control-closes-tools',await panel.isHidden()&&await page.locator('canvas').evaluate(c=>document.activeElement===c));
  for(const view of ['focus','exhibition']){
    await openPanel();await page.locator('#cybersand-ux-view').selectOption(view);
    check(`${view}-quiets-panel-with-summon-control`,await panel.isHidden()&&await page.locator('#cybersand-ux-open').isVisible());
    await openPanel();
    check(`${view}-reopens-complete-controls`,await page.locator('#cybersand-ux-scale').isVisible()&&await page.locator('#cybersand-ux-touch').count()===1&&await page.locator('[data-file-choose]').count()===1);
  }
  await page.locator('#cybersand-ux-view').selectOption('standard');await page.locator('#cybersand-ux-focus').click();
  const dropped=await page.evaluate(()=>{
    const transfer=new DataTransfer();transfer.items.add(new File(['{"fixture":true}'],'synthetic-private-start.json',{type:'application/json'}));
    const event=new DragEvent('drop',{dataTransfer:transfer,bubbles:true,cancelable:true});document.querySelector('canvas').dispatchEvent(event);return event.defaultPrevented;
  });
  check('drop-opens-hidden-tools-without-implicit-import',dropped&&await panel.isVisible()&&await page.evaluate(()=>CyberSandUXFiles.snapshot().staged&&fixtureImports.length===0));
  check('dropped-file-selects-files-section',await page.locator('#cybersand-ux-tab-files').getAttribute('aria-selected')==='true'&&await page.locator('[data-file-clear]').isVisible());
  await page.locator('[data-file-clear]').click();await page.locator('#cybersand-ux-focus').click();
  await page.evaluate(()=>CyberSandPlatform.downloadRequested('synthetic-native-backup.cyspbackup',128));
  check('download-notice-visible-with-panel-closed',await panel.isHidden()&&await page.locator('#cybersand-ux-notice').isVisible()&&
    await page.locator('#cybersand-ux-notice').textContent().then(t=>t.startsWith('Download requested.')&&/Check your browser/.test(t)&&!t.includes('synthetic-native-backup')),{scope:'Exact platform notification with fixture filename; actual download separately tested below'});
  const linked=origin+'/?web_ux=1&ux_link=1&ux_view=exhibition&ux_scale=integer&persistent_profile=PRIVATE_FIXTURE&web_test=1#PRIVATE_FRAGMENT';
  await page.goto(linked);await page.waitForFunction(()=>window.CyberSandUX?.snapshot().sharing);await page.evaluate(()=>fixturePublish());
  check('allowed-presentation-link-applies-once-with-touch-off',await page.evaluate(()=>{
    const s=CyberSandUX.snapshot().display.settings;return s.view==='exhibition'&&s.scale==='integer'&&s.touch==='off'&&fixtureSettingEvents.filter(e=>e.view==='exhibition').length===1;
  }));
  await openPanel();await page.locator('#cybersand-ux-view').selectOption('standard');await page.locator('#cybersand-ux-scale').selectOption('fit');
  await page.evaluate(()=>{window.dispatchEvent(new Event('online'));window.dispatchEvent(new Event('offline'));fixturePublish();});
  check('subsequent-observations-do-not-reapply-url',await page.evaluate(()=>{const s=CyberSandUX.snapshot().display.settings;return s.view==='standard'&&s.scale==='fit';}));
  await openPanel('share');
  await page.locator('#cybersand-ux-make-link').click();
  const shareURL=new URL(await page.locator('#cybersand-ux-share-link').inputValue());
  check('prepared-link-contains-only-four-whitelisted-fields',JSON.stringify([...shareURL.searchParams.keys()].sort())===JSON.stringify(['ux_link','ux_scale','ux_view','web_ux'])&&
    shareURL.hash===''&&!shareURL.href.includes('PRIVATE')&&!shareURL.searchParams.has('touch'));
  const pendingDownload=page.waitForEvent('download');await page.locator('#cybersand-ux-view-download').click();
  const download=await pendingDownload;const downloadPath=join(output,'view-settings-original.json');await download.saveAs(downloadPath);
  const original=readFileSync(downloadPath),value=JSON.parse(original.toString('utf8'));
  report.download={file:'view-settings-original.json',sha256:sha(original),bytes:original.length,suggested_filename:download.suggestedFilename()};
  check('original-presentation-file-is-bounded-and-no-world',value.schema==='cybersand-web-view-v1'&&value.view==='standard'&&value.scale==='fit'&&
    JSON.stringify(Object.keys(value).sort())===JSON.stringify(['scale','schema','view'])&&original.length<256);
  report.final_snapshot=await page.evaluate(()=>CyberSandUX.snapshot());
  await page.screenshot({path:join(output,'integrated-final.png')});
  const destroyed=await page.evaluate(async()=>{
    const canvas=document.querySelector('canvas'),tools=document.getElementById('cybersand-browser-tools');
    window.fixtureOriginalCanvas=canvas;window.fixtureOriginalTools=tools;
    CyberSandUX.destroy();
    window.dispatchEvent(new Event('resize'));
    await new Promise(resolve=>requestAnimationFrame(resolve));
    return {same_canvas:document.querySelector('canvas')===canvas,parent_is_body:canvas.parentElement===document.body,
      backing:[canvas.width,canvas.height],viewport_gone:!document.getElementById('cybersand-ux-viewport'),
      lab_gone:!document.getElementById('cybersand-ux-lab')&&!window.CyberSandUX&&!window.CyberSandUXFiles,
      position_restored:canvas.style.position==='',core_tools_restored:!tools.hidden};
  });
  check('destroy-restores-same-original-canvas-and-core-controls',destroyed.same_canvas&&destroyed.parent_is_body&&
    JSON.stringify(destroyed.backing)==='[1280,800]'&&destroyed.viewport_gone&&destroyed.lab_gone&&
    destroyed.position_restored&&destroyed.core_tools_restored,destroyed);
  await page.evaluate(async()=>{
    fixtureOriginalTools.remove();
    const [lab,display,files,share]=await Promise.all([
      import('/ux_lab.mjs'),import(CyberSandUXAssetURLs.display),import(CyberSandUXAssetURLs.files),import(CyberSandUXAssetURLs.share)]);
    lab.mountUXLab({mounts:{display:display.mountDisplayInputLab,files:files.mountFilesLab,share:share.mountOfflineShareLab}});
  });
  check('remount-before-core-tools-refuses-missing-diagnostics',await page.locator('#cybersand-ux-diagnostics').isDisabled()&&
    await page.locator('#cybersand-ux-diagnostics').textContent()==='Runtime diagnostics unavailable');
  await page.evaluate(()=>{document.body.appendChild(fixtureOriginalTools);CyberSandUX.observe(window.cybersand);});
  await openPanel('about');await page.locator('#cybersand-ux-diagnostics').click();
  check('late-core-tools-become-available-on-existing-observation-path',await page.evaluate(()=>
    fixtureOriginalTools.open&&!fixtureOriginalTools.hidden&&document.activeElement===fixtureOriginalTools.querySelector('summary')&&
    document.querySelector('canvas')===fixtureOriginalCanvas));
  await page.evaluate(()=>CyberSandUX.destroy());
  await context.close();

  // Isolated test-origin worker; no fetch handler and no user/service origin.
  // The application must refuse uncertainty without deleting the worker.
  const controlled=await browser.newContext({viewport:{width:1600,height:1000}});
  page=await controlled.newPage();page.setDefaultTimeout(15000);errors(page);
  await page.goto(origin+'/controlled/setup.html');
  const registration=await page.evaluate(async()=>{
    await navigator.serviceWorker.register('./sw.js',{scope:'./'});await navigator.serviceWorker.ready;
    if(!navigator.serviceWorker.controller)await new Promise(resolve=>navigator.serviceWorker.addEventListener('controllerchange',resolve,{once:true}));
    return{count:(await navigator.serviceWorker.getRegistrations()).length,script:navigator.serviceWorker.controller.scriptURL};
  });
  check('real-test-worker-controls-isolated-origin-path',registration.count===1&&registration.script.endsWith('/controlled/sw.js'));
  await page.goto(origin+'/controlled/index.html?web_ux=1');await page.waitForFunction(()=>window.CyberSandUX?.snapshot().sharing&&window.engineFixture?.result==='refused');
  check('generated-pre-engine-gate-refuses-existing-controller',await page.evaluate(()=>engineFixture.start_calls===0&&
    CyberSandUX.snapshot().launch==='refused'&&CyberSandUX.snapshot().sharing.offline.status==='launch-refused'&&!!navigator.serviceWorker.controller));
  check('controller-refusal-is-visible-and-actionable',await page.locator('#cybersand-ux-panel').isVisible()&&
    await page.locator('#cybersand-ux-launch-detail').textContent().then(t=>/existing offline cache/.test(t)&&/fresh address/.test(t)));
  const retained=await page.evaluate(async()=>({count:(await navigator.serviceWorker.getRegistrations()).length,script:navigator.serviceWorker.controller?.scriptURL}));
  check('refusal-retains-worker-and-does-not-unregister',retained.count===registration.count&&retained.script===registration.script);
  await page.screenshot({path:join(output,'existing-controller-refusal.png')});await controlled.close();
  check('no-page-or-console-errors',report.page_errors.length===0&&report.console_errors.length===0);
  report.status='passed';
}catch(error){
  report.status='failed';report.failure=error.stack||String(error);
  if(page)try{report.failure_state=await page.evaluate(()=>({engine:window.engineFixture,ux:window.CyberSandUX?.snapshot(),active:document.activeElement?.id}));await page.screenshot({path:join(output,'failure.png'),timeout:10000});}catch{}
}finally{
  report.elapsed_ms=performance.now()-started;save();if(browser)await browser.close();if(server)await new Promise(resolve=>server.close(resolve));
}
console.log(JSON.stringify({status:report.status,browser:browserName,checks:report.checks.length,report:join(output,'report.json'),failure:report.failure},null,2));
if(report.status==='passed'&&!preserve)rmSync(output,{recursive:true});
process.exitCode=report.status==='passed'?0:1;
