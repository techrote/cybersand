// Research only. Freestanding WASM primitive witness; NOT Godot, Emscripten or Rapier.
// Requires Node >=22, clang with wasm32 target, wasm-ld. No network.
import { execFileSync } from 'node:child_process';
import { mkdtempSync, writeFileSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createHash } from 'node:crypto';
import { Worker } from 'node:worker_threads';
import assert from 'node:assert/strict';
const dir = mkdtempSync(join(tmpdir(), 'r03-'));
const c = `
#ifdef SIMD
#include <wasm_simd128.h>
#endif
__attribute__((export_name("step"))) unsigned step(unsigned x,unsigned n) {
 for(unsigned i=0;i<n;i++) x=x*1664525u+1013904223u; return x;
}
#ifdef SIMD
__attribute__((export_name("vector_add"))) void vector_add(unsigned p,unsigned q) {
 v128_t v=wasm_v128_load((void*)(__UINTPTR_TYPE__)p);
 wasm_v128_store((void*)(__UINTPTR_TYPE__)q,wasm_i32x4_add(v,wasm_i32x4_splat(2)));
}
#endif
#ifdef SHARED
__attribute__((export_name("increment"))) void increment(unsigned p,unsigned n) {
 unsigned *v=(unsigned*)(__UINTPTR_TYPE__)p;
 for(unsigned i=0;i<n;i++) __atomic_fetch_add(v,1u,__ATOMIC_SEQ_CST);
}
#endif
`;
const report = {scope:'freestanding WASM primitives only',node:process.version,v8:process.versions.v8,clang:execFileSync('clang',['--version'],{encoding:'utf8'}).split('\n')[0],profiles:{}};
const profiles = {plain:[],simd:['-DSIMD','-msimd128'],shared:['-DSHARED','-matomics','-mbulk-memory','-Wl,--import-memory,--shared-memory,--initial-memory=131072,--max-memory=131072']};
let expected=123;for(let i=0;i<1000000;i++) expected=(Math.imul(expected,1664525)+1013904223)>>>0;
try {
 writeFileSync(join(dir,'probe.c'),c);
 for(const [name,flags] of Object.entries(profiles)) {
  const entry=report.profiles[name]={};
  try {
   const args=['--target=wasm32-unknown-unknown','-O2','-nostdlib','-Wl,--no-entry','probe.c',...flags,'-o',name+'.wasm'];
   entry.command=['clang',...args]; execFileSync('clang',args,{cwd:dir,stdio:'pipe'});
   const bytes=readFileSync(join(dir,name+'.wasm'));entry.size=bytes.length;entry.sha256=createHash('sha256').update(bytes).digest('hex');
   assert(WebAssembly.validate(bytes));const start=performance.now();const module=await WebAssembly.compile(bytes);
   const memory=name==='shared'?new WebAssembly.Memory({initial:2,maximum:2,shared:true}):null;
   const instance=await WebAssembly.instantiate(module,memory?{env:{memory}}:{});
   entry.step=instance.exports.step(123,1000000)>>>0;entry.expected=expected;entry.compileInstantiateStepMs=performance.now()-start;assert.equal(entry.step,expected);
   if(name==='simd') {const a=new Int32Array(instance.exports.memory.buffer);a.set([10,11,12,13],1024);instance.exports.vector_add(4096,4112);entry.vector=Array.from(a.slice(1028,1032));assert.deepEqual(entry.vector,[12,13,14,15]);}
   if(memory) {
    const a=new Uint32Array(memory.buffer,4096,1);Atomics.store(a,0,0);const workers=[];
    const t=performance.now();let timer;
    try {
     await Promise.race([Promise.all([0,1].map(()=>new Promise((resolve,reject)=>{
      const w=new Worker(`const {parentPort,workerData}=require('node:worker_threads');WebAssembly.instantiate(workerData.module,{env:{memory:workerData.memory}}).then(i=>{i.exports.increment(4096,100000);parentPort.postMessage('ok')}).catch(e=>{throw e});`,{eval:true,workerData:{module,memory}});
      workers.push(w);w.once('message',resolve);w.once('error',reject);w.once('exit',code=>{if(code!==0)reject(Error('exit '+code));});
     }))),new Promise((_,reject)=>{timer=setTimeout(()=>reject(Error('worker timeout')),10000);})]);
     entry.counter=Atomics.load(a,0);entry.workerMs=performance.now()-t;assert.equal(entry.counter,200000);
    } finally {clearTimeout(timer);await Promise.all(workers.map(w=>w.terminate()));}
   }
   entry.status='PASS';
  } catch(e) {entry.status='FAIL';entry.error=String(e);process.exitCode=1;}
 }
} finally {rmSync(dir,{recursive:true,force:true});console.log(JSON.stringify(report,null,2));}
