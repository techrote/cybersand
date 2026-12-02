import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {performance} from 'node:perf_hooks';

// Observe the opt-in shell alongside the original application state. This helper
// never calls its observer, persistence API or native commands.
export async function checkUXRecovery({page,enabled,report,check,label,expected,timeout,visible=false}) {
  if(!enabled)return;
  await page.waitForFunction(code=>{
    const lab=window.CyberSandUX?.snapshot?.(),files=lab?.files;
    return lab?.schema==='cybersand-web-ux-lab-v1'&&files?.observer_available&&
      (code==='ready'?['acknowledged','unsaved'].includes(files.recovery?.code):files.recovery?.code===code);
  },expected,{timeout,polling:250});
  const panel=page.locator('#cybersand-ux-panel');
  const opened=visible&&!await panel.isVisible();
  if(opened)await page.locator('#cybersand-ux-open').click({timeout});
  if(visible)await page.locator('#cybersand-ux-tab-files').click({timeout});
  const observed=await page.evaluate(()=>{
    const lab=window.CyberSandUX.snapshot(),profile=window.cybersand?.persistent_areas;
    return {opt_in:new URL(location.href).searchParams.get('web_ux')==='1',
      source:lab.application_source,profile:lab.profile,launch:lab.launch,files:lab.files,
      application:profile?{ready:profile.ready,busy:profile.busy,
        generation:profile.durable_generation,
        dirty:!!profile.resident_clock_dirty||Object.values(profile.areas||{}).some(area=>area?.dirty),
        recovery_required:!!(profile.quarantined||profile.publication_uncertain||
          profile.resident_storage_recovery_required||profile.owner_cleanup_required),message:profile.message}:null,
      rendered:{code:document.getElementById('cybersand-ux-files-host')?.dataset.profileStatus,
        title:document.querySelector('.cyux-files-recovery-title')?.textContent,
        detail:document.querySelector('.cyux-files-recovery')?.textContent}};
  });
  const application=observed.application,recovery=observed.files.recovery;
  // Restoring a saved profile may resume native play before the harness pauses
  // it. Its actual dirty flags decide whether the current RAM state is saved.
  const code=expected==='ready'?(application?.dirty?'unsaved':'acknowledged'):expected;
  const healthy=application?.ready&&!application.busy&&!application.recovery_required;
  const phase=code==='session'?!application:code==='locked'?
    application&&!application.ready&&!application.busy&&/open in another browser tab/i.test(application.message):
    code==='busy'?application?.busy&&!application.recovery_required:
    healthy&&(code==='unsaved'?application.dirty:code==='acknowledged'&&!application.dirty&&application.generation>0);
  const generation=Number.isSafeInteger(application?.generation)&&application.generation>0?application.generation:null;
  check(label+'-ux-recovery-matches-application',observed.opt_in&&
    observed.source===report.build_info.source_commit&&observed.profile===report.build_info.profile&&
    observed.launch==='ready'&&phase&&recovery.code===code&&recovery.generation===generation&&
    recovery.guard===(code==='unsaved'||code==='busy')&&observed.files.leave_warning_attached===recovery.guard&&
    observed.rendered.code===code&&observed.rendered.title===recovery.title&&
    observed.rendered.detail===recovery.detail,{expected:code,...observed});
  if(visible&&code==='locked')check(label+'-ux-release-and-retry-guidance-visible',
    await page.locator('.cyux-files-recovery-title').isVisible()&&
    await page.locator('.cyux-files-recovery').isVisible()&&
    /another tab/i.test(observed.rendered.title)&&/Save & Menu/.test(observed.rendered.detail)&&
    /retry here/i.test(observed.rendered.detail)&&/will not take ownership/i.test(observed.rendered.detail),
    {title:observed.rendered.title,detail:observed.rendered.detail});
  if(visible&&code==='busy')check(label+'-ux-pending-acknowledgement-guidance-visible',
    await page.locator('.cyux-files-recovery-title').isVisible()&&
    await page.locator('.cyux-files-recovery').isVisible()&&
    /operation is running/i.test(observed.rendered.title)&&/acknowledgement/i.test(observed.rendered.detail)&&
    /Closing now cannot complete a save/i.test(observed.rendered.detail),
    {title:observed.rendered.title,detail:observed.rendered.detail});
  if(opened)await page.locator('#cybersand-ux-focus').click({timeout});
}

