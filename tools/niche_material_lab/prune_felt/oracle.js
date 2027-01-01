'use strict';
const assert = require('node:assert/strict');
const { isDeepStrictEqual } = require('node:util');

// Standalone admission contract, NOT a World implementation. The result "delegate"
// means the existing TrellisBud path is solely responsible for any actual writes.
const clone = structuredClone;
const id = 'PruneFelt';
const own = c => c && c.domain === 'stored' && c.owner === 'Play' &&
    !c.mask && c.visible === c.payload.id;
const felt = c => own(c) && c.stationary && c.payload.id === id &&
    c.payload.a === 0 && c.payload.b === 0;
const bud = c => own(c) && c.payload.id === 'TrellisBud' &&
    Number.isInteger(c.payload.a) && c.payload.a >= 0 &&
    c.payload.a < 12 && c.payload.b === 255;
const vacant = c => own(c) && c.payload.id === 'Empty' &&
    c.payload.a === 0 && c.payload.b === 0;
const readset = w => clone({
    epoch:w.epoch, due:w.due, legacy:w.legacy, parent:w.parent,
    target:w.target, left:w.left, right:w.right
});
function inspect(w) {
    if (w.legacy !== 'child' || !w.due || !Number.isSafeInteger(w.epoch) ||
        w.epoch < 0 || !bud(w.parent) || !vacant(w.target) ||
        !(felt(w.left) || felt(w.right))) return {kind:'delegate'};
    return {kind:'veto', snapshot:readset(w)};
}
function review(w, proposal) {
    if (!proposal || proposal.kind === 'delegate') return 'delegate';
    if (proposal.kind !== 'veto' || !isDeepStrictEqual(readset(w),proposal.snapshot) ||
        inspect(w).kind !== 'veto') return 'defer';
    return 'veto';
}
const cell = (material,a=0,b=0) => ({
    visible:material, domain:'stored', owner:'Play', mask:false,
    stationary:true, revision:17,
    payload:{id:material,a,b,temperature:207,finish:0x1234}
});
function side(n) {
    const c = cell(n===0 ? 'Empty' : n===2 ? 'Wall' : id);
    if (n===3) c.mask=true;
    if (n===4) c.owner='Detached';
    if (n===5) c.payload.a=1;
    if (n===6) c.stationary=false;
    if (n===7) c.domain='visual-only';
    if (n===8) {c.visible=id;c.payload.id='Wall';}
    return c;
}
function scene() {
    return {epoch:31,due:true,legacy:'child',parent:cell('TrellisBud',4,255),
        target:cell('Empty'),left:cell('Empty'),right:cell('Empty'),
        below:cell('RichLoam',96),parentFlank:cell(id),unrelated:cell('DockMoss',1,255)};
}
let rows=0, vetoRows=0;
for (const legacy of ['wait','fade','ash','none','child'])
for (const due of [false,true])
for (const depth of [0,11,12])
for (const mature of [254,255])
for (const authority of ['valid','foreign-parent','masked-target','occupied-target'])
for(let a=0;a<9;a++) for(let b=0;b<9;b++) {
    const w=scene();w.legacy=legacy;w.due=due;w.parent.payload.a=depth;
    w.parent.payload.b=mature;w.left=side(a);w.right=side(b);
    if(authority==='foreign-parent') w.parent.owner='Detached';
    if(authority==='masked-target') w.target.mask=true;
    if(authority==='occupied-target') w.target=cell('Stone');
    const before=clone(w);
    const expected=legacy==='child'&&due&&depth!==12&&mature===255&&
        authority==='valid'&&(a===1||b===1) ? 'veto':'delegate';
    assert.equal(review(w,inspect(w)),expected);
    assert.deepEqual(w,before);
    rows++;if(expected==='veto')vetoRows++;
}
// These are 19 independent focused witness assertions in addition to the matrix.
let focused=0;
function check(got,want) {assert.deepEqual(got,want);focused++;}
let w=scene();
check(review(w,inspect(w)),'delegate');      // Felt beside parent, not destination.
w.left=cell(id);check(review(w,inspect(w)),'veto');
w.left=cell('Empty');w.right=cell(id);check(review(w,inspect(w)),'veto');
w.parent.payload.id='DockMoss';w.parent.visible='DockMoss';
check(review(w,inspect(w)),'delegate');
w.parent=cell('AshFern',4,255);check(review(w,inspect(w)),'delegate');
w.parent=cell('TrellisBud',4,255);
for(const n of ['wait','fade','ash','none']) {
    w.legacy=n;check(review(w,inspect(w)),'delegate');
}
w.legacy='child';
let p=inspect(w);w.right.revision++;
check(review(w,p),'defer');check(review(w,inspect(w)),'veto');
p=inspect(w);w.epoch++;check(review(w,p),'defer');
p=inspect(w);w.right=cell('Empty');
check(review(w,p),'defer');check(review(w,inspect(w)),'delegate');
w.left=cell(id);p=inspect(w);w.target=cell('Stone');
check(review(w,p),'defer');
w=scene();w.left=cell(id);p=inspect(w);w.parent.payload.b=128;
check(review(w,p),'defer');check(review(w,inspect(w)),'delegate');
w=scene();w.left=cell(id);p=inspect(w);w.unrelated.payload.temperature=999;
check(review(w,p),'veto'); // Unrelated material does not invalidate local witness.
const before=clone(w);review(w,inspect(w));check(w,before);
console.log(JSON.stringify({symbolicRows:rows,vetoRows,unchangedRows:rows,focusedWitnesses:focused}));
