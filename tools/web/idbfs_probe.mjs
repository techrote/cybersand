#!/usr/bin/env node
import {chromium,firefox} from 'playwright';
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {resolve} from 'node:path';
import {performance} from 'node:perf_hooks';

const args=new Map();for(let at=2;at<process.argv.length;at+=2)args.set(process.argv[at],process.argv[at+1]);
const url=new URL(args.get('--url')),output=resolve(args.get('--output'));
const browserName=args.get('--browser')||'chromium';
mkdirSync(output,{recursive:true});
const source=readFileSync(new URL('../../godot/scripts/web_file_transfer.gd',import.meta.url),'utf8');
const scratch=source.match(/^const WEB_IMPORT_DIRECTORY := "([^"]+)"$/m)?.[1];
if(!scratch||scratch.startsWith('/userfs/'))throw new Error('Production Web import scratch must be outside the persistent mount');
const started=performance.now();
const report={schema:'cybersand-godot-idbfs-scratch-regression-v1',status:'running',browser:browserName,
  host:{platform:process.platform,arch:process.arch,node:process.version},headless:args.get('--headed')!=='true',
  scope:'Actual pinned Godot WASM filesystem with no application main, scene, renderer or native World. Deliberate filesystem mutation reproduces a transient-file synchronization race; this is not application browser acceptance.',
  helper_sha256:createHash('sha256').update(source).digest('hex'),scratch_directory:scratch,checks:[],console:[]};
const launch={headless:args.get('--headed')!=='true'};
if(args.get('--executable'))launch.executablePath=args.get('--executable');
const browser=await (browserName==='firefox'?firefox:chromium).launch(launch);
writeFileSync(output+'/harness-idbfs_probe.mjs',readFileSync(new URL(import.meta.url)));
writeFileSync(output+'/helper-web_file_transfer.gd',source);
try {
  report.browser_version=browser.version();
  const page=await browser.newPage();
  page.setDefaultTimeout(Number(args.get('--timeout-ms')||120000));
  report.page_errors=[];
  page.on('pageerror',error=>report.page_errors.push(String(error)));
  page.on('console',event=>report.console.push({type:event.type(),text:event.text()}));
  const entry=new URL('index.html',url);
  await page.route(entry.href,route=>route.fulfill({status:200,contentType:'text/html',
    body:'<!doctype html><html><head><script src="index.js"></script></head><body>Isolated engine filesystem regression</body></html>'}));
  await page.goto(entry.href,{waitUntil:'load'});
  report.build_info=await page.evaluate(()=>fetch('build-info.json').then(response=>response.json()));
  const observed=await page.evaluate(async scratchDirectory=>{
    const module=await Godot({noInitialRun:true,
      locateFile:path=>path.endsWith('.wasm')?'index.wasm':path});
    const FS=module.FS,storage=module.GodotFS;
    const checks=[];
    const check=(name,ok,detail={})=>{checks.push({name,ok,...detail});if(!ok)throw new Error(name);};
    const initial=await module.initFS(['/userfs']);
    check('actual-engine-idbfs-mounted',!initial&&storage.is_persistent()===1);
    FS.mkdirTree('/userfs/browser-import');FS.mkdirTree(scratchDirectory);
    const keeper=new Uint8Array([67,89,66,69,82,83,65,78,68,0,255,17]);
    FS.writeFile('/userfs/retained-authoring.bin',keeper);
    check('original-user-file-synchronized',!(await storage.sync()));
    const old='/userfs/browser-import/ephemeral.jsonl';
    FS.writeFile(old,new Uint8Array([1,2,3]));
    // getLocalSet is synchronous, getRemoteSet uses an asynchronous IDB cursor.
    // Removing this inventoried file exposes the exact legacy path failure.
    const pending=storage.sync();FS.unlink(old);const legacyError=await pending;
    check('legacy-userfs-scratch-race-reproduced',legacyError?.errno===44,
      {errno:legacyError?.errno,message:String(legacyError?.message)});
    for(let at=0;at<8;at++){
      const path=scratchDirectory+'/ephemeral-'+at+'.jsonl';
      FS.writeFile(path,new Uint8Array([4,5,at]));
      const sync=storage.sync();FS.unlink(path);const error=await sync;
      check('memfs-scratch-sync-removal-'+at,!error,{error:error?String(error):null});
    }
    storage.deinit();
    check('persistent-userfs-remounted',!(await module.initFS(['/userfs'])));
    const restored=FS.readFile('/userfs/retained-authoring.bin');
    check('durable-user-file-retained-byte-exactly',restored.length===keeper.length&&
      restored.every((byte,index)=>byte===keeper[index]));
    const db=await new Promise((resolve,reject)=>module.IDBFS.getDB('/userfs',(error,value)=>error?reject(error):resolve(value)));
    const keys=await new Promise((resolve,reject)=>{
      const transaction=db.transaction([module.IDBFS.DB_STORE_NAME],'readonly');
      const request=transaction.objectStore(module.IDBFS.DB_STORE_NAME).getAllKeys();
      request.onsuccess=()=>resolve(request.result);request.onerror=()=>reject(request.error);
    });
    check('transient-files-never-enter-durable-inventory',!keys.some(key=>String(key).startsWith(scratchDirectory)||String(key).endsWith('.jsonl')),
      {durable_paths:keys});
    storage.deinit();
    return {checks,allocated_wasm_bytes:module.HEAPU8.buffer.byteLength};
  },scratch);
  report.checks=observed.checks;report.allocated_wasm_bytes=observed.allocated_wasm_bytes;
  const errors=report.console.filter(row=>row.type==='error');
  const expected='Failed to save IDB file system: undefined';
  if(errors.length!==1||errors[0].text!==expected)throw new Error('Unexpected engine errors: '+JSON.stringify(errors));
  if(report.page_errors.length)throw new Error('Unexpected page errors: '+JSON.stringify(report.page_errors));
  report.expected_legacy_failure=errors[0];
  report.status='passed';
} catch(error){report.status='failed';report.failure=error.stack||String(error);process.exitCode=1;}
finally {
  report.total_ms=performance.now()-started;
  await browser.close();
  writeFileSync(output+'/report.json',JSON.stringify(report,null,2)+'\n');
  console.log(JSON.stringify({status:report.status,checks:report.checks.length,failure:report.failure,report:output+'/report.json'},null,2));
}
