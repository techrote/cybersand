import {performance} from 'node:perf_hooks';
import {checkUXRecovery} from './persistent_backup_scenarios.mjs';

// Test-only callback boundary. The original store commits normally; this probe
// withholds one completed transaction receipt before Godot can acknowledge it.
// It never writes IndexedDB, changes a checkpoint, or supplies a substitute ACK.
export function installAcknowledgementProbe() {
  const api = window.CyberSandPersistent;
  if (!api?.bind || !api.open || window.__cyuxAckProbe) throw new Error('ACK probe requires one existing browser-store bridge.');
  const probe = {armed_revision: null, held: false, completed: false, error: '',
    callback_delivered: false, received: 0, forwarded: 0, capture: null};
  window.__cyuxAckProbe = probe;
  const keys = new Map(), originalBind = api.bind, originalOpen = api.open;
  const decodeContainer = (buffer, magic, metadataLimit, nativeLimit) => {
    if (!(buffer instanceof ArrayBuffer) || buffer.byteLength < 52 || buffer.byteLength > 64*1024*1024) {
      throw new Error('Observed container exceeds its original byte bounds.');
    }
    const bytes = new Uint8Array(buffer), view = new DataView(buffer);
    const metadata = view.getUint32(12,true), native = view.getUint32(16,true);
    if (new TextDecoder().decode(bytes.subarray(0,7)) !== magic || bytes[7] !== 0 ||
        view.getUint32(8,true) !== 1 || metadata < 1 || metadata > metadataLimit ||
        native > nativeLimit || 52+metadata+native !== bytes.length) {
      throw new Error('Observed container does not have the original bounded envelope.');
    }
    return {bytes, metadata: bytes.subarray(52,52+metadata), native: bytes.subarray(52+metadata),
      payload: bytes.subarray(52), checksum: bytes.subarray(20,52)};
  };
  const manifestFrom = buffer => JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(
    decodeContainer(buffer,'CYSPROF',262144,0).metadata));
  const hex = bytes => Array.from(bytes,byte=>byte.toString(16).padStart(2,'0')).join('');
  const digest = async bytes => hex(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)));
  const readCommitted = key => new Promise((resolve,reject) => {
    const request = indexedDB.open('cybersand-native-profiles-v1',1);
    request.onupgradeneeded = () => { request.transaction.abort(); reject(new Error('Existing profile database was unavailable.')); };
    request.onerror = () => reject(request.error || new Error('Could not read the committed profile.'));
    request.onblocked = () => reject(new Error('Read-only probe was blocked.'));
    request.onsuccess = () => {
      const db=request.result, tx=db.transaction('profiles','readonly'), read=tx.objectStore('profiles').get(key);
      let result;
      read.onsuccess=()=>{result=read.result;};
      tx.oncomplete=()=>{db.close();resolve(result);};
      tx.onabort=()=>{db.close();reject(tx.error || new Error('Read-only probe aborted.'));};
      tx.onerror=()=>{};
    };
  });
  const capture = async (id, token, reply, expectedManifest) => {
    const value = await readCommitted(keys.get(id));
    if (!value || value.schema !== 1 || value.generation !== reply.generation ||
        !Array.isArray(value.files) || value.files.length > 64 ||
        value.files.reduce((sum,file)=>sum+(file.bytes?.byteLength || 0),0) > 128*1024*1024) {
      throw new Error('Read-only database record differs from the completed transaction receipt.');
    }
    const files = new Map(value.files.map(file=>[file.name,file.bytes]));
    const current = decodeContainer(files.get('current.cypm'),'CYSPROF',262144,0);
    const manifest = manifestFrom(files.get('current.cypm'));
    if (JSON.stringify(manifest) !== JSON.stringify(expectedManifest)) throw new Error('Current manifest changed before the read-only probe.');
    const areas = {};
    for (const id of ['a','b','c']) {
      const record = manifest.areas?.[id];
      if (!record || typeof record.blob !== 'string' || record.blob.length > 128) throw new Error('Missing bounded native area record.');
      const area = decodeContainer(files.get(record.blob),'CYSAREA',8*1024*1024,32*1024*1024);
      areas[id] = {record: {native_sha256:record.native_sha256,physical_hash:record.physical_hash,
        completed_tick:record.completed_tick}, blob:record.blob, bytes:area.bytes.length,
        envelope_sha256:await digest(area.bytes), manifest_envelope_sha256:record.sha256,
        native_payload_sha256:await digest(area.native),
        payload_checksum:await digest(area.payload), envelope_checksum:hex(area.checksum)};
    }
    probe.capture = {receipt:reply, callback_token:token, callback_delivered:false,
      database_generation:value.generation, files:value.files.length,
      current:{bytes:current.bytes.length,sha256:await digest(current.bytes),
        payload_checksum:await digest(current.payload),envelope_checksum:hex(current.checksum)},
      manifest:{revision:manifest.revision,session_id:manifest.session_id,
        compatibility:manifest.compatibility,active_area:manifest.active_area}, areas};
    probe.completed = true;
  };
  api.open = function(id,token,key) {
    if (keys.size >= 8 && !keys.has(id)) throw new Error('ACK probe session bound exceeded.');
    keys.set(id,key); return originalOpen.call(api,id,token,key);
  };
  api.bind = function(id,callback) {
    return originalBind.call(api,id,function(token,text) {
      probe.received++;
      const reply = JSON.parse(text);
      if (probe.armed_revision !== null && !probe.held && reply.ok &&
          Number.isFinite(reply.transaction_ms)) {
        try {
          const manifest = manifestFrom(api.readBuffer(id,'current.cypm'));
          if (manifest.revision > probe.armed_revision) {
            probe.held = true;
            capture(id,token,reply,manifest).catch(error=>{probe.error=String(error);});
            return;
          }
        } catch(error) { probe.error=String(error); }
      }
      probe.forwarded++; return callback.call(this,token,text);
    });
  };
}

