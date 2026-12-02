// WEB-UX-EXPERIMENTS-001: opt-in browser transport and recovery guidance.
// Files remain opaque until the user selects an existing application importer.
// No parser, storage implementation, checkpoint identity or save ACK lives here.
export const MAX_STAGED_BYTES = 64 * 1024 * 1024;
const STAGED_SUFFIXES = ['.cybersand', '.cyspbackup', '.json', '.png'];

export function fileAdmission(file, maximum = MAX_STAGED_BYTES, accept = '') {
  if (!file || typeof file.name !== 'string' || !Number.isSafeInteger(file.size) ||
      typeof file.arrayBuffer !== 'function') return 'Drop one local file.';
  if (file.size < 1) return 'This file is empty. Choose a populated CyberSand document.';
  if (!Number.isSafeInteger(maximum) || maximum < 1 || maximum > MAX_STAGED_BYTES || file.size > maximum) {
    return `This file exceeds this import’s ${Math.min(maximum || MAX_STAGED_BYTES, MAX_STAGED_BYTES)} byte limit.`;
  }
  const name = file.name.toLowerCase();
  if (!STAGED_SUFFIXES.some(suffix => name.endsWith(suffix))) {
    return 'Stage a .cybersand, .cyspbackup, .json or .png file. Other files still use their existing application workflow.';
  }
  if (accept) {
    const types = accept.toLowerCase().split(',').map(value => value.trim()).filter(Boolean);
    const matches = types.some(type => type.startsWith('.') ? name.endsWith(type) :
      type.endsWith('/*') ? String(file.type || '').toLowerCase().startsWith(type.slice(0, -1)) :
        String(file.type || '').toLowerCase() === type);
    if (!matches) return `The import you chose accepts ${accept}. Choose its matching file or a different import command.`;
  }
  return '';
}

export function recoveryAdvice(state, isolated = false) {
  const profile = state?.persistent_areas;
  const capabilities = state?.capabilities;
  const message = String(profile?.message || '');
  const generation = Number.isSafeInteger(profile?.durable_generation) && profile.durable_generation > 0
    ? profile.durable_generation : null;
  const saved = generation === null ? '' : `Last acknowledged save: ${generation}. `;
  const common = {generation, guard: false};
  if (isolated) return {...common, code: 'isolated', title: 'Temporary evaluator session',
    detail: 'This entry cannot open persistent profiles. Download results before closing.'};
  if (profile?.publication_uncertain || profile?.resident_storage_recovery_required) {
    return {...common, code: 'uncertain', guard: true, title: 'Save confirmation is missing',
      detail: saved + 'Keep this tab open. Use the application’s recovery controls before reloading; this panel cannot confirm that save.'};
  }
  if (/open in another browser tab|another tab blocks/i.test(message)) {
    return {...common, code: 'locked', title: 'This profile is open in another tab',
      detail: 'Switch to that tab and use Save & Menu, then retry here. If it already closed, retry here after its owner is released. You can use ordinary Workbench separately. This tab will not take ownership from another tab.'};
  }
  if (!profile?.ready && /incompatible|mismatch|does not match|differs|does not identify/i.test(message) &&
      /runtime|identity|checkpoint|manifest/i.test(message)) {
    return {...common, code: 'incompatible', guard: !!profile?.quarantined, title: 'The checkpoint or profile did not match',
      detail: 'Read the application’s original refusal and use the evaluator that created this checkpoint. Compatibility and threaded profiles are separate; do not change file identities to force a restore.'};
  }
  if (profile?.quarantined || profile?.owner_cleanup_required) {
    return {...common, code: 'recovery', guard: true, title: 'Review recovery before leaving',
      detail: saved + 'Open Persistent areas recovery controls. The last acknowledged checkpoint and the current unsaved work are different states.'};
  }
  if (profile?.busy) return {...common, code: 'busy', guard: true, title: 'A profile operation is running',
    detail: saved + 'Wait for its acknowledgement, or use the application’s Cancel control if offered. Closing now cannot complete a save for you.'};
  if (profile?.resident_clock_dirty || Object.values(profile?.areas || {}).some(area => area?.dirty)) {
    return {...common, code: 'unsaved', guard: true, title: 'Changes need a save',
      detail: saved + 'Use Save & download checkpoint in Persistent areas. Wait for the save acknowledgement, then check your browser’s downloads.'};
  }
  if (profile?.ready && generation !== null) return {...common, code: 'acknowledged', title: 'Last observed save is acknowledged',
    detail: saved + 'The latest application observation reports no unsaved changes. Keep a downloaded checkpoint and its matching evaluator; clearing site data can remove browser saves.'};
  if (capabilities && (!capabilities.secure_context || !capabilities.indexed_db || !capabilities.web_locks ||
      capabilities.storage?.available === false || capabilities.storage?.error)) {
    return {...common, code: 'unavailable', title: 'Browser profile storage is unavailable',
      detail: 'Use HTTPS or localhost with storage allowed, or keep authored-file downloads. This panel cannot enable blocked storage or acknowledge a save.'};
  }
  if (profile) return {...common, code: 'not-ready', title: 'Read the profile’s result in CyberSand',
    detail: saved + 'The profile is not ready. Its existing application controls explain how to retry or return to the launcher.'};
  return {...common, code: 'session', title: 'Keep a file for work you want to retain',
    detail: 'Download an authored start to retain a design. Native checkpoints retain evolved state in Persistent areas. This panel does not track every unsaved authoring control.'};
}

