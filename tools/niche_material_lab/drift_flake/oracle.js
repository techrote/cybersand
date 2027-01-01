"use strict";
const assert = require("node:assert/strict");
const own = { identity: "DriftFlake", a: 0, b: 0, temperature: 173 };
const vacant = { identity: "Empty", owned: true, visible: true, obstacle: false };
const blocked = { identity: "Wall", owned: true, visible: true, obstacle: false };
const other = { identity: "Empty", owned: false, visible: false, obstacle: false };
const occupied = { identity: "Empty", owned: true, visible: true, obstacle: true };
const stock = [vacant, blocked, other, occupied];
const clear = c => c.identity === "Empty" && c.owned && c.visible && !c.obstacle;
const choose = (n, direction) => {
    if (clear(n.down)) return "down";
    for (const side of direction > 0 ? ["right", "left"] : ["left", "right"]) {
        if (clear(n[side]) && clear(n[side + "Down"])) return side + "Down";
    }
    return null;
};
function transition(cell, n, direction, c) {
    // Pure symbolic proposal: only accepted coherent samples have an effect.
    const same = () => ({ cell, neighbours: n, action: "unchanged", to: null });
    if (cell.identity !== "DriftFlake" || !Number.isInteger(cell.a) ||
        cell.a < 0 || cell.a > 3 || cell.b !== 0 ||
        !c.owned || !c.accepted || !c.revalidated) return same();
    const to = choose(n, direction);
    if (to === null) {
        if (cell.a === 0) return same();
        return { cell: { ...cell, a: 0 }, neighbours: n, action: "reset", to: null };
    }
    if (cell.a < 3) {
        return { cell: { ...cell, a: cell.a + 1 }, neighbours: n, action: "hold", to: null };
    }
    return { cell: null, neighbours: { ...n, [to]: { ...cell, a: 0, owned: true, visible: true, obstacle: false } }, action: "move", to };
}
let cases = 0, checks = 0;
const check = (a, b) => { ++checks; assert.deepEqual(a, b); };
const counts = { unchanged: 0, reset: 0, hold: 0, move: 0 };
for (const down of stock) for (const left of stock) for (const right of stock)
for (const leftDown of stock) for (const rightDown of stock)
for (const identity of ["DriftFlake", "Dust"]) for (const a of [0,1,2,3,4])
for (const b of [0,1]) for (const direction of [-1,1])
for (const allowed of [false,true]) for (const accepted of [false,true])
for (const revalidated of [false,true]) {
    const n = { down, left, right, leftDown, rightDown };
    const cell = { ...own, identity, a, b };
    const oldCell = JSON.stringify(cell), oldN = JSON.stringify(n);
    const out = transition(cell, n, direction, { owned: allowed, accepted, revalidated });
    ++cases; ++counts[out.action];
    check(JSON.stringify(cell), oldCell); check(JSON.stringify(n), oldN);
    // Independent expected selection based on all exact vacant tuple values.
    const route = down === vacant ? "down" :
        direction > 0 && right === vacant && rightDown === vacant ? "rightDown" :
        left === vacant && leftDown === vacant ? "leftDown" :
        right === vacant && rightDown === vacant ? "rightDown" : null;
    const eligible = identity === "DriftFlake" && a <= 3 && b === 0 && allowed && accepted && revalidated;
    const expected = !eligible ? "unchanged" :
        route === null ? (a === 0 ? "unchanged" : "reset") :
        a === 3 ? "move" : "hold";
    check(out.action, expected);
    if (expected === "move") {
        check(out.to, route); check(out.cell, null);
        for (const key of Object.keys(n)) {
            if (key === route) check(out.neighbours[key], { ...cell, a: 0, owned: true, visible: true, obstacle: false });
            else check(out.neighbours[key], n[key]);
        }
    } else {
        check(out.to, null); check(out.neighbours, n);
        check(out.cell, { ...cell, a: expected === "hold" ? a + 1 : expected === "reset" ? 0 : a });
    }
}
const live = { owned: true, accepted: true, revalidated: true };
const shaft = { down: vacant, left: blocked, right: blocked, leftDown: blocked, rightDown: blocked };
const sealed = { ...shaft, down: blocked };
let grain = { ...own }, falls = 0;
for (let i = 1; i <= 16; ++i) {
    const out = transition(grain, shaft, 1, live);
    if (out.action === "move") {
        ++falls; const { identity, a, b, temperature } = out.neighbours.down; grain = { identity, a, b, temperature };
    } else grain = out.cell;
    check(falls, Math.floor(i / 4));
}
check(grain, own);
grain = { ...own, a: 3 };
check(transition(grain, shaft, 1, { ...live, accepted: false }).cell, grain);
check(transition(grain, shaft, 1, { ...live, revalidated: false }).cell, grain);
check(transition(grain, shaft, 1, live).action, "move");
check(transition(grain, sealed, 1, live).action, "reset");
grain = transition(grain, sealed, 1, live).cell;
for (let i = 0; i < 100; ++i) check(transition(grain, sealed, 1, live).action, "unchanged");
check(transition(grain, shaft, 1, live).action, "hold");
console.log(JSON.stringify({ matrix: cases, assertions: checks, counts, clearShaftAcceptedUpdates: 16, driftFalls: falls, immediateGravityReference: 16, sealedIdleChecks: 100 }));
