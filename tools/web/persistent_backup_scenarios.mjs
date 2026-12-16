import {downloadWithClick,fileChooserWithClick} from './download_click_diagnostics.mjs';
import {ordinaryBrowserEntryReady} from './browser_entry_readiness.mjs';
import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {performance} from 'node:perf_hooks';

// Original native checkpoint transport, exercised through product buttons,
// downloads and file choosers. Page evaluation only observes application state.
export async function runPersistentBackupScenarios({page,report,output,deadline,
  clickControl,setPaused,snapshot,capture,check,selectLauncherPresentation,setPhase}) {
  const begun=performance.now();
  const limit=(maximum=180000)=>({timeout:Math.min(deadline(),maximum),polling:250});
  const current=()=>page.evaluate(()=>window.cybersand);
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
    return after;
  }
  async function save(label) {
    const before=await current();
    await clickControl(/^Save all areas$/);
    await page.waitForFunction(generation=>window.cybersand?.persistent_areas?.ready&&
      !window.cybersand.persistent_areas.busy&&window.cybersand.persistent_areas.durable_generation>generation,
      before.persistent_areas.durable_generation,limit());
    return snapshot(label);
  }
  async function importFile(path) {
    const click=await clickControl.prepare(/^Open persistent checkpoint/);
    const chooser=await fileChooserWithClick({page,report,options:{timeout:Math.min(deadline(),30000)},click,label:path});
    await chooser.setFiles(path);
  }

  setPhase('portable-checkpoint-original-owner');
  await clickControl(/^Persistent areas/);
  const original=await ready('backup-original-opened');
  const originalProfile=original.persistent_areas.profile;
  check('backup-starts-in-default-native-profile',original.persistent_areas.imported_profile===false&&
    originalProfile.endsWith('-web-'+report.build_info.profile),{profile:originalProfile});
  await advance('backup-original-evolved');
  setPhase('portable-checkpoint-download');
  const click=await clickControl.prepare(/^Save & download checkpoint$/);
  const download=await downloadWithClick({page,report,options:{timeout:Math.min(deadline(),180000)},click,
    label:'persistent-evolved.cyspbackup'}),archivePath=join(output,'persistent-evolved.cyspbackup');
  await download.saveAs(archivePath);
  const bytes=readFileSync(archivePath),sha256=createHash('sha256').update(bytes).digest('hex');
  await page.waitForFunction(hash=>window.cybersand?.persistent_areas?.ready&&
    !window.cybersand.persistent_areas.busy&&window.cybersand.persistent_areas.checkpoint_download?.sha256===hash,
    sha256,limit());
  const saved=await snapshot('backup-download-acknowledged');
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
  await page.waitForFunction(ordinaryBrowserEntryReady,'feature_launcher.tscn',limit());
  setPhase('portable-checkpoint-reload-bookmark');
  await selectLauncherPresentation('backup-bookmark-fresh-vm-reopen',page);
  await clickControl(/^Continue imported profile/);
  const continued=await ready('backup-copy-continued-after-new-vm');
  check('fresh-vm-restores-imported-profile-bookmark',continued.persistent_areas.imported_profile===true&&
    continued.persistent_areas.profile===importedProfile,{profile:continued.persistent_areas.profile});
  sameRecords(copyRecords,records(continued),'checkpoint-reload-preserves-copy-record');
  await capture('05-persistent-checkpoint-continued');
  await menu('backup-continued-copy-released');

  setPhase('portable-checkpoint-original-retained');
  await clickControl(/^Persistent areas/);
  const retained=await ready('backup-original-profile-reopened');
  check('default-profile-selection-remains-independent',retained.persistent_areas.profile===originalProfile&&
    retained.persistent_areas.imported_profile===false,{profile:retained.persistent_areas.profile});
  sameRecords(originalRecords,records(retained),'checkpoint-transport-retains-original-record');
  await capture('06-persistent-original-retained');
  await menu('backup-original-final-release');
  report.persistent_backup={schema:'cybersand-browser-native-checkpoint-transport-v1',
    elapsed_ms:performance.now()-begun,archive:{file:'persistent-evolved.cyspbackup',bytes:bytes.length,sha256},
    original_profile:originalProfile,imported_profile:importedProfile,original_records:originalRecords,
    imported_records:importedRecords,evolved_copy_records:copyRecords,original_retained_records:records(retained),
    scope:'Ordinary evolved native save/download, corrupt-checksum file chooser refusal, exact independent A/B/C restore, copy progression/save, fresh-VM bookmark continuation, and unchanged default durable checkpoint records. No cross-runtime translation or authored-start substitution.'};
}
