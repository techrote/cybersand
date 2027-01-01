'use strict';
const assert = require('node:assert/strict');

// A permission filter on an already eligible dry Sand update. It does not
// execute or replace World::try_move, and it has no mutation or retained state.
function diagonalPermission(c) {
  // A rejected straight-down transaction is NOT evidence of a real floor.
  // Evaluate with fresh authoritative stored tuples or delegate unchanged.
  const direct = c.down === 'blocked-by-sampled-fixed-support';
  const source = c.source;
  const support = c.support;
  const grip = source.kind === 'Sand' && source.a === 0 && source.b === 0 &&
    support.kind === 'GripSill' && support.a === 0 && support.b === 0;
  if (!direct || !grip || !c.due || !c.sourceOwned || !c.supportOwned ||
      !c.sourceCurrent || !c.supportCurrent || !c.sameDomain ||
      !c.stationarySupport || !c.clearMasks) return 'ordinary-fresh-dispatch';
  return 'suppress-both-diagonals';
}

const kinds = ['Sand','Salt','Stone','Dust','Cullet','GripSill'];
const supports = ['GripSill','CeramicTile','Wall','Sand','Water','Empty','Unknown'];
const dispositions = ['blocked-by-sampled-fixed-support','moved','deferred','not-sampled'];
const flags = ['due','sourceOwned','supportOwned','sourceCurrent','supportCurrent',
               'sameDomain','stationarySupport','clearMasks'];
let matrix = 0, held = 0, assertions = 0;
function check(b, msg) { assert.ok(b, msg); assertions++; }
for (const kind of kinds) for (const a of [0,1,255,1024]) for (const b of [0,1,213])
for (const supportKind of supports) for (const sa of [0,1]) for (const sb of [0,1])
for (const down of dispositions) for (let mask=0; mask<256; mask++) {
  const c = {source:{kind,a,b,t:271,provenance:'grain'},
             support:{kind:supportKind,a:sa,b:sb,t:433,provenance:'floor'},down};
  for (let i=0;i<flags.length;i++) c[flags[i]] = Boolean(mask & (1<<i));
  const source = {...c.source}, support={...c.support};
  const result=diagonalPermission(c); matrix++;
  if (result==='suppress-both-diagonals') {
    held++;
    check(kind==='Sand' && !a && !b && supportKind==='GripSill' &&
          !sa && !sb && down===dispositions[0] && mask===255,'unexpected permission');
  } else {
    check(result==='ordinary-fresh-dispatch','unknown result');
  }
  check(source.kind===c.source.kind && source.a===c.source.a && source.b===c.source.b &&
        source.t===c.source.t && source.provenance===c.source.provenance &&
        support.kind===c.support.kind && support.a===c.support.a && support.b===c.support.b &&
        support.t===c.support.t && support.provenance===c.support.provenance,'filter mutated a tuple');
}
check(held===1,'exactly one canonical permission row');
check(matrix===kinds.length*4*3*supports.length*2*2*dispositions.length*256,'matrix completeness');

// Toy single-update fixture, not the native scheduler. A genuine free
// downward slot always wins. Both ordinary diagonal vacancy candidates are
// offered in a fixed test order only if the permission filter delegates.
const make = (kind,id=null,a=0,b=0,t=273) => ({kind,id,a,b,t});
const blank = () => make('Empty');
const board = Array.from({length:6},()=>Array.from({length:11},blank));
const contexts = Object.fromEntries(flags.map(k=>[k,true]));
const at=(x,y)=>board[y]?.[x];
function countSand() { return board.flat().filter(p=>p.kind==='Sand').length; }
function step(x,y,overrides={}) {
  const source=at(x,y), support=at(x,y+1);
  if (source.kind!=='Sand' && source.kind!=='Salt') throw Error('fixture expects loose payload');
  // The fixture's immutable tuple relocation conserves both source and
  // destination payload. It does not model World thermal normalization.
  const move=(tx,ty)=>{
    const dest=at(tx,ty);
    board[ty][tx]=source; board[y][x]=dest; return [tx,ty];
  };
  if (support?.kind==='Empty') return move(x,y+1);
  const c={...contexts,source,support,down:'blocked-by-sampled-fixed-support',...overrides};
  if (diagonalPermission(c)==='suppress-both-diagonals') return [x,y];
  for (const dx of [-1,1]) if(at(x+dx,y+1)?.kind==='Empty') return move(x+dx,y+1);
  return [x,y];
}
board[1][2]=make('Sand','ordinary',0,0,282);
board[2][2]=make('CeramicTile','control');
board[1][8]=make('Sand','held',0,0,289);
board[2][8]=make('GripSill','sill');
let savedSill=board[2][8], savedGrain=board[1][8];
check(countSand()===2,'two starting grains');
assert.deepEqual(step(2,1),[1,2]); assertions++;
for(let i=0;i<64;i++){assert.deepEqual(step(8,1),[8,1]); assertions++;}
check(board[2][8]===savedSill && board[1][8]===savedGrain && countSand()===2,'retained tuples');
board[0][8]=make('Sand','stack');
assert.deepEqual(step(8,0),[7,1]); assertions++; // no retention propagated upwards
board[2][8]=blank();
assert.deepEqual(step(8,1),[8,2]); assertions++;
check(board[2][8]===savedGrain && countSand()===3,'support removal ordinary gravity and custody');

board[3][4]=make('GripSill','sill2');
board[2][4]=make('Sand','wet',1);
assert.deepEqual(step(4,2),[3,3]); assertions++;
board[2][4]=make('Salt','salt');
assert.deepEqual(step(4,2),[5,3]); assertions++;
check(board[3][4].kind==='GripSill','no spend/conversion');
const oldSupport=board[3][4];
board[3][4]=make('CeramicTile','replaced');
board[2][4]=make('Sand','stale');
board[3][3]=blank();
// The old Grip Sill sample is stale; the ordinary fixture dispatch uses the
// now-current Ceramic Tile, not a stale target. No special suppression.
assert.deepEqual(step(4,2,{support:oldSupport,supportCurrent:false}),[3,3]); assertions++;
check(board[3][4].kind==='CeramicTile','fresh replacement retained');
board[2][9]=make('Sand','offset');
board[3][8]=make('GripSill','off-axis');
assert.deepEqual(step(9,2),[9,3]); assertions++;
check(board[3][8].kind==='GripSill','offset sill never participates');
console.log(JSON.stringify({symbolicRows:matrix,assertions,heldRows:held,
  fixture:'ordinary tile releases; Grip Sill retains one own-contact grain for 64 samples; stack/wet/Salt/stale negatives; actual modeled support removal restores gravity'}));

