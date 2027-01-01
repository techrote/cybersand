# 039 · Thermal Strap (provisional)

**Status:** source-grounded fictional gameplay-material contract, standalone symbolic witness only. No active material ID, runtime implementation, shader, or real thermal engineering. Exact research parent `a73b26a21b30717aa582486677c9ec387c9b02d0`; native material registry `30bb93fa33b1a875a1ba3600050f703f64095dc9` (329 slots).

## What it adds

A reusable fixed masonry connector which moves only **existing game Hearthstone charge** between two exact, directly horizontal Hearthstone blocks. It has no local charge and does not itself emit heat, ignite objects, generate steam, carry a signal, transport a cell, or consume material. It lets authors put a one-cell inert divider between two heat stores: a left collector exposed to a furnace-like fictional game source can redistribute its abstract stored A value into a right-hand Hearthstone reservoir. Remove either store or rotate the layout by 90 degrees and the bridge stops. Flow automatically reverses if the right store has the higher charge. A row of spaced stores and straps can distribute existing charge, with a bounded pair step, not a source.

This is not a claim that surrounding materials become insulated or that global temperature follows that charge. Normal Hearthstone sources/sinks may continue separately. This is neither a battery nor an infinite heat source, and does not promise actual directional thermal insulation. The only proposed coupling is that between two specific gameplay-state counters.

## Why stock is insufficient

- Registry `native/include/cybersand/material.hpp` has fixed Hearthstone204, density 2900, Expansion kernel, A/B initially zero; Firebrick104 and HeatShieldTile131 have no rule. A fixed passive separator cannot transfer two nonadjacent Hearthstone counters.
- `native/src/world_expansion_kernels.inc` blob `ccaf83a4187e45e29f1e2d4a552ba6f8ae4da6fe`, Hearthstone case: declared source can add A to 240, neighbouring same-material cells can redistribute, and other adjacent stock may consume A as heat-work (Fire/Steam etc). This stock propagation is not a selectively bridged, one-cell separation. ChillStone205 uses a different store and can consume Hearthstone charge; KilnShelf303 propagates attenuated horizontal drive, may ignite nearby fuel and cools under wet interruption. CondenserFin323 changes Steam and retains its own state. Thermal Strap neither copies drive nor consumes stock. Hearthstone's native counter is not a thermodynamic temperature.
- The niche is repeatable **bounded equalisation of existing state**, not one-shot release, timed wear, mark, gate, conversion, payload, or density/sieve mechanism. No earlier lab proposal serves this function.

## Provisional descriptor

Ordinary fixed Solid, density 2500 game units, nonmovable, no generic density movement or acceptance, no lateral flow, A=B=0 permanently, no authored pair-reaction list, nominal max write radius one, no emissive shader. Candidate Expansion kernel rule. Mechanical, hardness and granular support classification must be separately audited at admission; no stronger support or actor immunity is promised. No numeric ID assigned. The stencil is only center/left/right; no diagonals, multi-cell search, timers or new payload bits.

## Rule and authority

A due visit captures the center and both exact stored Play stationary Hearthstone endpoints with coherent ownership/version. Reject if either is masked, foreign/attached/detached, invalid, not Hearthstone, B is not the normal supported value zero, or A is outside 0..240. Reject stale snapshots, duplicate event acceptance, missing counterpart or not-due visits. A difference of fewer than four integer A units is already settled; no write or wake loop required merely to maintain it.

For a coherent pair with difference d >= 4, q = min(8, floor(d/2)). Propose two state-only writes: high.A -= q, low.A += q, preserve both B, material identity, actual separately stored temperature/owner tuple and center exactly. Neither can cross the other. Both writes must succeed in one existing-authority transaction or neither happens. No partial debit, minting or preemption of Hearthstone's own step; revalidate coherent snapshot including center before commit. Do not implement using two independently fallible put calls. If atomicity cannot be provided under concurrent scheduling, leave the prototype unimplemented; deferred visit has no effect. Accepted transfers should mark appropriate two endpoint activity and wake affected neighbors by normal mechanisms; settled/invalid samples should return inert. Do not force global or indefinite watches.

Only exact stationary stored foreground cells in initial scope. ObjectShard bodies, STRATA layers, editor overlays, foreign write domains, unsupported save state and actual thermal energy ledger are **not** eligible. Later admission needs real save/reopen and remapping of material identities, native chunk-boundary ownership and one/multiworker checks, registry/authoring capability integration, and an actual gameplay comparison. No new serial fields or runtime changes here.

## Qualification

`node oracle.js` exhausts every pair of allowed 0..240 counters, both directional signs and equilibrium, plus separate invalid/authority masks, replay and repeated-settle witnesses. Executed Node PASS: 58,081 pairs, 461,354 assertions, 56,406 transfer-eligible pairs; a 240/0 store pair reaches 120/120 in 15 accepted abstract operations. It checks exact A balance, integer bounds, no reversal, unchanged center and metadata, no writes on refusal and no native effect claims. The oracle is a deliberately limited contract, not a compilation of native World code, not proof of native state-only atomicity, wake, cost, charge/heat behavior, actor contact, save, rendering, or visual results.

Native next step, if warranted: two Hearthstone stores on either side of one candidate plus no-strap, 90-degree and no-source controls; isolate charge operations from ordinary external heat-work during the balance witness, then run actual stock heat-work and wet controls separately. Record both A deltas, separately stored temperature, owner epoch and untouched surrounding cells. Test overlap from two straps on one endpoint, cross-chunk scheduling and native 1-vs-4 worker accounting without asserting unproven fixed per-frame timing. Refuse admission if the candidate duplicates charge or substitutes visible overlay state for stored state.
