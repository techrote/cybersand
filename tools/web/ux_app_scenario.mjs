import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';

const sourceSha = createHash('sha256').update(readFileSync(new URL(import.meta.url))).digest('hex');
const sameNative = (a,b) => ['generation','tick','simulation_revision','render_revision']
  .every(key => a.native[key] === b.native[key]);
// The observer reports the whole World Control, not its aspect-fitted content.
// Match Main.view_content_rect() using the published camera size so points and
// anchor comparisons cannot silently address a letterbox margin.
const worldContent = observation => {
  const [x,y,width,height]=observation.world_view_rect;
  const [cameraWidth,cameraHeight]=observation.camera.size;
  if(![width,height,cameraWidth,cameraHeight].every(value=>Number.isFinite(value)&&value>0))
    throw new Error('Observed World content geometry is unavailable');
  const fit=Math.min(width/cameraWidth,height/cameraHeight);
  const shownWidth=cameraWidth*fit,shownHeight=cameraHeight*fit;
  return[x+(width-shownWidth)/2,y+(height-shownHeight)/2,shownWidth,shownHeight];
};

// Runs after the existing ordinary brush/progression/download/corrupt+valid
// chooser roundtrip. Observations never issue a privileged World command.
export async function runBrowserUXScenario({page,report,output,deadline,
  clickControl,setPaused,snapshot,capture,check,setPhase}) {
  const limit = (maximum = 30000) => ({timeout:Math.min(deadline(), maximum)});
  const state = () => page.evaluate(() => window.cybersand);
  const lab = () => page.evaluate(() => window.CyberSandUX.snapshot());
  const pointInWorld = async () => {
    const s = await state(), canvas = await page.locator('canvas').boundingBox(), view = worldContent(s);
    return {x:canvas.x+(view[0]+view[2]*.62)*canvas.width/s.viewport[0],
      y:canvas.y+(view[1]+view[3]*.45)*canvas.height/s.viewport[1]};
  };
  const open = async (section = 'display') => {
    if (!await page.locator('#cybersand-ux-panel').isVisible())
      await page.locator('#cybersand-ux-open').click(limit());
    await page.locator('#cybersand-ux-tab-' + section).click(limit());
  };
  const focus = () => page.locator('#cybersand-ux-focus').click(limit());
  const waitNewObservation = async frame => page.waitForFunction(value =>
    window.cybersand.process_frames > value, frame, limit());
  report.browser_ux_scenario = {schema:'cybersand-web-ux-app-v1',sha256:sourceSha,
    scope:'Ordinary product controls, real native observations, file chooser/downloads and DOM controls. Chromium touch injection uses the browser input protocol; Firefox touch events are explicitly synthetic adapter integration, never physical touch evidence.'};
  setPhase('browser-ux-source-and-display');
  await page.waitForFunction(() => window.CyberSandUX?.schema === 'cybersand-web-ux-lab-v1', null, limit());
  await setPaused(true);
  const before = await snapshot('ux-before');
  const identity = await lab();
  check('ux-source-bound-lab-mounted', identity.application_source === report.build_info.source_commit &&
    identity.profile === report.build_info.profile && identity.launch === 'ready' &&
    report.build_info.browser_shell?.ux_lab?.schema === 'cybersand-web-ux-assets-v1', {identity});
  check('ux-matches-staged-web-reference-buffer', await page.locator('canvas').evaluate(c => c.width === 1280 && c.height === 800));
  await open();
  check('ux-launch-and-storage-readable', before.workbench?.ready === true &&
    (await page.locator('#cybersand-ux-launch-heading').textContent()) === 'Workbench is ready' &&
    /current tool.*portable authored start/.test(await page.locator('#cybersand-ux-launch-detail').textContent()) &&
    /Storage:/.test(await page.locator('#cybersand-ux-storage').textContent()));
  await page.locator('#cybersand-ux-scale').selectOption('integer', limit());
  await page.setViewportSize({width:1920,height:1080});
  await focus();
  await page.waitForFunction(() => {
    const layout = window.CyberSandUX.snapshot().display.layout;
    const canvas = document.querySelector('canvas').getBoundingClientRect();
    return window.innerWidth === 1920 && window.innerHeight === 1080 &&
      layout?.integer === true && layout.width === 1280 && layout.height === 800 &&
      layout.left === 320 && layout.top === 164 && canvas.x === 320 && canvas.y === 164 &&
      canvas.width === 1280 && canvas.height === 800;
  }, null, limit());
  const integral = (await lab()).display.layout;
  check('ux-integer-device-presentation-at-1920x1080', integral.device_scale === 1 && integral.width === 1280 && integral.height === 800 &&
    integral.left === 320 && integral.top === 164, {viewport:{width:1920,height:1080},layout:integral});
  await open();
  await page.waitForFunction(() => {
    const s=window.CyberSandUX.snapshot(),c=document.querySelector('canvas').getBoundingClientRect(),
      p=document.getElementById('cybersand-ux-panel').getBoundingClientRect();
    return s.ui.layout_mode==='docked'&&s.ui.viewport.width===1552&&
      s.display.layout.left===136&&c.x===136&&c.y===164&&c.right<p.left;
  },null,limit());
  check('ux-wide-dock-keeps-integer-native-canvas-clear-of-web-tools',await page.evaluate(()=>{
    const v=document.getElementById('cybersand-ux-viewport'),c=document.querySelector('canvas');
    return !v.inert&&c.width===1280&&c.height===800&&CyberSandUX.snapshot().display.layout.device_scale===1;
  }),{ui:(await lab()).ui,display:(await lab()).display.layout});
  await page.setViewportSize({width:960,height:700});
  await page.waitForFunction(() => window.CyberSandUX.snapshot().display.layout?.fallback === true, null, limit());
  const narrow = await page.locator('#cybersand-ux-panel').boundingBox();
  check('ux-small-window-controls-reachable-with-explicit-fit-fallback', narrow.x >= 0 && narrow.y >= 0 &&
    narrow.x+narrow.width<=960 && narrow.y+narrow.height<=700 &&
    /will not fit/.test(await page.locator('#cybersand-ux-display-note').textContent()), {panel:narrow});
  await capture('ux-960-layout');
  await page.setViewportSize({width:1600,height:1000});
  await page.locator('#cybersand-ux-scale').selectOption('fit', limit());
  const fullscreen = page.locator('#cybersand-ux-fullscreen');
  if (await fullscreen.isEnabled()) {
    await fullscreen.click(limit());
    await page.waitForFunction(() => !!document.fullscreenElement, null, limit(10000));
    await fullscreen.click(limit());
    await page.waitForFunction(() => !document.fullscreenElement, null, limit(10000));
    check('ux-fullscreen-enters-and-exits-through-user-controls', true);
  } else check('ux-fullscreen-refusal-is-visible', /unavailable/.test(await fullscreen.textContent()));
  const transitionEnd = await state();
  await waitNewObservation(transitionEnd.process_frames);
  check('ux-display-changes-preserve-paused-native-world', sameNative(before, await state()));

  setPhase('browser-ux-readable-viewport');
  await page.setViewportSize({width:960,height:700});
  await open();
  await page.locator('#cybersand-ux-tab-display').click(limit());
  await page.locator('#cybersand-ux-scale').selectOption('readable', limit());
  await page.waitForFunction(() => {
    const display=window.CyberSandUX.snapshot().display;
    return display.layout?.requested==='readable'&&display.layout.width===1280&&display.layout.height===800;
  }, null, limit());
  const readable = await lab();
  check('ux-readable-keeps-full-native-buffer-and-scrollable-css-size',
    readable.display.viewport.scroll_width>=1280&&readable.display.viewport.scroll_height>=800&&
    await page.locator('canvas').evaluate(c=>c.width===1280&&c.height===800)&&
    await page.evaluate(()=>document.documentElement.scrollWidth===innerWidth),
    {display:readable.display,ui:readable.ui});
  const navigationBefore=await state();
  await page.locator('#cybersand-ux-move-viewport').click(limit());
  check('ux-readable-navigation-closes-dialog-and-focuses-named-region',await page.evaluate(()=>{
    const v=document.getElementById('cybersand-ux-viewport');
    return document.getElementById('cybersand-ux-panel').hidden&&!v.inert&&document.activeElement===v&&
      v.tabIndex===0&&v.getAttribute('role')==='region'&&!!v.getAttribute('aria-label');
  }));
  await page.keyboard.press('ArrowRight');await page.keyboard.press('ArrowDown');
  await page.waitForFunction(()=>{
    const v=document.getElementById('cybersand-ux-viewport');return v.scrollLeft>0&&v.scrollTop>0;
  },null,limit(10000));
  await page.keyboard.press('Enter');
  await page.waitForFunction(()=>document.activeElement===document.querySelector('canvas'),null,limit(10000));
  await waitNewObservation((await state()).process_frames);
  const navigationAfter=await state();
  check('ux-readable-browser-keyboard-scroll-preserves-native-world-and-camera',
    sameNative(navigationBefore,navigationAfter)&&JSON.stringify(navigationBefore.camera)===JSON.stringify(navigationAfter.camera)&&
    (await lab()).display.viewport.scroll_left>0&&(await lab()).display.viewport.scroll_top>0,
    {before:navigationBefore.camera,after:navigationAfter.camera,viewport:(await lab()).display.viewport});
  await page.evaluate(()=>{
    const v=document.getElementById('cybersand-ux-viewport');
    v.scrollTo({left:Math.min(120,v.scrollWidth-v.clientWidth),
      top:Math.min(Math.ceil(v.getBoundingClientRect().top)+24,v.scrollHeight-v.clientHeight),behavior:'instant'});
    v.focus({preventScroll:true});
  });
  await page.keyboard.press('Enter');
  const visibleWorldPoint=async()=>page.evaluate(w=>{
    const s=window.cybersand,c=document.querySelector('canvas').getBoundingClientRect(),
      v=document.getElementById('cybersand-ux-viewport'),r=v.getBoundingClientRect();
    const left=Math.max(r.left,c.left+w[0]*c.width/s.viewport[0]);
    const top=Math.max(r.top,c.top+w[1]*c.height/s.viewport[1]);
    const right=Math.min(r.left+v.clientWidth,c.left+(w[0]+w[2])*c.width/s.viewport[0]);
    const bottom=Math.min(r.top+v.clientHeight,c.top+(w[1]+w[3])*c.height/s.viewport[1]);
    if(right-left<80||bottom-top<80)throw new Error('Readable viewport has no usable observed World intersection');
    return {x:left+(right-left)*.35,y:top+(bottom-top)*.6,
      visible_world:[left,top,right-left,bottom-top]};
  },worldContent(await state()));
  let readablePoint=await visibleWorldPoint();
  const scrollCancelBefore=await state();
  await page.mouse.move(readablePoint.x,readablePoint.y);await page.mouse.down();
  await page.waitForFunction(()=>window.cybersand.input_focus?.left_pressed===true,null,limit());
  await page.evaluate(()=>{
    const v=document.getElementById('cybersand-ux-viewport');
    v.scrollTo({left:v.scrollLeft+24,top:v.scrollTop,behavior:'instant'});
  });
  await page.waitForFunction(()=>window.cybersand.input_focus?.left_pressed===false,null,limit());
  await page.mouse.up();
  await waitNewObservation((await state()).process_frames);
  check('ux-readable-scroll-cancels-real-held-paint-without-native-commit',
    sameNative(scrollCancelBefore,await state())&&(await lab()).display.active_gesture===null&&
    (await lab()).display.last_cancellation==='viewport scrolled');
  readablePoint=await visibleWorldPoint();
  const clippedCancelBefore=await state();
  await page.mouse.move(readablePoint.x,readablePoint.y);await page.mouse.down();
  await page.waitForFunction(()=>window.cybersand.input_focus?.left_pressed===true,null,limit());
  const clippedPointInsideCanvas=await page.locator('canvas').evaluate(c=>{
    const r=c.getBoundingClientRect();return 4>=r.left&&4<r.right&&4>=r.top&&4<r.bottom;
  });
  await page.mouse.move(4,4);
  await page.waitForFunction(()=>window.cybersand.input_focus?.left_pressed===false,null,limit());
  await page.mouse.up();
  await waitNewObservation((await state()).process_frames);
  check('ux-readable-clipped-canvas-cancels-paint-behind-browser-toolbar',
    clippedPointInsideCanvas&&sameNative(clippedCancelBefore,await state())&&
    (await lab()).display.active_gesture===null&&(await lab()).display.last_cancellation==='pointer left the canvas');
  const readablePaintBefore=await state();
  readablePoint=await visibleWorldPoint();
  await page.mouse.move(readablePoint.x,readablePoint.y);await page.mouse.down();
  await page.mouse.move(readablePoint.x+24,readablePoint.y+8);await page.mouse.up();
  await page.waitForFunction(({generation,revision})=>window.cybersand.native.generation===generation&&
    window.cybersand.native.simulation_revision>revision&&window.cybersand.workbench?.ready===true&&
    window.cybersand.input_focus?.left_pressed===false,
    {generation:readablePaintBefore.native.generation,revision:readablePaintBefore.native.simulation_revision},limit(60000));
  const readablePainted=await snapshot('ux-readable-native-painted');
  check('ux-readable-scrolled-canvas-paints-real-native-world-and-releases',
    !readablePainted.native.failed&&(await lab()).display.active_gesture===null,
    {input:'Trusted browser mouse on the scrolled visible World',point:readablePoint,
      before:readablePaintBefore.native,after:readablePainted.native,display:(await lab()).display});
  await capture('ux-readable-960');
  await open();
  await page.locator('#cybersand-ux-scale').selectOption('fit',limit());
  await page.setViewportSize({width:1600,height:1000});
  await page.waitForFunction(()=>{
    const s=window.CyberSandUX.snapshot();
    return s.ui.viewport.width===1600&&s.display.layout.requested==='fit'&&
      s.display.viewport.scroll_left===0&&s.display.viewport.scroll_top===0;
  },null,limit());
  await focus();
  check('ux-leaving-readable-restores-entire-fitted-application',await page.evaluate(()=>{
    const s=window.CyberSandUX.snapshot().display;
    return s.layout.width<=s.viewport.width&&s.layout.height<=s.viewport.height&&
      document.activeElement===document.querySelector('canvas');
  }));

  setPhase('browser-ux-focus-and-pointer');
  await open();
  await page.locator('#cybersand-ux-view').selectOption('exhibition', limit());
  check('ux-exhibition-controls-summonable', !await page.locator('#cybersand-ux-panel').isVisible() && await page.locator('#cybersand-ux-open').isVisible());
  await open();
  await page.locator('#cybersand-ux-view').selectOption('standard', limit());
  await page.locator('#cybersand-ux-scale').focus();
  await page.keyboard.press('Escape');
  check('ux-keyboard-escape-returns-to-canvas', await page.evaluate(() =>
    document.getElementById('cybersand-ux-panel').hidden && document.activeElement === document.querySelector('canvas')));
  await page.keyboard.down('w');
  await page.waitForFunction(() => window.cybersand.input_focus?.physical_wasd_pressed === true, null, limit());
  await open();
  await page.keyboard.up('w');
  await page.waitForFunction(() => window.cybersand.input_focus?.physical_wasd_pressed === false, null, limit());
  check('ux-opening-tools-releases-actual-held-engine-key', true);

  await focus();
  const pointerBefore = await state(), pointerPoint = await pointInWorld();
  await page.mouse.move(pointerPoint.x,pointerPoint.y);
  await page.mouse.down();
  await page.waitForFunction(() => window.cybersand.input_focus?.left_pressed === true, null, limit());
  await page.mouse.move(1,1);
  await page.waitForFunction(() => window.cybersand.input_focus?.left_pressed === false, null, limit());
  await page.mouse.up();
  const cancelled = await state();
  await waitNewObservation(cancelled.process_frames);
  check('ux-leaving-canvas-cancels-real-native-paint-without-committing',
    sameNative(pointerBefore,await state()) && (await lab()).display.active_gesture === null);

  setPhase('browser-ux-native-touch-adapter');
  await open();
  await page.locator('#cybersand-ux-touch').selectOption('paint', limit());
  await focus();
  const touchBefore = await snapshot('ux-touch-before');
  let protocol = null;
  if (report.browser === 'chromium') {
    protocol = await page.context().newCDPSession(page);
    await protocol.send('Emulation.setTouchEmulationEnabled', {enabled:true,maxTouchPoints:1});
  }
  const gesture = async (from, to) => {
    if (protocol) {
      await protocol.send('Input.dispatchTouchEvent', {type:'touchStart',touchPoints:[{...from,id:1}]});
      await protocol.send('Input.dispatchTouchEvent', {type:'touchMove',touchPoints:[{...to,id:1}]});
      await protocol.send('Input.dispatchTouchEvent', {type:'touchEnd',touchPoints:[]});
    } else {
      // This tests the actual adapter -> Godot -> native seam. It deliberately
      // does not count as trusted OS/Firefox touchscreen input or tablet support.
      await page.evaluate(({from,to}) => {
        const canvas = document.querySelector('canvas');
        for (const [type,point,buttons] of [['pointerdown',from,1],['pointermove',to,1],['pointerup',to,0]])
          canvas.dispatchEvent(new PointerEvent(type,{bubbles:true,cancelable:true,pointerType:'touch',pointerId:71,
            isPrimary:true,button:0,buttons,clientX:point.x,clientY:point.y}));
      }, {from,to});
    }
  };
  const paintPoint = await pointInWorld(), paintEnd = {x:paintPoint.x+32,y:paintPoint.y+12};
  const touchAnchor=await page.locator('canvas').evaluate((c,point)=>{
    const r=c.getBoundingClientRect();return{x:(point.x-r.left)*c.width/r.width,y:(point.y-r.top)*c.height/r.height,
      backing_width:c.width,backing_height:c.height};
  },paintEnd);
  await gesture(paintPoint, paintEnd);
  await page.waitForFunction(({generation,revision}) => window.cybersand.native.generation===generation &&
    window.cybersand.native.simulation_revision>revision && window.cybersand.input_focus?.left_pressed===false &&
    window.cybersand.workbench?.ready===true,
    {generation:touchBefore.native.generation,revision:touchBefore.native.simulation_revision}, limit(60000));
  const painted = await snapshot('ux-native-touch-painted');
  check('ux-touch-adapter-paints-real-native-world-and-releases', painted.native.simulation_revision>touchBefore.native.simulation_revision &&
    !painted.native.failed && (await lab()).display.active_gesture === null,
    {input_kind:protocol?'Chromium trusted input protocol':'Firefox synthetic adapter integration', before:touchBefore.native, after:painted.native});
  await open();
  // Opening the wide tools dock changes the canvas rectangle. A touch anchor
  // is a backing-canvas point; the old screen position must not retarget zoom.
  await page.setViewportSize({width:1920,height:1080});
  await page.waitForFunction(()=>{
    const s=window.CyberSandUX.snapshot();
    return s.ui.layout_mode==='docked'&&s.ui.viewport.width<1920&&
      s.display.viewport.width===document.getElementById('cybersand-ux-viewport').clientWidth;
  },null,limit());
  await waitNewObservation((await state()).process_frames);
  // A preceding touch can leave the native cached mouse position at exactly
  // the wanted anchor, concealing a missing hover / buffered-motion handoff.
  // Move the real desktop pointer across native controls before the DOM
  // button. Disable Chromium's touch emulation only for this mouse boundary.
  if (protocol) await protocol.send('Emulation.setTouchEmulationEnabled',{enabled:false});
  const dockedState=await state(),dockedCanvas=await page.locator('canvas').boundingBox();
  if(dockedState.world_view_rect[1]<=2)throw new Error('No observed native control area above World');
  const controlPoint={x:dockedCanvas.x+200*dockedCanvas.width/dockedState.viewport[0],
    y:dockedCanvas.y+dockedState.world_view_rect[1]*.5*dockedCanvas.height/dockedState.viewport[1]};
  await page.mouse.move(controlPoint.x,controlPoint.y);
  await page.waitForFunction(()=>document.querySelector('canvas').matches(':hover'),null,limit());
  await waitNewObservation((await state()).process_frames);
  const zoomBefore = await state();
  const worldAnchor=s=>{
    const content=worldContent(s),x=touchAnchor.x*s.viewport[0]/touchAnchor.backing_width,
      y=touchAnchor.y*s.viewport[1]/touchAnchor.backing_height;
    return{x:s.camera.origin[0]+(x-content[0])*s.camera.size[0]/content[2],
      y:s.camera.origin[1]+(y-content[1])*s.camera.size[1]/content[3]};
  };
  const zoomAnchorBefore=worldAnchor(zoomBefore),zoomDisplayBefore=(await lab()).display;
  await page.locator('#cybersand-ux-zoom-in').click(limit());
  await page.waitForFunction(size => JSON.stringify(window.cybersand.camera?.size)!==JSON.stringify(size), zoomBefore.camera.size, limit());
  const zoomed = await snapshot('ux-native-touch-zoom');
  check('ux-touch-zoom-controls-move-real-application-camera-without-paint', sameNative(zoomBefore,zoomed) &&
    zoomed.camera.size[0]<zoomBefore.camera.size[0] && !zoomed.input_focus.left_pressed &&
    !zoomed.input_focus.middle_pressed && !(await lab()).display.pending_zoom,
    {before:zoomBefore.camera,after:zoomed.camera,
      hover_boundary:{input:'Trusted mouse over native controls before DOM Zoom click',point:controlPoint}});
  const zoomAnchorAfter=worldAnchor(zoomed);
  check('ux-touch-zoom-keeps-native-world-anchor-after-browser-docking',
    Math.abs(zoomAnchorAfter.x-zoomAnchorBefore.x)<=1&&Math.abs(zoomAnchorAfter.y-zoomAnchorBefore.y)<=1,
    {backing_anchor:touchAnchor,before:zoomAnchorBefore,after:zoomAnchorAfter,tolerance_world_cells:1,
      display:zoomDisplayBefore,input_kind:protocol?'Chromium trusted input protocol':'Firefox synthetic adapter integration'});
  await page.setViewportSize({width:1600,height:1000});
  await open();
  await page.locator('#cybersand-ux-tab-display').click(limit());
  await page.locator('#cybersand-ux-touch').selectOption('pan', limit());
  await focus();
  if (protocol) await protocol.send('Emulation.setTouchEmulationEnabled',{enabled:true,maxTouchPoints:1});
  const panBefore = await state(), panPoint = await pointInWorld();
  await gesture(panPoint,{x:panPoint.x-60,y:panPoint.y-40});
  await page.waitForFunction(origin => JSON.stringify(window.cybersand.camera?.origin)!==JSON.stringify(origin), panBefore.camera.origin, limit());
  const panned = await snapshot('ux-native-touch-pan');
  check('ux-touch-pan-moves-real-camera-without-paint', sameNative(panBefore,panned) &&
    !panned.native.failed && panned.input_focus.middle_pressed === false &&
    (await lab()).display.active_gesture === null && (await lab()).display.tracked_touches === 0,
    {before:panBefore.camera,after:panned.camera});
  if (protocol) { await protocol.send('Emulation.setTouchEmulationEnabled',{enabled:false}); await protocol.detach(); }
  await open();
  await page.locator('#cybersand-ux-touch').selectOption('off', limit());

  setPhase('browser-ux-staged-files');
  const openFiles = async () => {
    await open();
    await page.locator('#cybersand-ux-tab-files').click(limit());
  };
  const stage = async path => {
    await openFiles();
    const chooser = page.waitForEvent('filechooser', limit());
    await page.locator('[data-file-choose]').click(limit());
    await (await chooser).setFiles(path);
    await page.waitForFunction(() => window.CyberSandUXFiles.snapshot().staged, null, limit());
    await focus();
  };
  const corruptPath = output+'/malformed-authored-start.cybersand';
  await stage(corruptPath);
  const beforeCorrupt = await state();
  await clickControl(/^Import start/);
  await page.locator('[data-file-confirm]').waitFor({state:'visible', ...limit()});
  check('ux-staged-file-requires-explicit-import-confirmation', await page.locator('[data-file-confirm]').isVisible() && sameNative(beforeCorrupt,await state()));
  await page.locator('[data-file-confirm]').click(limit());
  await page.waitForFunction(frame => window.cybersand.process_frames>frame &&
    /Import refused:/.test(window.cybersand.workbench?.message||''), beforeCorrupt.process_frames, limit());
  check('ux-corrupted-staged-file-reaches-original-validator-without-changing-world', sameNative(beforeCorrupt,await state()));
  await openFiles();
  const applicationMessages = page.locator('.cyux-files-application');
  await applicationMessages.waitFor({state:'visible', ...limit()});
  if (!await applicationMessages.evaluate(element => element.open)) {
    await applicationMessages.locator('summary').click(limit());
  }
  const refusedMessage = (await state()).workbench.message.slice(0,1000);
  check('ux-native-validator-refusal-is-readable-without-reclassifying-transport',
    await page.locator('.cyux-files-workbench-message').isVisible() &&
    await page.locator('.cyux-files-workbench-message').textContent() === 'Workbench: '+refusedMessage &&
    (await lab()).files.transfer.phase === 'delivered' &&
    !('validated' in (await lab()).files.transfer) && sameNative(beforeCorrupt,await state()),
    {transport:(await lab()).files.transfer, application_message:refusedMessage});
  await stage(output+'/authored-start.cybersand');
  const beforeValid = await state();
  await clickControl(/^Import start/);
  await page.locator('[data-file-confirm]').click(limit());
  await page.waitForFunction(generation => window.cybersand.workbench?.ready &&
    window.cybersand.native.generation>generation, beforeValid.native.generation, limit(90000));
  check('ux-valid-staged-authored-start-adopted-by-original-importer', !await page.locator('dialog.cyux-files-confirm').count() &&
    !(await lab()).files.staged && !(await state()).native.failed);
  check('ux-staged-transport-and-native-adoption-have-separate-evidence',
    (await lab()).files.transfer.phase === 'delivered' &&
    (await lab()).files.transfer.source === 'staged' &&
    (await state()).native.generation > beforeValid.native.generation,
    {transport:(await lab()).files.transfer, before_generation:beforeValid.native.generation,
      adopted_generation:(await state()).native.generation});

  await stage({name:'wrong-import.png',mimeType:'image/png',buffer:Buffer.from('opaque fixture; no image validation')});
  const beforeAlternative = await state();
  await clickControl(/^Import start/);
  await page.locator('[data-file-other]').waitFor({state:'visible', ...limit()});
  const originalRequest = (await lab()).files.transfer.request_id;
  check('ux-wrong-staged-type-offers-another-file-before-reading',
    await page.locator('[data-file-confirm]').isDisabled() &&
    await page.locator('[data-file-other]').isEnabled() && sameNative(beforeAlternative,await state()));
  const anotherPicker = page.waitForEvent('filechooser',limit());
  await page.locator('[data-file-other]').click(limit());
  await (await anotherPicker).setFiles(output+'/authored-start.cybersand');
  await page.waitForFunction(generation => window.cybersand.workbench?.ready &&
    window.cybersand.native.generation>generation, beforeAlternative.native.generation, limit(90000));
  check('ux-alternative-file-reuses-import-owner-and-original-native-validator',
    (await lab()).files.transfer.request_id === originalRequest &&
    (await lab()).files.transfer.source === 'chooser' &&
    (await lab()).files.transfer.phase === 'delivered' &&
    (await lab()).files.staged && !(await state()).native.failed,
    {transport:(await lab()).files.transfer, before_generation:beforeAlternative.native.generation,
      adopted_generation:(await state()).native.generation});
  await openFiles();
  await page.locator('[data-file-clear]').click(limit());
  await focus();
  const beforeDownload = (await lab()).files.downloads_requested;
  const downloaded = page.waitForEvent('download',limit());
  await clickControl(/^Download start/);
  const file = await downloaded;
  await file.saveAs(output+'/ux-authored-start-original.cybersand');
  await page.waitForFunction(count => window.CyberSandUXFiles.snapshot().downloads_requested>count,beforeDownload,limit());
  check('ux-download-receipt-matches-actual-browser-handoff-without-durability-claim',
    /Download requested/.test(await page.locator('#cybersand-ux-notice').textContent()) &&
    readFileSync(output+'/ux-authored-start-original.cybersand').equals(readFileSync(output+'/authored-start.cybersand')));

  setPhase('browser-ux-share-and-cost');
  await open('share');
  await page.locator('#cybersand-ux-make-link').click(limit());
  const viewLink = new URL(await page.locator('#cybersand-ux-share-link').inputValue());
  check('ux-view-link-excludes-private-probes-and-world-content', [...viewLink.searchParams.keys()].sort().join(',') === 'ux_link,ux_scale,ux_view,web_ux' && !viewLink.hash);
  const viewSettingsDownload=page.waitForEvent('download',limit());
  await page.locator('#cybersand-ux-view-download').click(limit());
  const viewSettingsFile=await viewSettingsDownload,viewSettingsPath=output+'/ux-view-settings-original.cyview.json';
  await viewSettingsFile.saveAs(viewSettingsPath);
  const viewBytes=readFileSync(viewSettingsPath),viewDocument=JSON.parse(viewBytes.toString('utf8'));
  report.browser_ux_scenario.view_settings_download={bytes:viewBytes.length,
    sha256:createHash('sha256').update(viewBytes).digest('hex'),suggested_filename:viewSettingsFile.suggestedFilename()};
  check('ux-actual-view-settings-download-contains-only-small-presentation-document',
    viewDocument.schema==='cybersand-web-view-v1'&&viewDocument.view==='standard'&&viewDocument.scale==='fit'&&
    JSON.stringify(Object.keys(viewDocument).sort())==='["scale","schema","view"]'&&viewBytes.length<256);
  await open();
  await page.locator('#cybersand-ux-scale').selectOption('integer',limit());
  await page.locator('#cybersand-ux-view').selectOption('focus',limit());
  await open('share');
  const beforeViewImport=await state(),beforeViewSettings=(await lab()).display.settings;
  const viewPicker=page.waitForEvent('filechooser',limit());
  await page.locator('#cybersand-ux-view-load').click(limit());
  await (await viewPicker).setFiles(viewSettingsPath);
  await page.waitForFunction(()=>window.CyberSandUX.snapshot().sharing.document_import.status==='ready',null,limit());
  check('ux-view-file-preview-leaves-live-application-and-presentation-unchanged',
    sameNative(beforeViewImport,await state())&&
    JSON.stringify((await lab()).display.settings)===JSON.stringify(beforeViewSettings)&&
    await page.locator('#cybersand-ux-view-preview').isVisible());
  await page.locator('#cybersand-ux-view-apply').click(limit());
  await page.waitForFunction(()=>window.CyberSandUX.snapshot().sharing.document_import.status==='applied',null,limit());
  await waitNewObservation(beforeViewImport.process_frames);
  const afterViewImport=await state(),afterViewSettings=(await lab()).display.settings;
  check('ux-downloaded-view-settings-roundtrip-preserves-native-world-camera-and-touch',
    afterViewSettings.view===viewDocument.view&&afterViewSettings.scale===viewDocument.scale&&
    afterViewSettings.touch===beforeViewSettings.touch&&sameNative(beforeViewImport,afterViewImport)&&
    JSON.stringify(beforeViewImport.camera)===JSON.stringify(afterViewImport.camera)&&
    (await lab()).profile===report.build_info.profile);
  const current = await lab();
  await page.waitForFunction(count => window.CyberSandUX.snapshot().observations>=count+4,current.observations,limit());
  check('ux-idle-observations-do-not-rewrite-semantic-status', (await lab()).semantic_renders===current.semantic_renders);
  await capture('ux-complete');
  await focus();
  await snapshot('ux-application-complete');
}
