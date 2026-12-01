/** Ordinary authored-start Rapier experiments; no direct game mutation hooks. */
import {createHash} from 'node:crypto';
import {readFileSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {performance} from 'node:perf_hooks';
import {startBrowserSchedulingWindow, finishBrowserSchedulingWindow} from './performance_lab_browser.mjs';

const sha256 = bytes => createHash('sha256').update(bytes).digest('hex');
const OPTIONS = {budget: 20, mass_multiplier: 1, inertia_multiplier: 1,
  thrust_multiplier: 1, torque_multiplier: 1, boost_multiplier: 2};

export function buildActorStarts(original) {
  const policy = original?.liquid_policy;
  if (original?.version !== 2 || !Array.isArray(policy) || !policy.length || policy.length > 4096
    || policy.some(value => !Number.isInteger(value) || value < -2147483648 || value > 2147483647)) {
    throw new Error('Actor laboratory requires an ordinary Setup-v2 download with a valid copied liquid policy');
  }
  const fresh = () => ({version: 2, extent: [512, 512], actors: [], next_id: 1, selected: 0,
    edits: [[16, 480, 480, 16, 58], [16, 16, 8, 464, 58], [488, 16, 8, 464, 58]],
    response: 'LA-SELECTIVE', liquid_policy: policy.slice(), normalize: false, rule_radius: 2,
    source: [], material: 2, brush: 8, fire: false});
  return ['zero', 'falling', 'near-floor'].map(kind => {
    const document = fresh();
    if (kind !== 'zero') {
      document.actors = Array.from({length: 8}, (_, index) => ({id: index + 1,
        model: 'reference_barrel', hash: 'reference-barrel-v1', options: {...OPTIONS},
        spawn: kind === 'falling' ? [96 + index * 40, 64]
          : [176 + (index % 4) * 48, index < 4 ? 456 : 471]}));
      document.next_id = 9; document.selected = 1;
    }
    return {kind, expected_bodies: kind === 'zero' ? 0 : 8, document};
  });
}

export function classifyActorPhysics(observation) {
  const integer = value => Number.isSafeInteger(value) && value >= 0;
  const keys = ['total_bodies', 'observed_bodies', 'sleeping_bodies', 'awake_bodies',
    'bodies_with_reported_contacts', 'awake_bodies_with_reported_contacts',
    'reported_contact_points', 'unavailable_states'];
  if (!observation || observation.available !== true || observation.truncated !== false
    || keys.some(key => !integer(observation[key])) || observation.unavailable_states !== 0
    || observation.observed_bodies !== observation.total_bodies
    || observation.sleeping_bodies + observation.awake_bodies !== observation.total_bodies
    || observation.bodies_with_reported_contacts > observation.total_bodies
    || observation.reported_contact_points < observation.bodies_with_reported_contacts
    || observation.awake_bodies_with_reported_contacts > observation.awake_bodies
    || observation.awake_bodies_with_reported_contacts > observation.bodies_with_reported_contacts) {
    return {available: false, classification: 'unavailable'};
  }
  const result = Object.fromEntries(keys.map(key => [key, observation[key]]));
  result.available = true;
  result.classification = observation.total_bodies === 0 ? 'zero-owned-bodies'
    : observation.sleeping_bodies === observation.total_bodies ? 'all-observed-bodies-sleeping'
      : observation.awake_bodies_with_reported_contacts > 0
        ? 'awake-bodies-with-reported-contacts' : 'awake-bodies-without-reported-contacts';
  return result;
}

export function summarizeActorSamples(samples) {
  const seen = new Set(), observations = [];
  for (const sample of samples) {
    if (!Number.isFinite(sample.observation_sequence) || seen.has(sample.observation_sequence)) continue;
    seen.add(sample.observation_sequence);
    observations.push({observation_sequence: sample.observation_sequence,
      observation_uptime_ms: sample.observation_uptime_ms,
      ...classifyActorPhysics(sample.actor_physics)});
  }
  const counts = {};
  for (const row of observations) counts[row.classification] = (counts[row.classification] ?? 0) + 1;
  return {observations, classification_counts: counts,
    scope: 'Unique copied observation sequences, sampled at nominal 500 ms. State transitions between observations are not measured. Reported contact points are capped reports, not unique collision pairs or all solver contacts.'};
}

export async function runActorLab({page, report, output, remaining, check, save,
  setPhase, state, snapshot, clickControl, setPaused, phaseSummary, windowMs}) {
  const lab = report.actor_lab = {schema: 'cybersand-web-real-rapier-lab-v1', status: 'running',
    recipes: [], adoptions: [], conditions: [], waits: [], requested_window_ms: windowMs,
    scope: 'Three ordinary Setup-v2 imports through the actual file chooser. Same 512 floor/walls and copied policy envelope, with zero or eight existing passive Rapier barrel bodies. No forced sleep/wake, direct physics mutation or private World. Falling/contact windows can change activity; actual sampled classes are retained.',
    recipe_sources: ['godot/scripts/workbench_setup.gd', 'godot/scripts/workbench_actor_catalog.gd',
      'godot/scripts/physical_actor_catalog.gd'],
    sleep_contract: {wall_limit_ms: 120000, completed_physics_step_limit: 720,
      required_distinct_sleep_observations: 2, artificial_sleep: false}};
  save();
  await setPaused(true);
  setPhase('actor-lab-download-original');
  const pending = page.waitForEvent('download', {timeout: remaining(30000)});
  await clickControl(/^Download start/);
  const originalPath = join(output, 'actor-lab-original.cybersand');
  await (await pending).saveAs(originalPath);
  const originalBytes = readFileSync(originalPath);
  check('actor-original-authored-start-size-bound', originalBytes.length > 64 && originalBytes.length < 32 * 1024 * 1024);
  const starts = buildActorStarts(JSON.parse(originalBytes.toString('utf8')));
  lab.original = {file: 'actor-lab-original.cybersand', sha256: sha256(originalBytes), bytes: originalBytes.length};
  for (const recipe of starts) {
    const bytes = Buffer.from(JSON.stringify(recipe.document) + '\n');
    recipe.file = 'actor-lab-' + recipe.kind + '.cybersand';
    recipe.path = join(output, recipe.file); writeFileSync(recipe.path, bytes);
    lab.recipes.push({kind: recipe.kind, expected_bodies: recipe.expected_bodies,
      file: recipe.file, sha256: sha256(bytes), bytes: bytes.length, document: recipe.document});
  }
  save();
  const owner = value => ({world_generation: value.native?.generation,
    session: value.actors?.actor_session_id, epoch: value.actors?.actor_epoch});
  const sameOwner = (first, last) => first.world_generation === last.world_generation
    && first.session === last.session && first.epoch === last.epoch;
  async function adopt(path, label, expectedBodies = null) {
    setPhase('actor-lab-import-' + label); await setPaused(true);
    const before = await state(), began = performance.now();
    const chooser = page.waitForEvent('filechooser', {timeout: remaining(30000)});
    await clickControl(/^Import start/);
    await (await chooser).setFiles(path);
    await page.waitForFunction(generation => window.cybersand.workbench?.ready
      && window.cybersand.native?.generation !== generation && window.cybersand.main_paused
      && !window.cybersand.native.failed, before.native.generation,
    {timeout: remaining(180000), polling: 100});
    const adopted = await snapshot();
    const physical = classifyActorPhysics(adopted.application.actors?.physics_observation);
    lab.adoptions.push({label, wall_ms: performance.now() - began, physical, observation: adopted}); save();
    if (expectedBodies !== null) check('actor-' + label + '-actual-owned-body-count',
      physical.available && physical.total_bodies === expectedBodies
      && adopted.application.extent.join(',') === '512,512'
      && (expectedBodies === 0 || adopted.application.actors.workbench_bodies?.length === expectedBodies),
    {expected_bodies: expectedBodies, physical});
    return adopted.application;
  }
  async function runFromPaused(label, before) {
    setPhase('actor-lab-first-progress-' + label);
    const began = performance.now(); await setPaused(false);
    await page.waitForFunction(({generation, tick, physical}) => window.cybersand.native?.generation === generation
      && window.cybersand.native.tick > tick
      && (physical === null || window.cybersand.actors?.physical_tick > physical),
    {generation: before.native.generation, tick: before.native.tick,
      physical: before.actors?.physical_tick ?? null}, {timeout: remaining(60000), polling: 100});
    const after = await snapshot();
    lab.adoptions.at(-1).first_progress = {request_to_observed_progress_ms: performance.now() - began,
      observation: after, scope: 'Play request through first copied completed native/actor progress; includes callback and observer delay. This is not isolated first Rapier-step duration.'}; save();
    return owner(after.application);
  }
  async function measure(label, expectedOwner, expectedBodies) {
    setPhase('actor-lab-window-' + label);
    const before = await snapshot();
    await startBrowserSchedulingWindow(page, 'actor-' + label, {kind: 'real-rapier', expected_bodies: expectedBodies});
    await page.evaluate(duration => new Promise(resolve => setTimeout(resolve, duration)), windowMs);
    const scheduling = await finishBrowserSchedulingWindow(page), after = await snapshot();
    const row = {label, before, after, scheduling, subsampled_phase_summary: phaseSummary(scheduling),
      actor_activity: summarizeActorSamples(scheduling.subsampled_completed_phases.samples)};
    lab.conditions.push(row); save();
    const physical = classifyActorPhysics(after.application.actors?.physics_observation);
    check('actor-' + label + '-same-owner-and-progress', scheduling.same_world
      && sameOwner(expectedOwner, owner(before.application)) && sameOwner(expectedOwner, owner(after.application))
      && scheduling.application_rates.native_ticks.completed > 0
      && (expectedBodies === 0 || (scheduling.same_actor_owner
        && scheduling.application_rates.actor_physics_steps.completed > 0))
      && physical.available && physical.total_bodies === expectedBodies
      && scheduling.document_visibility_start === 'visible'
      && scheduling.document_visibility_end === 'visible' && scheduling.hidden_transitions === 0,
    {physical});
    return row;
  }
  async function waitForClass(label, expectedOwner, predicate, maxWallMs, maxSteps, confirmations) {
    setPhase('actor-lab-wait-' + label);
    const started = performance.now(), initial = await state();
    const receipt = {label, status: 'waiting', maximum_wall_ms: maxWallMs,
      maximum_completed_physics_steps: maxSteps, observations: []};
    lab.waits.push(receipt); save();
    let consecutive = 0, previousSequence = -1;
    while (performance.now() - started < maxWallMs && remaining(maxWallMs) > 1) {
      const current = await state(), sequence = current.observation_clock?.sequence;
      if (!sameOwner(expectedOwner, owner(current)) || current.main_paused
        || current.actors?.suspended || current.native.failed) {
        check('actor-' + label + '-waiting-owner-retained', false);
      }
      const steps = current.actors.physical_tick - initial.actors.physical_tick;
      if (sequence !== previousSequence) {
        const physical = classifyActorPhysics(current.actors.physics_observation);
        if (receipt.observations.length === 512) {
          receipt.observations.shift(); receipt.observations_dropped = (receipt.observations_dropped ?? 0) + 1;
        }
        receipt.observations.push({sequence, observation_uptime_ms: current.uptime_ms,
          physical_tick: current.actors.physical_tick, physical});
        previousSequence = sequence;
        consecutive = physical.available && predicate(physical) ? consecutive + 1 : 0;
        if (consecutive >= confirmations) { receipt.status = 'observed'; break; }
      }
      if (steps >= maxSteps) { receipt.status = 'step-bound-without-witness'; break; }
      await page.waitForTimeout(100);
    }
    if (receipt.status === 'waiting') receipt.status = 'wall-bound-without-witness';
    receipt.wall_ms = performance.now() - started; save();
    return receipt.status === 'observed';
  }

  for (const recipe of starts.slice(0, 2)) {
    const adopted = await adopt(recipe.path, recipe.kind, recipe.expected_bodies);
    const expectedOwner = await runFromPaused(recipe.kind, adopted);
    await measure(recipe.kind, expectedOwner, recipe.expected_bodies);
  }
  const recipe = starts[2], adopted = await adopt(recipe.path, recipe.kind, 8);
  const expectedOwner = await runFromPaused(recipe.kind, adopted);
  const contact = await waitForClass('active-contacts', expectedOwner,
    physical => physical.total_bodies === 8
      && physical.awake_bodies_with_reported_contacts > 0, 30000, 360, 1);
  if (contact) await measure('contact-to-settling', expectedOwner, 8);
  else lab.conditions.push({label: 'contact-to-settling', status: 'unobserved',
    reason: 'No sampled state with both awake bodies and reported contacts before the explicit bound.'});
  const asleep = await waitForClass('natural-sleep', expectedOwner,
    physical => physical.total_bodies === 8 && physical.sleeping_bodies === 8, 120000, 720, 2);
  if (asleep) {
    const sleepingWindow = await measure('naturally-sleeping', expectedOwner, 8);
    const counts = sleepingWindow.actor_activity.classification_counts;
    sleepingWindow.all_retained_observations_sleeping = Object.keys(counts).length === 1
      && counts['all-observed-bodies-sleeping'] > 0;
    sleepingWindow.sleep_scope = 'Two distinct initial sleep observations; this flag additionally checks every retained in-window readback. It does not prove there were no transitions between samples.';
  } else lab.conditions.push({label: 'naturally-sleeping', status: 'unobserved',
    reason: 'Natural sleep was not observed twice before the explicit wall/step bound; no sleep state was forced.'});
  await adopt(originalPath, 'original-restored');
  lab.status = 'completed'; save();
}
