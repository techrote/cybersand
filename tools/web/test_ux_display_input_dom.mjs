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
let viewport=null;
if(new URLSearchParams(location.search).get('viewport')==='1'){
  canvas.width=1280;canvas.height=800;
  viewport=document.createElement('div');viewport.id='cybersand-ux-viewport';viewport.tabIndex=-1;
  Object.assign(viewport.style,{position:'fixed',left:'0',right:'0',top:'48px',bottom:'0',overflow:'hidden',padding:'0',overscrollBehavior:'contain'});
  canvas.before(viewport);viewport.appendChild(canvas);
}
window.CyberSandUXDisplayBootstrap={schema:'cybersand-web-ux-display-bootstrap-v1',width:canvas.width,height:canvas.height};
const ctx=canvas.getContext('2d');
for(let y=0;y<canvas.height;y+=32)for(let x=0;x<canvas.width;x+=32){ctx.fillStyle=((x+y)/32)%2?'#173b4c':'#21596b';ctx.fillRect(x,y,32,32)}
ctx.fillStyle='#d6f7ec';ctx.font='36px sans-serif';ctx.fillText('Synthetic browser input fixture — no Godot / WASM',80,canvas.height-80);
window.sink={pressed:[],downs:[],ups:[],moves:[],blurs:0,wheels:[],keys:[],touches:0};
canvas.addEventListener('mousedown',e=>{canvas.focus();sink.pressed.push(e.button);sink.downs.push({button:e.button,x:e.clientX,y:e.clientY,trusted:e.isTrusted});e.preventDefault()});
window.addEventListener('mouseup',e=>{sink.pressed=sink.pressed.filter(b=>b!==e.button);sink.ups.push({button:e.button,trusted:e.isTrusted})});
window.addEventListener('pointermove',e=>{const r=canvas.getBoundingClientRect();sink.moves.push({x:(e.clientX-r.left)*canvas.width/r.width,y:(e.clientY-r.top)*canvas.height/r.height,dx:e.movementX*canvas.width/r.width,dy:e.movementY*canvas.height/r.height,buttons:e.buttons,type:e.pointerType,trusted:e.isTrusted})});
canvas.addEventListener('blur',()=>{sink.blurs++;sink.pressed=[]});
canvas.addEventListener('wheel',e=>{const r=canvas.getBoundingClientRect();sink.wheels.push({deltaY:e.deltaY,x:(e.clientX-r.left)*canvas.width/r.width,y:(e.clientY-r.top)*canvas.height/r.height,move_x:sink.moves.at(-1)?.x,move_y:sink.moves.at(-1)?.y});e.preventDefault()});
canvas.addEventListener('touchstart',()=>sink.touches++);
canvas.addEventListener('keydown',e=>{sink.keys.push(e.key);e.preventDefault()});
// Separate synthetic model of the pinned engine's hover guard, buffered
// pointer motion and wheel-at-cached-position contract. Raw sink events above
// remain independent, so this model cannot silently replace native evidence.
window.hoverSink={inside:false,position:null,frame:0,pending:null,events:[],wheels:[]};
canvas.addEventListener('mouseover',e=>{hoverSink.inside=true;hoverSink.events.push({type:'mouseover',trusted:e.isTrusted})});
canvas.addEventListener('mouseleave',e=>{hoverSink.inside=false;hoverSink.events.push({type:'mouseleave',trusted:e.isTrusted})});
window.addEventListener('pointermove',e=>{
  if(!hoverSink.inside&&!sink.pressed.length)return;
  const r=canvas.getBoundingClientRect();
  hoverSink.pending={x:(e.clientX-r.left)*canvas.width/r.width,y:(e.clientY-r.top)*canvas.height/r.height};
  hoverSink.events.push({type:'motion',trusted:e.isTrusted});
  if(!hoverSink.frame)hoverSink.frame=requestAnimationFrame(()=>{
    hoverSink.position=hoverSink.pending;hoverSink.frame=0;hoverSink.events.push({type:'frame-flush'});
  });
});
canvas.addEventListener('wheel',()=>{
  hoverSink.wheels.push({position:hoverSink.position&&{...hoverSink.position},inside:hoverSink.inside});
  hoverSink.events.push({type:'wheel'});
});
document.getElementById('fullscreen').onclick=async()=>{if(document.fullscreenElement)await document.exitFullscreen();else await document.documentElement.requestFullscreen()};
</script><script type="module">
import{mountDisplayInputLab}from'/input.mjs';
window.lab=mountDisplayInputLab({win:window,doc:document,canvas:document.querySelector('canvas'),host:document.getElementById('host'),viewport:document.getElementById('cybersand-ux-viewport')});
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
const observePage = value => {
  value.on('pageerror', error => report.page_errors.push(String(error)));
  value.on('console', message => { if (message.type() === 'error') report.console_errors.push(message.text()); });
  return value;
};
try {
  browser = await ({chromium, firefox}[browserName]).launch({headless: args.get('--headed') !== 'true'});
  report.browser_version = browser.version();
  // Firefox's Playwright touch emulation intentionally suppresses mouse
  // PointerEvents. Exercise desktop mouse and emulated touch in distinct
  // contexts rather than calling that automation behavior a product failure.
  let context = await browser.newContext({viewport: {width: 1600, height: 1000}, hasTouch: false});
  page = observePage(await context.newPage());
  await page.goto(url);
  await page.waitForFunction(() => window.lab);
  check('opt-in-only', await page.evaluate(async () => {
    const {mountDisplayInputLab} = await import('/input.mjs');
    return mountDisplayInputLab({win:{location:{search:''}},doc:document,canvas:document.querySelector('canvas'),host:document.getElementById('host')}) === null;
  }));
  check('invalid-setting-is-atomic', await page.evaluate(() => {
    const before=JSON.stringify(lab.getSettings());return !lab.applySettings({view:'focus',touch:'erase'}).ok&&JSON.stringify(lab.getSettings())===before;
  }));
  check('readable-without-viewport-refuses-atomically', await page.evaluate(() => {
    const before=JSON.stringify(lab.getSettings()),result=lab.applySettings({view:'exhibition',scale:'readable'});
    return !result.ok&&/scroll viewport/.test(result.error)&&JSON.stringify(lab.getSettings())===before;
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
  check('browser-focus-traversal-retains-its-default',await page.evaluate(()=>{
    const before=sink.keys.length;
    for(const shiftKey of [false,true]){
      const event=new KeyboardEvent('keydown',{key:'F6',code:'F6',shiftKey,bubbles:true,cancelable:true});
      document.querySelector('canvas').dispatchEvent(event);
      if(event.defaultPrevented)return false;
    }
    return sink.keys.length===before;
  }),{input:'Synthetic F6 / Shift+F6 propagation contract; physical browser-chrome focus traversal untested'});
  await page.locator('canvas').focus();
  check('ordinary-authoring-shortcut-reaches-engine-sink',await page.evaluate(()=>{
    const e=new KeyboardEvent('keydown',{key:'z',code:'KeyZ',ctrlKey:true,bubbles:true,cancelable:true});
    document.querySelector('canvas').dispatchEvent(e);return e.defaultPrevented&&sink.keys.at(-1)==='z';
  }));
  report.desktop_snapshot=await page.evaluate(()=>lab.snapshot());
  await context.close();

  // Production backing size inside a real scrolling wrapper. This remains a
  // synthetic engine sink: geometry, focus and cancellation are browser proof.
  context=await browser.newContext({viewport:{width:960,height:700},hasTouch:false});
  page=observePage(await context.newPage());
  await page.goto(url+'&viewport=1');await page.waitForFunction(()=>window.lab);
  await page.locator('#cybersand-ux-scale').selectOption('readable');
  const readable=await page.evaluate(()=>({snapshot:lab.snapshot(),
    canvas:[document.querySelector('canvas').width,document.querySelector('canvas').height],
    document_width:document.documentElement.scrollWidth,window_width:innerWidth}));
  check('readable-preserves-actual-size-and-full-canvas-scroll',
    readable.canvas.join(',')==='1280,800'&&readable.snapshot.layout.width===1280&&readable.snapshot.layout.height===800&&
    readable.snapshot.viewport.scroll_width>=1280&&readable.snapshot.viewport.scroll_height>=800&&
    readable.document_width===readable.window_width&&readable.snapshot.layout.scrollable,
    {geometry:readable});
  await page.screenshot({path:join(output,'readable-960.png')});
  await page.locator('#cybersand-ux-move-viewport').click();
  check('readable-keyboard-region-is-named-and-focusable',await page.evaluate(()=>{
    const v=document.getElementById('cybersand-ux-viewport');
    return document.activeElement===v&&v.tabIndex===0&&v.getAttribute('role')==='region'&&
      v.getAttribute('aria-label')==='CyberSand scroll viewport'&&
      document.getElementById(v.getAttribute('aria-describedby')).textContent.includes('Enter');
  }));
  const beforeScrollKeys=await page.evaluate(()=>sink.keys.length);
  await page.keyboard.press('ArrowRight');await page.keyboard.press('ArrowDown');
  await page.waitForFunction(()=>{
    const v=document.getElementById('cybersand-ux-viewport');return v.scrollLeft>0&&v.scrollTop>0;
  },null,{timeout:5000});
  check('readable-trusted-arrow-keys-scroll-without-gameplay',await page.evaluate(before=>
    sink.keys.length===before&&document.activeElement===document.getElementById('cybersand-ux-viewport'),beforeScrollKeys),
    {input:'Trusted browser keyboard arrows on the named scroll region'});
  await page.keyboard.press('Enter');
  await page.waitForFunction(()=>document.activeElement===document.querySelector('canvas'),null,{timeout:5000});
  check('readable-enter-hands-focus-back-without-jumping',await page.evaluate(before=>{
    const v=document.getElementById('cybersand-ux-viewport');
    return v.scrollLeft>0&&v.scrollTop>0&&sink.keys.length===before;
  },beforeScrollKeys));
  await page.evaluate(()=>{
    const v=document.getElementById('cybersand-ux-viewport');
    v.scrollTo({left:100,top:100,behavior:'instant'});v.focus({preventScroll:true});
  });
  await page.mouse.click(240,220);
  check('readable-engine-focus-keeps-scroll-position',await page.evaluate(()=>{
    const v=document.getElementById('cybersand-ux-viewport');
    return document.activeElement===document.querySelector('canvas')&&v.scrollLeft===100&&v.scrollTop===100&&sink.pressed.length===0;
  }),{input:'Trusted pointer click, synthetic engine sink calls canvas.focus() without preventScroll'});
  await page.mouse.move(240,220);await page.mouse.down();
  const heldBeforeScroll=await page.evaluate(()=>lab.snapshot().active_gesture==='native-pointer'&&sink.pressed.includes(0));
  await page.evaluate(()=>document.getElementById('cybersand-ux-viewport').scrollTo({left:140,top:100,behavior:'instant'}));
  await page.waitForFunction(()=>lab.snapshot().active_gesture===null,null,{timeout:5000});
  check('readable-scroll-cancels-held-pointer-before-release',heldBeforeScroll&&await page.evaluate(()=>
    sink.pressed.length===0&&lab.snapshot().last_cancellation==='viewport scrolled'));
  await page.mouse.up();
  await page.mouse.move(240,220);await page.mouse.down();
  const hiddenCanvasPoint=await page.locator('canvas').evaluate(c=>{
    const r=c.getBoundingClientRect();return 4>=r.left&&4<r.right&&4>=r.top&&4<r.bottom;
  });
  await page.mouse.move(4,4);
  check('readable-clipped-canvas-does-not-paint-behind-toolbar',hiddenCanvasPoint&&await page.evaluate(()=>
    sink.pressed.length===0&&lab.snapshot().active_gesture===null&&lab.snapshot().last_cancellation==='pointer left the canvas'));
  await page.mouse.up();
  await page.mouse.move(240,220);await page.mouse.down();
  await page.evaluate(()=>{
    document.getElementById('cybersand-ux-viewport').style.right='280px';
    window.dispatchEvent(new CustomEvent('cybersand-ux-viewport-change',{detail:{reason:'fixture dock opened'}}));
  });
  check('docking-cancels-input-and-keeps-readable-size',await page.evaluate(()=>{
    const s=lab.snapshot();return !s.active_gesture&&!sink.pressed.length&&s.layout.width===1280&&
      s.layout.height===800&&s.viewport.width<=680&&s.last_cancellation==='browser layout changed';
  }));
  await page.mouse.up();
  await page.evaluate(()=>{
    document.getElementById('cybersand-ux-viewport').style.right='0';
    window.dispatchEvent(new CustomEvent('cybersand-ux-viewport-change'));
    lab.applySettings({scale:'fit'});
  });
  check('leaving-readable-resets-scroll-and-restores-full-fit',await page.evaluate(()=>{
    const s=lab.snapshot(),v=document.getElementById('cybersand-ux-viewport');
    return v.scrollLeft===0&&v.scrollTop===0&&v.tabIndex===-1&&!v.hasAttribute('role')&&
      s.layout.width<=s.viewport.width&&s.layout.height<=s.viewport.height;
  }));
  check('changed-backing-buffer-refuses-layout-settings-atomically',await page.evaluate(()=>{
    const c=document.querySelector('canvas'),before=JSON.stringify(lab.getSettings());
    c.width=1279;lab.refreshLayout();
    const result=lab.applySettings({view:'focus',scale:'readable'});
    const refused=!result.ok&&JSON.stringify(lab.getSettings())===before&&!lab.snapshot().geometry_owned&&
      document.getElementById('cybersand-ux-scale').disabled;
    c.width=1280;lab.refreshLayout();
    return refused&&!document.getElementById('cybersand-ux-scale').disabled;
  }));
  report.readable_snapshot=await page.evaluate(()=>lab.snapshot());
  await page.evaluate(()=>lab.destroy());
  check('readable-destroy-restores-wrapper-contract',await page.evaluate(()=>{
    const v=document.getElementById('cybersand-ux-viewport');
    return v.contains(document.querySelector('canvas'))&&v.tabIndex===-1&&v.style.overflow==='hidden'&&
      !v.hasAttribute('role')&&!v.hasAttribute('aria-label')&&!v.hasAttribute('aria-describedby')&&
      document.querySelector('canvas').style.width==='';
  }));
  await context.close();

  context=await browser.newContext({viewport:{width:1600,height:1000},hasTouch:true});
  page=observePage(await context.newPage());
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
  await page.waitForFunction(()=>sink.wheels.length>0);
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

  context=await browser.newContext({viewport:{width:1600,height:1000},hasTouch:true});
  page=observePage(await context.newPage());
  await page.goto(url+'&viewport=1');await page.waitForFunction(()=>window.lab);
  await page.locator('#cybersand-ux-touch').selectOption('paint');
  const anchor=await page.locator('canvas').evaluate(c=>{
    const r=c.getBoundingClientRect();return{x:r.left+640*r.width/c.width,y:r.top+400*r.height/c.height};
  });
  await touch('pointerdown',81,anchor.x,anchor.y);await touch('pointerup',81,anchor.x,anchor.y);
  await page.evaluate(()=>{
    document.getElementById('cybersand-ux-viewport').style.right='420px';
    window.dispatchEvent(new CustomEvent('cybersand-ux-viewport-change'));
  });
  await page.locator('#cybersand-ux-zoom-in').click();
  await page.waitForFunction(()=>sink.wheels.length>0);
  const anchorWheel=await page.evaluate(()=>sink.wheels.at(-1));
  const wheelCoordinateStep=await page.locator('canvas').evaluate(c=>{
    const r=c.getBoundingClientRect();return{x:c.width/r.width,y:c.height/r.height};
  });
  check('touch-zoom-keeps-backing-anchor-after-layout-change',
    Math.abs(anchorWheel.x-640)<wheelCoordinateStep.x&&Math.abs(anchorWheel.y-400)<wheelCoordinateStep.y&&
    Math.abs(anchorWheel.move_x-640)<0.01&&Math.abs(anchorWheel.move_y-400)<0.01,
    {input:'Synthetic touch anchor; real DOM docking and ordinary zoom button; native camera separately qualified',
      wheel:anchorWheel,wheel_coordinate_tolerance_css_pixels:1,
      note:'The preceding PointerEvent preserves the exact anchor. WheelEvent client coordinates may be integer-quantized by the browser.'});
  await page.evaluate(()=>{
    lab.applySettings({scale:'readable'});
    const v=document.getElementById('cybersand-ux-viewport');v.style.right='1280px';
    window.dispatchEvent(new CustomEvent('cybersand-ux-viewport-change'));
    v.scrollTo({left:720,top:0,behavior:'instant'});
  });
  const wheelsBeforeClip=await page.evaluate(()=>sink.wheels.length);
  await page.locator('#cybersand-ux-zoom-in').click();
  check('touch-zoom-refuses-a-scrolled-out-anchor',await page.evaluate(count=>
    sink.wheels.length===count&&document.getElementById('cybersand-ux-input-note').textContent.includes('outside the viewport'),wheelsBeforeClip));
  await page.evaluate(()=>document.getElementById('cybersand-ux-viewport').scrollTo({left:500,top:0,behavior:'instant'}));
  await page.locator('#cybersand-ux-zoom-in').click();
  await page.waitForFunction(count=>sink.wheels.length===count+1,wheelsBeforeClip);
  check('touch-zoom-restores-visible-anchor-without-scroll-jump',await page.evaluate(count=>{
    const wheel=sink.wheels.at(-1),v=document.getElementById('cybersand-ux-viewport');
    return sink.wheels.length===count+1&&Math.abs(wheel.x-640)<0.01&&Math.abs(wheel.y-400)<0.01&&
      v.scrollLeft===500&&sink.pressed.length===0;
  },wheelsBeforeClip));
  await touch('pointerdown',82,100,400);
  await page.evaluate(()=>document.getElementById('cybersand-ux-viewport').scrollTo({left:540,top:0,behavior:'instant'}));
  await page.waitForFunction(()=>lab.snapshot().active_gesture===null,null,{timeout:5000});
  check('readable-scroll-cancels-translated-touch-without-release',await page.evaluate(()=>
    sink.pressed.length===0&&lab.snapshot().last_cancellation==='viewport scrolled'),
    {input:'Synthetic touch sequence; actual scroll event and canvas blur'});
  await touch('pointerup',82,100,400);
  report.anchor_snapshot=await page.evaluate(()=>lab.snapshot());
  await context.close();

  // Desktop mouse hover remains real in this context. Touch only establishes
  // the explicit synthetic anchor; it does not emulate a physical device.
  context=await browser.newContext({viewport:{width:1600,height:1000},hasTouch:false});
  page=observePage(await context.newPage());
  await page.goto(url+'&viewport=1');await page.waitForFunction(()=>window.lab);
  await page.locator('#cybersand-ux-touch').selectOption('paint');
  const anchored=await page.locator('canvas').evaluate(c=>{
    const r=c.getBoundingClientRect();return{x:r.left+640*r.width/c.width,y:r.top+400*r.height/c.height};
  });
  await touch('pointerdown',91,anchored.x,anchored.y);await touch('pointerup',91,anchored.x,anchored.y);
  const toolbarPoint=await page.locator('canvas').evaluate(c=>{
    const r=c.getBoundingClientRect();return{x:r.left+100*r.width/c.width,y:r.top+60*r.height/c.height};
  });
  await page.mouse.move(toolbarPoint.x,toolbarPoint.y);
  await page.waitForFunction(()=>hoverSink.position&&Math.abs(hoverSink.position.y-60)<1);
  await page.evaluate(()=>{hoverSink.events=[];});
  await page.locator('#cybersand-ux-zoom-in').click();
  await page.waitForFunction(()=>hoverSink.wheels.length===1&&!lab.snapshot().pending_zoom);
  const hoverHandoff=await page.evaluate(()=>({wheel:hoverSink.wheels[0],events:hoverSink.events,
    hover:document.querySelector('canvas').matches(':hover'),inside:hoverSink.inside,focused:document.activeElement.id}));
  check('zoom-handoff-flushes-anchor-before-engine-shaped-wheel',
    Math.abs(hoverHandoff.wheel.position.x-640)<.01&&Math.abs(hoverHandoff.wheel.position.y-400)<.01&&
    hoverHandoff.events.findIndex(e=>e.type==='frame-flush')<hoverHandoff.events.findIndex(e=>e.type==='wheel'),
    {input:'Trusted mouse leaves native-shaped toolbar for DOM Zoom; synthetic frame-buffered engine contract',handoff:hoverHandoff});
  check('zoom-handoff-restores-outside-hover-without-losing-canvas-focus',
    !hoverHandoff.hover&&!hoverHandoff.inside&&hoverHandoff.focused==='canvas'&&
    hoverHandoff.events.some(e=>e.type==='mouseover'&&!e.trusted)&&
    hoverHandoff.events.at(-1).type==='mouseleave'&&!hoverHandoff.events.at(-1).trusted);
  await page.mouse.move(toolbarPoint.x,toolbarPoint.y);
  await page.waitForFunction(()=>hoverSink.inside);
  await page.locator('#cybersand-ux-zoom-in').focus();
  await page.evaluate(()=>{hoverSink.events=[];});
  await page.keyboard.press('Enter');
  await page.waitForFunction(()=>hoverSink.wheels.length===2&&!lab.snapshot().pending_zoom);
  check('keyboard-zoom-preserves-real-canvas-hover',await page.evaluate(()=>
    document.querySelector('canvas').matches(':hover')&&hoverSink.inside&&
    !hoverSink.events.some(e=>['mouseover','mouseleave'].includes(e.type)&&!e.trusted)),
    {input:'Trusted Enter activation with the real mouse still over the canvas'});
  await page.mouse.move(4,4);
  const cancelledZoom=async action=>page.evaluate(async action=>{
    const before=hoverSink.wheels.length;
    document.getElementById('cybersand-ux-zoom-in').click();
    const pending=lab.snapshot().pending_zoom;
    if(action==='blur')document.querySelector('canvas').blur();
    else if(action==='geometry')window.dispatchEvent(new CustomEvent('cybersand-ux-viewport-change'));
    else lab.destroy();
    await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
    return pending&&!lab.snapshot().pending_zoom&&hoverSink.wheels.length===before&&!hoverSink.inside;
  },action);
  check('pending-zoom-cancels-on-canvas-blur',await cancelledZoom('blur'));
  check('pending-zoom-cancels-on-geometry-change',await cancelledZoom('geometry'));
  check('pending-zoom-cancels-on-destroy',await cancelledZoom('destroy'));
  await context.close();

  // High-DPI presentation is a separate real context, not a monkeypatched DPR.
  const high=await browser.newContext({viewport:{width:1920,height:1200},deviceScaleFactor:2});
  const hp=observePage(await high.newPage());await hp.goto(url);await hp.waitForFunction(()=>window.lab);
  await hp.evaluate(()=>lab.applySettings({scale:'integer'}));
  const hi=await hp.evaluate(()=>lab.snapshot().layout);
  check('real-high-dpi-integer-scale',hi.device_scale===2&&hi.integer&&!hi.fallback,{layout:hi});
  await hp.goto(url+'&viewport=1');await hp.waitForFunction(()=>window.lab);
  await hp.evaluate(()=>lab.applySettings({scale:'readable'}));
  const readableHi=await hp.evaluate(()=>lab.snapshot().layout);
  check('real-high-dpi-readable-keeps-css-control-size',readableHi.width===1280&&readableHi.height===800&&
    readableHi.css_scale===1&&readableHi.device_scale===2,{layout:readableHi});
  await high.close();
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
