import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';

const sourceSha = createHash('sha256').update(readFileSync(new URL(import.meta.url))).digest('hex');
const sameNative = (a,b) => ['generation','tick','simulation_revision','render_revision']
  .every(key => a.native[key] === b.native[key]);

// Runs after the existing ordinary brush/progression/download/corrupt+valid
// chooser roundtrip. Observations never issue a privileged World command.
export async function runBrowserUXScenario({page,report,output,deadline,
  clickControl,setPaused,snapshot,capture,check,setPhase}) {
  const limit = (maximum = 30000) => ({timeout:Math.min(deadline(), maximum)});
  const state = () => page.evaluate(() => window.cybersand);
  const lab = () => page.evaluate(() => window.CyberSandUX.snapshot());
  const pointInWorld = async () => {
    const s = await state(), canvas = await page.locator('canvas').boundingBox(), view = s.world_view_rect;
    return {x:canvas.x+(view[0]+view[2]*.62)*canvas.width/s.viewport[0],
      y:canvas.y+(view[1]+view[3]*.45)*canvas.height/s.viewport[1]};
  };
  const open = async () => {
    if (!await page.locator('#cybersand-ux-panel').isVisible())
      await page.locator('#cybersand-ux-open').click(limit());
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
  check('ux-launch-and-storage-readable', /CyberSand is ready/.test(await page.locator('#cybersand-ux-launch-heading').textContent()) &&
    /Choose a specimen or Shared Workbench/.test(await page.locator('#cybersand-ux-launch-detail').textContent()) &&
    /Storage:/.test(await page.locator('#cybersand-ux-storage').textContent()));
  await page.locator('#cybersand-ux-scale').selectOption('integer', limit());
  await page.setViewportSize({width:1920,height:1080});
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
  const paintPoint = await pointInWorld();
  await gesture(paintPoint, {x:paintPoint.x+32,y:paintPoint.y+12});
  await page.waitForFunction(({generation,revision}) => window.cybersand.native.generation===generation &&
    window.cybersand.native.simulation_revision>revision && window.cybersand.input_focus?.left_pressed===false &&
    window.cybersand.workbench?.ready===true,
    {generation:touchBefore.native.generation,revision:touchBefore.native.simulation_revision}, limit(60000));
  const painted = await snapshot('ux-native-touch-painted');
  check('ux-touch-adapter-paints-real-native-world-and-releases', painted.native.simulation_revision>touchBefore.native.simulation_revision &&
    !painted.native.failed && (await lab()).display.active_gesture === null,
    {input_kind:protocol?'Chromium trusted input protocol':'Firefox synthetic adapter integration', before:touchBefore.native, after:painted.native});
  await open();
  const zoomBefore = await state();
  await page.locator('#cybersand-ux-zoom-in').click(limit());
  await page.waitForFunction(size => JSON.stringify(window.cybersand.camera?.size)!==JSON.stringify(size), zoomBefore.camera.size, limit());
  const zoomed = await snapshot('ux-native-touch-zoom');
  check('ux-touch-zoom-controls-move-real-application-camera-without-paint', sameNative(zoomBefore,zoomed) &&
    zoomed.camera.size[0]<zoomBefore.camera.size[0], {before:zoomBefore.camera,after:zoomed.camera});
  await page.locator('#cybersand-ux-touch').selectOption('pan', limit());
  await focus();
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
  const stage = async path => {
    await open();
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
  await stage(output+'/authored-start.cybersand');
  const beforeValid = await state();
  await clickControl(/^Import start/);
  await page.locator('[data-file-confirm]').click(limit());
  await page.waitForFunction(generation => window.cybersand.workbench?.ready &&
    window.cybersand.native.generation>generation, beforeValid.native.generation, limit(90000));
  check('ux-valid-staged-authored-start-adopted-by-original-importer', !await page.locator('dialog.cyux-files-confirm').count() &&
    !(await lab()).files.staged && !(await state()).native.failed);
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
  await open();
  await page.locator('#cybersand-ux-make-link').click(limit());
  const viewLink = new URL(await page.locator('#cybersand-ux-share-link').inputValue());
  check('ux-view-link-excludes-private-probes-and-world-content', [...viewLink.searchParams.keys()].sort().join(',') === 'ux_link,ux_scale,ux_view,web_ux' && !viewLink.hash);
  const current = await lab();
  await page.waitForFunction(count => window.CyberSandUX.snapshot().observations>=count+4,current.observations,limit());
  check('ux-idle-observations-do-not-rewrite-semantic-status', (await lab()).semantic_renders===current.semantic_renders);
  await capture('ux-complete');
  await focus();
  await snapshot('ux-application-complete');
}
