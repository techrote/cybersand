#!/usr/bin/env node
// Exercise the actual IndexedDB/Web Locks implementation in independent tabs.
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {resolve,dirname} from 'node:path';
import {createServer} from 'node:http';
import {chromium,firefox} from 'playwright';
const args=new Map();for(let i=2;i<process.argv.length;i+=2)args.set(process.argv[i],process.argv[i+1]);
const output=resolve(args.get('--output'));
const browserName=args.get('--browser')||'chromium';
const source=readFileSync(new URL('../../godot/scripts/web_persistent_storage.gd',import.meta.url),'utf8');
const script=source.match(/const JAVASCRIPT := """\r?\n([\s\S]*?)\r?\n"""/)[1];
const authored=readFileSync(new URL('../../godot/scripts/workbench_browser_files.gd',import.meta.url),'utf8');
const readback=authored.match(/const READBACK := """\r?\n([\s\S]*?)\r?\n"""/)[1];
const startup=readFileSync(new URL('./browser_startup.js',import.meta.url),'utf8');
const report={schema:'cybersand-browser-storage-probe-v1',browser:browserName,status:'running',checks:[]};
mkdirSync(dirname(output),{recursive:true});
const server=createServer((req,res)=>{res.writeHead(200,{'Content-Type':'text/html','Cross-Origin-Opener-Policy':'same-origin','Cross-Origin-Embedder-Policy':'require-corp'});res.end('<!doctype html><title>CyberSand storage qualification</title>');});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
let browser;
const check=(name,ok,extra={})=>{report.checks.push({name,ok:!!ok,result:extra});if(!ok)throw new Error(name);};
try{
  const launch={headless:args.get('--headed')!=='true'};
  if(browserName==='chromium')launch.args=['--no-sandbox'];
  browser=await({chromium,firefox}[browserName]).launch(launch);
  report.version=browser.version();
  const context=await browser.newContext();
  const makePage=async()=>{
    const page=await context.newPage();await page.goto('http://127.0.0.1:'+server.address().port+'/');
    await page.evaluate(script);
    await page.evaluate(()=>{
      window.replies=new Map();window.waiters=new Map();
      window.bindOwner=id=>CyberSandPersistent.bind(id,(token,result)=>{
        const key=id+':'+token,value=JSON.parse(result);
        if(waiters.has(key)){waiters.get(key)(value);waiters.delete(key);}else replies.set(key,value);
      });
      window.result=(id,token)=>new Promise((resolve,reject)=>{
        const key=id+':'+token;
        if(replies.has(key)){resolve(replies.get(key));replies.delete(key);return;}
        const timer=setTimeout(()=>{waiters.delete(key);reject(new Error('Storage completion expired '+key));},30000);
        waiters.set(key,value=>{clearTimeout(timer);resolve(value);});
      });
      window.readText=(id,name)=>new TextDecoder().decode(CyberSandPersistent.readBuffer(id,name));
    });return page;
  };
  const first=await makePage();
  const open=await first.evaluate(()=>{bindOwner('first');CyberSandPersistent.open('first',1,'fixture');return result('first',1);});
  check('exclusive-first-open',open.ok&&open.generation===0&&open.files.length===0,open);
  const second=await makePage();
  const locked=await second.evaluate(()=>{bindOwner('second');CyberSandPersistent.open('second',1,'fixture');return result('second',1);});
  check('concurrent-tab-refused',!locked.ok&&locked.error.includes('another browser tab'),locked);
  const busy=await second.evaluate(async()=>{
    const t=performance.now();
    CyberSandPersistent.open('second',2,'fixture',true);
    const reply=await result('second',2);
    const queue=await navigator.locks.query();
    return {reply,elapsed_ms:performance.now()-t,queued:queue.pending.length};
  });
  check('explicit-retry-refuses-live-owner-and-cancels-queue',
    !busy.reply.ok&&busy.reply.error.includes('another browser tab')&&busy.queued===0,busy);
  const closed=await second.evaluate(async()=>{
    bindOwner('cancel');
    CyberSandPersistent.open('cancel',1,'fixture',true);
    CyberSandPersistent.close('cancel');
    const state=await navigator.locks.query();
    return {queued:state.pending.length,late:replies.has('cancel:1')};
  });
  check('closing-a-queued-retry-never-starts-a-world',!closed.late&&!closed.queued,closed);
  const committed=await first.evaluate(()=>{
    CyberSandPersistent.begin('first');CyberSandPersistent.stage('first','current.cypm',btoa('manifest-exact-bytes'));
    CyberSandPersistent.stage('first','area-a.cypa',btoa('native-opaque-checkpoint'));
    CyberSandPersistent.stage('first','obsolete.cypa',btoa('stale-staging'));
    CyberSandPersistent.commit('first',2);return result('first',2);
  });
  check('awaited-atomic-commit',committed.ok&&committed.generation===1,committed);
  const delta=await first.evaluate(async()=>{
    CyberSandPersistent.begin('first');CyberSandPersistent.stage('first','current.cypm',btoa('manifest-updated-exact-bytes'));
    CyberSandPersistent.remove('first','obsolete.cypa');CyberSandPersistent.commit('first',3);
    const reply=await result('first',3);
    return {...reply,retained:readText('first','area-a.cypa'),deleted:CyberSandPersistent.readBuffer('first','obsolete.cypa')===null};
  });
  check('delta-publication-retains-unchanged-opaque-bytes-and-deletes-staging',delta.ok&&delta.generation===2&&
    delta.retained==='native-opaque-checkpoint'&&delta.deleted,delta);
  await second.evaluate(()=>{CyberSandPersistent.open('second',3,'fixture',true);});
  await second.waitForFunction(async()=>(await navigator.locks.query()).pending.some(
    entry=>entry.name==='cybersand-native-profile:fixture'),null,{polling:10,timeout:2000});
  await first.close();
  const transfer=await second.evaluate(async()=>{
    const reply=await result('second',3);
    return {...reply,manifest:readText('second','current.cypm'),late:replies.has('cancel:1')};
  });
  check('explicit-retry-hands-off-only-after-owner-closes',
    transfer.ok&&transfer.generation===2&&!transfer.late&&transfer.manifest==='manifest-updated-exact-bytes',transfer);
  await second.evaluate(async()=>{
    CyberSandPersistent.close('second');
    await navigator.locks.request('cybersand-native-profile:fixture',()=>{});
  });
  const reopened=await makePage();
  const durable=await reopened.evaluate(async()=>{bindOwner('reopen');CyberSandPersistent.open('reopen',1,'fixture');
    const reply=await result('reopen',1);return {...reply,manifest:readText('reopen','current.cypm'),area:readText('reopen','area-a.cypa')};});
  check('fresh-page-exact-readback',durable.ok&&durable.generation===2&&durable.files.length===2&&
    durable.manifest==='manifest-updated-exact-bytes'&&durable.area==='native-opaque-checkpoint',durable);
  await reopened.evaluate(()=>new Promise((resolve,reject)=>{
    const request=indexedDB.open('cybersand-native-profiles-v1',1);
    request.onsuccess=()=>{const db=request.result,tx=db.transaction('profiles','readwrite'),store=tx.objectStore('profiles'),get=store.get('fixture');
      get.onsuccess=()=>{const row=get.result;row.generation++;store.put(row,'fixture');};
      tx.oncomplete=()=>{db.close();resolve();};tx.onerror=()=>reject(tx.error);};
  }));
  const stale=await reopened.evaluate(()=>{CyberSandPersistent.begin('reopen');CyberSandPersistent.stage('reopen','current.cypm',btoa('stale-write'));CyberSandPersistent.commit('reopen',2);return result('reopen',2);});
  check('stale-generation-refused',!stale.ok&&stale.error.includes('Stored generation changed'),stale);
  await reopened.close();
  const final=await makePage();
  const retained=await final.evaluate(async()=>{bindOwner('final');CyberSandPersistent.open('final',1,'fixture');
    const reply=await result('final',1);return {...reply,manifest:readText('final','current.cypm')};});
  check('failed-publication-retains-last-durable-bytes',retained.ok&&retained.generation===3&&
    retained.manifest==='manifest-updated-exact-bytes');
  const isolated=await makePage();
  const refused=await isolated.evaluate(()=>{
    window.CyberSandGoblinBootstrap={isolated_memfs:true};
    bindOwner('isolated');CyberSandPersistent.open('isolated',1,'fixture');return result('isolated',1);
  });
  check('isolated-developer-evaluator-refuses-durable-profile',!refused.ok&&refused.error.includes('isolated developer'),refused);
  const close=await final.evaluate(async()=>{
    bindOwner('retire');CyberSandPersistent.open('retire',1,'retiring');
    if(!(await result('retire',1)).ok)throw new Error('Initial profile refused');
    CyberSandPersistent.begin('retire');
    CyberSandPersistent.stage('retire','current.cypm',btoa('in-flight'));
    CyberSandPersistent.commit('retire',2);
    CyberSandPersistent.close('retire');
    await navigator.locks.request('cybersand-native-profile:retiring',()=>{});
    bindOwner('after');CyberSandPersistent.open('after',1,'retiring');
    const reply=await result('after',1);
    return {generation:reply.generation,lateReply:replies.has('retire:2'),manifest:readText('after','current.cypm')};
  });
  check('close-while-committing-detaches-callback-and-releases-after-publication',
    close.generation===1&&!close.lateReply&&close.manifest==='in-flight',close);
  const empty=await final.evaluate(async()=>{
    CyberSandPersistent.begin('after');CyberSandPersistent.remove('after','current.cypm');
    CyberSandPersistent.commit('after',2);return result('after',2);
  });
  check('refuse-empty-generation',!empty.ok&&empty.error.includes('empty'),empty);
  // An isolated IDBFS-shaped fixture exercises the shipped reader, including a
  // delayed update. It cannot substitute for the separate real engine reload.
  await final.evaluate(readback);
  const receipts=await final.evaluate(async()=>{
    const path='/userfs/workbench/setup-sample.json';
    const bytes=new TextEncoder().encode('original');
    const hash=new Uint8Array(await crypto.subtle.digest('SHA-256',bytes));
    const sha=Array.from(hash,n=>n.toString(16).padStart(2,'0')).join('');
    const receipts=[];
    const verify=id=>new Promise(resolve=>CyberSandStartReceipt.watch(id,path,sha,(id,ok)=>{
      receipts.push([id,ok]);resolve();
    }));
    await verify('unmounted');
    const db=await new Promise((resolve,reject)=>{
      const request=indexedDB.open('/userfs',21);
      request.onupgradeneeded=()=>request.result.createObjectStore('FILE_DATA');
      request.onsuccess=()=>resolve(request.result);
      request.onerror=()=>reject(request.error);
    });
    const write=contents=>new Promise((resolve,reject)=>{
      const tx=db.transaction('FILE_DATA','readwrite');
      tx.objectStore('FILE_DATA').put({contents},path);
      tx.oncomplete=resolve;tx.onabort=()=>reject(tx.error);
    });
    await write(new TextEncoder().encode('previous'));
    verify('superseded');
    const current=verify('latest');
    await new Promise(resolve=>setTimeout(resolve,350));
    const confirmedBeforeMatch=receipts.length!==1;
    await write(bytes);
    await current;
    verify('retired');
    CyberSandStartReceipt.cancel('retired');
    await new Promise(resolve=>setTimeout(resolve,250));
    db.close();
    return {confirmedBeforeMatch,receipts};
  });
  check('authored-saves-confirm-only-current-exact-idbfs-bytes',
    !receipts.confirmedBeforeMatch&&JSON.stringify(receipts.receipts)===JSON.stringify([['unmounted',false],['latest',true]]),receipts);
  // Stub only the engine's startGame to inspect admission and passed options.
  // Use the actual startup adapter, browser lock manager and document lifetime.
  const mount=async(page,options={})=>{
    await page.evaluate(()=>{
      window.CyberSandBrowserIdentity={profile:'compat'};
      window.engine={startGame(options){window.mounted=options;}};
    });
    await page.evaluate(startup);
    await page.evaluate(options=>{void engine.startGame(options);},options);
    await page.waitForFunction(()=>!!window.mounted);
    return page.evaluate(()=>({state:CyberSandStartup.snapshot().userfs,paths:mounted.persistentPaths,drops:mounted.persistentDrops}));
  };
  const firstMount=await mount(final);
  const secondMount=await mount(second);
  check('exclusive-idbfs-mount',firstMount.state==='exclusive'&&firstMount.paths===undefined,firstMount);
  check('concurrent-tab-uses-transient-files',secondMount.state==='transient'&&
    secondMount.paths.length===0&&secondMount.drops===false,secondMount);
  await final.close();
  const third=await makePage();
  const afterClose=await mount(third);
  check('exclusive-idbfs-after-owner-closes',afterClose.state==='exclusive',afterClose);
  await third.close();
  const optOut=await mount(isolated);
  check('explicit-isolation-does-not-acquire-idbfs',optOut.state==='transient'&&optOut.paths.length===0,optOut);
  report.status='passed';
}catch(error){report.status='failed';report.error=error.stack||String(error);}
finally{if(browser)await browser.close();await new Promise(resolve=>server.close(resolve));writeFileSync(output,JSON.stringify(report,null,2)+'\n');}
console.log(JSON.stringify(report,null,2));process.exitCode=report.status==='passed'?0:1;
