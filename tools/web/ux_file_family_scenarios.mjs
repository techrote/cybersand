import {readFileSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {runModernFeatureScenarios} from './modern_feature_scenarios.mjs';

const sourceSha = createHash('sha256').update(readFileSync(new URL(import.meta.url))).digest('hex');
const sha256 = bytes => createHash('sha256').update(bytes).digest('hex');
const sameNative = (before, after) => ['generation', 'tick', 'simulation_revision', 'render_revision']
  .every(key => before.native[key] === after.native[key]);
const escaped = text => String(text).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const planeOwners = state => Object.fromEntries(Object.entries(state.strata?.owner?.layers || {})
  .map(([id, value]) => [id, Object.fromEntries(['owner_id', 'native_instance_id', 'native_tick',
    'native_revision', 'revision', 'ready', 'failed', 'undo', 'redo'].map(key => [key, value[key]]))]));

// Qualification only. All application input uses ordinary controls, keyboard,
// browser choosers and the opt-in staged inbox. Evaluation reads existing
// observations; it does not call a validator, World, importer or controller.
export async function runUXFileFamilyScenarios(context) {
  const {page, report, output, deadline, clickControl: hostClick, setPaused,
    waitState, snapshot, capture, check, setPhase} = context;
  if (!output) throw new Error('File-family qualification requires original download custody.');
  const limit = (maximum = 30000) => ({timeout: Math.min(deadline(), maximum)});
  const current = () => page.evaluate(() => window.cybersand);
  const files = () => page.evaluate(() => window.CyberSandUXFiles.snapshot());
  const observed = async frame => page.waitForFunction(previous =>
    window.cybersand.process_frames > previous, frame, limit());
  const click = async pattern => {
    const target = await hostClick(pattern);
    await observed((await current()).process_frames);
    return target;
  };
  const started = performance.now();
  let activePhase;
  report.qualification_scope = 'ordinary-staged-file-families-native-application';
  report.ux_file_families = {schema: 'cybersand-web-ux-file-families-v1', sha256: sourceSha,
    scope: 'Original application exports and validators; staged import is transport only. Material and Architecture use native receipt assertions, Strata stops at zero-write preview, Art is export-only. No physical input, general file compatibility or disk-durability claim.',
    phases: [], families: [], downloads: [], altered_fixtures: []};
  const evidence = report.ux_file_families;
  const phase = name => {
    if (activePhase) {
      activePhase.elapsed_ms = performance.now() - started - activePhase.started_ms;
      activePhase.status = 'completed';
    }
    activePhase = {name, started_ms: performance.now() - started,
      remaining_route_budget_ms: deadline(), status: 'started'};
    evidence.phases.push(activePhase);
    setPhase?.('ux-file-families-' + name);
  };
  const fileRecord = (path, bytes) => ({file: path.split(/[\\/]/).at(-1), bytes: bytes.length,
    sha256: sha256(bytes)});
  async function download(pattern, filename) {
    const before = (await files()).downloads_requested;
    const pending = page.waitForEvent('download', limit());
    await click(pattern);
    const event = await pending, path = join(output, filename);
    await event.saveAs(path);
    const bytes = readFileSync(path);
    const artifact = {...fileRecord(path, bytes), suggested_filename: event.suggestedFilename()};
    evidence.downloads.push(artifact);
    await page.waitForFunction(previous => window.CyberSandUXFiles.snapshot().downloads_requested > previous,
      before, limit());
    check('ux-family-original-browser-download-' + filename, bytes.length > 0 && bytes.length <= 64*1024*1024 &&
      (await files()).downloads_requested === before + 1, artifact);
    return {path, bytes, artifact};
  }
  function altered(original, filename, property) {
    // Change one recorded digest in a copy of an actual application export.
    // The original bytes are retained; only the original importer judges it.
    const value = JSON.parse(original.bytes.toString('utf8'));
    if (!/^[0-9a-f]{64}$/.test(value[property] || '')) throw new Error('Original export lacks its expected digest: ' + property);
    value[property] = value[property] === '0'.repeat(64) ? 'f'.repeat(64) : '0'.repeat(64);
    const bytes = Buffer.from(JSON.stringify(value) + '\n'), path = join(output, filename);
    writeFileSync(path, bytes);
    evidence.altered_fixtures.push({...fileRecord(path, bytes), changed_property: property,
      original_file: original.artifact.file, original_sha256: original.artifact.sha256});
    return path;
  }
  async function stageAndImport(pattern, path, label) {
    const before = await current();
    if (!await page.locator('#cybersand-ux-panel').isVisible())
      await page.locator('#cybersand-ux-open').click(limit());
    await page.locator('#cybersand-ux-tab-files').click(limit());
    const pending = page.waitForEvent('filechooser', limit());
    await page.locator('[data-file-choose]').click(limit());
    await (await pending).setFiles(path);
    await page.waitForFunction(() => window.CyberSandUXFiles.snapshot().staged, null, limit());
    await page.locator('#cybersand-ux-focus').click(limit());
    await click(pattern);
    const confirm = page.locator('[data-file-confirm]');
    await confirm.waitFor({state: 'visible', ...limit()});
    const offered = await files();
    check('ux-family-' + label + '-requires-explicit-import-confirmation',
      offered.transfer.phase === 'confirming' && offered.transfer.pending &&
      await confirm.isEnabled() && sameNative(before, await current()),
      {transfer: offered.transfer});
    await confirm.click(limit());
    await page.waitForFunction(id => {
      const transfer = window.CyberSandUXFiles.snapshot().transfer;
      return transfer.request_id === id && transfer.phase === 'delivered' && !transfer.pending;
    }, offered.transfer.request_id, limit());
    await observed(before.process_frames);
    const delivered = await files();
    check('ux-family-' + label + '-transport-does-not-claim-validator-success',
      delivered.transfer.source === 'staged' && !delivered.staged &&
      !('validated' in delivered.transfer) && !('saved' in delivered.transfer),
      {transfer: delivered.transfer});
  }
  async function freshBlank() {
    await setPaused(true);
    const before = await current();
    await click(/^New blank$/);
    await page.waitForFunction(generation => window.cybersand.workbench?.ready &&
      window.cybersand.native.generation > generation, before.native.generation, limit(120000));
    await setPaused(true);
  }
  async function selectOption(predicate, wanted) {
    const state = await current(), item = state.controls.find(row => row.options && !row.disabled && predicate(row));
    if (!item) throw new Error('Required visible file-family option is unavailable.');
    const index = item.options.findIndex(wanted);
    if (index < 0) throw new Error('Required file-family choice is unavailable.');
    if (item.selected !== index) {
      await click(new RegExp('^' + escaped(item.text) + '$'));
      for (let at = 0; at <= index; at++) await page.keyboard.press('ArrowDown');
      await page.keyboard.press('Enter');
      await page.waitForFunction(({path, index}) => window.cybersand.controls.some(row =>
        row.path === path && row.selected === index), {path: item.path, index}, limit());
    }
    return item.options[index];
  }

  await page.waitForFunction(() => window.CyberSandUX?.schema === 'cybersand-web-ux-lab-v1' &&
    window.CyberSandUXFiles?.snapshot, null, limit());
  await setPaused(true);
  check('ux-family-exact-profile-lab-mounted', await page.evaluate(profile =>
    window.CyberSandUX.snapshot().profile === profile, report.build_info.profile));

  phase('material-audition');
  // Retain the original native capability/edit/export/reset/draft/apply checks.
  // Only its import transport is substituted, after a digest-refusal control.
  await runModernFeatureScenarios({...context, materialOnly: true, importFile: async (pattern, path) => {
    const bytes = readFileSync(path), original = {path, bytes, artifact: fileRecord(path, bytes)};
    evidence.downloads.push({...original.artifact, retained_by: 'original Material Audition scenario'});
    const badPath = altered(original, 'ux-material-profile-digest-refusal.json', 'sha256');
    const before = await snapshot('ux-family-material-before-refusal');
    await stageAndImport(pattern, badPath, 'material-digest-refusal');
    await waitState(() => window.cybersand.material_audition?.status ===
      'Material profile digest does not match its validated contents.');
    const after = await snapshot('ux-family-material-original-digest-refusal');
    check('ux-family-material-validator-refusal-preserves-native-profile-and-draft',
      sameNative(before, after) && before.material_audition.revision === after.material_audition.revision &&
      JSON.stringify(before.material_audition.profile) === JSON.stringify(after.material_audition.profile) &&
      JSON.stringify(before.material_audition.fields) === JSON.stringify(after.material_audition.fields),
      {original_status: after.material_audition.status, revision: after.material_audition.revision});
    await capture('ux-family-material-refusal');
    await stageAndImport(pattern, path, 'material-original-profile');
  }});
  evidence.families.push({family: 'Material Audition', status: 'passed',
    scope: 'Original same-runtime profile download; corrupt digest refused; staged original import remains a draft; original explicit Apply changes the existing native profile.'});

  phase('architecture-session');
  await freshBlank();
  await click(/^Architecture…$/);
  await waitState(() => window.cybersand.controls.some(row => row.type === 'Tab' && row.text === 'Construction'));
  await click(/^Construction$/);
  await waitState(() => window.cybersand.architecture?.stages?.length > 0);
  const architectureBefore = await snapshot('ux-family-architecture-original-proposal');
  check('ux-family-architecture-source-starts-unexecuted', architectureBefore.architecture.stages.every(stage =>
    stage.state === 'proposed' && !stage.native_result.result_sha256));
  await click(/^Inspect \+ zero-write preview$/);
  await waitState(() => window.cybersand.architecture?.has_current_preview && !window.cybersand.architecture.busy);
  const architecturePreview = await snapshot('ux-family-architecture-zero-write-preview');
  check('ux-family-architecture-original-preview-preserves-native-source',
    sameNative(architectureBefore, architecturePreview) &&
    architecturePreview.architecture.stages[architecturePreview.architecture.selected].host_budget.changed_cells > 0);
  await click(/^Approve stage$/);
  await waitState(() => window.cybersand.architecture?.stages?.some(stage => stage.state === 'completed' &&
    stage.native_result.status === 'completed' && stage.native_result.result_sha256.length === 64) &&
    !window.cybersand.architecture.busy);
  const architectureBuilt = await snapshot('ux-family-architecture-native-result');
  const completed = architectureBuilt.architecture.stages.find(stage => stage.state === 'completed');
  check('ux-family-architecture-retains-actual-native-stage-receipt', completed.native_result.changed_cells > 0 &&
    completed.native_result.checked_cells >= completed.native_result.changed_cells && completed.native_result.same_stage &&
    architectureBuilt.native.generation === architectureBefore.native.generation &&
    architectureBuilt.native.simulation_revision > architectureBefore.native.simulation_revision,
    {stage: completed.id, native_result: completed.native_result});
  const session = await download(/^Save session/, 'ux-architecture-original-session.json');
  const sessionValue = JSON.parse(session.bytes.toString('utf8'));
  check('ux-family-architecture-download-retains-native-receipt', sessionValue.plan_sha256?.length === 64 &&
    sessionValue.states[completed.id] === 'completed' && sessionValue.records.some(record =>
      record.status === 'completed' && record.result_sha256 === completed.native_result.result_sha256));
  const badSession = altered(session, 'ux-architecture-plan-digest-refusal.json', 'plan_sha256');
  const beforeSessionImport = await current();
  await stageAndImport(/^Open session/, badSession, 'architecture-plan-digest-refusal');
  await waitState(() => window.cybersand.controls.some(row => row.type === 'Label' &&
    row.text === 'Saved plan identity does not match its content.'));
  const refusedSession = await snapshot('ux-family-architecture-original-digest-refusal');
  check('ux-family-architecture-refusal-preserves-native-world-and-stage-records',
    sameNative(beforeSessionImport, refusedSession) &&
    JSON.stringify(beforeSessionImport.architecture.stages) === JSON.stringify(refusedSession.architecture.stages) &&
    beforeSessionImport.architecture.records === refusedSession.architecture.records);
  await stageAndImport(/^Open session/, session.path, 'architecture-original-session');
  await waitState(() => window.cybersand.architecture?.imported_history_bytes > 0 &&
    window.cybersand.architecture.records === 0 && window.cybersand.architecture.stages.every(stage => stage.state === 'proposed'));
  const reopened = await snapshot('ux-family-architecture-reopened-historical-session');
  check('ux-family-architecture-import-never-promotes-historical-execution', sameNative(beforeSessionImport, reopened) &&
    !reopened.architecture.has_current_preview && reopened.architecture.stages.every(stage => !stage.native_result.result_sha256),
    {history_bytes: reopened.architecture.imported_history_bytes, native_revision: reopened.native.simulation_revision});
  await capture('ux-family-architecture-historical-session');
  await click(/^Close Architecture$/);
  evidence.families.push({family: 'Architecture session', status: 'passed',
    scope: 'One original native stage, portable session download, altered plan-digest refusal and staged original reopen; historical records require fresh approval and do not write cells.'});

  phase('strata-native-module');
  await click(/^Strata Theatre/);
  await click(/^Scenes$/);
  await selectOption(row => row.options.some(text => text.startsWith('Industrial assembly hall')),
    text => text.startsWith('Industrial assembly hall'));
  const oldStrataGeneration = (await current()).native.generation;
  await click(/^Load selected example/);
  await page.waitForFunction(generation => window.cybersand.workbench?.ready &&
    window.cybersand.native.generation > generation && window.cybersand.strata?.ready,
  oldStrataGeneration, limit(120000));
  await click(/^Fit loaded scene$/);
  await click(/^Close Strata Theatre$/);
  await setPaused(true);
  await click(/^Strata Theatre/);
  await click(/^Compose$/);
  await selectOption(row => row.options.includes('Rear truss bay'), text => text === 'Rear truss bay');
  const strataBefore = await snapshot('ux-family-strata-before-module-export');
  check('ux-family-strata-keeps-three-original-static-native-owners',
    strataBefore.strata.owner.native_world_count === 3 && !strataBefore.strata.owner.owns_play_world &&
    Object.values(strataBefore.strata.owner.layers).every(layer => layer.ready && !layer.failed && layer.native_tick === 0));
  const module = await download(/^Export selected part/, 'ux-strata-original-native-module.json');
  const moduleValue = JSON.parse(module.bytes.toString('utf8'));
  check('ux-family-strata-download-is-original-native-id-module', moduleValue.format === 'cybersand-strata-module-v1' &&
    moduleValue.id === 'rear-truss-bay' && /^[0-9a-f]{64}$/.test(moduleValue.content_sha256) &&
    /^[0-9a-f]{64}$/.test(moduleValue.geometry?.sha256) && moduleValue.extent.join(',') === '128,80',
    {id: moduleValue.id, content_sha256: moduleValue.content_sha256, geometry_sha256: moduleValue.geometry.sha256});
  await click(/^Import$/);
  const badModule = altered(module, 'ux-strata-content-digest-refusal.json', 'content_sha256');
  await stageAndImport(/^Browse…$/, badModule, 'strata-content-digest-refusal');
  await waitState(() => window.cybersand.controls.some(row => row.type === 'Label' &&
    row.text === 'Module content identity differs.'));
  const strataRefused = await snapshot('ux-family-strata-original-content-refusal');
  check('ux-family-strata-refusal-preserves-play-and-all-decorative-native-owners',
    sameNative(strataBefore, strataRefused) &&
    JSON.stringify(planeOwners(strataBefore)) === JSON.stringify(planeOwners(strataRefused)) &&
    strataRefused.controls.some(row => row.text === 'Approve reviewed placement' && row.disabled));
  await stageAndImport(/^Browse…$/, module.path, 'strata-original-native-module');
  await page.waitForFunction(digest => window.cybersand.controls.some(row => row.type === 'Label' &&
    row.text.includes('NATIVE-ID MODE') && row.text.includes('SHA-256 ' + digest)), module.artifact.sha256, limit());
  const inspected = await snapshot('ux-family-strata-original-module-inspected');
  check('ux-family-strata-inspection-preserves-exact-original-file-identity-without-writing',
    sameNative(strataBefore, inspected) &&
    JSON.stringify(planeOwners(strataBefore)) === JSON.stringify(planeOwners(inspected)) &&
    inspected.controls.some(row => row.text === 'Approve reviewed placement' && row.disabled),
    {source_sha256: module.artifact.sha256});
  await click(/^Preview proposed native placement$/);
  await waitState(() => !window.cybersand.strata?.authoring_busy && window.cybersand.controls.some(row =>
    row.text === 'Approve reviewed placement' && !row.disabled));
  const strataPreview = await snapshot('ux-family-strata-original-zero-write-preview');
  // The inspector identifies exact imported file bytes. The existing plan
  // separately carries the module's retained provenance identity; those hashes
  // are intentionally not conflated or presented as fresh native execution.
  const planSource = /^[0-9a-f]{64}$/.test(moduleValue.provenance?.source_sha256 || '')
    ? moduleValue.provenance.source_sha256 : moduleValue.content_sha256;
  check('ux-family-strata-preview-needs-approval-and-preserves-native-state',
    sameNative(strataBefore, strataPreview) &&
    JSON.stringify(planeOwners(strataBefore)) === JSON.stringify(planeOwners(strataPreview)) &&
    strataPreview.controls.some(row => row.type === 'Label' && row.text.startsWith('Target: scripted') &&
      row.text.includes('Source: ' + planSource)),
    {imported_file_sha256: module.artifact.sha256, retained_plan_source_sha256: planSource,
      owners: planeOwners(strataPreview)});
  await capture('ux-family-strata-reviewed-proposal');
  await click(/^Close Strata Theatre$/);
  evidence.families.push({family: 'Strata native module', status: 'passed',
    scope: 'One original 128×80 native-ID part export, altered digest refusal, staged original inspection and zero-write native preview. Placement is deliberately unapproved; PNG, other parts and physical input are not covered.'});

  phase('art-original-traffic-export');
  await freshBlank();
  await click(/^Art batches$/);
  await waitState(() => window.cybersand.controls.some(row => row.options?.includes('Direct JSON')));
  const beforeArt = await snapshot('ux-family-art-before-native-draw');
  check('ux-family-art-uses-existing-local-json-mode', beforeArt.controls.some(row =>
    row.options?.[row.selected] === 'Direct JSON'));
  await click(/^Draw$/);
  await page.waitForFunction(revision => window.cybersand.native.simulation_revision > revision &&
    window.cybersand.controls.some(row => row.type === 'Label' &&
      /^Completed · \d+ checked · [1-9]\d* changed/.test(row.text)),
  beforeArt.native.simulation_revision, limit(90000));
  const drawn = await snapshot('ux-family-art-original-native-draw');
  const nativeResult = drawn.controls.find(row => row.type === 'Label' && /^Completed · \d+ checked/.test(row.text));
  check('ux-family-art-original-direct-json-has-native-result', drawn.native.generation === beforeArt.native.generation &&
    drawn.native.simulation_revision > beforeArt.native.simulation_revision &&
    /0 protected\/outside skipped · 0 refused/.test(nativeResult.text), {status: nativeResult.text});
  await click(/^Traffic…$/);
  const beforePrepared = (await files()).downloads_requested;
  let unexpectedDownloads = 0;
  const countDownload = () => unexpectedDownloads++;
  page.on('download', countDownload);
  try {
    await click(/^Save full JSONL…$/);
    await waitState(() => window.cybersand.controls.some(row => row.text === 'Download prepared JSONL' && !row.disabled));
    await observed((await current()).process_frames);
    const prepared = await snapshot('ux-family-art-prepared-before-download');
    check('ux-family-art-preparation-does-not-imply-browser-download', unexpectedDownloads === 0 &&
      (await files()).downloads_requested === beforePrepared && sameNative(drawn, prepared) &&
      prepared.controls.some(row => row.type === 'Label' &&
        row.text === 'Full redacted session is prepared. Click Download prepared JSONL to save it.'));
    check('ux-family-art-prepared-download-can-be-cancelled-through-original-control',
      prepared.controls.some(row => row.text === 'Cancel export' && !row.disabled));
    await capture('ux-family-art-prepared-download');
    await click(/^Cancel export$/);
    await waitState(() => window.cybersand.controls.some(row => row.text === 'Save full JSONL…' && !row.disabled) &&
      window.cybersand.controls.some(row => row.type === 'Label' && row.text.startsWith('Prepared browser download cancelled.')) &&
      !window.cybersand.controls.some(row => row.text === 'Download prepared JSONL'));
    const cancelled = await snapshot('ux-family-art-prepared-download-cancelled');
    check('ux-family-art-cancel-prepared-export-preserves-native-work-without-downloading',
      unexpectedDownloads === 0 && (await files()).downloads_requested === beforePrepared && sameNative(drawn, cancelled) &&
      cancelled.controls.some(row => row.text === 'Cancel export' && row.disabled),
      {original_status: cancelled.controls.find(row => row.type === 'Label' &&
        row.text.startsWith('Prepared browser download cancelled.')).text});
    await capture('ux-family-art-cancelled-preparation');
    await click(/^Save full JSONL…$/);
    await waitState(() => window.cybersand.controls.some(row => row.text === 'Download prepared JSONL' && !row.disabled));
    await observed((await current()).process_frames);
    const preparedAgain = await snapshot('ux-family-art-prepared-again-before-download');
    check('ux-family-art-can-prepare-again-with-fresh-explicit-download-control',
      unexpectedDownloads === 0 && (await files()).downloads_requested === beforePrepared && sameNative(drawn, preparedAgain) &&
      preparedAgain.controls.some(row => row.text === 'Cancel export' && !row.disabled) &&
      preparedAgain.controls.some(row => row.type === 'Label' &&
        row.text === 'Full redacted session is prepared. Click Download prepared JSONL to save it.'));
    evidence.art_prepared = {downloads_requested_before_explicit_download: beforePrepared,
      cancelled_then_prepared_again: true,
      scope: 'Original UI preparation, cancellation, fresh preparation and explicit download. Native state remains unchanged while the original provider retains the audit source.'};
  } finally { page.off('download', countDownload); }
  const traffic = await download(/^Download prepared JSONL$/, 'ux-art-original-traffic.jsonl');
  const events = traffic.bytes.toString('utf8').trim().split(/\r?\n/).map(line => JSON.parse(line));
  const receipt = events.find(event => event.kind === 'manual_result' &&
    event.data.native_terminal && event.data.result.status === 'completed')?.data.result;
  check('ux-family-art-original-download-retains-native-receipt-with-no-provider-request',
    receipt?.changed > 0 && receipt.refused === 0 && events.every(event => event.kind !== 'request') &&
    sameNative(drawn, await current()), {events: events.length, original_native_receipt: receipt});
  evidence.families.push({family: 'Art redacted traffic', status: 'passed',
    scope: 'Export-only: one ordinary Direct JSON native draw; original audited preparation, ordinary Cancel, fresh preparation, no automatic download, explicit download and original native receipt. There is no browser Art file importer in this route.'});
  await capture('ux-family-art-original-download');
  activePhase.elapsed_ms = performance.now() - started - activePhase.started_ms;
  activePhase.status = 'completed';
  evidence.elapsed_ms = performance.now() - started;
}