// Original native checkpoint transport, exercised through product buttons,
// downloads and file choosers. Page evaluation only observes application state.
export async function runPersistentBackupScenarios({page,report,output,deadline,
  clickControl,setPaused,snapshot,capture,check,setPhase}) {
  const begun=performance.now();
  const limit=(maximum=180000)=>({timeout:Math.min(deadline(),maximum),polling:250});
  const current=()=>page.evaluate(()=>window.cybersand);
  const uxEnabled=new URL(page.url()).searchParams.get('web_ux')==='1';
  const uxRecovery=(label,expected)=>checkUXRecovery({page,enabled:uxEnabled,report,check,
    label,expected,timeout:limit().timeout});
  const records=state=>Object.fromEntries(['a','b','c'].map(id=>{
    const row=state.persistent_manifest?.areas?.[id]||{};
    return [id,{native_sha256:row.native_sha256,physical_hash:row.physical_hash,completed_tick:row.completed_tick}];
  }));
  const sameRecords=(before,after,label)=>{
    for(const id of ['a','b','c'])check(label+'-'+id,
      /^[a-f0-9]{64}$/.test(before[id]?.native_sha256||'')&&
      JSON.stringify(before[id])===JSON.stringify(after[id]),{before:before[id],after:after[id]});
  };
  async function ready(label) {
    await page.waitForFunction(()=>window.cybersand?.persistent_areas&&
      (!window.cybersand.persistent_areas.busy||window.cybersand.persistent_areas.quarantined),null,limit());
    await setPaused(true);
    const state=await snapshot(label);
    check(label+'-healthy',state.persistent_areas.ready&&!state.persistent_areas.quarantined&&
      !state.native.failed,{status:state.persistent_areas});
    return state;
  }
  async function menu(label) {
    await clickControl(/^Save & Menu$/);
    await page.waitForFunction(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn'),null,limit());
    await snapshot(label);
  }
  async function advance(label) {
    await setPaused(false);
    const before=await current();
    await page.waitForFunction(tick=>window.cybersand?.native?.tick>tick+8,before.native.tick,limit());
    await setPaused(true);
    const after=await snapshot(label);
    check(label+'-native-progress',after.native.generation===before.native.generation&&
      after.native.tick>before.native.tick+8&&!after.native.failed,
      {before_tick:before.native.tick,after_tick:after.native.tick});
    await uxRecovery(label,'unsaved');
    return after;
  }
  async function save(label) {
    const before=await current();
    await clickControl(/^Save all areas$/);
    await page.waitForFunction(generation=>window.cybersand?.persistent_areas?.ready&&
      !window.cybersand.persistent_areas.busy&&window.cybersand.persistent_areas.durable_generation>generation,
      before.persistent_areas.durable_generation,limit());
    const state=await snapshot(label);
    await uxRecovery(label,'acknowledged');
    return state;
  }
  async function importFile(path) {
    const pending=page.waitForEvent('filechooser',{timeout:Math.min(deadline(),30000)});
    await clickControl(/^Open persistent checkpoint/);
    await (await pending).setFiles(path);
  }

  setPhase('portable-checkpoint-original-owner');
  await clickControl(/^Persistent areas/);
  const original=await ready('backup-original-opened');
  const originalProfile=original.persistent_areas.profile;
  check('backup-starts-in-default-native-profile',original.persistent_areas.imported_profile===false&&
    originalProfile.endsWith('-web-'+report.build_info.profile),{profile:originalProfile});
  await advance('backup-original-evolved');
  setPhase('portable-checkpoint-download');
  const pending=page.waitForEvent('download',{timeout:Math.min(deadline(),180000)});
  await clickControl(/^Save & download checkpoint$/);
  const download=await pending,archivePath=join(output,'persistent-evolved.cyspbackup');
  await download.saveAs(archivePath);
  const bytes=readFileSync(archivePath),sha256=createHash('sha256').update(bytes).digest('hex');
  await page.waitForFunction(hash=>window.cybersand?.persistent_areas?.ready&&
    !window.cybersand.persistent_areas.busy&&window.cybersand.persistent_areas.checkpoint_download?.sha256===hash,
    sha256,limit());
  const saved=await snapshot('backup-download-acknowledged');
  await uxRecovery('backup-download-acknowledged','acknowledged');
  const originalRecords=records(saved),downloadReceipt=saved.persistent_areas.checkpoint_download;
  check('ordinary-checkpoint-download-is-original-bounded-bytes',bytes.length>1024&&bytes.length<=64*1024*1024&&
    downloadReceipt.bytes===bytes.length&&downloadReceipt.sha256===sha256&&
    bytes.subarray(0,8).toString('ascii')==='CYSPBACK',
    {file:'persistent-evolved.cyspbackup',suggested_filename:download.suggestedFilename(),bytes:bytes.length,sha256,
      receipt:downloadReceipt});
  check('downloaded-checkpoint-contains-evolved-native-state',originalRecords.a.completed_tick>0,
    {records:originalRecords});
  await capture('02-persistent-checkpoint-downloaded');
  await menu('backup-original-released');

  // Keep the valid original format/header and corrupt only the archive checksum.
  // The ordinary importer must refuse before activating a World or replacing a
  // default profile. The original profile is re-opened and compared below.
  setPhase('portable-checkpoint-invalid-import');
  const tampered=Buffer.from(bytes);tampered[tampered.length-1]^=1;
  const tamperedPath=join(output,'persistent-invalid-checksum.cyspbackup');
  writeFileSync(tamperedPath,tampered);
  await importFile(tamperedPath);
  await page.waitForFunction(()=>window.cybersand?.controls?.some(item=>
    /Checkpoint refused:.*checksum/i.test(item.text)),null,limit());
  const refused=await snapshot('backup-invalid-checksum-refused');
  check('ordinary-corrupt-checkpoint-refused-before-world-adoption',
    refused.scene.endsWith('feature_launcher.tscn')&&!refused.persistent_areas&&!refused.native,
    {messages:refused.controls.filter(item=>/Checkpoint refused:/.test(item.text)).map(item=>item.text)});
  await capture('03-persistent-checkpoint-refused');

  setPhase('portable-checkpoint-independent-import');
  await importFile(archivePath);
  const imported=await ready('backup-independent-copy-opened'),importedProfile=imported.persistent_areas.profile;
  check('ordinary-checkpoint-import-creates-independent-profile',imported.persistent_areas.imported_profile===true&&
    importedProfile!==originalProfile&&importedProfile.includes('/imported-web-'+report.build_info.profile+'-'),
    {original_profile:originalProfile,imported_profile:importedProfile});
  const importedRecords=records(imported);
  sameRecords(originalRecords,importedRecords,'checkpoint-import-preserves-exact-native-record');
  await capture('04-persistent-checkpoint-restored');
  await advance('backup-independent-copy-evolved');
  const copySaved=await save('backup-independent-copy-saved'),copyRecords=records(copySaved);
  check('independent-checkpoint-copy-actually-advances',copyRecords.a.completed_tick>originalRecords.a.completed_tick&&
    copyRecords.a.native_sha256!==originalRecords.a.native_sha256,
    {original:originalRecords.a,copy:copyRecords.a});
  await menu('backup-independent-copy-released');

  // A new WASM VM must recover the explicit imported-profile bookmark. This is
  // a browser reload, not an in-memory scene transition or direct store call.
  setPhase('intentional-reload');
  const reloaded=new URL(page.url());
  for(const key of ['web_native_test','web_residency_test','web_memory_test'])reloaded.searchParams.delete(key);
  await page.goto(reloaded.toString(),{waitUntil:'load',timeout:Math.min(deadline(),90000)});
  await page.waitForFunction(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn')&&
    window.cybersand.process_frames>4,null,limit());
  await uxRecovery('backup-lab-remounted-after-reload','session');
  setPhase('portable-checkpoint-reload-bookmark');
  await clickControl(/^Continue imported profile/);
  const continued=await ready('backup-copy-continued-after-new-vm');
  check('fresh-vm-restores-imported-profile-bookmark',continued.persistent_areas.imported_profile===true&&
    continued.persistent_areas.profile===importedProfile,{profile:continued.persistent_areas.profile});
  sameRecords(copyRecords,records(continued),'checkpoint-reload-preserves-copy-record');
  await uxRecovery('backup-copy-continued-after-new-vm','ready');
  await capture('05-persistent-checkpoint-continued');
  await menu('backup-continued-copy-released');

  if (uxEnabled) {
    // Keep the entire original chooser route above. Only the byte transport is
    // supplied by the explicit inbox; original validators and owners adopt.
    const inbox=report.persistent_backup_staged_inbox={
      schema:'cybersand-browser-staged-native-checkpoint-v1',status:'running',
      scope:'Ordinary staging and original checkpoint importer: refusal, real confirmation cancellation and an independent native copy. No validator or storage call is substituted.',
      original_archive:{file:'persistent-evolved.cyspbackup',bytes:bytes.length,sha256},
      corrupted_archive:{file:'persistent-invalid-checksum.cyspbackup',bytes:tampered.length,
        sha256:createHash('sha256').update(tampered).digest('hex')},
      confirmations:[],corrupt_refusal:null,cancellation:null,imported_copy:null};
    const ui=()=>({timeout:Math.min(deadline(),30000)});
    const files=()=>page.evaluate(()=>window.CyberSandUXFiles.snapshot());
    const stage=async path=>{
      if(!await page.locator('#cybersand-ux-panel').isVisible())
        await page.locator('#cybersand-ux-open').click(ui());
      await page.locator('#cybersand-ux-tab-files').click(ui());
      const choosing=page.waitForEvent('filechooser',ui());
      await page.locator('[data-file-choose]').click(ui());
      await (await choosing).setFiles(path);
      await page.waitForFunction(()=>window.CyberSandUXFiles.snapshot().staged,null,limit(30000));
    };
    const openStaged=async label=>{
      await page.locator('#cybersand-ux-focus').click(ui());
      await clickControl(/^Open persistent checkpoint/);
      await page.locator('[data-file-confirm]').waitFor({state:'visible',...ui()});
      await page.waitForFunction(()=>window.CyberSandUXFiles.snapshot().transfer.phase==='confirming',null,limit(30000));
      const application=await snapshot(label+'-confirmation'),observed=await files();
      const receipt={label,request_id:observed.transfer.request_id,transfer:observed.transfer,
        staged_bytes:observed.staged_bytes,process_frames:application.process_frames};
      inbox.confirmations.push(receipt);
      check(label+'-requires-confirmation-before-native-adoption',
        observed.staged&&observed.staged_bytes===bytes.length&&observed.import_pending&&
        observed.transfer.pending&&observed.transfer.source==='staged'&&
        await page.locator('[data-file-confirm]').isEnabled()&&
        (await page.locator('.cyux-file-confirm-types').textContent()).includes('.cyspbackup')&&
        application.scene.endsWith('feature_launcher.tscn')&&!application.persistent_areas&&!application.native,
        receipt);
      return receipt;
    };
    const confirm=async (offered,label)=>{
      await page.locator('[data-file-confirm]').click(ui());
      await page.waitForFunction(id=>{
        const state=window.CyberSandUXFiles.snapshot();
        return state.transfer.request_id===id&&state.transfer.phase==='delivered'&&
          !state.transfer.pending&&!state.import_pending&&!state.staged;
      },offered.request_id,limit(30000));
      const transfer=(await files()).transfer;
      check(label+'-delivery-does-not-claim-native-validation',
        transfer.source==='staged'&&transfer.bytes===bytes.length&&
        !('validated' in transfer)&&!('saved' in transfer),{transfer});
      return transfer;
    };

    setPhase('portable-checkpoint-staged-corrupt-refusal');
    await stage(tamperedPath);
    const corruptOffer=await openStaged('staged-checkpoint-corrupt');
    const corruptTransfer=await confirm(corruptOffer,'staged-checkpoint-corrupt');
    await page.waitForFunction(frame=>window.cybersand?.process_frames>frame&&
      window.cybersand.controls?.some(item=>/Checkpoint refused:.*checksum/i.test(item.text)),
    corruptOffer.process_frames,limit());
    const stagedRefused=await snapshot('staged-checkpoint-original-checksum-refusal');
    inbox.corrupt_refusal={transfer:corruptTransfer,
      messages:stagedRefused.controls.filter(item=>/Checkpoint refused:/.test(item.text)).map(item=>item.text)};
    check('staged-corrupt-checkpoint-refused-before-native-adoption',
      stagedRefused.scene.endsWith('feature_launcher.tscn')&&!stagedRefused.persistent_areas&&!stagedRefused.native,
      inbox.corrupt_refusal);
    await capture('07-staged-checkpoint-original-refusal');

    setPhase('portable-checkpoint-staged-confirmation-cancel');
    await stage(archivePath);
    const cancelledOffer=await openStaged('staged-checkpoint-cancel');
    await page.locator('[data-file-cancel]').click(ui());
    await page.waitForFunction(({id,frame})=>{
      const files=window.CyberSandUXFiles.snapshot(),state=window.cybersand;
      return files.transfer.request_id===id&&files.transfer.phase==='cancelled'&&
        !files.transfer.pending&&!files.import_pending&&state?.process_frames>frame&&
        state.controls?.some(item=>/Checkpoint refused: File selection cancelled\./.test(item.text));
    },{id:cancelledOffer.request_id,frame:cancelledOffer.process_frames},limit(30000));
    const cancelledState=await snapshot('staged-checkpoint-cancelled-before-reading'),cancelledFiles=await files();
    const retainedArchive=readFileSync(archivePath);
    inbox.cancellation={request_id:cancelledOffer.request_id,transfer:cancelledFiles.transfer,
      staged:cancelledFiles.staged,staged_bytes:cancelledFiles.staged_bytes,
      original_archive_sha256:createHash('sha256').update(retainedArchive).digest('hex')};
    check('staged-checkpoint-cancel-retains-file-and-launcher-owner',
      cancelledFiles.staged&&cancelledFiles.staged_bytes===bytes.length&&
      cancelledState.scene.endsWith('feature_launcher.tscn')&&!cancelledState.persistent_areas&&!cancelledState.native&&
      cancelledState.controls.some(item=>/^Open persistent checkpoint/.test(item.text)&&!item.disabled),
      inbox.cancellation);
    check('staged-checkpoint-cancel-preserves-original-download-bytes',
      inbox.cancellation.original_archive_sha256===sha256&&retainedArchive.length===bytes.length,
      {archive:inbox.original_archive,retained_sha256:inbox.cancellation.original_archive_sha256});

    setPhase('portable-checkpoint-staged-independent-import');
    // Reuse Cancel's retained file through a fresh ordinary importer request.
    const validOffer=await openStaged('staged-checkpoint-original-retry');
    check('staged-checkpoint-retry-has-a-new-original-import-owner',
      validOffer.request_id>cancelledOffer.request_id,
      {cancelled_request:cancelledOffer.request_id,retry_request:validOffer.request_id});
    const validTransfer=await confirm(validOffer,'staged-checkpoint-original-retry');
    const stagedCopy=await ready('staged-checkpoint-independent-copy-opened');
    const stagedProfile=stagedCopy.persistent_areas.profile,stagedRecords=records(stagedCopy);
    check('staged-checkpoint-import-creates-another-independent-profile',
      stagedCopy.persistent_areas.imported_profile===true&&stagedProfile!==originalProfile&&
      stagedProfile!==importedProfile&&stagedProfile.includes('/imported-web-'+report.build_info.profile+'-'),
      {default_profile:originalProfile,chooser_imported_profile:importedProfile,staged_imported_profile:stagedProfile});
    sameRecords(originalRecords,stagedRecords,'staged-checkpoint-import-preserves-exact-native-record');
    await uxRecovery('staged-checkpoint-independent-copy-opened','ready');
    inbox.imported_copy={profile:stagedProfile,records:stagedRecords,transfer:validTransfer};
    await capture('08-staged-checkpoint-exact-native-copy');
    await menu('staged-checkpoint-copy-released');
  }

  setPhase('portable-checkpoint-original-retained');
  await clickControl(/^Persistent areas/);
  const retained=await ready('backup-original-profile-reopened');
  check('default-profile-selection-remains-independent',retained.persistent_areas.profile===originalProfile&&
    retained.persistent_areas.imported_profile===false,{profile:retained.persistent_areas.profile});
  sameRecords(originalRecords,records(retained),'checkpoint-transport-retains-original-record');
  await uxRecovery('backup-original-profile-reopened','ready');
  await capture('06-persistent-original-retained');
  await menu('backup-original-final-release');
  if(report.persistent_backup_staged_inbox){
    report.persistent_backup_staged_inbox.default_retained_records=records(retained);
    report.persistent_backup_staged_inbox.status='completed';
  }
  report.persistent_backup={schema:'cybersand-browser-native-checkpoint-transport-v1',
    elapsed_ms:performance.now()-begun,archive:{file:'persistent-evolved.cyspbackup',bytes:bytes.length,sha256},
    original_profile:originalProfile,imported_profile:importedProfile,original_records:originalRecords,
    imported_records:importedRecords,evolved_copy_records:copyRecords,original_retained_records:records(retained),
    scope:'Ordinary evolved native save/download, corrupt-checksum file chooser refusal, exact independent A/B/C restore, copy progression/save, fresh-VM bookmark continuation, and unchanged default durable checkpoint records. No cross-runtime translation or authored-start substitution.'};
}
