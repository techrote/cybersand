'use strict';
const assert = require('node:assert/strict');
let assertions = 0;
function check(a,b) { assert.deepEqual(a,b); assertions++; }
const tuple = (id,a=0,b=0,t=20) => ({id,a,b,t});
const flake = tuple('SteamSailFlake',0,0,31);
const live = tuple('Steam',91,77,81);
const empty = tuple('Empty',0,0,13);
const floor = tuple('Wall',0,0,44);
function observe({own,below,above,eligible,ownAuthority,belowAuthority,aboveAuthority,accepted,unchanged}) {
  const same = {own,below,above};
  if (!eligible || own.id !== 'SteamSailFlake' || !ownAuthority || !belowAuthority || !aboveAuthority)
    return {kind:'refuse',cells:same};
  if (below.id !== 'Steam' || below.a === 0 || above.id !== 'Empty')
    return {kind:'fall-permission',cells:same}; // not an implemented/downward move
  if (!accepted || !unchanged)
    return {kind:'refuse',cells:same};
  return {kind:'up',cells:{own:tuple('Empty',0,0,own.t),below,above:own}};
}
const srcs = [flake,tuple('Sand'),tuple('Empty')];
const lows = [live,tuple('Steam',0,0,80),tuple('Smoke',100),tuple('Water',128),tuple('Brine'),tuple('Fire',90),floor,empty];
const highs = [empty, floor, tuple('Steam',42),flake,tuple('Water',255)];
const keys = ['eligible','ownAuthority','belowAuthority','aboveAuthority','accepted','unchanged'];
let rows=0,up=0,fall=0,refused=0;
for (const own of srcs) for (const below of lows) for (const above of highs) for(let n=0;n<64;n++){
  const flags=Object.fromEntries(keys.map((k,i)=>[k,Boolean(n&(1<<i))]));
  const args={own,below,above,...flags};
  const result=observe(args);
  const validUpdate=flags.eligible&&flags.ownAuthority&&flags.belowAuthority&&flags.aboveAuthority&&own.id==='SteamSailFlake';
  const ready=validUpdate&&below.id==='Steam'&&below.a>0&&above.id==='Empty';
  const validUp=ready&&flags.accepted&&flags.unchanged;
  check(result.kind,validUp?'up':validUpdate&&!ready?'fall-permission':'refuse');
  check(result.cells.below,below);
  const count = cells=>Object.values(cells).filter(c=>c.id==='SteamSailFlake').length;
  check(count(result.cells),count({own,below,above}));
  if(validUp){up++;check(result.cells.above,own);check(result.cells.own,tuple('Empty',0,0,own.t));}
  else { if(result.kind==='fall-permission')fall++;else refused++; check(result.cells,{own,below,above}); }
  rows++;
}
const yes=Object.fromEntries(keys.map(k=>[k,true]));
const first=observe({own:flake,below:live,above:empty,...yes});
check(first.kind,'up');
check(first.cells.below,live);
check(first.cells.above,flake);
// Real relocation leaves former source empty, so the old Steam does not by itself lift twice.
const nextWithoutStimulus=observe({own:first.cells.above,below:first.cells.own,above:empty,...yes});
check(nextWithoutStimulus.kind,'fall-permission');
// A distinct externally supplied witness is required; this is deliberately not a Steam transport model.
const supplied=tuple('Steam',57,19,72);
const nextWithStimulus=observe({own:first.cells.above,below:supplied,above:empty,...yes});
check(nextWithStimulus.kind,'up');check(nextWithStimulus.cells.below,supplied);
check(observe({own:flake,below:live,above:floor,...yes}).kind,'fall-permission');
check(observe({own:flake,below:live,above:empty,...yes,unchanged:false}).cells,{own:flake,below:live,above:empty});
console.log(`${rows} combinations, ${assertions} assertions; ${up} accepted up, ${fall} ordinary-fall permissions, ${refused} refused. Symbolic only.`);
