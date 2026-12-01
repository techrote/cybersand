#!/usr/bin/env node
// Real browser input/geometry with a clearly synthetic engine-shaped sink.
// This runner does not establish CyberSand native behavior or tablet support.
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
const output = preserve ? resolve(args.get('--output')) : mkdtempSync(join(tmpdir(), 'cybersand-ux-display-'));
mkdirSync(output, {recursive: true});
const script = readFileSync(new URL('ux_display_input.mjs', import.meta.url));
const style = readFileSync(new URL('ux_display_input.css', import.meta.url));
const digest = value => createHash('sha256').update(value).digest('hex');
const started = performance.now();
const html = `<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>CyberSand display/input LAB — synthetic fixture</title><link rel="stylesheet" href="/input.css">
<style>:root{--cybersand-ux-top-inset:48px;color-scheme:dark}html,body{margin:0;background:#09131d;font:14px system-ui;color:#e7eff4}
header{position:fixed;height:48px;top:0;left:0;right:0;background:#16252c;z-index:100;display:flex;align-items:center;gap:12px;padding:0 12px}
#host{position:fixed;right:12px;top:60px;z-index:101;background:#172a32;padding:14px;width:300px;max-height:calc(100vh - 100px);overflow:auto;box-sizing:border-box}
#host select,#host button{color:#f2faf9;background:#263e48;border:1px solid #738b93;border-radius:4px;padding:7px}canvas{image-rendering:pixelated}
html[data-cybersand-ux-view=focus] #host,html[data-cybersand-ux-view=exhibition] #host{display:none}
@media(max-width:400px){#host{right:8px;left:8px;width:auto}}
</style></head><body><header><button id="summon">Controls</button><button id="fullscreen">Fullscreen</button><span>Input fixture · no simulation</span></header>
<canvas id="canvas" tabindex="0" width="1920" height="1080" aria-label="Synthetic pixel grid"></canvas><div id="host"></div>
<script>
const canvas = document.querySelector('canvas');
window.CyberSandUXDisplayBootstrap={schema:'cybersand-web-ux-display-bootstrap-v1',width:1920,height:1080};
const ctx=canvas.getContext('2d');
for(let y=0;y<1080;y+=32)for(let x=0;x<1920;x+=32){ctx.fillStyle=((x+y)/32)%2?'#173b4c':'#21596b';ctx.fillRect(x,y,32,32)}
ctx.fillStyle='#d6f7ec';ctx.font='36px sans-serif';ctx.fillText('Synthetic browser input fixture — no Godot / WASM',80,1000);
window.sink={pressed:[],downs:[],ups:[],moves:[],blurs:0,wheels:[],keys:[],touches:0};
canvas.addEventListener('mousedown',e=>{canvas.focus();sink.pressed.push(e.button);sink.downs.push({button:e.button,x:e.clientX,y:e.clientY,trusted:e.isTrusted});e.preventDefault()});
window.addEventListener('mouseup',e=>{sink.pressed=sink.pressed.filter(b=>b!==e.button);sink.ups.push({button:e.button,trusted:e.isTrusted})});
window.addEventListener('pointermove',e=>{const r=canvas.getBoundingClientRect();sink.moves.push({x:(e.clientX-r.left)*canvas.width/r.width,y:(e.clientY-r.top)*canvas.height/r.height,dx:e.movementX*canvas.width/r.width,dy:e.movementY*canvas.height/r.height,buttons:e.buttons,type:e.pointerType,trusted:e.isTrusted})});
canvas.addEventListener('blur',()=>{sink.blurs++;sink.pressed=[]});
canvas.addEventListener('wheel',e=>{sink.wheels.push({deltaY:e.deltaY});e.preventDefault()});
canvas.addEventListener('touchstart',()=>sink.touches++);
canvas.addEventListener('keydown',e=>{sink.keys.push(e.key);e.preventDefault()});
document.getElementById('fullscreen').onclick=async()=>{if(document.fullscreenElement)await document.exitFullscreen();else await document.documentElement.requestFullscreen()};
</script><script type="module">
import{mountDisplayInputLab}from'/input.mjs';
window.lab=mountDisplayInputLab({win:window,doc:document,canvas:document.querySelector('canvas'),host:document.getElementById('host')});
document.getElementById('summon').onclick=()=>lab.applySettings({view:'standard'});
</script></body></html>`;
const server = createServer((request, response) => {
  const path = new URL(request.url, 'http://localhost').pathname;
  const asset = {'/': ['text/html', html], '/input.mjs': ['text/javascript', script], '/input.css': ['text/css', style]}[path];
  if (path === '/favicon.ico') { response.writeHead(204).end(); return; }
  if (!asset) { response.writeHead(404).end(); return; }
  response.writeHead(200, {'Content-Type': asset[0], 'Cache-Control': 'no-store'}).end(asset[1]);
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const url = `http://127.0.0.1:${server.address().port}/?web_ux=1`;
const report = {schema: 'cybersand-web-ux-display-input-dom-v1', status: 'running', browser: browserName,
  scope: 'Actual browser CSS/fullscreen/focus/mouse/touch APIs against a synthetic engine-shaped sink. Translated input and no Godot/WASM/native state, no physical tablet or owner-device acceptance.',
  source: {module_sha256: digest(script), css_sha256: digest(style),
    harness_sha256: digest(readFileSync(new URL(import.meta.url)))},
  host: {platform: process.platform, arch: process.arch, node: process.version},
  checks: [], page_errors: [], console_errors: []};
const save = () => writeFileSync(join(output, 'report.json'), JSON.stringify(report, null, 2) + '\n');
const check = (name, ok, details = {}) => {
  report.checks.push({name, ok: !!ok, ...details}); save();
  if (!ok) throw new Error(name);
};
let browser, page;
try {
  browser = await ({chromium, firefox}[browserName]).launch({headless: args.get('--headed') !== 'true'});
  report.browser_version = browser.version();
  // Firefox's Playwright touch emulation intentionally suppresses mouse
  // PointerEvents. Exercise desktop mouse and emulated touch in distinct
  // contexts rather than calling that automation behavior a product failure.
  let context = await browser.newContext({viewport: {width: 1600, height: 1000}, hasTouch: false});
  page = await context.newPage();
  page.on('pageerror', error => report.page_errors.push(String(error)));
  page.on('console', message => { if (message.type() === 'error') report.console_errors.push(message.text()); });
  await page.goto(url);
  await page.waitForFunction(() => window.lab);
  check('opt-in-only', await page.evaluate(async () => {
    const {mountDisplayInputLab} = await import('/input.mjs');
    return mountDisplayInputLab({win:{location:{search:''}},doc:document,canvas:document.querySelector('canvas'),host:document.getElementById('host')}) === null;
  }));
  check('invalid-setting-is-atomic', await page.evaluate(() => {
    const before=JSON.stringify(lab.getSettings());return !lab.applySettings({view:'focus',touch:'erase'}).ok&&JSON.stringify(lab.getSettings())===before;
  }));
  const dimensions = () => page.locator('canvas').evaluate(c => {const r=c.getBoundingClientRect();return {width:c.width,height:c.height,x:r.x,y:r.y,w:r.width,h:r.height};});
  for (const size of [{width:1600,height:1000},{width:1024,height:768},{width:320,height:640}]) {
    await page.setViewportSize(size);
    for (const scale of ['fit','integer']) {
      await page.evaluate(scale=>lab.applySettings({scale}),scale);
      const d=await dimensions();
      check(`fixed-buffer-reachable-${size.width}-${scale}`,d.width===1920&&d.height===1080&&d.x>=0&&d.y>=47&&d.x+d.w<=size.width+1&&d.y+d.h<=size.height+1,{dimensions:d});
    }
  }
  check('integer-small-window-explicit-fallback',await page.locator('#cybersand-ux-display-note').textContent().then(t=>t.includes('fallback')));
  await page.screenshot({path:join(output,'small-window.png')});
  await page.setViewportSize({width:1600,height:1000});
  await page.locator('#cybersand-ux-view').selectOption('focus');
  check('focus-keeps-summon-control',await page.locator('#summon').isVisible()&&!(await page.locator('#host').isVisible()));
  await page.locator('#summon').click();
  await page.locator('#cybersand-ux-view').selectOption('exhibition');
  await page.locator('#summon').click();
  check('exhibition-restores-all-controls',await page.locator('#host').isVisible()&&await page.locator('#cybersand-ux-view').inputValue()==='standard');
  const point = await page.locator('canvas').evaluate(c=>{const r=c.getBoundingClientRect();return{x:r.x+r.width*.25,y:r.y+r.height*.5};});
  await page.mouse.move(point.x,point.y);await page.mouse.down();
  check('native-mouse-captured',await page.evaluate(()=>lab.snapshot().active_gesture==='native-pointer'&&sink.pressed.includes(0)));
  await page.mouse.move(4,4);
  check('outside-canvas-cancels-before-release',await page.evaluate(()=>lab.snapshot().active_gesture===null&&sink.pressed.length===0&&lab.snapshot().last_cancellation==='pointer left the canvas'));
  await page.mouse.up();
  await page.mouse.move(point.x,point.y);await page.mouse.down();
  await page.locator('#summon').focus();
  check('ordinary-dom-focus-cancels-held-mouse',await page.evaluate(()=>sink.pressed.length===0&&lab.snapshot().active_gesture===null));await page.mouse.up();
  await page.locator('canvas').focus();
  check('reserved-shortcut-preserves-browser-default',await page.evaluate(()=>{
    const before=sink.keys.length,e=new KeyboardEvent('keydown',{key:'r',code:'KeyR',ctrlKey:true,bubbles:true,cancelable:true});
    document.querySelector('canvas').dispatchEvent(e);return !e.defaultPrevented&&sink.keys.length===before;
  }),{input:'synthetic-key-event-default-not-prevented'});
  await page.locator('canvas').focus();
  check('ordinary-authoring-shortcut-reaches-engine-sink',await page.evaluate(()=>{
    const e=new KeyboardEvent('keydown',{key:'z',code:'KeyZ',ctrlKey:true,bubbles:true,cancelable:true});
    document.querySelector('canvas').dispatchEvent(e);return e.defaultPrevented&&sink.keys.at(-1)==='z';
  }));
  report.desktop_snapshot=await page.evaluate(()=>lab.snapshot());
  await context.close();
  context=await browser.newContext({viewport:{width:1600,height:1000},hasTouch:true});
  page=await context.newPage();
  page.on('pageerror',error=>report.page_errors.push(String(error)));
  page.on('console',message=>{if(message.type()==='error')report.console_errors.push(message.text());});
  await page.goto(url);await page.waitForFunction(()=>window.lab);
  check('native-touch-must-end-before-lab-takes-over',await page.evaluate(()=>{
    const canvas=document.querySelector('canvas'),r=canvas.getBoundingClientRect();
    const options={pointerType:'touch',pointerId:66,isPrimary:true,clientX:r.x+r.width*.25,clientY:r.y+r.height*.5,bubbles:true,cancelable:true};
    canvas.dispatchEvent(new PointerEvent('pointerdown',options));
    const refused=!lab.applySettings({touch:'paint'}).ok&&lab.getSettings().touch==='off';
    canvas.dispatchEvent(new PointerEvent('pointerup',options));
    return refused&&lab.snapshot().native_touches===0;
  }),{input:'Synthetic mode-transition contract; prevents swallowing a native touch end'});
  await page.locator('#cybersand-ux-touch').selectOption('paint');
  const beforeTap=await page.evaluate(()=>({downs:sink.downs.length,ups:sink.ups.length,touches:sink.touches,moves:sink.moves.length}));
  await page.touchscreen.tap(point.x,point.y);
  const tap=await page.evaluate(()=>({downs:sink.downs.slice(-1),ups:sink.ups.slice(-1),touches:sink.touches,metrics:lab.snapshot().metrics,held:sink.pressed}));
  check('trusted-touch-tap-translates-once',await page.evaluate(before=>sink.downs.length===before.downs+1&&sink.ups.length===before.ups+1&&sink.touches===before.touches&&sink.pressed.length===0,beforeTap),{input:'Playwright touchscreen.tap',tap});
  const touch = async (type, id, x, y, primary=true) => page.evaluate(({type,id,x,y,primary})=>{
    document.querySelector('canvas').dispatchEvent(new PointerEvent(type,{pointerType:'touch',pointerId:id,isPrimary:primary,
      clientX:x,clientY:y,buttons:type==='pointerup'?0:1,button:0,bubbles:true,cancelable:true}));
  },{type,id,x,y,primary});
  await page.locator('#cybersand-ux-touch').selectOption('pan');
  if(browserName==='chromium'){
    const cdp=await context.newCDPSession(page);
    await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{id:1,x:point.x,y:point.y}]});
    await cdp.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[{id:1,x:point.x+30,y:point.y+20}]});
    await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
    check('trusted-pan-drag-translates-middle-mouse',await page.evaluate(()=>sink.downs.at(-1).button===1&&sink.ups.at(-1).button===1&&sink.moves.some(m=>m.buttons===4&&Math.abs(m.dx)>0)&&sink.pressed.length===0),{input:'Chromium DevTools trusted touch sequence'});
    await cdp.detach();
  }else{
    await touch('pointerdown',41,point.x,point.y);await touch('pointermove',41,point.x+30,point.y+20);await touch('pointerup',41,point.x+30,point.y+20);
    check('pan-drag-translation-contract',await page.evaluate(()=>sink.downs.at(-1).button===1&&sink.ups.at(-1).button===1&&sink.moves.some(m=>m.buttons===4&&Math.abs(m.dx)>0)&&sink.pressed.length===0),{input:'Synthetic PointerEvent sequence; trusted tap separately covered'});
  }
  await touch('pointerdown',51,point.x,point.y);
  const upBefore=await page.evaluate(()=>sink.ups.length);
  await touch('pointerdown',52,point.x+5,point.y+5,false);
  check('multitouch-cancels-without-committing',await page.evaluate(n=>sink.ups.length===n&&sink.pressed.length===0&&lab.snapshot().touch_blocked,upBefore),{input:'Synthetic simultaneous PointerEvents'});
  await touch('pointerup',51,point.x,point.y);await touch('pointerup',52,point.x+5,point.y+5,false);
  await touch('pointerdown',53,point.x,point.y);await touch('pointercancel',53,point.x,point.y);
  check('pointercancel-clears-held-input',await page.evaluate(()=>sink.pressed.length===0&&lab.snapshot().active_gesture===null));
  await touch('pointerdown',60,point.x,point.y);
  await page.evaluate(()=>window.dispatchEvent(new Event('blur')));
  await touch('pointerdown',61,point.x,point.y);
  check('lost-page-touch-end-does-not-block-new-touch',await page.evaluate(()=>lab.snapshot().active_gesture==='pan'&&lab.snapshot().tracked_touches===1),{input:'Synthetic lifecycle event; missing pointerup intentionally retained'});
  await touch('pointerup',61,point.x,point.y);
  await touch('pointerdown',54,point.x,point.y);await page.setViewportSize({width:1280,height:800});
  await page.waitForFunction(()=>lab.snapshot().active_gesture===null);
  check('resize-cancels-in-flight-touch',await page.evaluate(()=>sink.pressed.length===0&&lab.snapshot().active_gesture===null));
  await touch('pointerup',54,point.x,point.y);
  await page.locator('#cybersand-ux-zoom-in').click();
  check('zoom-uses-existing-wheel-path',await page.evaluate(()=>sink.wheels.at(-1)?.deltaY<0&&lab.snapshot().metrics.wheel_requests===1));
  if(await page.evaluate(()=>document.fullscreenEnabled)){
    await page.locator('#fullscreen').click();await page.waitForFunction(()=>!!document.fullscreenElement);
    check('fullscreen-enter-retains-backing-buffer',(await dimensions()).width===1920);
    await page.locator('canvas').focus();
    check('fullscreen-escape-does-not-reach-gameplay',await page.evaluate(()=>{
      const before=sink.keys.length,e=new KeyboardEvent('keydown',{key:'Escape',code:'Escape',bubbles:true,cancelable:true});
      document.querySelector('canvas').dispatchEvent(e);return !e.defaultPrevented&&sink.keys.length===before;
    }),{input:'Synthetic Escape propagation check while actually fullscreen; browser exit separately exercised'});
    await page.locator('#fullscreen').click();await page.waitForFunction(()=>!document.fullscreenElement);
    check('fullscreen-exit-retains-controls',await page.locator('#summon').isVisible());
  }else check('fullscreen-capability-unavailable',true,{scope:'Browser reports unavailable; transition untested'});
  report.final_snapshot=await page.evaluate(()=>lab.snapshot());
  await page.screenshot({path:join(output,'final.png')});
  await page.evaluate(()=>lab.destroy());
  check('destroy-retires-ui-and-owned-style',await page.evaluate(()=>!document.getElementById('cybersand-ux-display-input')&&document.querySelector('canvas').style.width===''));
  await context.close();
  // High-DPI presentation is a separate real context, not a monkeypatched DPR.
  const high=await browser.newContext({viewport:{width:1920,height:1200},deviceScaleFactor:2});
  const hp=await high.newPage();await hp.goto(url);await hp.waitForFunction(()=>window.lab);
  await hp.evaluate(()=>lab.applySettings({scale:'integer'}));
  const hi=await hp.evaluate(()=>lab.snapshot().layout);
  check('real-high-dpi-integer-scale',hi.device_scale===2&&hi.integer&&!hi.fallback,{layout:hi});await high.close();
  check('no-browser-errors',!report.page_errors.length&&!report.console_errors.length);
  report.status='passed';
}catch(error){report.status='failed';report.failure=error.stack||String(error);if(page)try{
  report.failure_state=await page.evaluate(()=>({lab:window.lab?.snapshot(),sink:window.sink,
    active:document.activeElement?.id,viewport:[innerWidth,innerHeight],canvas:document.querySelector('canvas')?.getBoundingClientRect().toJSON()}));
  await page.screenshot({path:join(output,'failure.png'),timeout:10000});}catch{}}
finally{report.elapsed_ms=performance.now()-started;save();if(browser)await browser.close();await new Promise(resolve=>server.close(resolve));}
console.log(JSON.stringify({status:report.status,browser:browserName,checks:report.checks.length,report:join(output,'report.json'),failure:report.failure},null,2));
if(report.status==='passed'&&!preserve)rmSync(output,{recursive:true});
process.exitCode=report.status==='passed'?0:1;
