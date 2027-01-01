#!/usr/bin/env node
// Launch the same real evaluator twice in a single clean browser profile.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { page,dir,hash,report,log,check,snapshot,wait,find,point,target,click,choose,newTab,run } from './play_browser_session.mjs';

async function ready(label) {
  await wait(label,()=>{
    const p=window.cybersand?.persistent_areas;
    return p&&!p.busy&&p.ready&&!p.quarantined;
  },undefined,60000);
  const c=await snapshot(label);
  const p=c.persistent_areas;
  check(label+' active native profile',p.ready&&!p.quarantined&&!c.native.failed,
    {profile:p.profile,revision:p.durable_generation,session:p.session_id,game_tick:p.game_tick,message:p.message});
  return c;
}

function validate(bytes,current) {
  const manifest=current.persistent_manifest;
  const receipt=current.persistent_areas.checkpoint_download;
  const n=bytes.readUInt32LE(12);
  check('Bounded CYSPBACK v1 archive',bytes.subarray(0,8).toString()==='CYSPBACK'&&bytes.readUInt32LE(8)===1&&
    bytes.length<=64*1024*1024&&n>0&&n<=65536&&16+n<=bytes.length-32&&
    hash(bytes.subarray(0,-32))===bytes.subarray(-32).toString('hex')&&
    receipt.bytes===bytes.length&&receipt.revision===manifest.revision&&receipt.sha256===hash(bytes),receipt);
  const header=JSON.parse(bytes.subarray(16,16+n));
  check('Checkpoint identity',header.schema===1&&header.profile_id===manifest.profile_id&&
    header.compatibility===manifest.compatibility&&header.files.length<=64,{files:header.files.length});
  const entries=new Map();
  let cursor=16+n;
  for (const file of header.files) {
    const payload=bytes.subarray(cursor,cursor+file.bytes);
    if(entries.has(file.name)||!Number.isInteger(file.bytes)||file.bytes<=0||
      payload.length!==file.bytes||hash(payload)!==file.sha256) throw Error('Invalid checkpoint file '+file.name);
    cursor+=file.bytes;
    entries.set(file.name,file.sha256);
  }
  const areas=Object.values(manifest.areas);
  check('All three current area envelopes present and exact',cursor===bytes.length-32&&entries.has('current.cypm')&&
    areas.length===3&&areas.every(area=>entries.get(area.blob)===area.sha256));
}

function continuation(label,state,previous,copy) {
  // Activation republishes the prepared capsule with a fresh revision and
  // nonce. Compare the actual durable clocks, hashes and identities.
  const before=previous.persistent_manifest,after=state.persistent_manifest;
  const profile=state.persistent_areas;
  const keys=['physical_hash','physical_hash_version','incarnation','policy_sha256',
    'physics_profile_sha256','authoring_sha256','completed_tick'];
  const exact=Object.entries(before.areas).every(([id,area])=>
    keys.every(k=>area[k]!==undefined&&area[k]===after.areas[id]?.[k]));
  check(label+' restored all three native states',after.session_id===before.session_id&&
    after.compatibility===before.compatibility&&after.revision>before.revision&&
    after.active_area===before.active_area&&JSON.stringify(before.clock)===JSON.stringify(after.clock)&&
    profile.imported_profile===copy&&exact,
    {area:after.active_area,game_ticks:after.clock.game_ticks,hashes:Object.values(after.areas).map(a=>a.physical_hash)});
}

async function reload(label) {
  log('Reload');
  await page.reload();
  await wait('reacquired launcher',()=>window.CyberSandStartup?.snapshot().phase==='ready'&&
    window.cybersand?.controls?.some(c=>c.text==='Persistent areas'&&c.rect[1]>100),undefined,60000);
  const current=await snapshot(label);
  check('Reacquired userfs',current.capabilities.userfs_persistent&&
    await page.evaluate(()=>CyberSandStartup.snapshot().userfs==='exclusive'));
}

