'use strict';
const assert = require('node:assert/strict');
const cell = (kind, a=0, b=0, temp=19) => ({kind,a,b,temp});
const positive = Object.freeze({material:'Sand',dx:0,dy:1,accepted:true,inTick:true,emptyBefore:true,ordinary:true,play:true,authoritative:true,solidSource:false});
const accept = Object.freeze({face:'left',selfOwned:true,stationary:true,play:true,protected:false,coherent:true,unique:true,accepted:true});
function eligibleMove(e) {
  return e.material==='Sand' && e.dx===0 && e.dy===1 && e.accepted && e.inTick && e.emptyBefore && e.ordinary && e.play && e.authoritative && !e.solidSource;
}
function debit(tile,event,context) {
  if (!eligibleMove(event) || !['left','right'].includes(context.face) ||
      !context.selfOwned || !context.stationary || !context.play || context.protected ||
      !context.coherent || !context.unique || !context.accepted ||
      tile.kind!=='FrettingStrip' || !Number.isInteger(tile.a) || tile.a<1 || tile.a>8 || tile.b!==0) return {...tile};
  return tile.a===1 ? cell('Dust',0,0,tile.temp) : {...tile,a:tile.a-1};
}
let rows=0, checks=0, converted=0, advanced=0;
const boolean=[false,true];
const copy=x=>JSON.stringify(x);
for (const material of ['Sand','Dust'])
for (const [dx,dy] of [[0,1],[0,-1],[1,0],[1,1],[0,0]])
for (let em=0;em<128;em++)
for (const face of ['left','right','diagonal'])
for (let cm=0;cm<128;cm++)
for (const tile of [cell('FrettingStrip',8),cell('FrettingStrip',1,0,53),cell('FrettingStrip',0),cell('FrettingStrip',9),cell('FrettingStrip',1,1),cell('Dust')]) {
  const bit=(m,i)=>Boolean(m&(1<<i));
  const event={material,dx,dy,accepted:bit(em,0),inTick:bit(em,1),emptyBefore:bit(em,2),ordinary:bit(em,3),play:bit(em,4),authoritative:bit(em,5),solidSource:bit(em,6)};
  const ctx={face,selfOwned:bit(cm,0),stationary:bit(cm,1),play:bit(cm,2),protected:bit(cm,3),coherent:bit(cm,4),unique:bit(cm,5),accepted:bit(cm,6)};
  const before=copy([tile,event,ctx]);
  const out=debit(tile,event,ctx);
  // Independent truth-table acceptance: exact event bits 0..5, no bit6;
  // exact face bits 0,1,2,4,5,6, no protected bit3.
  const good=material==='Sand'&&dx===0&&dy===1&&em===63&&face!=='diagonal'&&cm===119&&tile.kind==='FrettingStrip'&&tile.a>=1&&tile.a<=8&&tile.b===0;
  if(good){assert.deepEqual(out,tile.a===1?cell('Dust',0,0,tile.temp):{...tile,a:tile.a-1});advanced++;if(tile.a===1)converted++;}
  else assert.deepEqual(out,tile);
  assert.equal(copy([tile,event,ctx]),before);
  assert.equal(out.temp,tile.temp);
  assert.equal(typeof out.kind,'string');
  rows++;checks+=4;
}
assert.equal(advanced,4);assert.equal(converted,2);checks+=2;
// Mirrored side faces, unchanged source grain, rejected samples and replay.
let left=cell('FrettingStrip',8),right=cell('FrettingStrip',8),idle=cell('FrettingStrip',8);
const sand=Object.freeze(cell('Sand',37,4,27)), sandBefore=copy(sand);
const sandEvent=Object.freeze({...positive,grain:sand});
for(let i=0;i<16;i++){
  left=debit(left,sandEvent,accept);
  right=debit(right,sandEvent,{...accept,face:'right',accepted:i>=4});
  idle=debit(idle,{...positive,accepted:false},accept);
  assert.equal(copy(sand),sandBefore);
  assert.deepEqual(debit(left,positive,{...accept,unique:false}),left);
  assert.deepEqual(debit(right,positive,{...accept,coherent:false}),right);
  assert.equal(idle.a,8);checks+=4;
  if(i===6){assert.equal(left.a,1);assert.equal(right.a,5);checks+=2;}
  if(i===7){assert.equal(left.kind,'Dust');assert.equal(right.a,4);checks+=2;}
}
assert.deepEqual(left,cell('Dust'));assert.deepEqual(right,cell('Dust'));assert.equal(idle.a,8);checks+=3;
for(let i=0;i<100;i++){
  assert.deepEqual(debit(left,positive,accept),left);
  assert.deepEqual(debit(idle,{...positive,ordinary:false},accept),idle);checks+=2;
}
console.log(JSON.stringify({rows,checks,advanced,converted,mirrored:'Dust/Dust',blockedControl:idle.a,scope:'symbolic only'}));
