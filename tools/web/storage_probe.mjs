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
const script=source.match(/const JAVASCRIPT := """\n([\s\S]*?)\n"""/)[1];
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
      window.result=(id,token)=>new Promise(resolve=>{const key=id+':'+token;if(replies.has(key)){resolve(replies.get(key));replies.delete(key);}else waiters.set(key,resolve);});
      window.readText=(id,name)=>new TextDecoder().decode(CyberSandPersistent.readBuffer(id,name));
    });return page;
  };
  const first=await makePage();
  const open=await first.evaluate(()=>{bindOwner('first');CyberSandPersistent.open('first',1,'fixture');return result('first',1);});
  check('exclusive-first-open',open.ok&&open.generation===0&&open.files.length===0,open);
  const second=await makePage();
  const locked=await second.evaluate(()=>{bindOwner('second');CyberSandPersistent.open('second',1,'fixture');return result('second',1);});
  check('concurrent-tab-refused',!locked.ok&&locked.error.includes('another browser tab'),locked);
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
  await first.close();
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
  report.status='passed';
}catch(error){report.status='failed';report.error=error.stack||String(error);}
finally{if(browser)await browser.close();await new Promise(resolve=>server.close(resolve));writeFileSync(output,JSON.stringify(report,null,2)+'\n');}
console.log(JSON.stringify(report,null,2));process.exitCode=report.status==='passed'?0:1;
