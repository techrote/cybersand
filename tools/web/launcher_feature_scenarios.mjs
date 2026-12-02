import {readFileSync} from 'node:fs';
import {performance} from 'node:perf_hooks';
import {PNG} from 'pngjs';

// All actions below enter through the visible launcher and ordinary pointer/
// keyboard controls. Standalone telemetry reads existing copied snapshots;
// it never steps a World, constructs a scene or issues an actor command lease.
export async function runLauncherFeatureScenarios({
  page, report, output, deadline, clickControl, waitState, snapshot, capture, check, setPhase,
}) {
  report.launcher_features = [];
  const limit = (maximum = 120000) => ({timeout: Math.min(deadline(), maximum), polling: 250});
  const exact = text => new RegExp('^' + text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '$');
  const wait = (predicate, argument = null, maximum = 120000) =>
    page.waitForFunction(predicate, argument, limit(maximum));
  const launcher = async () => wait(() =>
    window.cybersand?.scene?.endsWith('feature_launcher.tscn') && window.cybersand.process_frames > 4);
  const launch = async (name, pattern, scene) => {
    setPhase('launcher-' + name);
    await launcher();
    await clickControl(pattern);
    await wait(path => window.cybersand?.scene?.endsWith(path), scene);
  };
  const returnMenu = async name => {
    await page.keyboard.press('F2');
    await launcher();
    const returned = await snapshot(name + '-returned-launcher');
    check(name + '-ordinary-F2-retires-scene', !returned.native && !returned.launcher_feature,
      {scene: returned.scene, owner_status: returned.owner_status});
  };
  const selectOption = async (matches, target) => {
    const state = await page.evaluate(() => window.cybersand);
    const control = state.controls.find(item => item.options && matches(item));
    if (!control) throw new Error('Launcher feature option control not found');
    const index = typeof target === 'number' ? target : control.options.findIndex(target);
    if (index < 0) throw new Error('Launcher feature option value not found');
    await clickControl(exact(control.text));
    await wait(frame => window.cybersand.process_frames > frame, state.process_frames, 30000);
    // A pointer-opened Godot PopupMenu starts with no keyboard focus. Home and
    // PageUp are not supported here; enter the requested item from that state.
    for (let item = 0; item <= index; item++) await page.keyboard.press('ArrowDown');
    await page.keyboard.press('Enter');
    await wait(({path, index, frame}) => window.cybersand.process_frames > frame &&
      window.cybersand.controls.some(item => item.path === path && item.selected === index),
    {path: control.path, index, frame: state.process_frames}, 30000);
  };
  const witness = async (label, state) => {
    const shot = await capture(label);
    const rect = state.launcher_feature?.render_rect || state.world_view_rect;
    const canvas = await page.locator('canvas').boundingBox();
    if (!rect || !canvas) throw new Error('Missing ordinary scene render rectangle');
    const viewport = state.viewport;
    const png = PNG.sync.read(readFileSync(output + '/' + shot.file));
    const left = Math.max(0, Math.ceil(canvas.x + rect[0] * canvas.width / viewport[0]));
    const top = Math.max(0, Math.ceil(canvas.y + rect[1] * canvas.height / viewport[1]));
    const right = Math.min(png.width, Math.floor(canvas.x + (rect[0] + rect[2]) * canvas.width / viewport[0]));
    const bottom = Math.min(png.height, Math.floor(canvas.y + (rect[1] + rect[3]) * canvas.height / viewport[1]));
    const colors = new Set(); let pixels = 0;
    for (let y = top; y < bottom; y += 3) for (let x = left; x < right; x += 3) {
      const at = (y * png.width + x) * 4;
      colors.add(((png.data[at] >> 3) << 10) | ((png.data[at + 1] >> 3) << 5) | (png.data[at + 2] >> 3));
      pixels++;
    }
    check(label + '-ordinary-world-region-rendered', pixels >= 1024 && colors.size >= 3,
      {render_rect_pixels: [left, top, right - left, bottom - top], sampled_pixels: pixels,
        quantized_colors: colors.size, screenshot: shot.file,
        scope: 'Actual scene canvas region; material and physics progression are checked independently.'});
  };
  const withKeyUntil = async (key, predicate, argument, maximum = 90000) => {
    await page.keyboard.down(key);
    try { await wait(predicate, argument, maximum); }
    finally { await page.keyboard.up(key); }
  };
  const pauseMain = async wanted => {
    const state = await page.evaluate(() => window.cybersand);
    if (state.main_paused !== wanted) await page.keyboard.press('p');
    await wait(({frame, wanted}) => window.cybersand.process_frames > frame &&
      window.cybersand.main_paused === wanted && window.cybersand.native?.paused === wanted,
    {frame: state.process_frames, wanted}, 60000);
  };
  const awaitPhysicalAdmission = async label => {
    const requested = await snapshot(label + '-physical-admission-requested');
    // Native reset acknowledgement precedes the budgeted initial collider
    // install. Ordinary Play may run during that fence, but a native tick is
    // not proof that a newly created Rapier owner has completed any step.
    await wait(() => {
      const state = window.cybersand, actor = state?.actors;
      return !state.main_paused && !state.native?.paused && !state.native?.failed &&
        actor?.terrain_ready === true && actor.actor_reset_receipt === 0 &&
        actor.pending_hard_surface_chunks === 0 && actor.suspended === false &&
        actor.physical_tick >= 2 && actor.accepted_commands >= 2;
    });
    const admitted = await snapshot(label + '-physical-admission-completed');
    check(label + '-physical-owner-admitted-before-input',
      admitted.actors.physical_tick >= 2 && admitted.actors.accepted_commands >= 2,
      {requested: {native: requested.native, actors: requested.actors},
        admitted: {native: admitted.native, actors: admitted.actors},
        early_rejected_commands: admitted.actors.rejected_commands,
        early_last_error: admitted.actors.last_error,
        scope: 'Absolute early counters/reason are retained. No counter is reset; the following input window requires no additional rejection after actual terrain and physical admission.'});
    return admitted;
  };
  const bodyDisplacement = (before, after) => {
    let maximum = 0, matched = 0;
    for (let start = 0; start + 10 < before.length; start += 11) {
      for (let finish = 0; finish + 10 < after.length; finish += 11) {
        if (after[finish] !== before[start]) continue;
        maximum = Math.max(maximum, Math.hypot(after[finish + 1] - before[start + 1],
          after[finish + 2] - before[start + 2]));
        matched++; break;
      }
    }
    return {maximum, matched};
  };
  const run = async (id, action) => {
    const begun = performance.now();
    try {
      const detail = await action();
      await returnMenu(id);
      report.launcher_features.push({id, status: 'passed', elapsed_ms: performance.now() - begun, ...detail});
    } catch (error) {
      report.launcher_features.push({id, status: 'failed', elapsed_ms: performance.now() - begun,
        error: error.stack || String(error)});
      try { await snapshot(id + '-failure'); await capture(id + '-failure'); await returnMenu(id); }
      catch (recoveryError) { throw new Error(id + ' could not return through ordinary F2: ' + recoveryError); }
    }
  };

  await run('wave-flow-launcher', async () => {
    await launch('wave-flow', /^Wave Flow —/, 'wave_flow_evaluation.tscn');
    await wait(() => window.cybersand.launcher_feature?.ready);
    const opened = await snapshot('launcher-wave-flow-ready');
    const first = opened.launcher_feature;
    check('launcher-wave-flow-native-law-admitted', first.native.solver === 'wave_flow_v1' &&
      first.error === '' && first.native.water_quantity > 0 && first.paused,
    {feature: first});
    if (report.build_info.profile === 'compat') check('launcher-wave-flow-compat-worker-control-admitted',
      first.worker_control.value === 1 && first.worker_control.maximum === 1 &&
      first.worker_control.editable === false && first.native.workers_requested === 1,
    {control: first.worker_control, requested: first.native.workers_requested});
    await clickControl(/^Single tick$/);
    await wait(tick => window.cybersand.launcher_feature.ticks === tick + 1, first.ticks);
    await clickControl(/^Run$/);
    await wait(tick => window.cybersand.launcher_feature.ticks > tick + 16, first.ticks);
    await clickControl(/^Pause$/);
    await wait(() => window.cybersand.launcher_feature.paused);
    const progressed = await snapshot('launcher-wave-flow-progressed');
    check('launcher-wave-flow-actual-ticks-and-conserved-water', progressed.launcher_feature.ticks > first.ticks + 16 &&
      progressed.launcher_feature.native.water_quantity === first.native.water_quantity &&
      progressed.launcher_feature.native.workers_observed >= 1 && progressed.launcher_feature.error === '',
    {before: first, after: progressed.launcher_feature});
    await witness('20-launcher-wave-flow-native', progressed);
    await selectOption(item => item.options.includes('Pilot the real Needle'), text => text === 'Pilot the real Needle');
    await clickControl(/^Reset scene$/);
    await wait(() => window.cybersand.launcher_feature?.ready && window.cybersand.launcher_feature.native.scene === 'needle');
    const needle = await snapshot('launcher-wave-flow-needle-ready');
    check('launcher-wave-flow-real-needle-created', needle.launcher_feature.physical?.actor_count === 1 &&
      needle.launcher_feature.physical.body_count > 0 && needle.launcher_feature.error === '',
    {physical: needle.launcher_feature.physical});
    await clickControl(/^Run$/);
    await withKeyUntil('w', tick => window.cybersand.launcher_feature.ticks > tick + 16,
      needle.launcher_feature.ticks);
    await clickControl(/^Pause$/); await wait(() => window.cybersand.launcher_feature.paused);
    const moved = await snapshot('launcher-wave-flow-needle-progressed');
    const beforeBody = needle.launcher_feature.physical, afterBody = moved.launcher_feature.physical;
    const displacement = Math.hypot(afterBody.position[0] - beforeBody.position[0], afterBody.position[1] - beforeBody.position[1]);
    check('launcher-wave-flow-needle-native-and-rapier-progress', moved.launcher_feature.ticks > needle.launcher_feature.ticks + 16 &&
      afterBody.tick > beforeBody.tick && displacement > 0.05 && afterBody.accepted_commands > 0 && afterBody.error === '',
    {before: beforeBody, after: afterBody, displacement});
    await witness('21-launcher-wave-flow-needle', moved);
    return {scope: 'Ordinary experimental Wave Flow evaluator, current law admission, conserved-water progression, real Needle Rapier motion and keyboard input.'};
  });

  await run('player-playground-launcher', async () => {
    await launch('player-playground', /^Player playground —/, 'player_playground.tscn');
    await wait(() => window.cybersand.launcher_feature?.ready);
    const before = await snapshot('launcher-player-buggy-ready');
    check('launcher-player-real-mechanical-rig', before.launcher_feature.actor.representation === 'articulated-rapier' &&
      before.launcher_feature.selection === 'stuntbuggy' && !before.launcher_feature.failed,
    {feature: before.launcher_feature});
    // The buggy's visible control card assigns forward drive to W; D leans
    // its chassis and is deliberately not substituted for the drive axis.
    await withKeyUntil('w', tick => window.cybersand.launcher_feature.tick > tick + 30, before.launcher_feature.tick);
    await clickControl(/^Pause\s+·\s+P$/); await wait(() => window.cybersand.launcher_feature.paused);
    const moved = await snapshot('launcher-player-buggy-driven');
    const original = before.launcher_feature.actor.position, actual = moved.launcher_feature.actor.position;
    const displacement = Math.hypot(actual[0] - original[0], actual[1] - original[1]);
    check('launcher-player-keyboard-drives-real-rig', moved.launcher_feature.tick > before.launcher_feature.tick + 30 &&
      displacement > 0.25 && moved.launcher_feature.actor.last_sequence > before.launcher_feature.actor.last_sequence &&
      !moved.launcher_feature.failed, {before: before.launcher_feature, after: moved.launcher_feature, displacement});
    await witness('22-launcher-player-buggy', moved);
    await clickControl(/^6\s+Undertow$/);
    await wait(() => window.cybersand.launcher_feature?.selection === 'liquidswarm' && window.cybersand.launcher_feature.ready);
    const swarm = await snapshot('launcher-player-water-swarm-ready');
    await withKeyUntil('d', tick => window.cybersand.launcher_feature.tick > tick + 24, swarm.launcher_feature.tick);
    await clickControl(/^Pause\s+·\s+P$/); await wait(() => window.cybersand.launcher_feature.paused);
    const steered = await snapshot('launcher-player-water-swarm-steered');
    check('launcher-player-native-material-field-progresses', steered.launcher_feature.material_mode &&
      steered.launcher_feature.actor.representation === 'native-material-field' &&
      steered.launcher_feature.actor.field.accepted && steered.launcher_feature.actor.field.controlled_cells > 0 &&
      steered.launcher_feature.tick > swarm.launcher_feature.tick + 24 && !steered.launcher_feature.failed,
    {before: swarm.launcher_feature, after: steered.launcher_feature});
    check('launcher-player-native-render-publications-accepted', steered.launcher_feature.render.accepted_packets > 0 &&
      steered.launcher_feature.render.rejected_packets === 0, {render: steered.launcher_feature.render});
    await witness('23-launcher-player-water-swarm', steered);
    return {scope: 'Standalone native-cell/Rapier course, actual buggy input/motion and separate native Water material-field progression; no course-completion claim.'};
  });

  await run('play-session-launcher', async () => {
    await launch('play-session', /^Play session —/, 'main.tscn');
    await wait(() => window.cybersand.controls.some(item => item.text === 'Build selected session' && !item.disabled));
    const initial = await snapshot('launcher-play-selection');
    await clickControl(/^Build selected session$/);
    await wait(generation => window.cybersand.native?.generation > generation &&
      window.cybersand.controls.some(item => item.text === 'Play / resume' && !item.disabled), initial.native.generation);
    const built = await snapshot('launcher-play-session-built');
    check('launcher-play-native-course-and-actor-built', built.native.backend === 'native-phased' && !built.native.failed &&
      built.actors?.body_states?.length >= 11 && built.controls.some(item => /^Applied: Player Playground \/ acrobat/.test(item.text)),
    {native: built.native, bodies: built.actors.body_states});
    await clickControl(/^Play \/ resume$/);
    await wait(() => window.cybersand.main_paused === false && window.cybersand.native?.paused === false);
    const before = await awaitPhysicalAdmission('launcher-play-session');
    await withKeyUntil('d', ticks => window.cybersand.native.tick > ticks.native + 24 &&
      window.cybersand.actors.physical_tick > ticks.physical + 24,
    {native: before.native.tick, physical: before.actors.physical_tick});
    await pauseMain(true);
    const after = await snapshot('launcher-play-session-after-input');
    const displacement = bodyDisplacement(before.actors.body_states, after.actors.body_states);
    check('launcher-play-native-and-articulated-physics-progress', after.native.tick > before.native.tick + 24 &&
      after.actors.physical_tick > before.actors.physical_tick &&
      after.actors.accepted_commands > before.actors.accepted_commands &&
      after.actors.rejected_commands === before.actors.rejected_commands &&
      !after.native.failed && displacement.matched > 0 && displacement.maximum > 0.25,
    {before_tick: before.native.tick, after_tick: after.native.tick, displacement,
      before_physical: {tick: before.actors.physical_tick, accepted: before.actors.accepted_commands, rejected: before.actors.rejected_commands},
      after_physical: {tick: after.actors.physical_tick, accepted: after.actors.accepted_commands, rejected: after.actors.rejected_commands}});
    await witness('24-launcher-shared-play-session', after);
    return {scope: 'Ordinary selection/build/resume path, default articulated Acrobat, native material/physical progression and keyboard input; no completed lap claim.'};
  });

  await run('actor-sandbox-launcher', async () => {
    await launch('actor-sandbox', /^Actor sandbox —/, 'main.tscn');
    await wait(() => window.cybersand.controls.some(item => item.options?.some(text => text.startsWith('Articulated Rapier —'))));
    await selectOption(item => item.options.some(text => text.startsWith('Articulated Rapier —')),
      text => text.startsWith('Articulated Rapier —'));
    await snapshot('launcher-actor-popup-selected');
    await capture('25a-launcher-actor-popup');
    // The embedded actor form owns a separate input viewport. Exercise F2
    // with an actual focused selection before rebuilding and applying it.
    await returnMenu('actor-sandbox-popup');
    await launch('actor-sandbox', /^Actor sandbox —/, 'main.tscn');
    await wait(() => window.cybersand.controls.some(item => item.options?.some(text => text.startsWith('Articulated Rapier —'))));
    await selectOption(item => item.options.some(text => text.startsWith('Articulated Rapier —')),
      text => text.startsWith('Articulated Rapier —'));
    const beforeApply = await snapshot('launcher-actor-selection');
    await clickControl(/^Apply \+ restore this map$/);
    await wait(generation => window.cybersand.native?.generation > generation && window.cybersand.actors?.body_states?.length >= 11,
      beforeApply.native.generation);
    // The ordinary Apply action closes its popup after successful admission.
    await pauseMain(false);
    const before = await awaitPhysicalAdmission('launcher-actor');
    await withKeyUntil('d', ticks => window.cybersand.native.tick > ticks.native + 24 &&
      window.cybersand.actors.physical_tick > ticks.physical + 24,
    {native: before.native.tick, physical: before.actors.physical_tick});
    await pauseMain(true);
    const after = await snapshot('launcher-actor-after-input');
    const displacement = bodyDisplacement(before.actors.body_states, after.actors.body_states);
    check('launcher-actor-sandbox-real-native-and-rig-progression', after.native.backend === 'native-phased' &&
      after.native.tick > before.native.tick + 24 &&
      after.actors.physical_tick > before.actors.physical_tick &&
      after.actors.accepted_commands > before.actors.accepted_commands &&
      after.actors.rejected_commands === before.actors.rejected_commands &&
      !after.native.failed && displacement.matched > 0 && displacement.maximum > 0.25,
    {before_tick: before.native.tick, after_tick: after.native.tick, physical_rig_id: after.physical_rig_id, displacement,
      before_physical: {tick: before.actors.physical_tick, accepted: before.actors.accepted_commands, rejected: before.actors.rejected_commands},
      after_physical: {tick: after.actors.physical_tick, accepted: after.actors.accepted_commands, rejected: after.actors.rejected_commands}});
    await witness('25-launcher-actor-sandbox', after);
    return {scope: 'Visible articulated actor selection, ordinary map restore, real native/Rapier progression and keyboard input; one catalogue actor exercised.'};
  });

  await run('deepworks-launcher', async () => {
    await launch('deepworks', /^Deepworks —/, 'deepworks.tscn');
    await wait(() => window.cybersand.launcher_feature?.ready);
    const before = await snapshot('launcher-deepworks-ready');
    check('launcher-deepworks-four-native-planes', before.launcher_feature.extent.join(',') === '1024,1024' &&
      Object.values(before.launcher_feature.native.layers).length === 4 &&
      Object.values(before.launcher_feature.native.layers).every(layer => layer.resident) && !before.launcher_feature.failed,
    {native: before.launcher_feature.native});
    await clickControl(/^Run exhibits\s*\/\s*P$/);
    await wait(ticks => {
      const current = window.cybersand.launcher_feature?.native?.layers;
      return current && current.play.native_tick > ticks.play + 8 &&
        current.scripted.native_tick > ticks.scripted + 4 && current.effects.native_tick > ticks.effects + 3;
    }, Object.fromEntries(Object.entries(before.launcher_feature.native.layers).map(([id, layer]) => [id, layer.native_tick])));
    await clickControl(/^Pause\s*\/\s*P$/); await wait(() => window.cybersand.launcher_feature.paused);
    await clickControl(/^D4$/); await wait(() => window.cybersand.launcher_feature.district === 15);
    const after = await snapshot('launcher-deepworks-progressed-and-explored');
    check('launcher-deepworks-native-layer-and-source-progression', after.launcher_feature.events.applications > before.launcher_feature.events.applications &&
      after.launcher_feature.native.layers.background.native_tick === before.launcher_feature.native.layers.background.native_tick &&
      !after.launcher_feature.failed && after.launcher_feature.error === '',
    {before: before.launcher_feature.native, after: after.launcher_feature.native, events: after.launcher_feature.events});
    check('launcher-deepworks-native-render-packets-accepted', Object.values(after.launcher_feature.render.layers).every(layer =>
      layer.accepted_packets > 0 && layer.rejected_packets === 0), {render: after.launcher_feature.render});
    await witness('26-launcher-deepworks-district', after);
    return {scope: 'Four real 1024-square native planes, three advancing material clocks, authored source pulses, frozen background and actual district navigation.'};
  });
  const failed = report.launcher_features.filter(feature => feature.status !== 'passed');
  check('launcher-feature-campaign-completed', report.launcher_features.length === 5 && failed.length === 0,
    {features: report.launcher_features.map(({id, status}) => ({id, status}))});
}
