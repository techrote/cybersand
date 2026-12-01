/** Source-bound ordinary Workbench workload admission through public UI. */
import {createHash} from 'node:crypto';
import {readFileSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {performance} from 'node:perf_hooks';
import {buildActorStarts} from './performance_lab_actor_scenarios.mjs';

const sha256 = bytes => createHash('sha256').update(bytes).digest('hex');

export function buildWave512Start(original) {
  const document = buildActorStarts(original)[0].document;
  // Match the native corpus's reservoir geometry. The real Workbench solver
  // selection is separately acknowledged below; geometry alone does not prove
  // identical host scheduling, every solver knob, material identities or state.
  // Workbench uses authorable ReinforcedConcrete58; native corpus Wall is1.
  document.edits = [[0, 0, 512, 1, 58], [0, 511, 512, 1, 58],
    [0, 0, 1, 512, 58], [511, 0, 1, 512, 58],
    [1, 256, 170, 255, 3], [171, 448, 340, 63, 3], [256, 384, 8, 127, 58]];
  document.material = 3;
  return document;
}

export async function prepareWave512Workload({page, report, output, remaining, check,
  save, setPhase, state, snapshot, clickControl, setPaused, freshObservation}) {
  await setPaused(true); setPhase('wave512-download-policy');
  const pending = page.waitForEvent('download', {timeout: remaining(30000)});
  await clickControl(/^Download start/);
  const originalPath = join(output, 'wave512-original.cybersand');
  await (await pending).saveAs(originalPath);
  const bytes = readFileSync(originalPath);
  check('wave512-original-download-size-bound', bytes.length > 64 && bytes.length < 32 * 1024 * 1024);
  const fixture = buildWave512Start(JSON.parse(bytes.toString('utf8')));
  const fixtureBytes = Buffer.from(JSON.stringify(fixture) + '\n');
  const fixturePath = join(output, 'wave512-start.cybersand'); writeFileSync(fixturePath, fixtureBytes);
  const workload = report.workload = {schema: 'cybersand-web-ordinary-wave512-v1', kind: 'wave512',
    original: {file: 'wave512-original.cybersand', sha256: sha256(bytes), bytes: bytes.length},
    fixture: {file: 'wave512-start.cybersand', sha256: sha256(fixtureBytes), bytes: fixtureBytes.length,
      document: fixture, expected_water_cells_before_ticks: 64266},
    geometry_source: 'tools/bench/web_performance_native.cpp reservoir recipe',
    boundary_and_obstacle_material: {browser: {id: 58, name: 'ReinforcedConcrete'},
      native_corpus: {id: 1, name: 'Wall'}, material_identities_equal: false},
    scope: 'Ordinary 512 Workbench with two unequal Water reservoirs and a hard obstacle, imported through the file chooser, then explicitly acknowledged Wave Flow through Water Lab. Shared geometry uses different boundary material identities and is not equal initial native state or identical native-only versus rendered-host execution.'}; save();

  setPhase('wave512-import-authored-water');
  const before = await state(), adoptionStarted = performance.now();
  const chooser = page.waitForEvent('filechooser', {timeout: remaining(30000)});
  await clickControl(/^Import start/); await (await chooser).setFiles(fixturePath);
  await page.waitForFunction(generation => window.cybersand.workbench?.ready
    && window.cybersand.native?.generation !== generation && window.cybersand.main_paused
    && !window.cybersand.native.failed, before.native.generation,
  {timeout: remaining(180000), polling: 100});
  workload.import_ms = performance.now() - adoptionStarted;
  workload.imported = await snapshot(); save();
  check('wave512-imported-native-extent', workload.imported.application.extent.join(',') === '512,512');

  setPhase('wave512-ordinary-solver-apply');
  await clickControl(/^Water Lab/); await freshObservation();
  await clickControl(/^Solvers & scenes$/); await freshObservation();
  const text = 'Wave Flow · default';
  await page.waitForFunction(wanted => window.cybersand.controls?.some(row =>
    row.options?.includes(wanted) && !row.disabled), text, {timeout: remaining(30000), polling: 100});
  const observed = await state(), item = observed.controls.find(row => row.options?.includes(text) && !row.disabled);
  const index = item.options.indexOf(text);
  if (item.selected !== index) {
    const escape = value => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    await clickControl(new RegExp('^' + escape(item.text) + '$'), item.path);
    // Mouse-opened Godot PopupMenu begins with no focused row, as in the
    // existing ordinary feature scenarios; the first ArrowDown selects row0.
    for (let row = 0; row <= index; row++) await page.keyboard.press('ArrowDown');
    await page.keyboard.press('Enter');
    await page.waitForFunction(({path, selected}) => window.cybersand.controls.some(row =>
      row.path === path && row.selected === selected), {path: item.path, selected: index},
    {timeout: remaining(30000), polling: 100});
  }
  const staged = await state(), solverStarted = performance.now();
  await clickControl(/^Apply solver \/ tuning$/);
  await page.waitForFunction(generation => window.cybersand.workbench?.ready
    && window.cybersand.native?.generation !== generation
    && window.cybersand.wave_flow?.enabled === true && window.cybersand.wave_flow.healthy === true,
  staged.native.generation, {timeout: remaining(180000), polling: 100});
  workload.solver_apply_ms = performance.now() - solverStarted;
  await clickControl(/^Close Water Lab$/); await freshObservation(2);
  workload.acknowledged = await snapshot(); save();
  const app = workload.acknowledged.application;
  check('wave512-authoritative-water-and-law', app.extent.join(',') === '512,512'
    && app.main_paused && app.native.paused && !app.native.failed
    && app.wave_flow?.enabled === true && app.wave_flow.healthy === true
    && app.wave_flow.version > 0 && app.wave_flow.water_cells === 64266,
  {wave_flow: app.wave_flow, native: app.native});
  return app;
}
