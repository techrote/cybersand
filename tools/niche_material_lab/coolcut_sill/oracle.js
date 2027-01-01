'use strict';
const assert = require('node:assert/strict');
const {isDeepStrictEqual} = require('node:util');

// Contract oracle, not a World implementation. "epoch" and "revision" are
// abstract accepted-motion and read-set tokens, not native field declarations.
const ID = 'CoolcutSill';
const OFFSET = 80;
const int16 = n => Number.isInteger(n) && n >= -32768 && n <= 32767;
const own = c => c && c.domain === 'stored' && c.owner === 'Play' && !c.mask;
const zero = c => c.payload.a === 0 && c.payload.b === 0;
const canMove = (c, tick) => c.epoch !== tick;
const clone = structuredClone;

function propose(world, y) {
    const top = world.cells[y-1], sill = world.cells[y], out = world.cells[y+1];
    if (!world.due || !int16(world.ambient) || (!Number.isSafeInteger(world.tick) || world.tick <= 0)) return null;
    if (![top,sill,out].every(own) || ![top,sill,out].every(c=>canMove(c,world.tick))) return null;
    if (top.payload.id !== 'Sand' || sill.payload.id !== ID || out.payload.id !== 'Empty') return null;
    if (![top,sill,out].every(c=>zero(c)&&int16(c.payload.temp))) return null;
    // Widened signed arithmetic: no i16 wrap near the domain edges.
    const hi = world.ambient + OFFSET;
    if (![top,sill].every(c=>int16(c.payload.temp) && c.payload.temp <= hi)) return null;
    return {y, tick:world.tick, ambient:world.ambient, readSet:clone([top,sill,out])};
}
function commit(world, p, permit=true) {
    // Null/rejected/stale attempts return the same world, unmodified.
    if (!p || !permit || !world.due || p.tick !== world.tick || p.ambient !== world.ambient)
        return world;
    const cur = [world.cells[p.y-1], world.cells[p.y], world.cells[p.y+1]];
    if (!isDeepStrictEqual(cur,p.readSet) || !isDeepStrictEqual(propose(world,p.y),p)) return world;
    const [top,,out] = cur;
    const next = clone(world);
    // Preserve exact payloads, including the old vacancy's heat; slot ownership
    // and revision/epoch stay at their coordinates. Native transaction pending.
    next.cells[p.y-1] = {...top,payload:clone(out.payload),revision:top.revision+1,epoch:world.tick};
    next.cells[p.y+1] = {...out,payload:clone(top.payload),revision:out.revision+1,epoch:world.tick};
    return next;
}

let checks=0;
const eq = (actual,expected) => { assert.deepStrictEqual(actual,expected); checks++; };
const same = (actual,expected) => { assert.strictEqual(actual,expected); checks++; };
const slot = (id,temp=200, finish='plain') =>
    ({payload:{id,a:0,b:0,temp,finish},domain:'stored',owner:'Play',mask:false,epoch:0,revision:12});
const rig = (grainTemp=200, sillTemp=200, ambient=200) =>
    ({ambient,tick:12,due:true,cells:{0:slot('Sand',grainTemp,'grain-style'),
        1:slot(ID,sillTemp,'gate-style'),2:slot('Empty',Math.max(-32768,Math.min(32767,ambient+4)),'no-finish')}});
const countSand = w => Object.values(w.cells).filter(c=>c.payload.id==='Sand').length;
const pass = w => commit(w,propose(w,1));

const base = rig(280,280);
const pre = clone(base);
const passed = pass(base);
eq(base,pre); eq(passed.cells[0].payload,base.cells[2].payload);
eq(passed.cells[2].payload,base.cells[0].payload);
eq(passed.cells[1],base.cells[1]); eq(countSand(passed),1);
eq([passed.cells[0].epoch,passed.cells[2].epoch],[12,12]);
eq([passed.cells[0].revision,passed.cells[2].revision],[13,13]);
same(pass(passed),passed);   // Cannot manufacture another grain.

for (const [g,s,a,ok] of [
    [200,200,200,true],[280,281,200,false],[281,200,200,false],
    [281,281,200,false],[-120,-120,-200,true],[-119,-120,-200,false],
    [32767,32767,32767,true],[-32688,-32688,-32768,true],
    [-32687,-32688,-32768,false],[NaN,200,200,false],
    [200,Infinity,200,false],[200,200,32768,false]
]) {
    const w=rig(g,s,a); const p=propose(w,1);
    eq(Boolean(p),ok);
    if (!ok) same(commit(w,p),w);
}
for (const [idx,change] of [
    [0,c=>c.payload.id='Stone'],[0,c=>c.payload.id='Cullet'],
    [0,c=>c.payload.id='Water'],[0,c=>c.payload.a=1],
    [1,c=>c.payload.id='SaltScreen'],[1,c=>c.payload.b=1],
    [2,c=>c.payload.id='Wall'],[2,c=>c.payload.id='Sand'],
    [2,c=>c.payload.b=1],[0,c=>c.domain='detached'],
    [1,c=>c.owner='Shard'],[2,c=>c.mask=true],[2,c=>c.domain='missing'],
    [0,c=>c.epoch=12],[2,c=>c.epoch=12]
]) {
    const w=rig(); change(w.cells[idx]); const old=clone(w);
    same(pass(w),w); eq(w,old);
}
const notDue=rig(); notDue.due=false; same(pass(notDue),notDue);
same(commit(base,propose(base,1),false),base);

// Reject stale temperatures, payload, mask, ownership and revisions even
// if the old snapshot was valid. A harmless external cell isn't in the set.
for (const change of [
    w=>w.cells[0].payload.temp=281, w=>w.cells[1].payload.temp=281,
    w=>w.cells[0].payload.temp=220, w=>w.cells[1].revision++,
    w=>w.cells[2].mask=true, w=>w.cells[1].owner='Shard',
    w=>w.cells[2].payload.id='Sand', w=>w.ambient--, w=>w.tick++
]) {
    const w=rig(); const p=propose(w,1); change(w); const old=clone(w);
    same(commit(w,p),w); eq(w,old);
}
const off=rig(); const pOff=propose(off,1); off.cells[9]=slot('Wall');
eq(commit(off,pOff).cells[9],off.cells[9]);

// A matched held/cooling story: only the external stock thermal samples
// change temperatures; the candidate neither cools nor transforms matter.
let w=rig(360,340), held=0;
for (const [tick,g,s] of [[20,360,340],[22,320,300],[24,280,281],[26,280,280]]) {
    w.tick=tick; w.cells[0].payload.temp=g; w.cells[1].payload.temp=s;
    const next=pass(w);
    eq(countSand(next),1);
    if (tick!==26) {same(next,w);held++;}
    else eq(next.cells[2].payload.id,'Sand');
    w=next;
}
eq(held,3);

// Two ports with exactly one real vacant break: no second transfer can
// accept during the first accepted-motion epoch. It can on a later visit.
const stack=rig(); stack.cells[3]=slot(ID); stack.cells[4]=slot('Empty');
const first=pass(stack);
same(commit(first,propose(first,3)),first);
const later={...first,tick:14};
const second=commit(later,propose(later,3));
eq(second.cells[4].payload.id,'Sand');eq(countSand(second),1);
eq(second.cells[2].payload.id,'Empty');
console.log(JSON.stringify({checks,heldSamples:held,stackedSameEpoch:'refused',stackedLater:'accepted',native:false}));
