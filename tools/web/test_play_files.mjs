#!/usr/bin/env node
// Exercise the actual shipped Workbench by pointer, keyboard and browser file
// events. Read only the existing ?web_test=1 observations and downloaded bytes.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { page,dir,hash,report,log,check,snapshot,wait,find,point,target,click,choose,run } from './play_browser_session.mjs';

async function open() {
  await wait('launcher',()=>window.CyberSandStartup?.snapshot().terminal,undefined,60000);
  const launch=await page.evaluate(()=>({startup:CyberSandStartup.snapshot(),capabilities:cybersand.capabilities,
    renderer:cybersand.controls.find(c=>c.text?.includes('Rapier'))?.text}));
  report.launch=launch;
  if(!report.initial)report.initial=launch;
  check('Exclusive writable userfs',launch.startup.userfs==='exclusive'&&launch.capabilities.userfs_persistent);
  check('Native launcher',launch.startup.phase==='ready'&&launch.capabilities.native_available);
  await click('New Workbench');
  await wait('settled Workbench',()=>window.cybersand?.workbench?.ready&&cybersand.native?.generation>0&&cybersand.main_paused,undefined,60000);
  log('Workbench ready');
  const c=await snapshot('workbench-'+report.checks.length);
  check('Native paused World',!c.native.failed&&c.last_uploaded_world_generation===c.native.generation,
    {generation:c.native.generation,extent:c.extent,material:c.workbench.brush_material});
  return c;
}
async function shelf() {
  const toggle=await find('+ Controls')||await find('▸ Controls');
  if(toggle) {
    await click(toggle.text);
    await wait('open shelf',()=>cybersand.controls.some(c=>c.text==='Paint & save'));
  }
  if(!await find('Download start…')&&await find('Paint & save')) await click('Paint & save');
  await wait('file controls',()=>cybersand.controls.some(c=>c.text==='Download start…'));
}
async function backup(name) {
  const pos=await target('Download start…');
  log('Download '+name);
  const [file]=await Promise.all([
    page.waitForEvent('download',{timeout:30000}),page.mouse.click(...pos)
  ]);
  const path=join(dir,name+'.cybersand');
  await file.saveAs(path);
  const bytes=readFileSync(path);
  check('Backup '+name,bytes.length>0,{filename:file.suggestedFilename(),size:bytes.length,sha256:hash(bytes)});
  return {bytes,document:JSON.parse(bytes),filename:file.suggestedFilename()};
}
async function verified(name='my-canvas') {
  await wait('exact browser save '+name,name=>cybersand.controls.some(c=>
    c.path.endsWith('/BrowserStartStatus')&&c.text==='Verified · '+name),name);
}
async function exercise() {
  const c=await open();
  const [x,y,w,h]=c.world_view_rect;
  const mark=await point([x+w*0.49,y+h*0.37]);
  log('Paint '+mark);
  await page.mouse.click(...mark);
  await wait('acknowledged paint',before=>cybersand.workbench?.paint_actions>before&&cybersand.workbench.ready,c.workbench.paint_actions);
  const painted=await snapshot('painted');
  report.presentation=painted.presentation_route;
  check('Native revision advanced',painted.native.simulation_revision>c.native.simulation_revision,
    {before:c.native.simulation_revision,after:painted.native.simulation_revision,actions:painted.workbench.paint_actions});
  await shelf();
  await click('Save start [Ctrl+S]');
  await verified();
  const original=await backup('painted');
  check('Saved current paint encoding and actual stroke',original.document.paint_version===2&&
    original.document.edits.some(row=>row.at(-1)===painted.workbench.brush_material),{edits:original.document.edits.length});
  await verified('my-canvas');
  await snapshot('saved');
  log('Reload');
  await page.reload();
  const fresh=await open();
  await shelf();
  await click('Load start');
  await wait('reopened native map',old=>cybersand.workbench?.ready&&cybersand.native.generation!==old,fresh.native.generation);
  const reopened=await backup('reopened');
  check('Fresh browser reload retained exact authoring',original.bytes.equals(reopened.bytes));
  const before=await page.evaluate(()=>cybersand.native.generation);
  await choose(original.bytes.subarray(0,12),'broken.cybersand','Import start…');
  await wait('corrupt import refused',()=>cybersand.workbench?.message.includes('Import refused'));
  check('Refusal retained native World',await page.evaluate(old=>cybersand.native.generation===old&&cybersand.workbench.ready,before));
  await choose(original.bytes,original.filename,'Import start…');
  await wait('confirmation',()=>cybersand.controls.some(c=>c.text==='Replace and open'));
  check('Import awaits confirmation',await page.evaluate(old=>cybersand.native.generation===old,before));
  await snapshot('offer');
  await click('Replace and open');
  await wait('new native owner',old=>cybersand.workbench?.ready&&cybersand.native.generation!==old,before);
  const imported=await backup('imported');
  check('Independent file name and identical authored start',imported.filename!==original.filename&&original.bytes.equals(imported.bytes));
  await verified('import-my-canvas');
  await snapshot('imported');
  check('No browser errors',!report.errors.length,{errors:report.errors});
}

await run('cybersand-authored-browser-v1',import.meta.url,exercise);
