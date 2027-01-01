'use strict';
// Symbolic local contract only. Rail observations/commit acceptance are abstract.
const assert = require('node:assert/strict');
let checks=0;
function eq(a,b){assert.deepEqual(a,b);checks++}
const T='TokenGrit', L='Cullet', R='AlloyFilings';
const grain=(m=T,a=0,b=0,temp=17)=>({m,a,b,temp});
const rail=(m='Synaptech',a=1,owner=true,masked=false,b=0)=>({m,a,b,owner,masked});
function live(c){return c.owner && !c.masked &&
  (c.m==='Synaptech'||c.m==='MemoryMesh') && c.a!==0;}
function attempt(src,left,right,{accepted=true,sourceOwned=true,coherent=true}={}){
  if(src.m!==T || src.a!==0 || src.b!==0 || !sourceOwned || !coherent)
    return {action:'refuse',src};
  const l=live(left),r=live(right);
  if(l===r) return {action:'fall-dispatch',src};
  if(!accepted)return {action:'refuse',src};
  return {action:'mark',src:grain(l?L:R,0,0,src.temp)};
}
const on=rail(), off=rail('MemoryMesh',0), wrong=rail('Wall',255,true,false,255);
const invalid=[wrong,rail('Synaptech',1,false),rail('MemoryMesh',1,true,true)];
const src=grain(); const combined=JSON.stringify([src,on,off,wrong,...invalid]);
eq(attempt(src,on,off),{action:'mark',src:grain(L)});
eq(attempt(src,off,on),{action:'mark',src:grain(R)});
eq(attempt(src,on,on),{action:'fall-dispatch',src});
eq(attempt(src,off,off),{action:'fall-dispatch',src});
for(const bad of invalid){
  eq(attempt(src,bad,off),{action:'fall-dispatch',src});
  eq(attempt(src,bad,on),{action:'mark',src:grain(R)});
  eq(attempt(src,on,bad),{action:'mark',src:grain(L)});
}
for(const gate of ['accepted','sourceOwned','coherent']){
  eq(attempt(src,on,off,{[gate]:false}),{action:'refuse',src});
  eq(attempt(src,off,on,{[gate]:false}),{action:'refuse',src});
}
for(const bad of [grain(L),grain(R),grain('Sand'),grain('Empty'),grain(T,1),grain(T,0,1)]){
  eq(attempt(bad,on,off),{action:'refuse',src:bad});
}
eq(attempt(grain(T,0,0,91),rail('MemoryMesh',2),off),
  {action:'mark',src:grain(L,0,0,91)});
eq(JSON.stringify([src,on,off,wrong,...invalid]),combined);
// Finite batch: 7 left, 5 right, 3 both, 4 neither, 2 refused.
const receipt=[];
for(const [a,b,opts,count] of [[on,off,{},7],[off,on,{},5],[on,on,{},3],
  [off,off,{},4],[on,off,{accepted:false},2]]){
  for(let i=0;i<count;i++)receipt.push(attempt(grain(),a,b,opts).src);
}
const count=m=>receipt.filter(c=>c.m===m).length;
eq([count(L),count(R),count(T)],[7,5,9]);eq(receipt.length,21);
for(const marked of receipt.filter(c=>c.m!==T))
  eq(attempt(marked,off,on),{action:'refuse',src:marked});
console.log('PASS',checks,'focused assertions; 21 stock tokens: 7 Cullet, 5 AlloyFilings, 9 unmarked; no spent replay');
