import {pacingControl,waitForPacingControl} from './workbench_navigation.mjs';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';

const scenarioSha256 = createHash('sha256').update(readFileSync(new URL(import.meta.url))).digest('hex');

/** Real application shell route. UI actions are ordinary DOM pointer/keyboard
 * actions; page evaluation observes state only. The caller retains crash/error,
 * source/package and warm-reload gates from the integrated browser harness.
 */
export async function runBrowserShellScenario({page, report, output, deadline,
  clickControl, setPaused, snapshot, capture, check, setPhase}) {
  const limit = maximum => ({timeout: Math.min(deadline(), maximum)});
  setPhase?.('browser-shell');
  report.browser_shell_scenario = {schema: 'cybersand-browser-shell-ui-v1', sha256: scenarioSha256,
    input_scope: 'Ordinary browser controls, embedded pacing popup, fullscreen gesture, viewport resize, download and keyboard focus. No privileged World mutations.'};
  await page.waitForFunction(() => window.CyberSandBrowser?.schema === 'cybersand-web-browser-tools-v1', null, limit(30000));
  await setPaused(true);
  const disclosureSequence=await page.evaluate(()=>window.cybersand.observation_clock.sequence);
  // The current Workbench groups this control under Tools & settings / Details.
  // Keep ordinary popup/focus predicates intact after revealing its actual page.
  const pacingShown = state => !!pacingControl(state);
  const advanceControl = async pattern => {
    const frame = await page.evaluate(() => window.cybersand.process_frames);
    await clickControl(pattern);
    await page.waitForFunction(previous => window.cybersand.process_frames > previous,
      frame, limit(30000));
  };
  let openedPacingDetails = false, navigatedPacingTab = false;
  if (!pacingShown(await page.evaluate(() => window.cybersand))) {
    await advanceControl(/^Tools & settings$/); navigatedPacingTab = true;
    if (!pacingShown(await page.evaluate(() => window.cybersand))) {
      await advanceControl(/^Details$/); openedPacingDetails = true;
    }
  }
  await waitForPacingControl({page,deadline,afterSequence:disclosureSequence});
  const before = await snapshot('browser-shell-before');
  const originalViewport = page.viewportSize();
  const initialGeometry = await page.locator('canvas').boundingBox();
  const initialSize = await page.locator('canvas').evaluate(canvas => [canvas.width, canvas.height]);
  const originalFilter = await page.locator('#cybersand-browser-filter').inputValue();
  const summary = page.locator('#cybersand-browser-tools > summary');
  const pacingOptions = ['Responsive · 2 catch-up steps', 'Input priority · 1 step', 'Maximum ticks · 8 steps'];
  const pacingPattern = /^(?:Responsive · 2 catch-up steps|Input priority · 1 step|Maximum ticks · 8 steps)$/;
  const pacing = before.controls?.find(item => !item.disabled &&
    JSON.stringify(item.options) === JSON.stringify(pacingOptions));
  const initialEmbedded = before.input_focus?.embedded_window_count;
  check('browser-shell-observes-pacing-control-and-popup-owner',
    !!pacing?.options?.length && pacingPattern.test(pacing.text) &&
    before.max_physics_steps_per_frame === [2, 1, 8][pacing.selected] &&
    Number.isInteger(initialEmbedded) && initialEmbedded >= 0,
    {pacing, input_focus: before.input_focus});

  // Pinned Godot keyboard listeners belong to the canvas. Releasing W while
  // focus is on the DOM summary must not leave a held gameplay key behind.
  await page.locator('canvas').focus();
  await page.keyboard.down('w');
  await page.waitForFunction(() => window.cybersand.input_focus?.physical_wasd_pressed === true,
    null, limit(30000));
  setPhase?.('browser-shell-popup-focus');
  const beforePopupFrame = await page.evaluate(() => window.cybersand.process_frames);
  await clickControl(pacingPattern);
  await page.waitForFunction(({frame, count}) => window.cybersand.process_frames > frame &&
    window.cybersand.input_focus?.embedded_window_count > count &&
    window.cybersand.input_focus?.physical_wasd_pressed === true &&
    window.cybersand.input_focus?.browser_canvas_focused === true &&
    document.activeElement === document.querySelector('canvas'),
    {frame: beforePopupFrame, count: initialEmbedded}, limit(30000));
  const popup = await snapshot('browser-shell-popup-with-held-key');
  check('browser-shell-embedded-popup-keeps-canvas-and-held-key',
    popup.input_focus.embedded_window_count > initialEmbedded &&
    popup.input_focus.browser_canvas_focused === true &&
    popup.input_focus.physical_wasd_pressed === true, {input_focus: popup.input_focus});
  await capture('browser-shell-popup-with-held-key');
  const heldFrame = popup.process_frames;
  await summary.click(limit(30000));
  await page.keyboard.up('w');
  await page.waitForFunction(frame => window.cybersand.process_frames > frame &&
    window.cybersand.input_focus?.physical_wasd_pressed === false, heldFrame, limit(30000));
  check('browser-shell-canvas-blur-releases-held-key', await page.evaluate(() =>
    window.cybersand.input_focus?.left_pressed === false &&
    window.cybersand.input_focus?.right_pressed === false));
  check('browser-shell-ordinary-open', await page.locator('#cybersand-browser-panel').isVisible());
  setPhase?.('browser-shell');
  const identity = await page.evaluate(() => window.CyberSandBrowser.snapshot().identity);
  check('browser-shell-exact-application-native-identity',
    identity.source_commit === report.build_info.source_commit &&
    identity.application_inputs_sha256 === report.build_info.application_inputs_sha256 &&
    identity.native_sha256 === report.build_info.water_runtime.sha256 &&
    identity.profile === report.build_info.profile &&
    identity.source_dirty === report.build_info.has_local_changes, {identity});

  await page.locator('#cybersand-browser-filter').selectOption('smooth', limit(30000));
  check('browser-shell-filtered-presentation', await page.locator('canvas').evaluate(canvas => getComputedStyle(canvas).imageRendering) === 'auto');
  await page.locator('#cybersand-browser-filter').selectOption('crisp', limit(30000));
  check('browser-shell-crisp-presentation', await page.locator('canvas').evaluate(canvas => getComputedStyle(canvas).imageRendering) === 'pixelated');
  await page.waitForFunction(frame => window.cybersand.process_frames > frame, before.process_frames, limit(30000));
  const afterFilter = await snapshot('browser-shell-filtered');
  const afterGeometry = await page.locator('canvas').boundingBox();
  const afterSize = await page.locator('canvas').evaluate(canvas => [canvas.width, canvas.height]);
  check('browser-shell-interpolation-preserves-viewport-and-native-state',
    JSON.stringify(initialSize) === JSON.stringify(afterSize) &&
    ['x', 'y', 'width', 'height'].every(key => Math.abs(initialGeometry[key] - afterGeometry[key]) < 1) &&
    ['generation', 'tick', 'simulation_revision'].every(key => before.native[key] === afterFilter.native[key]),
    {before_native: before.native, after_native: afterFilter.native,
      initial_geometry: initialGeometry, after_geometry: afterGeometry});

  const fullscreen = page.locator('#cybersand-browser-fullscreen');
  if (await fullscreen.isEnabled()) {
    await fullscreen.click(limit(30000));
    await page.waitForFunction(() => !!document.fullscreenElement, null, limit(10000));
    check('browser-shell-fullscreen-user-gesture', true);
    await fullscreen.click(limit(30000));
    await page.waitForFunction(() => !document.fullscreenElement, null, limit(10000));
    check('browser-shell-fullscreen-exit', true);
  } else {
    const supported = await page.evaluate(() => !!document.documentElement.requestFullscreen && document.fullscreenEnabled !== false);
    check('browser-shell-fullscreen-honest-unavailable', !supported);
  }
  if (originalViewport) {
    await page.setViewportSize({width: 1280, height: 800});
    await page.waitForFunction(() => {
      const rect = document.querySelector('canvas').getBoundingClientRect();
      return Math.abs(rect.width - innerWidth) < 2 && Math.abs(rect.height - innerHeight) < 2;
    }, null, limit(30000));
    const panel = await page.locator('#cybersand-browser-panel').boundingBox();
    check('browser-shell-resize-controls-remain-reachable', panel.x >= 0 && panel.y >= 0 &&
      panel.x + panel.width <= 1280 && panel.y + panel.height <= 800, {panel});
    await capture('browser-shell-resized');
    await page.setViewportSize(originalViewport);
  }

  const [download] = await Promise.all([
    page.waitForEvent('download', limit(30000)),
    page.locator('#cybersand-browser-download').click(limit(30000)),
  ]);
  const filename = 'browser-details-original.json';
  await download.saveAs(output + '/' + filename);
  const bytes = readFileSync(output + '/' + filename);
  const details = JSON.parse(bytes.toString('utf8'));
  report.browser_details_download = {file: filename, suggested_name: download.suggestedFilename(),
    bytes: bytes.length, sha256: createHash('sha256').update(bytes).digest('hex'), report: details};
  check('browser-shell-original-details-download', details.schema === 'cybersand-web-browser-details-v1' &&
    details.identity.native_sha256 === report.build_info.water_runtime.sha256 &&
    details.identity.source_commit === report.build_info.source_commit &&
    details.browser.pixel_filter === 'crisp' && !Object.hasOwn(details, 'persistent_areas'),
    report.browser_details_download);
  await page.locator('#cybersand-browser-filter').selectOption(originalFilter, limit(30000));
  const returnFrame = await page.evaluate(() => window.cybersand.process_frames);
  await page.locator('#cybersand-browser-resume').click(limit(30000));
  await page.waitForFunction(frame => window.cybersand.process_frames > frame &&
    window.cybersand.input_focus?.browser_canvas_focused === true, returnFrame, limit(30000));
  check('browser-shell-return-focus-keeps-paused-state',
    await page.evaluate(() => document.activeElement === document.querySelector('canvas') &&
      !document.getElementById('cybersand-browser-tools').open && window.cybersand.main_paused === true));
  // Browser blur need not dismiss a Godot popup. Restore ordinary root input
  // through its existing Escape path after a fresh canvas-focus observation.
  if (await page.evaluate(count => window.cybersand.input_focus.embedded_window_count > count, initialEmbedded)) {
    await page.keyboard.press('Escape');
    await page.waitForFunction(count => window.cybersand.input_focus.embedded_window_count === count,
      initialEmbedded, limit(30000));
  }
  check('browser-shell-popup-dismissal-keeps-pacing-selection',
    await page.evaluate(({path, selected, count}) =>
      window.cybersand.input_focus.embedded_window_count === count &&
      window.cybersand.controls.some(item => item.path === path && item.selected === selected),
      {path: pacing.path, selected: pacing.selected, count: initialEmbedded}));
  await page.keyboard.down('w');
  await page.waitForFunction(() => window.cybersand.input_focus?.physical_wasd_pressed === true,
    null, limit(30000));
  await page.keyboard.up('w');
  await page.waitForFunction(() => window.cybersand.input_focus?.physical_wasd_pressed === false,
    null, limit(30000));
  check('browser-shell-canvas-keyboard-rearms-after-focus-return', true);
  // Cellular evaluators must refuse the public F9 route before opening a
  // Rapier-only boating lab, while retaining ordinary native Water controls.
  const capabilityBefore = await snapshot('browser-shell-capabilities-before');
  if (capabilityBefore.capabilities?.rapier_available === false) {
    setPhase?.('browser-shell-cellular-capabilities');
    await page.keyboard.press('F9');
    await page.waitForFunction(frame => window.cybersand.process_frames > frame &&
      /Refused · The boating laboratory requires a source-built Rapier browser runtime/.test(
        window.cybersand.workbench?.message || ''), capabilityBefore.process_frames, limit(30000));
    const refused = await snapshot('browser-shell-f9-refused');
    const sameOwner = state => state.main_paused && state.native.paused && !state.native.failed &&
      ['generation', 'tick', 'simulation_revision'].every(key =>
        state.native[key] === capabilityBefore.native[key]) &&
      JSON.stringify(state.extent) === JSON.stringify(capabilityBefore.extent);
    check('browser-shell-f9-refusal-preserves-cellular-owner',
      sameOwner(refused) && /Water Lab/.test(refused.workbench.message),
      {before: capabilityBefore.native, after: refused.native, message: refused.workbench.message});
    await clickControl(/^Water Lab…$/);
    await page.waitForFunction(() => window.cybersand.controls?.some(item =>
      item.text === 'Close Water Lab' && !item.disabled), null, limit(30000));
    const water = await snapshot('browser-shell-water-lab-available');
    check('browser-shell-water-lab-remains-accessible-without-rapier', sameOwner(water),
      {native: water.native, extent: water.extent});
    await capture('browser-shell-cellular-water-lab');
    await clickControl(/^Close Water Lab$/);
    await page.waitForFunction(() => !window.cybersand.controls?.some(item =>
      item.text === 'Close Water Lab' && !item.disabled), null, limit(30000));
    const closed = await snapshot('browser-shell-water-lab-closed');
    check('browser-shell-water-lab-close-retains-cellular-owner', sameOwner(closed),
      {native: closed.native, extent: closed.extent});
    report.browser_shell_scenario.cellular_capabilities = {
      rapier_available: false, f9_refused: true, water_lab_opened_and_closed: true,
      owner_generation: closed.native.generation, owner_tick: closed.native.tick};
  } else {
    report.browser_shell_scenario.cellular_capabilities = {
      rapier_available: capabilityBefore.capabilities?.rapier_available ?? null,
      scope: 'Cellular-only refusal predicate not applicable; no claim about Rapier gameplay.'};
  }
  if (openedPacingDetails) await advanceControl(/^Details$/);
  if (navigatedPacingTab) await advanceControl(/^Paint & save$/);
  report.browser_shell_scenario.pacing_navigation = {
    tools_tab_opened: navigatedPacingTab, details_opened: openedPacingDetails,
    baseline_paint_page_restored: navigatedPacingTab};
  await snapshot('browser-shell-complete');
}
