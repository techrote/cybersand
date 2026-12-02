#!/usr/bin/env node
// Actual DOM modules and browser focus/media APIs. No Godot/native execution,
// platform screen reader, physical browser zoom or owner-device acceptance.
import {chromium, firefox} from 'playwright';
import {readFileSync, writeFileSync, mkdirSync, mkdtempSync, rmSync} from 'node:fs';
import {createServer} from 'node:http';
import {tmpdir} from 'node:os';
import {join, resolve} from 'node:path';
import {createHash} from 'node:crypto';
import {performance} from 'node:perf_hooks';

const args=new Map();
for(let i=2;i<process.argv.length;i+=2)args.set(process.argv[i],process.argv[i+1]);
const browserName=args.get('--browser')||'chromium';
if(!['chromium','firefox'].includes(browserName))throw new Error('Expected --browser chromium or firefox.');
const preserve=args.has('--output');
const output=preserve?resolve(args.get('--output')):mkdtempSync(join(tmpdir(),'cybersand-ux-accessibility-'));
mkdirSync(output,{recursive:true});
const sha=value=>createHash('sha256').update(value).digest('hex');
const names=['browser_shell.mjs','browser_shell.css','ux_lab.mjs','ux_lab.css','ux_display_input.mjs',
  'ux_display_input.css','ux_files.mjs','ux_files.css','ux_offline_share.mjs'];
const assets=new Map(names.map(name=>[name,readFileSync(new URL(name,import.meta.url))]));
const platform=readFileSync(new URL('../../godot/scripts/web_platform.gd',import.meta.url));
const bridge=platform.toString().match(/const BRIDGE_SCRIPT\s*:?=\s*"""([\s\S]*?)"""/);
if(!bridge)throw new Error('Exact Web bridge source was not found.');
const sources=Object.fromEntries([...assets].map(([name,bytes])=>[name,sha(bytes)]));
sources['godot/scripts/web_platform.gd']=sha(platform);
sources['test_ux_accessibility_dom.mjs']=sha(readFileSync(new URL(import.meta.url)));
const html=`<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>CyberSand accessibility fixture — DOM only</title>
${names.filter(name=>name.endsWith('.css')).map(name=>'<link rel="stylesheet" href="/'+name+'">').join('')}
<style>html,body{margin:0;overflow:hidden;background:#07141c;color:#e9f0f4;font:14px system-ui}#canvas{display:block;outline:none}dialog{max-width:80vw}dialog label{display:block}</style>
</head><body><canvas id="canvas" width="1280" height="800" tabindex="0"></canvas>
<script>${bridge[1]}</script>
<script>
window.CyberSandBrowserIdentity={schema:'cybersand-web-browser-identity-v1',profile:'compat',source_commit:'synthetic-accessibility-fixture',source_dirty:true};
window.CyberSandUXDisplayBootstrap={schema:'cybersand-web-ux-display-bootstrap-v1',width:1280,height:800};
window.CyberSandUXBootstrap={schema:'cybersand-web-ux-bootstrap-v1'};
window.fixtureKeys=[];
document.querySelector('canvas').addEventListener('keydown',event=>{fixtureKeys.push(event.key);event.preventDefault()});
const ctx=document.querySelector('canvas').getContext('2d');
ctx.fillStyle='#194655';ctx.fillRect(0,0,1280,800);ctx.fillStyle='#d2ede9';ctx.font='24px system-ui';
ctx.fillText('DOM accessibility fixture — no native application',32,100);
</script><script type="module">
import{installBrowserPanel}from'/browser_shell.mjs';
import{mountUXLab}from'/ux_lab.mjs';import{mountDisplayInputLab}from'/ux_display_input.mjs';
import{mountFilesLab}from'/ux_files.mjs';import{mountOfflineShareLab}from'/ux_offline_share.mjs';
installBrowserPanel();
mountUXLab({mounts:{display:mountDisplayInputLab,files:mountFilesLab,share:mountOfflineShareLab}});
const caps=JSON.parse(CyberSandPlatform.capabilities());caps.native_available=true;caps.storage={available:true,persisted:false};
CyberSandPlatform.publish(JSON.stringify({capabilities:caps,process_frames:1,main_paused:true}));
window.fixtureReady=true;
</script></body></html>`;
const report={schema:'cybersand-web-ux-accessibility-dom-v1',status:'running',browser:browserName,sources,
  scope:'Actual shipped DOM modules and bridge, browser focus/media APIs and emulated DPR. Synthetic canvas/key sink only; no Godot/native state, actual screen reader, physical tablet or owner-device acceptance. Browser zoom is claimed only if the trusted shortcut changes observed viewport/DPR.',
  host:{platform:process.platform,arch:process.arch,node:process.version},checks:[],page_errors:[],console_errors:[]};