// Exercise real product entry, refusal, save and retry actions in two independent
// WASM VMs sharing one origin. The original owner/refusal phases use ordinary
// controls only. The final separately labelled reload phase holds one original
// completed-store callback; it never changes stored records or invents an ACK.
export async function runPersistenceAdversarialScenarios({
  page, context, url, report, output, deadline, clickControl, setPaused,
  waitState, snapshot, capture, check, setPhase,
}) {
  const begun = performance.now();
  const bound = (maximum = 120000) => Math.min(deadline(), maximum);
  const uxEnabled = new URL(page.url() || url).searchParams.get('web_ux') === '1';
  const uxRecovery = (target, label, expected, visible = false) => checkUXRecovery({
    page: target, enabled: uxEnabled, report, check, label, expected, visible, timeout: bound()});
  const terminal = async target => target.waitForFunction(() => {
    const state = window.cybersand?.persistent_areas;
    return state && (!state.busy || state.quarantined);
  }, null, {timeout: bound(), polling: 250});
  const launcher = async target => target.waitForFunction(() =>
    window.cybersand?.scene?.endsWith('feature_launcher.tscn') &&
    window.cybersand.process_frames > 4,
  null, {timeout: bound(), polling: 250});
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
    await uxRecovery(target, label, 'unsaved');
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
    await uxRecovery(target, label, 'acknowledged');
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
  // Keep launch diagnostics bounded and observational. HTTP refusal responses
  // (for example 503) complete normally and do not emit requestfailed.
  const transport = {limit: 64, observed_requests: 0, omitted_requests: 0, requests: []};
  const requestRows = new WeakMap();
  const requestStarted = request => {
    const row = {id: ++transport.observed_requests,
      url: request.url().slice(0,2048), method: request.method(),
      resource_type: request.resourceType(), started_ms: performance.now() - begun};
    requestRows.set(request,row);
    transport.requests.push(row);
    if (transport.requests.length > transport.limit) {
      transport.requests.shift(); transport.omitted_requests++;
    }
  };
  const responseReceived = response => {
    const row = requestRows.get(response.request());
    if (!row) return;
    const headers = response.headers();
    Object.assign(row,{response_ms: performance.now() - begun,
      status: response.status(), status_text: response.statusText().slice(0,128),
      from_service_worker: response.fromServiceWorker(),
      content_type: String(headers['content-type'] || '').slice(0,256),
      content_length: String(headers['content-length'] || '').slice(0,64)});
  };
  const requestFinished = request => {
    const row = requestRows.get(request);
    if (row) row.completed_ms = performance.now() - begun;
  };
  const requestFailed = request => {
    const row = requestRows.get(request);
    if (row) Object.assign(row,{failed_ms: performance.now() - begun,
      failure: String(request.failure()?.errorText || 'Unknown failure').slice(0,1024)});
  };
  contender.on('request',requestStarted);
  contender.on('response',responseReceived);
  contender.on('requestfinished',requestFinished);
  contender.on('requestfailed',requestFailed);
  report.contender_launch = {activated: false, observations: [], transport};
  const observeContenderLaunch = async label => {
    let timer;
    try {
      const state = await Promise.race([
        contender.evaluate(() => {
          const loader = id => {
            const element = document.getElementById(id);
            if (!element) return null;
            const style = getComputedStyle(element);
            const result = {hidden: element.hidden, display: style.display,
              visibility: style.visibility, text: String(element.textContent || '').slice(0,2048)};
            if (element instanceof HTMLProgressElement) Object.assign(result,{
              value: element.hasAttribute('value') ? element.value : null,
              max: element.max, position: element.position});
            return result;
          };
          let runtime = null;
          try {
            const active = typeof engine === 'undefined' ? null : engine?.rtenv;
            const pool = active?.PThread;
            runtime = {present: !!active, wasm_linear_memory_bytes: active?.HEAPU8?.buffer?.byteLength ?? null,
              called_run: typeof active?.calledRun === 'boolean' ? active.calledRun : null,
              runtime_initialized: typeof active?.runtimeInitialized === 'boolean' ? active.runtimeInitialized : null,
              pthread_pool: pool ? {running: pool.runningWorkers?.length ?? null,
                unused: pool.unusedWorkers?.length ?? null, finished: pool.finishedThreads?.size ?? null,
                pthreads: Object.keys(pool.pthreads || {}).length} : null};
          } catch (error) { runtime = {error: String(error).slice(0,512)}; }
          const observer = window.__cybersandBrowser;
          return {ready_state: document.readyState,
            visibility: document.visibilityState, focused: document.hasFocus(),
            cross_origin_isolated: window.crossOriginIsolated,
            shared_array_buffer: typeof SharedArrayBuffer === 'function',
            hardware_concurrency: navigator.hardwareConcurrency,
            scene: window.cybersand?.scene || null,
            process_frames: window.cybersand?.process_frames ?? null,
            native_available: window.cybersand?.capabilities?.native_available ?? null,
            bootstrap_refusal: String(window.CyberSandUXBootstrap?.refusal || '').slice(0,512),
            loader: Object.fromEntries(['status','status-splash','status-progress','status-notice'].map(id=>[id,loader(id)])),
            runtime, workers: observer ? {created: observer.workers_created,
              active: observer.workers_active, errors: observer.worker_errors.slice(-64).map(value=>String(value).slice(0,512)),
              recent_creations: observer.worker_create_events.slice(-64).map(row=>({
                time_ms: row.time_ms, name: String(row.name || '').slice(0,128),
                native_probe_terminal: row.native_probe_terminal === true,
                residency_probe_terminal: row.residency_probe_terminal === true,
                memory_probe_terminal: row.memory_probe_terminal === true})),
              memory_samples: observer.memory_samples.slice(-2).map(row=>({time_ms: row.time_ms,
                wasm_linear_memory_bytes: row.wasm_linear_memory_bytes,
                scene: row.scene === null ? null : String(row.scene).slice(0,512),
                generation: row.generation})), raf_samples: observer.raf.length} : null,
            worker_count_scope: 'Created minus explicit terminate; separate from PThread running/unused metadata.',
            resources: performance.getEntriesByType('resource').slice(-64).map(entry=>({
              name: entry.name.slice(0,2048), initiator_type: entry.initiatorType,
              start_ms: entry.startTime, duration_ms: entry.duration,
              response_end_ms: entry.responseEnd, response_status: entry.responseStatus ?? null,
              transfer_bytes: entry.transferSize, encoded_bytes: entry.encodedBodySize,
              decoded_bytes: entry.decodedBodySize})),
            visible_text: String(document.body?.innerText || '').slice(0,1024)};
        }),
        new Promise((_,reject) => { timer = setTimeout(() =>
          reject(new Error('Contender launch diagnostic exceeded its five-second bound.')),bound(5000)); }),
      ]);
      report.contender_launch.observations.push({label,elapsed_ms:performance.now()-begun,...state});
    } catch (error) {
      report.contender_launch.observations.push({label,error:String(error).slice(0,1024)});
    } finally { clearTimeout(timer); }
  };
  try {
    // Headed multi-tab runs must explicitly activate the tab whose native
    // launcher is awaited. A new Page alone does not assert that it is visible.
    await contender.bringToFront();
    report.contender_launch.activated = true;
    await contender.goto(contenderUrl.toString(), {waitUntil: 'load', timeout: bound()});
    await observeContenderLaunch('navigated');
    await launcher(contender);
    await observeContenderLaunch('launcher-ready');
  } catch (error) {
    await observeContenderLaunch('launcher-failed');
    throw error;
  } finally {
    contender.off('request',requestStarted);
    contender.off('response',responseReceived);
    contender.off('requestfinished',requestFinished);
    contender.off('requestfailed',requestFailed);
    transport.stopped_ms = performance.now() - begun;
  }
  await uxRecovery(contender, 'contender-lab-mounted', 'session');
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
  await uxRecovery(contender, 'contender-open-refused', 'locked', true);
  await capture('03-contender-informative-refusal', contender);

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
  await uxRecovery(page, 'exclusive-owner-released-through-menu', 'session');

  setPhase('persistent-contender-retry');
  await contender.bringToFront();
  const beforeRetry = await contender.evaluate(() => window.cybersand.process_frames);
  await clickControl(/^Retry safely$/, contender);
  await contender.waitForFunction(frame => {
    const state = window.cybersand;
    return state?.process_frames > frame && state.persistent_areas?.ready &&
      !state.persistent_areas.busy;
  }, beforeRetry, {timeout: bound(), polling: 250});
  await setPaused(true, contender);
  const adopted = await snapshot('contender-retry-restored-native-profile', contender);
  check('released-profile-opens-in-original-contending-tab', !adopted.persistent_areas.quarantined &&
    adopted.persistent_areas.session_id === finalSaved.persistent_areas.session_id &&
    adopted.persistent_areas.durable_generation >= finalSaved.persistent_areas.durable_generation,
  {session_id: adopted.persistent_areas.session_id,
    durable_generation: adopted.persistent_areas.durable_generation});
  const adoptedRecords = retained(adopted);
  await uxRecovery(contender, 'contender-retry-restored-native-profile', 'ready');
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
  const warning = 'WARNING: PERSISTENT_AREAS_REFUSED: This persistent profile is open in another browser tab.';
  const warningIndices = contenderConsole.flatMap((item, index) => item.text === warning ? [index] : []);
  const warningIndex = warningIndices.length === 1 ? warningIndices[0] : -1;
  const warningStack = contenderConsole[warningIndex + 1];
  check('contender-reports-only-the-expected-refusal-warning', warningIndex >= 0 &&
    /^\s+at: push_warning \(core\/variant\/variant_utility\.cpp:\d+\)$/.test(warningStack?.text || ''),
  {matching_warning_count: warningIndices.length});
  report.expected_refusal_messages = [contenderConsole[warningIndex], warningStack];
  for (const item of report.expected_refusal_messages) item.expected_refusal = true;
  const errors = contenderConsole.filter(item => item.type === 'error' &&
    !item.expected_refusal && !/favicon\.ico.*404/.test(item.text));
  check('contender-has-no-runtime-exceptions', contenderErrors.length === 0,
    {errors: contenderErrors});
  check('contender-has-no-engine-errors', errors.length === 0, {errors});
  report.persistence_adversarial = {
    schema: 'cybersand-browser-exclusive-profile-v1',
    elapsed_ms: performance.now() - begun,
    scope: 'Two ordinary application VMs sharing the same browser origin; real UI refusal, continued native progression, acknowledged save, lease release, safe retry and exact native checkpoint transfer.',
    initial_owner: {session_id: saved.persistent_areas.session_id,
      generation: saved.persistent_areas.durable_generation, records: originalRecords},
    transferred_records: finalRecords,
    restored_records: adoptedRecords,
  };

  setPhase('persistent-pre-ack-reload-prepare');
  await page.bringToFront();
  await page.evaluate(installAcknowledgementProbe);
  await clickControl(/^Persistent areas/,page);
  await terminal(page);
  await setPaused(true,page);
  const beforeAck = await advance(page,'pre-ack-owner-dirty');
  await page.evaluate(revision=>{window.__cyuxAckProbe.armed_revision=revision;},
    beforeAck.persistent_manifest.revision);
  await clickControl(/^Save all areas$/,page);
  await page.waitForFunction(()=>window.__cyuxAckProbe.completed||window.__cyuxAckProbe.error,
    null,{timeout:bound(),polling:100});
  const probe = await page.evaluate(()=>({held:__cyuxAckProbe.held,completed:__cyuxAckProbe.completed,
    error:__cyuxAckProbe.error,received:__cyuxAckProbe.received,forwarded:__cyuxAckProbe.forwarded,
    callback_delivered:__cyuxAckProbe.callback_delivered,capture:__cyuxAckProbe.capture}));
  report.persistence_pre_ack_reload = {schema:'cybersand-web-pre-ack-reload-v1',
    scope:'A test-only wrapper withholds one original completed IndexedDB transaction callback before Godot receives it. Original storage bytes and validators are unchanged; independent readonly IndexedDB inspection captures exact committed envelopes. Deliberate navigation is not abrupt process death or power-loss testing.',
    previous_application_generation:beforeAck.persistent_areas.durable_generation,
    probe,dialogs:[],restored:null};
  check('pre-ack-probe-holds-one-real-completed-store-receipt',probe.held&&probe.completed&&!probe.error&&
    !probe.callback_delivered&&probe.received-probe.forwarded===1&&probe.capture?.receipt?.ok===true&&
    probe.capture.receipt.generation===probe.capture.database_generation&&
    probe.capture.manifest.revision===beforeAck.persistent_areas.durable_generation+1,
    {probe});
  const committed = probe.capture;
  check('pre-ack-readonly-database-manifest-has-original-envelope-checksum',
    committed.current.payload_checksum===committed.current.envelope_checksum&&
    /^[a-f0-9]{64}$/.test(committed.current.sha256),{current:committed.current});
  for(const id of ['a','b','c']){
    const area=committed.areas[id];
    check('pre-ack-committed-native-envelope-identity-'+id,
      area.envelope_sha256===area.manifest_envelope_sha256&&
      area.native_payload_sha256===area.record.native_sha256&&
      area.payload_checksum===area.envelope_checksum,{area});
  }
  await page.waitForFunction(()=>window.cybersand?.persistent_areas?.busy,null,{timeout:bound(),polling:100});
  const awaitingAck = await snapshot('pre-ack-committed-but-not-acknowledged',page);
  check('pre-ack-application-keeps-previous-generation-while-receipt-is-held',
    awaitingAck.persistent_areas.busy&&!awaitingAck.persistent_areas.publication_uncertain&&
    awaitingAck.persistent_areas.durable_generation===beforeAck.persistent_areas.durable_generation&&
    JSON.stringify(retained(awaitingAck))===JSON.stringify(retained(beforeAck)),
    {application_generation:awaitingAck.persistent_areas.durable_generation,
      committed_manifest_revision:committed.manifest.revision,
      committed_database_generation:committed.database_generation});
  await uxRecovery(page,'pre-ack-committed-but-not-acknowledged','busy',true);
  await capture('05-pre-ack-save-awaiting-confirmation',page);

  // A real navigation creates a fresh WASM VM. Prompt delivery is recorded,
  // never assumed: the strict real beforeunload prompt gate is in Files fixture.
  const dialogTasks=[];
  const onDialog=dialog=>{
    report.persistence_pre_ack_reload.dialogs.push({type:dialog.type(),message:dialog.message()});
    dialogTasks.push(dialog.type()==='beforeunload'?dialog.accept():dialog.dismiss());
  };
  page.on('dialog',onDialog);
  setPhase('intentional-reload');
  const reloadUrl=new URL(page.url());
  for(const key of ['web_native_test','web_residency_test','web_memory_test','web_performance_test'])reloadUrl.searchParams.delete(key);
  try {
    await page.goto(reloadUrl.toString(),{waitUntil:'load',timeout:bound()});
    await launcher(page);
    await Promise.all(dialogTasks);
  } finally { page.off('dialog',onDialog); }
  check('pre-ack-navigation-discards-old-probe-and-VM',
    await page.evaluate(()=>!window.__cyuxAckProbe)&&
    report.persistence_pre_ack_reload.dialogs.every(dialog=>dialog.type==='beforeunload'),
    {dialogs:report.persistence_pre_ack_reload.dialogs,
      scope:'Prompt presence is browser-dependent; old VM retirement and native recovery are the gates.'});
  await uxRecovery(page,'pre-ack-fresh-launcher','session');
  setPhase('persistent-pre-ack-reopen');
  await clickControl(/^Persistent areas/,page);
  await terminal(page);
  await setPaused(true,page);
  const recovered=await snapshot('pre-ack-native-profile-reopened',page);
  // Original _restore_target startup publishes the validated candidate, then
  // its active selection. Both are real atomic commits before readiness; they
  // advance metadata by exactly two without changing these checkpoint bytes.
  const expectedRestoredRevision=committed.manifest.revision+2;
  const restoreOperation=recovered.persistent_areas.operation;
  check('pre-ack-reopen-accepts-complete-committed-manifest-through-original-loader',
    recovered.persistent_areas.ready&&!recovered.persistent_areas.quarantined&&
    recovered.persistent_areas.durable_generation===expectedRestoredRevision&&
    recovered.persistent_manifest.revision===expectedRestoredRevision&&
    recovered.persistent_areas.session_id===committed.manifest.session_id&&
    recovered.persistent_manifest.active_area===committed.manifest.active_area&&
    recovered.persistent_manifest.compatibility===committed.manifest.compatibility&&
    restoreOperation?.kind==='open'&&restoreOperation.native_ticks_executed===0&&
    restoreOperation.plan_source_debt_ticks===0&&
    restoreOperation.plan_source_native_tick===committed.areas[committed.manifest.active_area].record.completed_tick&&
    !recovered.native.failed,
    {restored_generation:recovered.persistent_areas.durable_generation,
      committed_manifest:committed.manifest,expected_restored_revision:expectedRestoredRevision,
      startup_publications:['validated-candidate','active-selection'],restore_operation:restoreOperation});
  for(const id of ['a','b','c']){
    const before=committed.areas[id].record,after=retained(recovered)[id];
    check('pre-ack-reload-preserves-exact-committed-native-checkpoint-'+id,
      JSON.stringify(before)===JSON.stringify(after),{before,after});
  }
  report.persistence_pre_ack_reload.restored={generation:recovered.persistent_areas.durable_generation,
    records:retained(recovered),native:recovered.native};
  await uxRecovery(page,'pre-ack-native-profile-reopened','ready');
  await advance(page,'pre-ack-recovered-owner');
  await save(page,'pre-ack-recovered-owner-save');
  await clickControl(/^Save & Menu$/,page);
  await launcher(page);
  await uxRecovery(page,'pre-ack-recovered-owner-released','session');
}
