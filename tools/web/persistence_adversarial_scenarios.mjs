import {performance} from 'node:perf_hooks';
import {monitorContenderLaunch} from './contender_launch_diagnostics.mjs';
import {ordinaryBrowserEntryReady} from './browser_entry_readiness.mjs';

// Exercise real product entry, refusal, save and retry actions in two independent
// WASM VMs that share one browser origin. Observation never writes application
// state, IndexedDB records, Web Locks or Godot callbacks.
export async function runPersistenceAdversarialScenarios({
  page, context, url, report, output, deadline, clickControl, setPaused,
  waitState, snapshot, capture, check, selectLauncherPresentation, setPhase, runtimeRefusalPolicy = false, orderlyRetirementDiagnostic = false,
}) {
  const begun = performance.now();
  const bound = (maximum = 120000) => Math.min(deadline(), maximum);
  const terminal = async target => target.waitForFunction(() => {
    const state = window.cybersand?.persistent_areas;
    return state && (!state.busy || state.quarantined);
  }, null, {timeout: bound(), polling: 250});
  const launcher = async target => target.waitForFunction(ordinaryBrowserEntryReady,
    'feature_launcher.tscn', {timeout: bound(), polling: 250});
  const advance = async (target, label) => {
    await target.bringToFront();
    const before = await snapshot(label + '-before', target);
    await setPaused(false, target);
    await target.waitForFunction(tick => window.cybersand?.native?.tick > tick + 8,
      before.native.tick, {timeout: bound(), polling: 250});
    await setPaused(true, target);
    const after = await snapshot(label + '-after', target);
    check(label + '-native-progress', after.native.tick > before.native.tick + 8 &&
      !after.native.failed, {before_tick: before.native.tick, after_tick: after.native.tick});
    return after;
  };
  const save = async (target, label) => {
    await target.bringToFront();
    const before = await snapshot(label + '-before', target);
    await clickControl(/^Save all areas$/, target);
    await target.waitForFunction(generation => {
      const state = window.cybersand?.persistent_areas;
      return state?.ready && !state.busy && state.durable_generation > generation;
    }, before.persistent_areas.durable_generation, {timeout: bound(), polling: 250});
    const after = await snapshot(label + '-acknowledged', target);
    check(label + '-durable-generation', !after.persistent_areas.quarantined &&
      after.persistent_areas.durable_generation > before.persistent_areas.durable_generation,
    {before_generation: before.persistent_areas.durable_generation,
      after_generation: after.persistent_areas.durable_generation});
    return after;
  };
  const retained = state => Object.fromEntries(['a', 'b', 'c'].map(id => {
    const record = state.persistent_manifest?.areas?.[id] || {};
    return [id, {native_sha256: record.native_sha256,
      physical_hash: record.physical_hash, completed_tick: record.completed_tick}];
  }));

  setPhase('persistent-exclusive-owner');
  await clickControl(/^Persistent areas/, page);
  await terminal(page);
  const opened = await snapshot('exclusive-owner-opened', page);
  check('exclusive-owner-opens-native-profile', opened.persistent_areas.ready &&
    !opened.persistent_areas.quarantined, {status: opened.persistent_areas});
  await setPaused(true, page);
  await advance(page, 'exclusive-owner-initial');
  const saved = await save(page, 'exclusive-owner-initial-save');
  const originalRecords = retained(saved);
  await capture('02-exclusive-owner-saved', page);

  const contender = await context.newPage();
  const launchMonitor = monitorContenderLaunch(contender, report);
  const contenderConsole = [], contenderErrors = [];
  contender.on('console', message => {
    const item = {type: message.type(), text: message.text(),
      phase: 'persistent-contender', page: 'contender', elapsed_ms: performance.now() - begun};
    contenderConsole.push(item);
    report.console.push(item);
  });
  contender.on('pageerror', error => {
    const item = {text: error.stack || String(error), page: 'contender',
      elapsed_ms: performance.now() - begun};
    contenderErrors.push(item);
    report.page_errors.push(item);
  });
  contender.on('requestfailed', request => report.request_failures.push({
    url: request.url(), failure: request.failure(), page: 'contender'}));
  const contenderUrl = new URL(page.url() || url);
  for (const key of ['web_native_test', 'web_residency_test', 'web_memory_test'])
    contenderUrl.searchParams.delete(key);
  setPhase('persistent-contending-tab');
  try {
    launchMonitor.mark('navigation-attempt');
    await contender.goto(contenderUrl.toString(), {waitUntil: 'load', timeout: bound()});
    launchMonitor.mark('navigation-returned');
    if(runtimeRefusalPolicy) {
      await contender.waitForFunction(()=>window.CyberSandStartup?.snapshot().terminal===true,
        null,{timeout:bound(210000),polling:250});
    } else await launcher(contender);
  } catch (error) {
    await launchMonitor.finish('launcher-failed');
    throw error;
  }
  await launchMonitor.finish(runtimeRefusalPolicy?'runtime-policy-terminal':'launcher-ready');
  if(runtimeRefusalPolicy) {
    const evidence = report.contender_launch_diagnostics;
    const refused = evidence.snapshot?.startup;
    check('firefox-threaded-policy-refuses-before-engine',
      report.browser==='firefox' && report.build_info.profile==='threaded' &&
      refused?.phase==='busy' && refused.terminal===true &&
      refused.capabilities.firefox_threaded_origin_admission===true &&
      !refused.engine_invoked && !refused.admitted && !evidence.snapshot.scene &&
      evidence.snapshot.worker_attempts===0 &&
      !evidence.events.some(event=>event.event==='playwright-worker'||(event.event==='request'&&/\.wasm$/.test(event.path))),
      {startup:refused,diagnostics:evidence});
    check('runtime-refusal-panel-visible',await contender.locator('#cybersand-startup').isVisible());
    await capture('03-contender-runtime-refusal',contender);
    // The pinned shell emits a generic console Error for a rejected startGame.
    // Permit that exact message only during this independently witnessed busy
    // state; retain it, and fail every unrelated console or page exception.
    const known=contenderConsole.filter(item=>item.type==='error'&&item.text==='Error');
    check('runtime-refusal-console-bounded',known.length<=1,{messages:contenderConsole});
    for(const item of known)item.expected_refusal=true;
  } else {
  await selectLauncherPresentation('contender-fresh-vm-launcher',contender);
  await clickControl(/^Persistent areas/, contender);
  await terminal(contender);
  const refused = await snapshot('contender-open-refused', contender);
  const refusal = refused.persistent_areas;
  check('second-tab-profile-open-fails-closed', !refusal.ready && !refusal.busy &&
    /open in another browser tab/i.test(refusal.message) &&
    !Object.values(refusal.areas || {}).some(area => area.active),
  {status: refusal});
  check('second-tab-does-not-adopt-or-regenerate-persistent-areas',
    Object.keys(refused.persistent_manifest?.areas || {}).length === 0 &&
    refusal.durable_generation === 0, {manifest: refused.persistent_manifest || {},
      durable_generation: refusal.durable_generation});
  await capture('03-contender-informative-refusal', contender);
  }

  await page.bringToFront();
  await page.waitForFunction(frame => window.cybersand.process_frames > frame,
    saved.process_frames, {timeout: bound(30000)});
  const unaffected = await snapshot('exclusive-owner-after-contention', page);
  check('contending-tab-cannot-change-live-owner', unaffected.persistent_areas.ready &&
    unaffected.native.paused && !unaffected.native.failed &&
    unaffected.persistent_areas.session_id === saved.persistent_areas.session_id &&
    unaffected.native.generation === saved.native.generation &&
    unaffected.native.tick === saved.native.tick &&
    unaffected.native.simulation_revision === saved.native.simulation_revision &&
    unaffected.persistent_areas.durable_generation === saved.persistent_areas.durable_generation,
  {before_native: saved.native, after_native: unaffected.native,
    before_generation: saved.persistent_areas.durable_generation,
    after_generation: unaffected.persistent_areas.durable_generation});
  check('contending-tab-cannot-change-durable-area-records',
    JSON.stringify(originalRecords) === JSON.stringify(retained(unaffected)),
  {before: originalRecords, after: retained(unaffected)});

  await advance(page, 'exclusive-owner-during-contention');
  const finalSaved = await save(page, 'exclusive-owner-second-save');
  const finalRecords = retained(finalSaved);
  setPhase('persistent-owner-release');
  await clickControl(/^Save & Menu$/, page);
  await launcher(page);
  await snapshot('exclusive-owner-released-through-menu', page);

  setPhase('persistent-contender-retry');
  if(runtimeRefusalPolicy) {
    check('runtime-owner-lease-remains-until-document-retirement',
      await page.evaluate(()=>window.CyberSandStartup?.snapshot().admitted===true));
    const stillBusy=await contender.evaluate(()=>window.CyberSandStartup?.snapshot());
    check('refusal-remains-terminal-until-explicit-retry',stillBusy?.phase==='busy'&&stillBusy.terminal);
    if(orderlyRetirementDiagnostic) {
      // Diagnostic ONLY, not a shipped user action or original transfer pass.
      // The native owner has acknowledged Save All and returned to the launcher.
      // Use the pinned Engine's public quit request, and require its actual
      // exit cleanup callback (rtenv becomes null), not a sleep or manual worker kill.
      setPhase('diagnostic-orderly-engine-retirement');
      const receipt=await page.evaluate(()=>{
        if(typeof engine==='undefined'||typeof engine.requestQuit!=='function'||!engine.rtenv)
          return {available:false};
        const before={available:true,had_runtime:!!engine.rtenv,
          phase:window.CyberSandStartup?.snapshot().phase};
        engine.requestQuit();
        return before;
      });
      check('diagnostic-engine-quit-requested',receipt.available&&receipt.had_runtime&&receipt.phase==='ready',{receipt});
      await page.waitForFunction(()=>typeof engine!=='undefined'&&engine.rtenv===null,null,{timeout:bound(60000),polling:250});
      check('diagnostic-engine-exit-cleanup-observed',true);
      check('diagnostic-document-still-holds-runtime-lease',
        await page.evaluate(()=>window.CyberSandStartup?.snapshot().admitted===true));
    }
    await page.close();
    await contender.bringToFront();
    setPhase('persistent-runtime-explicit-reload');
    await Promise.all([contender.waitForNavigation({waitUntil:'domcontentloaded',timeout:bound(90000)}),
      contender.getByRole('button',{name:'Reload this evaluator'}).click({timeout:bound(10000)})]);
    await contender.waitForFunction(()=>{
      const startup=window.CyberSandStartup?.snapshot();
      return startup?.terminal===true;
    },null,{timeout:bound(210000),polling:250});
    const startup=await contender.evaluate(()=>window.CyberSandStartup?.snapshot());
    check('runtime-retry-ready-after-owner-document-closed',
      startup?.phase==='ready'&&startup.admitted&&startup.engine_invoked&&startup.engine_start_promise_resolved,
      {startup});
    await launcher(contender);
    await selectLauncherPresentation('runtime-policy-transferred-launcher',contender);
    await clickControl(/^Persistent areas/,contender);
    await terminal(contender);
  } else {
  await contender.bringToFront();
  const beforeRetry = await contender.evaluate(() => window.cybersand.process_frames);
  await clickControl(/^Retry safely$/, contender);
  await contender.waitForFunction(frame => {
    const state = window.cybersand;
    return state?.process_frames > frame && state.persistent_areas?.ready &&
      !state.persistent_areas.busy;
  }, beforeRetry, {timeout: bound(), polling: 250});
  }
  await setPaused(true, contender);
  const adopted = await snapshot('contender-retry-restored-native-profile', contender);
  check('released-profile-opens-in-original-contending-tab', !adopted.persistent_areas.quarantined &&
    adopted.persistent_areas.ready && !adopted.persistent_areas.busy &&
    adopted.persistent_areas.session_id === finalSaved.persistent_areas.session_id &&
    adopted.persistent_areas.durable_generation >= finalSaved.persistent_areas.durable_generation,
  {session_id: adopted.persistent_areas.session_id,
    durable_generation: adopted.persistent_areas.durable_generation});
  const adoptedRecords = retained(adopted);
  for (const area of ['a', 'b', 'c']) {
    const before = finalRecords[area], after = adoptedRecords[area];
    check('lease-transfer-preserves-exact-native-checkpoint-' + area,
      /^[a-f0-9]{64}$/.test(before.native_sha256 || '') &&
      before.native_sha256 === after.native_sha256 &&
      before.physical_hash === after.physical_hash &&
      before.completed_tick === after.completed_tick, {before, after});
  }
  await capture('04-contender-restored-exact-world', contender);
  await advance(contender, 'new-exclusive-owner');
  await save(contender, 'new-exclusive-owner-save');
  await clickControl(/^Save & Menu$/, contender);
  await launcher(contender);
  await snapshot('new-exclusive-owner-released', contender);
  // Godot sends push_warning through stderr, represented as console.error by
  // the Web template. Admit only the deliberately exercised lock refusal and
  // its immediately paired engine stack line; retain both original messages.
  if(!runtimeRefusalPolicy) {
  const warning = 'WARNING: PERSISTENT_AREAS_REFUSED: This persistent profile is open in another browser tab.';
  const warningIndices = contenderConsole.flatMap((item, index) => item.text === warning ? [index] : []);
  const warningIndex = warningIndices.length === 1 ? warningIndices[0] : -1;
  const warningStack = contenderConsole[warningIndex + 1];
  check('contender-reports-only-the-expected-refusal-warning', warningIndex >= 0 &&
    /^\s+at: push_warning \(core\/variant\/variant_utility\.cpp:\d+\)$/.test(warningStack?.text || ''),
  {matching_warning_count: warningIndices.length});
  report.expected_refusal_messages = [contenderConsole[warningIndex], warningStack];
  for (const item of report.expected_refusal_messages) item.expected_refusal = true;
  } else report.expected_refusal_messages=contenderConsole.filter(item=>item.expected_refusal===true);
  const errors = contenderConsole.filter(item => item.type === 'error' &&
    !item.expected_refusal && !/favicon\.ico.*404/.test(item.text));
  check('contender-has-no-runtime-exceptions', contenderErrors.length === 0,
    {errors: contenderErrors});
  check('contender-has-no-engine-errors', errors.length === 0, {errors});
  report.persistence_adversarial = {
    schema: orderlyRetirementDiagnostic?'cybersand-firefox-orderly-retirement-diagnostic-v1':runtimeRefusalPolicy?'cybersand-firefox-runtime-refusal-transfer-v1':'cybersand-browser-exclusive-profile-v1',
    orderly_retirement_diagnostic: orderlyRetirementDiagnostic,
    original_two_vm_predicate_qualified: !runtimeRefusalPolicy,
    elapsed_ms: performance.now() - begun,
    scope: orderlyRetirementDiagnostic
      ?'Diagnostic only: acknowledged native save and launcher, direct public Engine.requestQuit, observed engine cleanup, owner document close, explicit retry and exact native checkpoint transfer; not a shipped user action or original immediate transfer pass.'
      :runtimeRefusalPolicy
      ?'One admitted Firefox Threaded runtime; explicit pre-engine refusal, unaffected native owner, acknowledged save, document retirement, explicit reload and exact checkpoint transfer. Not simultaneous two-VM execution.'
      :'Two ordinary application VMs sharing the same browser origin; real UI refusal, continued native progression, acknowledged save, lease release, safe retry and exact native checkpoint transfer.',
    initial_owner: {session_id: saved.persistent_areas.session_id,
      generation: saved.persistent_areas.durable_generation, records: originalRecords},
    transferred_records: finalRecords,
    restored_records: adoptedRecords,
  };
  return runtimeRefusalPolicy?contender:page;
}