const TRANSFER_PHASES = new Set(['choosing', 'confirming', 'reading', 'delivered', 'cancelled', 'failed']);
const TRANSFER_TERMINAL = new Set(['delivered', 'cancelled', 'failed']);

// Copy only bounded, non-document transport facts. A delayed old request cannot
// overwrite a newer request, and transport delivery is never validation success.
export function transferObservation(previous, event) {
  if (!event || !Number.isSafeInteger(event.request_id) || event.request_id < 1 ||
      !TRANSFER_PHASES.has(event.phase)) return previous;
  const id = previous?.request_id || 0, phase = previous?.phase || 'idle';
  if (event.request_id < id || (event.request_id > id && event.phase !== 'choosing') ||
      (event.request_id === id && TRANSFER_TERMINAL.has(phase))) return previous;
  const allowed = {idle: ['choosing'], choosing: ['confirming', 'reading', 'cancelled', 'failed'],
    confirming: ['choosing', 'reading', 'cancelled', 'failed'], reading: ['delivered', 'cancelled', 'failed']};
  if (event.request_id === id && !allowed[phase]?.includes(event.phase)) return previous;
  const bytes = Number.isSafeInteger(event.bytes) && event.bytes >= 0 && event.bytes <= MAX_STAGED_BYTES
    ? event.bytes : 0;
  return {request_id: event.request_id, phase: event.phase,
    pending: !TRANSFER_TERMINAL.has(event.phase), bytes,
    source: event.source === 'staged' ? 'staged' : 'chooser'};
}

