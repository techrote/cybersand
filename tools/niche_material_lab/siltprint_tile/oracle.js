'use strict';
const assert = require('node:assert/strict');
let checks=0, rows=0;
const eq=(a,b)=>{assert.deepEqual(a,b);checks++};
const T=(m,a=0,b=0,temp=19,owner='play',visible=true)=>Object.freeze({m,a,b,temp,owner,visible});
const C=(eligible=true,liveSelf=true,liveContact=true,accept=true)=>({eligible,liveSelf,liveContact,accept});
function propose(tile,above,ctx) {
 if(tile.m!=='Siltprint' || tile.a<0 || tile.a>1 || !Number.isInteger(tile.a) ||
    tile.b!==0 || tile.owner!=='play' || !tile.visible ||
    !ctx.eligible || !ctx.liveSelf || !ctx.liveContact || !ctx.accept) return tile;
 const positive=above.m==='Sand' && above.owner==='play' && above.visible;
 if(positive && tile.a===1) return T('Slate',0,0,tile.temp);
 if(positive) return T('Siltprint',1,0,tile.temp);
 return tile.a===1 ? T('Siltprint',0,0,tile.temp) : tile;
}
for(const m of ['Siltprint','Slate','ChalkBlock','Empty'])
for(const a of [0,1,2,255])
for(const b of [0,7])
for(const owner of ['play','external'])
for(const visible of [true,false])
for(const above of [T('Sand'),T('Sand',32,3,88),T('Dust'),T('Cullet'),T('Water'),T('Empty'),T('Sand',0,0,19,'foreign'),T('Sand',0,0,19,'play',false),T('Outside')])
for(const eligible of [false,true])
for(const liveSelf of [false,true])
for(const liveContact of [false,true])
for(const accept of [false,true]) {
 rows++;
 const tile=T(m,a,b,-21,owner,visible), saved=JSON.stringify(above);
 const got=propose(tile,above,C(eligible,liveSelf,liveContact,accept));
 const ok=m==='Siltprint' && a<=1 && b===0 && owner==='play' && visible &&
  eligible && liveSelf && liveContact && accept;
 const positive=above.m==='Sand' && above.owner==='play' && above.visible;
 const expected=!ok ? tile : positive&&a===1 ? T('Slate',0,0,-21) :
   positive ? T('Siltprint',1,0,-21) : T('Siltprint',0,0,-21);
 eq(got,expected);eq(JSON.stringify(above),saved);eq(got.temp,tile.temp);
 eq(got.m==='Empty',tile.m==='Empty');
}
let tile=T('Siltprint'), sand=T('Sand',200,0,22);
tile=propose(tile,sand,C());eq(tile.a,1);
tile=propose(tile,T('Empty'),C());eq(tile.a,0);
tile=propose(tile,sand,C());eq(tile.a,1);
tile=propose(tile,sand,C(true,true,false,true));eq(tile.a,1);eq(tile.m,'Siltprint');
tile=propose(tile,sand,C());eq(tile.m,'Slate');
for(let i=0;i<100;i++)eq(propose(tile,sand,C()),tile);
const tiles=Array.from({length:12},()=>T('Siltprint'));
const contacts=tiles.map((_,i)=>i<5 ? sand : i<8 ? T('Sand',0,0,19,'other') : T('Empty'));
let s1=tiles.map((t,i)=>propose(t,contacts[i],C()));
let s2=s1.map((t,i)=>propose(t,i===4?T('Empty'):contacts[i],C()));
eq(s2.filter(t=>t.m==='Slate').length,4);
eq(s2.filter(t=>t.m==='Siltprint').length,8);
eq(s2.every(t=>t.a===0 && t.b===0),true);
eq(contacts.filter(c=>c.m==='Sand').length,8);
console.log('PASS',rows,'matrix rows',checks,'assertions; 12-tile witness: 4 marked / 8 unmarked, Sand contacts unchanged');
