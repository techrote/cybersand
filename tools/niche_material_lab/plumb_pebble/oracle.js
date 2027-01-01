'use strict';
// Descriptor-law witness only. No native World execution.
const assert = require('node:assert/strict');
const stock = {
  Sand:{phase:'powder', density:1600,motion:'Down',accept:true},
  Stone:{phase:'powder', density:2400,motion:'Down',accept:true},
  Water:{phase:'liquid',density:1000,motion:'Down',accept:true},
  Brine:{phase:'liquid',density:1120,motion:'Down',accept:true},
  Oil:{phase:'liquid',density:800,motion:'Down',accept:true},
  Mercury:{phase:'liquid',density:13500,motion:'Down',accept:true},
  Smoke:{phase:'gas',density:20,motion:'Up',accept:true},
  Pebble:{phase:'powder',density:2400,motion:'None',accept:false},
  Wall:{phase:'solid',density:65535,motion:'None',accept:false},
};
function canExchange(s,t,dy,sourceName) {
  if(!dy || (s.phase==='powder' && t.phase==='powder') ||
      (sourceName==='Oil' && t.phase==='powder') || !t.accept) return false;
  return dy>0 ? s.motion==='Down' && s.density>t.density
              : s.motion==='Up' && s.density<t.density;
}
// Canonical zero-B Stone kernel, real vacant target before exchange.
// Deliberately preserve the exact stock-Stone upper-diagonal witness.
function straightProposal(source,target,upperLeft,upperRight,obstacle,stored) {
  if(upperLeft==='Stone' && upperRight==='Stone') return false;
  if(obstacle || !stored) return false;
  if(target==='Empty') return true;
  return canExchange(stock[source],stock[target],1,source);
}
let checks=0;
function eq(a,b){assert.equal(a,b);checks++}
for (const [name,target] of Object.entries(stock)) for(const dy of [-1,0,1]) {
  eq(canExchange(stock.Pebble,target,dy,'Pebble'),false);
  eq(canExchange(target,stock.Pebble,dy,name),false);
}
eq(canExchange(stock.Stone,stock.Water,1,'Stone'),true);
eq(canExchange(stock.Stone,stock.Oil,1,'Stone'),true);
eq(canExchange(stock.Mercury,stock.Stone,1,'Mercury'),true);
eq(canExchange(stock.Smoke,stock.Stone,-1,'Smoke'),true);
eq(canExchange({...stock.Pebble,motion:'Down'},stock.Water,1,'Pebble'),true);
eq(canExchange(stock.Mercury,{...stock.Pebble,accept:true},1,'Mercury'),true);
eq(straightProposal('Pebble','Empty','Empty','Empty',false,true),true);
eq(straightProposal('Pebble','Empty','Stone','Stone',false,true),false);
eq(straightProposal('Pebble','Empty','Stone','Wall',false,true),true);
eq(straightProposal('Pebble','Empty','Pebble','Pebble',false,true),true);
eq(straightProposal('Pebble','Empty','Empty','Empty',true,true),false);
eq(straightProposal('Pebble','Empty','Empty','Empty',false,false),false);
eq(straightProposal('Pebble','Water','Empty','Empty',false,true),false);
eq(straightProposal('Stone','Water','Empty','Empty',false,true),true);
// A blocked direct target cannot ask for a diagonal; reopening allows one direct move.
const grid=['Pebble','Wall','Empty'];
if(straightProposal(grid[0],grid[1],'Empty','Empty',false,true)) throw Error('block accepted');
grid[1]='Empty';
if(straightProposal(grid[0],grid[1],'Empty','Empty',false,true)) [grid[0],grid[1]]=[grid[1],grid[0]];
eq(grid.join(','),'Empty,Pebble,Empty');
console.log('PASS: '+checks+' focused assertions; 54 directional exchange probes; one symbolic vacant-slot relocation');