export function mountFilesLab({win = window, doc = document, canvas, host}) {
  if (!host || !canvas) throw new Error('Files LAB needs a host and the application canvas.');
  if (win.CyberSandUXFiles) throw new Error('Files LAB already has an owner.');
  const cleanups = [];
  const canConfirm = typeof doc.createElement('dialog').showModal === 'function';
  let staged = null, offer = null, destroyed = false, guardAttached = false;
  let advice = recoveryAdvice(win.cybersand), observed = null, downloadCount = 0;
  let transfer = {request_id: 0, phase: 'idle', pending: false, bytes: 0, source: 'chooser'};
  let applicationObserved = false;
  let transferMessage = 'Drop one supported file here, then choose its matching import command in CyberSand. Nothing is imported automatically.';
  const listen = (target, name, handler, options) => {
    target.addEventListener(name, handler, options);
    cleanups.push(() => target.removeEventListener(name, handler, options));
  };
  host.classList.add('cyux-files');
  host.innerHTML = `
    <h3>Files and recovery</h3>
    <div class="cyux-files-drop" tabindex="0" role="group" aria-label="Stage one CyberSand file">
      <p><strong>File inbox</strong> · .cybersand · .cyspbackup · .json · .png · up to 64 MiB</p>
      <p class="cyux-files-staged">No file staged.</p>
      <div class="cyux-files-actions">
        <button type="button" data-file-choose>Stage a file…</button>
        <button type="button" data-file-clear disabled>Remove staged file</button>
        <button type="button" data-file-cancel-pending hidden disabled>Cancel file transfer</button>
      </div>
      <p class="cyux-files-transfer" role="status" aria-live="polite"></p>
      <details class="cyux-files-transfer-diagnostics" hidden><summary>File transfer details</summary><p></p></details>
      <details class="cyux-files-application" hidden><summary>Current application messages</summary>
        <p>The application owns validation. These are its latest published messages; they may describe another operation.</p>
        <p class="cyux-files-workbench-message" hidden></p><p class="cyux-files-profile-message" hidden></p>
      </details>
    </div>
    <p class="cyux-files-instructions">After staging, return to CyberSand and choose the intended import: authored start, native checkpoint, Material Audition, Architecture, Strata or the supported Art file workflow. JSON alone does not identify an operation. The chosen importer validates the file.</p>
    <h4 class="cyux-files-recovery-title"></h4>
    <p class="cyux-files-recovery"></p>
    <details><summary>Reload, profiles and downloads</summary>
      <p>For saved profiles, reopen the same evaluator, browser address and port. Compatibility and threaded versions keep independent profiles. Open checkpoint creates a separate copy; Continue imported profile reopens the latest imported copy.</p>
      <p>After a crash or reload, the existing profile loader verifies a complete stored checkpoint. An interrupted save may have committed before this page received confirmation; reopening checks what was retained. Unsaved work may be lost. No save is attempted while a page closes.</p>
      <p>A download request is separate from a saved file. Check the browser’s download list and retain the completed file. A leave-page warning is a convenience: browsers may omit it, and it cannot recover work.</p>
    </details>`;
  const find = selector => host.querySelector(selector);
  const stagedText = find('.cyux-files-staged'), transferText = find('.cyux-files-transfer');
  const clearButton = find('[data-file-clear]'), cancelTransferButton = find('[data-file-cancel-pending]');
  const transferDiagnostics = find('.cyux-files-transfer-diagnostics');
  const applicationMessages = find('.cyux-files-application');
  const workbenchText = find('.cyux-files-workbench-message'), profileText = find('.cyux-files-profile-message');
  const setText = (element, value) => { if (element.textContent !== value) element.textContent = value; };
  const setHidden = (element, value) => { if (element.hidden !== value) element.hidden = value; };
  function renderStaged() {
    setText(stagedText, staged ? `${staged.name} · ${staged.size.toLocaleString()} bytes · awaiting your import choice` : 'No file staged.');
    clearButton.disabled = !staged || !!offer || transfer.pending;
    find('[data-file-choose]').disabled = !!offer || transfer.pending || !canConfirm;
    cancelTransferButton.hidden = !transfer.pending || !!offer;
    cancelTransferButton.disabled = !transfer.pending;
    setText(transferText, transferMessage);
  }
  function tell(message) { transferMessage = message; renderStaged(); }
  function stageFiles(files, items) {
    if (destroyed) return false;
    if (!canConfirm) { tell('This browser cannot show the import confirmation. Use CyberSand’s existing file import controls.'); return false; }
    if (offer || transfer.pending) { tell('Finish or cancel the current import before staging another file.'); return false; }
    const entries = Array.from(items || []);
    if (entries.some(item => item.webkitGetAsEntry?.()?.isDirectory)) {
      tell('Folders cannot be staged. Drop one supported file.'); return false;
    }
    if (!files || files.length !== 1) { tell('Stage exactly one file; multiple files and folders are not imported.'); return false; }
    const error = fileAdmission(files[0]);
    if (error) { tell(error); return false; }
    staged = files[0];
    tell('File staged only. Return to CyberSand and choose the matching import command; you will confirm before its bytes are read.');
    return true;
  }
  const stagingPicker = doc.createElement('input');
  stagingPicker.type = 'file'; stagingPicker.accept = STAGED_SUFFIXES.join(','); stagingPicker.hidden = true;
  host.appendChild(stagingPicker);
  listen(find('[data-file-choose]'), 'click', () => stagingPicker.click());
  listen(stagingPicker, 'change', () => { stageFiles(stagingPicker.files); stagingPicker.value = ''; });
  listen(stagingPicker, 'cancel', () => tell('File staging cancelled. Existing work is unchanged.'));
  listen(clearButton, 'click', () => {
    if (offer || transfer.pending) return;
    staged = null; tell('Staged file removed. No file was imported.');
  });
  listen(cancelTransferButton, 'click', () => {
    if (transfer.pending && win.CyberSandPlatform?.pending?.id === transfer.request_id) {
      win.CyberSandPlatform.cancelImport();
    }
  });
  // The containing browser panel owns Escape-to-close. Other control keys
  // must not bubble into application gameplay listeners.
  listen(host, 'keydown', event => { if (event.key !== 'Escape') event.stopPropagation(); });
  listen(host, 'keyup', event => event.stopPropagation());
  const isFileDrag = event => Array.from(event.dataTransfer?.types || []).includes('Files');
  listen(doc, 'dragover', event => {
    if (!isFileDrag(event)) return;
    event.preventDefault();
    if (event.dataTransfer) event.dataTransfer.dropEffect = offer || transfer.pending ? 'none' : 'copy';
  }, true);
  listen(doc, 'drop', event => {
    if (!isFileDrag(event)) return;
    // Files must not navigate away from a running simulation, even outside the
    // inbox. Ordinary text/link dragging remains owned by the browser.
    event.preventDefault(); event.stopPropagation();
    stageFiles(event.dataTransfer.files, event.dataTransfer.items);
    const details = host.closest('details');
    if (details) details.open = true;
    host.dispatchEvent(new win.CustomEvent('cybersand-ux-open-tools', {
      bubbles: true, detail: {reason: 'file-drop', section: 'files'},
    }));
  }, true);

  function disposeOffer(current) {
    if (offer !== current) return;
    offer = null;
    current.dialog.close(); current.dialog.remove();
    renderStaged();
    if (current.previousFocus?.isConnected) current.previousFocus.focus({preventScroll: true});
  }
  function offerForImport({accept, maximum, onFile, onCancel, onChooseAnother}) {
    if (!staged || destroyed) return null;
    if (offer) throw new Error('Another staged import is still pending.');
    const file = staged, error = fileAdmission(file, maximum, accept);
    const dialog = doc.createElement('dialog');
    dialog.className = 'cyux-files-confirm';
    dialog.setAttribute('aria-labelledby', 'cyux-file-confirm-title');
    dialog.innerHTML = `<h2 id="cyux-file-confirm-title">Use this file for the import you chose?</h2>
      <p class="cyux-file-confirm-name"></p><p class="cyux-file-confirm-types"></p>
      <p class="cyux-file-confirm-detail" role="status"></p>
      <div class="cyux-files-actions"><button type="button" data-file-confirm>Use file for chosen import</button>
      <button type="button" data-file-other>Choose another file…</button>
      <button type="button" data-file-cancel>Cancel import</button></div>`;
    dialog.querySelector('.cyux-file-confirm-name').textContent = `${file.name} · ${file.size.toLocaleString()} bytes`;
    dialog.querySelector('.cyux-file-confirm-types').textContent = `Selected importer accepts: ${accept || 'its validated document format'}; limit ${maximum.toLocaleString()} bytes.`;
    dialog.querySelector('.cyux-file-confirm-detail').textContent = error ||
      'You selected the import command in CyberSand. Confirm that this file belongs to that operation. The application will validate it before adoption; a matching extension is not validation.';
    const confirm = dialog.querySelector('[data-file-confirm]');
    confirm.disabled = !!error;
    const other = dialog.querySelector('[data-file-other]');
    other.hidden = typeof onChooseAnother !== 'function';
    const current = {dialog, previousFocus: doc.activeElement, reading: false, error};
    offer = current;
    const cancel = () => {
      if (offer !== current) return;
      tell(current.reading ? 'Import cancelled. Any unfinished browser read will be discarded.' : 'Import cancelled. The staged file is still available for a different import command.');
      disposeOffer(current); onCancel();
    };
    dialog.addEventListener('cancel', event => { event.preventDefault(); cancel(); });
    dialog.addEventListener('keydown', event => event.stopPropagation());
    dialog.addEventListener('keyup', event => event.stopPropagation());
    dialog.querySelector('[data-file-cancel]').addEventListener('click', cancel);
    other.addEventListener('click', () => {
      if (offer !== current || current.reading || typeof onChooseAnother !== 'function') return;
      disposeOffer(current);
      tell('Choose another file for this import. The staged file stays in the inbox.');
      onChooseAnother();
    });
    confirm.addEventListener('click', () => {
      if (offer !== current || current.reading || error) return;
      current.reading = true; confirm.disabled = true; other.disabled = true; staged = null;
      dialog.querySelector('.cyux-file-confirm-detail').textContent = 'Reading the selected file. Cancel discards a late result; validation then belongs to the application.';
      tell('The selected importer is handling this request. Its validation result appears in CyberSand.');
      onFile(file);
    });
    // Native <dialog> supplies focus containment, Escape and an accessible modal
    // only for this explicitly selected import, never for onboarding.
    doc.body.appendChild(dialog);
    try { dialog.showModal(); }
    catch (error) {
      offer = null; dialog.remove(); renderStaged();
      throw new Error('The browser could not show file confirmation. Remove the staged file and use the normal file chooser.');
    }
    renderStaged();
    return {cancel: () => disposeOffer(current)};
  }

  function importTransport(event) {
    if (destroyed) return;
    const next = transferObservation(transfer, event);
    if (next === transfer) return;
    transfer = next;
    if (transfer.phase === 'choosing' || transfer.phase === 'confirming') {
      applicationObserved = false;
      applicationMessages.hidden = true;
    }
    const detail = transfer.phase === 'failed' ? String(event.detail || '').slice(0, 1000) : '';
    transferDiagnostics.hidden = !detail;
    setText(transferDiagnostics.querySelector('p'), detail);
    const messages = {
      choosing: staged ? 'Choose a file for this import. The staged file remains in the inbox.' : 'Choose a file using the browser picker. Nothing has been sent to the application.',
      confirming: offer?.error || 'Review the staged file for the import you selected. Its contents have not been read.',
      reading: 'Reading the selected file. Cancel discards a late result before it can reach the application.',
      delivered: 'File sent to the selected application importer. Transport is complete; check CyberSand for its validation result.',
      cancelled: staged ? 'Import cancelled. The staged file is still available for a different import command.' : 'Import cancelled. No file was sent to the application; any unfinished read will be discarded.',
      failed: 'The browser could not finish this file transfer. No file was sent to the application. Retry the import or choose another file.',
    };
    tell(messages[transfer.phase]);
  }
  function observeApplicationMessages(state) {
    if (transfer.phase !== 'delivered') return;
    applicationObserved = true;
    const workbench = typeof state?.workbench?.message === 'string' ? state.workbench.message.slice(0, 1000) : '';
    const profile = typeof state?.persistent_areas?.message === 'string' ? state.persistent_areas.message.slice(0, 1000) : '';
    setText(workbenchText, workbench ? 'Workbench: ' + workbench : '');
    setText(profileText, profile ? 'Persistent areas: ' + profile : '');
    setHidden(workbenchText, !workbench); setHidden(profileText, !profile);
    setHidden(applicationMessages, !workbench && !profile);
  }

  function beforeUnload(event) {
    // The observer is deliberately not a save API. Re-evaluate its latest copy,
    // without flushing storage or starting asynchronous work during navigation.
    if (!recoveryAdvice(win.cybersand, win.CyberSandGoblinBootstrap?.isolated_memfs === true).guard) return;
    event.preventDefault(); event.returnValue = '';
  }
  function observe(state) {
    if (destroyed) return;
    observed = state;
    advice = recoveryAdvice(state, win.CyberSandGoblinBootstrap?.isolated_memfs === true);
    if (advice.guard !== guardAttached) {
      if (advice.guard) win.addEventListener('beforeunload', beforeUnload);
      else win.removeEventListener('beforeunload', beforeUnload);
      guardAttached = advice.guard;
    }
    setText(find('.cyux-files-recovery-title'), advice.title);
    setText(find('.cyux-files-recovery'), advice.detail);
    if (host.dataset.profileStatus !== advice.code) host.dataset.profileStatus = advice.code;
    observeApplicationMessages(state);
  }
  function downloadRequested(name, bytes) {
    if (destroyed) return;
    downloadCount += 1;
    tell(`Download requested: ${String(name).slice(0, 180)} (${Number.isSafeInteger(bytes) && bytes >= 0 ? bytes.toLocaleString() : '?'} bytes). Check your browser’s downloads; this page cannot confirm a completed file.`);
    // The containing panel may be closed. Announce only this user-triggered
    // request, without putting a filename or document data into the event.
    host.dispatchEvent(new win.CustomEvent('cybersand-ux-download-requested', {bubbles: true}));
  }
  const snapshot = () => ({schema: 'cybersand-web-ux-files-v1', staged: !!staged,
    staged_bytes: staged?.size || 0, import_pending: !!offer, reading: !!offer?.reading,
    recovery: {...advice}, leave_warning_attached: guardAttached, downloads_requested: downloadCount,
    observer_available: !!observed, transfer: {...transfer}, application_message_observed: applicationObserved,
    scope: 'Optional transport and latest-observation guidance. File validation, atomic saves and recovery remain application-owned; no download completion or crash recovery guarantee.'});
  function destroy() {
    if (destroyed) return;
    if (offer) {
      const current = offer;
      disposeOffer(current);
      win.CyberSandPlatform?.cancelImport();
    }
    destroyed = true; staged = null;
    win.removeEventListener('beforeunload', beforeUnload); guardAttached = false;
    for (const cleanup of cleanups.splice(0)) cleanup();
    if (win.CyberSandUXFiles === api) delete win.CyberSandUXFiles;
    host.replaceChildren();
  }
  listen(win, 'pagehide', () => {
    const pending = !!offer || (transfer.pending && win.CyberSandPlatform?.pending?.id === transfer.request_id);
    const heldFile = !!staged;
    if (pending) win.CyberSandPlatform?.cancelImport();
    win.removeEventListener('beforeunload', beforeUnload); guardAttached = false;
    staged = null;
    if (pending || heldFile) tell('The file inbox was cleared when this page was left. Choose the file again before importing.');
  });
  listen(win, 'pageshow', () => { observe(win.cybersand); renderStaged(); });
  const api = Object.freeze({offerForImport, importTransport, observe, downloadRequested, snapshot, destroy});
  win.CyberSandUXFiles = api;
  if (!canConfirm) transferMessage = 'This browser cannot show the import confirmation. Use CyberSand’s existing file import controls.';
  observe(win.cybersand); renderStaged();
  return {snapshot, destroy};
}