const started=performance.now();
const save=()=>writeFileSync(join(output,'report.json'),JSON.stringify(report,null,2)+'\n');
const check=(name,ok,detail={})=>{report.checks.push({name,ok:!!ok,...detail});save();if(!ok)throw new Error(name);};
let browser,page;
const server=createServer((request,response)=>{
  const path=new URL(request.url,'http://localhost').pathname;
  if(path==='/favicon.ico'){response.writeHead(204).end();return;}
  const name=path.slice(1),body=path==='/'?html:assets.get(name);
  if(!body){response.writeHead(404).end();return;}
  response.writeHead(200,{'Content-Type':path==='/'?'text/html; charset=utf-8':name.endsWith('.css')?'text/css':'text/javascript','Cache-Control':'no-store'}).end(body);
});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
const url='http://127.0.0.1:'+server.address().port+'/?web_ux=1';
const errors=p=>{p.on('pageerror',e=>report.page_errors.push(String(e)));p.on('console',m=>{if(m.type()==='error')report.console_errors.push(m.text());});return p;};
const open=async(section='display')=>{
  if(!await page.locator('#cybersand-ux-panel').isVisible())await page.locator('#cybersand-ux-open').click();
  await page.locator('#cybersand-ux-tab-'+section).click();
};
const readable=async()=>{
  await open();await page.locator('#cybersand-ux-scale').selectOption('readable');
  await page.locator('#cybersand-ux-move-viewport').click();
  await page.keyboard.press('ArrowRight');await page.keyboard.press('ArrowDown');await page.keyboard.press('Enter');
};
const frame=()=>page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve))));
// Deliberately narrow: known opaque sRGB DOM surfaces, not canvas text,
// anti-aliasing, an OS widget popup or a general WCAG conformance claim.
const textContrast=async(label,selectors)=>{
  const result=await page.evaluate(selectors=>{
    const rgb=value=>{
      const match=value.match(/^rgba?\(([^)]+)\)$/);
      if(!match||match[1].includes('%'))throw new Error('Unsupported computed color: '+value);
      const channels=match[1].split(/[\s,/]+/).filter(Boolean).map(Number);
      if(channels.length===3)channels.push(1);
      if(channels.length!==4||channels.some(value=>!Number.isFinite(value)))throw new Error('Invalid computed color: '+value);
      return channels;
    };
    const luminance=channels=>channels.slice(0,3).map(value=>{
      const s=value/255;return s<=.04045?s/12.92:((s+.055)/1.055)**2.4;
    }).reduce((sum,value,index)=>sum+value*[.2126,.7152,.0722][index],0);
    const ratio=(a,b)=>{
      const x=luminance(a),y=luminance(b);return(Math.max(x,y)+.05)/(Math.min(x,y)+.05);
    };
    const rows=selectors.map(selector=>{
      const element=document.querySelector(selector);
      if(!element||![...element.getClientRects()].some(rect=>rect.width>0&&rect.height>0)||element.matches(':disabled'))
        throw new Error('Contrast target is missing, hidden or disabled: '+selector);
      const style=getComputedStyle(element),foreground=rgb(style.color);
      if(style.visibility!=='visible'||!String(element.value||element.textContent||'').trim())
        throw new Error('Contrast target has no visible text: '+selector);
      if(element instanceof HTMLInputElement&&element.selectionStart!==element.selectionEnd)
        throw new Error('Selected input text needs a separate color measurement: '+selector);
      if(foreground[3]!==1||style.textShadow!=='none')throw new Error('Unsupported text effect: '+selector);
      let background=null,backgroundOwner=null;
      for(let node=element;node;node=node.parentElement){
        const layer=getComputedStyle(node);
        if(Number(layer.opacity)!==1||layer.filter!=='none'||layer.mixBlendMode!=='normal')
          throw new Error('Unsupported compositing layer: '+selector);
        if(background)continue;
        if(layer.backgroundImage!=='none')throw new Error('Unsupported background image: '+selector);
        const color=rgb(layer.backgroundColor);
        if(color[3]!==0&&color[3]!==1)throw new Error('Unsupported translucent background: '+selector);
        if(color[3]===1){background=color;backgroundOwner=node.id||node.tagName.toLowerCase();}
      }
      if(!background)throw new Error('No declared opaque background: '+selector);
      return{selector,foreground:style.color,background_rgb:background.slice(0,3),background_owner:backgroundOwner,
        ratio:ratio(foreground,background),font_px:parseFloat(style.fontSize),font_weight:style.fontWeight};
    });
    return{rows,reference_black_white:ratio([0,0,0],[255,255,255]),reference_same_color:ratio([17,30,39],[17,30,39])};
  },selectors);
  const detail={label,threshold:4.5,minimum_ratio:Math.min(...result.rows.map(row=>row.ratio)),...result,
    scope:'Unrounded specified sRGB text/background contrast on named normal-theme DOM surfaces with unselected text. This is not an occlusion/onscreen-placement check. Disabled controls, native canvas, platform popups and physical readability are outside this measurement.',
    reference:'https://www.w3.org/TR/WCAG22/#dfn-relative-luminance'};
  check('normal-theme-text-contrast-'+label,result.rows.length===selectors.length&&
    result.reference_black_white===21&&result.reference_same_color===1&&result.rows.every(row=>row.ratio>=4.5),detail);
};
const focusPixels=async(bytes,rect,color,windowSize)=>{
  const witness=await page.evaluate(async({image,rect,color,windowSize})=>{
    const data=Uint8Array.from(atob(image),character=>character.charCodeAt(0));
    const bitmap=await createImageBitmap(new Blob([data],{type:'image/png'}));
    const canvas=document.createElement('canvas');canvas.width=bitmap.width;canvas.height=bitmap.height;
    const ctx=canvas.getContext('2d',{willReadFrequently:true});ctx.drawImage(bitmap,0,0);bitmap.close();
    const scaleX=canvas.width/windowSize[0],scaleY=canvas.height/windowSize[1];
    const channels=(color.match(/[\d.]+/g)||[]).map(Number),alpha=channels[3]??1;
    // The owned fixture has a solid #194655 background at every sampled edge.
    // Chromium's system Highlight can carry alpha even in forced-colors mode.
    const underlay=[25,70,85];
    const expected=channels.slice(0,3).map((value,i)=>Math.round(value*alpha+underlay[i]*(1-alpha)));
    const points=[[rect.left+rect.width/2,rect.top+1.5],[rect.left+1.5,rect.top+rect.height/2],
      [rect.right-1.5,rect.top+rect.height/2],[rect.left+rect.width/2,rect.bottom-1.5]];
    const samples=points.map(([cx,cy])=>{
      const x=Math.floor(cx*scaleX),y=Math.floor(cy*scaleY);
      return{x,y,rgba:[...ctx.getImageData(x,y,1,1).data]};
    });
    return{ok:expected.length===3&&samples.every(sample=>sample.rgba[3]===255&&
      expected.every((channel,i)=>Math.abs(sample.rgba[i]-channel)<=1)),expected_rgb:expected,
      border_color:color,fixture_underlay_rgb:underlay,samples};
  },{image:bytes.toString('base64'),rect,color,windowSize});
  return{...witness,screenshot_sha256:sha(bytes)};
};
try{
  browser=await({chromium,firefox}[browserName]).launch({headless:args.get('--headed')!=='true'});
  report.browser_version=browser.version();
  let context=await browser.newContext({viewport:{width:960,height:700}});
  page=errors(await context.newPage());page.setDefaultTimeout(10000);
  await page.goto(url);await page.waitForFunction(()=>window.fixtureReady);
  await textContrast('closed-toolbar',['#cybersand-ux-profile','#cybersand-ux-storage',
    '#cybersand-ux-focus','#cybersand-ux-open']);
  await open();
  await textContrast('display',['#cybersand-ux-title','#cybersand-ux-tab-display','#cybersand-ux-tab-files',
    '#cybersand-ux-launch-heading','#cybersand-ux-launch-detail','#cybersand-ux-scale',
    '#cybersand-ux-display-note','#cybersand-ux-touch-note']);
  await page.locator('#cybersand-ux-close').hover();
  await textContrast('hovered-control',['#cybersand-ux-close']);
  await open('files');
  await textContrast('files-and-recovery',['.cyux-files-staged','.cyux-files-instructions',
    '.cyux-files-recovery-title','.cyux-files-recovery']);
  await open('share');
  await page.locator('#cybersand-ux-make-link').click();
  await page.locator('#cybersand-ux-share-link').evaluate(input=>{input.setSelectionRange(0,0);input.blur();});
  await textContrast('share-preview',['#cybersand-ux-share-title','#cybersand-ux-make-link',
    '#cybersand-ux-share-link','#cybersand-ux-link-detail']);
  await open('about');
  await page.locator('#cybersand-ux-capabilities summary').click();
  await textContrast('about',['#cybersand-ux-pane-about .cybersand-ux-muted',
    '#cybersand-ux-capabilities summary','#cybersand-ux-capabilities dt','#cybersand-ux-capabilities dd']);
  await page.evaluate(()=>document.getElementById('cybersand-ux-lab').dispatchEvent(new CustomEvent('cybersand-ux-download-requested')));
  await textContrast('notification',['#cybersand-ux-notice']);
  // Restore the original fresh-fixture precondition for the focus/input cases.
  await page.goto(url);await page.waitForFunction(()=>window.fixtureReady);
  check('ordinary-canvas-keeps-owner-accessible-name',await page.locator('canvas').getAttribute('aria-label')==='CyberSand simulation canvas');
  await readable();await frame();
  const focusState=await page.evaluate(()=>{
    const c=document.querySelector('canvas'),v=document.getElementById('cybersand-ux-viewport'),
      cr=c.getBoundingClientRect(),vr=v.getBoundingClientRect(),style=getComputedStyle(v,'::after');
    return{active:document.activeElement.id,canvas:cr.toJSON(),viewport:vr.toJSON(),
      border_style:style.borderTopStyle,border_width:parseFloat(style.borderTopWidth),border_color:style.borderTopColor,
      position:style.position,pointer_events:style.pointerEvents,window:[innerWidth,innerHeight],
      clipped_all_edges:cr.left<vr.left&&cr.top<vr.top&&cr.right>vr.right&&cr.bottom>vr.bottom};
  });
  check('readable-canvas-keyboard-focus-remains-visible-inside-clip',focusState.active==='canvas'&&focusState.clipped_all_edges&&
    focusState.border_style!=='none'&&focusState.border_width>=2&&focusState.position==='fixed'&&focusState.pointer_events==='none',focusState);
  const focusImage=await page.screenshot({path:join(output,'readable-focus.png')});
  const focusWitness=await focusPixels(focusImage,focusState.viewport,focusState.border_color,focusState.window);
  check('clipped-canvas-focus-border-is-painted-in-all-four-screenshot-edges',focusWitness.ok,focusWitness);
  await open();
  await page.locator('#cybersand-ux-tab-share').focus();
  await page.keyboard.press('ArrowLeft');
  check('tab-arrows-follow-actual-focused-tab',await page.evaluate(()=>
    CyberSandUX.snapshot().ui.active_section==='files'&&document.activeElement.id==='cybersand-ux-tab-files'));
  await page.locator('#cybersand-ux-tab-display').click();
  const tree=await page.locator('#cybersand-ux-lab').ariaSnapshot();
  writeFileSync(join(output,'tools-aria-snapshot.txt'),tree+'\n');
  check('active-pane-exposes-labelled-controls-and-one-selected-tab',
    tree.includes('combobox "Canvas scale"')&&tree.includes('tab "Display" [selected]')&&
    [...tree.matchAll(/^\s*- tab .+ \[selected\]/gm)].length===1&&
    [...tree.matchAll(/^\s*- tabpanel /gm)].length===1&&
    !tree.includes('button "Prepare view link"')&&!tree.includes('button "Stage a file…"')&&
    !await page.locator('#cybersand-ux-make-link').isVisible()&&!await page.locator('[data-file-choose]').isVisible(),
    {snapshot_sha256:sha(tree+'\n'),
      scope:'Playwright DOM-derived ARIA snapshot; not an operating-system screen reader'});
  await page.locator('#cybersand-ux-scale').focus();
  await page.evaluate(()=>{
    const dialog=document.createElement('dialog');dialog.id='fixture-external-dialog';
    dialog.setAttribute('aria-label','External native dialog fixture');
    dialog.innerHTML='<label>File label<input id="fixture-dialog-input"></label><button id="fixture-dialog-close">Close dialog</button>';
    document.body.appendChild(dialog);dialog.querySelector('button').onclick=()=>dialog.close();dialog.showModal();
  });
  check('top-layer-dialog-retains-focus-over-narrow-web-tools',await page.evaluate(()=>
    document.activeElement.id==='fixture-dialog-input'&&document.getElementById('fixture-external-dialog').matches(':modal')&&
    CyberSandUX.snapshot().ui.layout_mode==='dialog'));
  await page.keyboard.press('Tab');
  check('external-dialog-tab-is-not-routed-into-web-tools',await page.evaluate(()=>document.activeElement.id==='fixture-dialog-close'));
  await page.keyboard.press('Enter');
  check('external-dialog-close-restores-underlying-tools-focus',await page.evaluate(()=>
    !document.getElementById('fixture-external-dialog').open&&document.getElementById('cybersand-ux-lab').contains(document.activeElement)));
  await page.keyboard.press('Escape');
  check('dialog-escape-still-restores-canvas-after-nested-dialog',await page.evaluate(()=>
    document.getElementById('cybersand-ux-panel').hidden&&document.activeElement===document.querySelector('canvas')));
  const zoomBefore=await page.evaluate(()=>({dpr:devicePixelRatio,width:innerWidth,height:innerHeight,visual_scale:visualViewport?.scale,keys:[...fixtureKeys]}));
  await page.keyboard.press('Control+=');await frame();
  const zoomAfter=await page.evaluate(()=>({dpr:devicePixelRatio,width:innerWidth,height:innerHeight,visual_scale:visualViewport?.scale,keys:[...fixtureKeys]}));
  report.browser_zoom={input:'Trusted Control+= keyboard event',before:zoomBefore,after:zoomAfter,
    observed:zoomBefore.dpr!==zoomAfter.dpr||zoomBefore.width!==zoomAfter.width||zoomBefore.visual_scale!==zoomAfter.visual_scale};
  if(!report.browser_zoom.observed)report.browser_zoom.limit='The cloud browser did not change zoom; this is shortcut-routing evidence only. DPR contexts below do not replace a browser zoom or physical test.';
  check('browser-zoom-action-does-not-reach-canvas-key-sink',
    zoomAfter.keys.slice(zoomBefore.keys.length).every(key=>key==='Control'),
    {...report.browser_zoom,modifier_scope:'The initial Control modifier may reach the application; the zoom action key must not.'});
  await context.close();

  context=await browser.newContext({viewport:{width:360,height:740},forcedColors:'active',reducedMotion:'reduce'});
  page=errors(await context.newPage());page.setDefaultTimeout(10000);
  await page.goto(url);await page.waitForFunction(()=>window.fixtureReady);
  await open();
  const contrast=await page.evaluate(()=>{
    const p=document.getElementById('cybersand-ux-panel'),s=getComputedStyle(p),r=p.getBoundingClientRect();
    return{forced:matchMedia('(forced-colors: active)').matches,reduced:matchMedia('(prefers-reduced-motion: reduce)').matches,
      color:s.color,background:s.backgroundColor,border:s.borderTopWidth,panel:r.toJSON(),window:[innerWidth,innerHeight],
      scroll_behavior:s.scrollBehavior,transitions:[...p.querySelectorAll('*')].some(n=>
        getComputedStyle(n).transitionDuration.split(',').some(value=>parseFloat(value)>0)||
        getComputedStyle(n).animationDuration.split(',').some(value=>parseFloat(value)>0))};
  });
  check('forced-colors-and-reduced-motion-keep-readable-contained-tools',contrast.forced&&contrast.reduced&&
    contrast.color!==contrast.background&&parseFloat(contrast.border)>=1&&!contrast.transitions&&
    contrast.panel.left>=0&&contrast.panel.right<=360&&contrast.panel.bottom<=740,contrast);
  await page.screenshot({path:join(output,'forced-colors-tools-360.png')});
  await readable();await frame();
  const contrastFocus=await page.locator('#cybersand-ux-viewport').evaluate(v=>{
    const s=getComputedStyle(v,'::after');return{color:s.borderTopColor,width:parseFloat(s.borderTopWidth),style:s.borderTopStyle,
      pointer_events:s.pointerEvents,viewport:v.getBoundingClientRect().toJSON(),window:[innerWidth,innerHeight]};
  });
  check('forced-colors-retains-inset-canvas-focus-indicator',contrastFocus.style!=='none'&&contrastFocus.width>=2&&contrastFocus.pointer_events==='none',contrastFocus);
  const contrastImage=await page.screenshot({path:join(output,'forced-colors-readable-focus.png')});
  const contrastWitness=await focusPixels(contrastImage,contrastFocus.viewport,contrastFocus.color,contrastFocus.window);
  check('forced-colors-focus-border-is-painted-in-all-four-screenshot-edges',contrastWitness.ok,contrastWitness);
  await context.close();

  for(const dpr of [1.25,2]){
    context=await browser.newContext({viewport:{width:960,height:700},deviceScaleFactor:dpr});
    page=errors(await context.newPage());page.setDefaultTimeout(10000);
    await page.goto(url);await page.waitForFunction(()=>window.fixtureReady);await readable();
    const geometry=await page.evaluate(()=>({dpr:devicePixelRatio,display:CyberSandUX.snapshot().display,
      backing:[document.querySelector('canvas').width,document.querySelector('canvas').height]}));
    check('readable-keeps-css-size-at-emulated-dpr-'+dpr,geometry.dpr===dpr&&
      geometry.backing.join(',')==='1280,800'&&geometry.display.layout.width===1280&&geometry.display.layout.height===800,
      {geometry,scope:'Browser deviceScaleFactor emulation; not a monitor or browser-zoom acceptance result'});
    await context.close();
  }
  check('all-contexts-have-no-page-or-console-errors',!report.page_errors.length&&!report.console_errors.length);
  report.status='passed';
}catch(error){report.status='failed';report.failure=error.stack||String(error);if(page)try{
  report.failure_state=await page.evaluate(()=>({active:document.activeElement?.id,lab:window.CyberSandUX?.snapshot()}));
  await page.screenshot({path:join(output,'failure.png'),timeout:10000});
}catch{}}
finally{report.elapsed_ms=performance.now()-started;save();if(browser)await browser.close();await new Promise(resolve=>server.close(resolve));}
console.log(JSON.stringify({status:report.status,browser:browserName,checks:report.checks.length,report:join(output,'report.json'),failure:report.failure},null,2));
if(report.status==='passed'&&!preserve)rmSync(output,{recursive:true});
process.exitCode=report.status==='passed'?0:1;