async function exercise(original) {
  const launch=await snapshot('initial');
  check('Exclusive first tab',launch.capabilities.userfs_persistent&&
    await page.evaluate(()=>CyberSandStartup.snapshot().userfs==='exclusive'));
  await click('Persistent areas');
  const c=await ready('seeded');
  const storage=c.persistent_storage;
  check('One completed transaction per durable seed revision',
    storage.acquired&&storage.web_indexeddb&&!storage.pending_durable_publication&&
    storage.indexeddb_commits>0&&storage.indexeddb_commits===c.persistent_areas.durable_generation,
    {commits:storage.indexeddb_commits,revision:c.persistent_areas.durable_generation,
      bytes:storage.indexeddb_bytes,bridge_us:storage.bridge_send_us,transaction_ms:storage.transaction_ms});
  await wait('actual native progress',()=>cybersand.persistent_areas.game_tick>0);
  if(!c.main_paused) await page.keyboard.press('p');
  await wait('paused',()=>cybersand.main_paused);
  const paused=await snapshot('paused');
  const [x,y,w,h]=paused.world_view_rect;
  await page.mouse.click(...await point([x+w/2,y+h*.26]));
  await wait('persistent paint',old=>cybersand.workbench.paint_actions>old&&cybersand.workbench.ready,paused.workbench.paint_actions);
  await click('Save all areas');
  await wait('durable generation',old=>!cybersand.persistent_areas.busy&&
    cybersand.persistent_areas.durable_generation>old,c.persistent_areas.durable_generation);
  const saved=await ready('saved');
  check('Published edited native state',saved.persistent_manifest.clock.game_ticks>0&&
    saved.persistent_manifest.areas.a.physical_hash!==c.persistent_manifest.areas.a.physical_hash&&
    saved.persistent_manifest.areas.a.authoring_sha256!==c.persistent_manifest.areas.a.authoring_sha256);
  const pos=await target('Save & download checkpoint');
  const [download]=await Promise.all([page.waitForEvent('download',{timeout:45000}),page.mouse.click(...pos)]);
  const path=join(dir,'areas.cyspbackup');
  await download.saveAs(path);
  const bytes=readFileSync(path);
  await wait('checkpoint receipt',digest=>cybersand.persistent_areas.checkpoint_download.sha256===digest,hash(bytes));
  const checkpoint=await ready('checkpoint');
  validate(bytes,checkpoint);
  await newTab();
  const transient=await snapshot('contender');
  check('Second tab isolated from userfs',!transient.capabilities.userfs_persistent&&
    await page.evaluate(()=>CyberSandStartup.snapshot().userfs==='transient'));
  await click('Persistent areas');
  await wait('profile refused',()=>window.cybersand?.persistent_areas?.message.includes('another browser tab'));
  const refused=await snapshot('refused');
  check('Denied competing profile without new world',!refused.persistent_areas.ready&&
    refused.persistent_areas.quarantined&&!refused.persistent_areas.durable_generation&&
    !refused.persistent_areas.session_id&&refused.persistent_areas.profile===checkpoint.persistent_areas.profile);
  check('Original remains owner',await original.evaluate(id=>
    cybersand.persistent_areas.ready&&cybersand.persistent_areas.session_id===id,checkpoint.persistent_areas.session_id));
  // Optional deterministic overlap. Keep the real native owner alive until
  // the contender is visibly queued, then close it and compare all states.
  const overlap=process.env.CYBERSAND_WEB_OVERLAP_RETRY==='1';
  if(overlap) {
    await click('Retry safely');
    await page.waitForFunction(async()=>(await navigator.locks.query()).pending.some(
      entry=>entry.name.startsWith('cybersand-native-profile:')),null,{polling:10,timeout:3000});
    check('Queued retry has no live native profile',await page.evaluate(()=>!cybersand.persistent_areas.ready));
  }
  log('Retire original tab');
  await original.close();
  if(!overlap)await click('Retry safely');
  const transfer=await ready('transfer');
  continuation('After exclusive transfer',transfer,checkpoint,false);
  await reload('reloaded');
  await click('Persistent areas');
  const reopened=await ready('reopened');
  continuation('Fresh browser reload',reopened,transfer,false);
  await click('Save & Menu');
  await wait('return to launcher',()=>window.cybersand?.controls?.some(c=>c.text==='Import checkpoint…'&&!c.disabled&&c.rect[1]>100));
  const corrupted=Buffer.from(bytes);
  corrupted[corrupted.length-1]^=1;
  await choose(corrupted,'corrupt.cyspbackup','Import checkpoint…');
  await wait('bad checksum refused',()=>window.cybersand?.controls?.some(c=>c.text?.includes('archive checksum does not match')));
  check('Refused corrupt file without making a new profile',!await find('Continue imported copy'));
  await choose(bytes,download.suggestedFilename(),'Import checkpoint…');
  const restored=await ready('restored');
  check('Import uses an independent profile',restored.persistent_areas.profile!==checkpoint.persistent_areas.profile);
  continuation('Imported raw checkpoint',restored,checkpoint,true);
  await reload('reloaded-copy');
  await click('Continue imported copy');
  const resumed=await ready('resumed');
  check('Reopened the bookmarked copy',resumed.persistent_areas.profile===restored.persistent_areas.profile);
  continuation('Bookmarked copy',resumed,restored,true);
  // Godot prints push_warning's location as its own console error. Allow
  // only the specific expected refusal and its immediately adjacent location.
  const warning='WARNING: PERSISTENT_AREAS_REFUSED: This persistent profile is open in another browser tab.';
  const index=report.errors.indexOf(warning);
  const unexpected=report.errors.filter((message,i)=>!(index>=0&&
    (i===index||i===index+1&&/^\s+at: push_warning \(core\/variant\/variant_utility\.cpp:\d+\)$/.test(message))));
  check('No unexpected browser errors',!unexpected.length,{unexpected});
}

await run('cybersand-native-profile-browser-v1',import.meta.url,exercise);
