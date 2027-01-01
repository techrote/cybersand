# 038 · Draw Shim (provisional)

**Status:** source-grounded fictional game-material proposal and standalone transition/authority oracle only. No active numeric ID, shader, native implementation, mechanical load/contact simulation or real material recipe. Cumulative parent `885ab8d53e79b5765c907b2a6d3f944206b6ecbb`; admitted main `e05f658fb41845a35e2cb6573b4443c8fce071ca`; pinned native registry `30bb93fa33b1a875a1ba3600050f703f64095dc9` (329 descriptor slots).

## Map-authoring need

A fixed ordinary brittle shim that stays parked between two retaining Wall cells. When **exactly one** of its two direct horizontal neighbors becomes an actual vacant stored Play slot, and the other remains a stationary ordinary Wall, it withdraws into that unique vacant slot and becomes existing loose Cullet. Its original cell is now genuinely Empty. The Cullet may subsequently fall using its normal native behavior; the proposed rule never propels it or changes the Wall. Both sides open is ambiguous and must not trigger; this prevents an exposed free fragment from choosing a random outlet.

This is a local one-use gameplay release: a player clears one side access cell to withdraw a shim at the lip of a vertical chute, reveals a blocked route from an adjacent service bay, or changes a previously parked dry divider while retrieving its spent stock. Rows may be laid out as discrete parallel release points, never as self-propagating moving walls. Put a catch shelf below the outlet to retain the spent stock. The author needs only ordinary geometry, not a new device, timer, moving actor, signal network or load-calculation machinery. This rule describes fictional cell behavior, not the mechanics of a real shim.

## Why not existing stock?

- [Native material registry](../../../native/include/cybersand/material.hpp) defines ordinary fixed Wall1 (nonmobile, no rule), fixed Glass35 and loose Cullet213 (mobile Powder, density 2300, Expansion kernel). None of those alone withdraw from a fixed slot into a unique side vacancy while consuming their own one-cell stock.
- [Expansion kernel](../../../native/src/world_expansion_kernels.inc) blob `ccaf83a4187e45e29f1e2d4a552ba6f8ae4da6fe` shows that SlipGrout moves material **down** into a supported wet vacancy and creates fixed Concrete; FusiblePlate becomes loose beads on heat; ShatterPanel can propagate a timed failure; ShutterCell/Slat regenerate signal-driven slats. Draw Shim instead creates a local one-shot vacancy, moves one existing solid stock sideways once, and outputs loose material, without water, heat, signals, generation or timers.
- [Compound aperture rules](../../../native/src/world_compound_kernels.inc) blob `133a0b32e66284a9d968c050496709eb73b5b416` transfer a separate inlet material through a stationary fixed aperture. Draw Shim is neither a CulletChute nor Side Flue/Wear Grille counterpart: the **aperture's own stock** relocates and the aperture no longer exists. Crown Grit changes its own cell at backing loss, whereas this proposal strictly relocates into a unique adjacent outlet; the old cell is explicitly vacant. Recession Seal uses remembered Water/Empty history and converts in place; Facing Tab changes a neighboring plate. Neither is the directional one-hop withdrawal.

## Descriptor / rule contract

Symbolic identity only: requested ordinary fixed Solid, nonmobile, nominal density 2300 game units, neutral A=B=0, no generic density-motion or exchange, no liquid flow, fuel, absorption, autonomous lifecycle, conduction or new signal. Placeholder palette value only if later needed. Existing ordinary default fixed-solid strength semantics are a starting assumption, not a new physics claim. A special bounded rule in the Expansion family would be necessary. Proposed maximum write radius 1. Read the two direct horizontal neighbors, never diagonal/vertical cells. These are **stored Play** authority witnesses, not visible overlay or assumed out-of-world Empty.

```
left    source     right      accepted transition
Wall    DrawShim   Empty   -> Wall   Empty  Cullet
Empty   DrawShim   Wall    -> Cullet Empty  Wall
Wall    DrawShim   Wall    -> unchanged
Empty   DrawShim   Empty   -> unchanged (ambiguous)
Wall    DrawShim   Water   -> unchanged (occupied)
Steel   DrawShim   Empty   -> unchanged (nonmatching backing)
```

For either mirrored transition require the source, matched Wall and unique outlet to be coherent, current, authoritative same-domain stored Play samples, all A=B=0, neither hidden/masked/foreign/transient-owner nor out-of-bounds, with genuinely vacant writable destination. A valid due update must accept a **single** atomic two-write transaction: the source takes the old Empty outlet tuple; the outlet takes the original source tuple with only the material identity changed to stock Cullet and ordinary A=B=0. The backing is read-only and byte-identical. This model follows exact source/destination identity-associated payload custody (including abstract temperatures and provenance markers); native storage may differ, so actual thermal and provenance handling must be specified, proved or refuse the operation rather than quietly discarding them. No liquid mass is moved or generated by this rule. It conserves one occupied stock cell, **not physical mass or energy**.

Only exact Wall1 is an eligible fixed backing. A Cullet arrival, ordinary Water, any visible-only gap, other solid, malformed source/backing/outlet state, both-open ambiguity or stale observed backing vetoes the move. No side fallback. A denied transaction leaves every tuple unchanged. No automatic recharge, propagation, return movement, output signal or new state field. After acceptance the spent product follows stock Cullet's existing powder/melting rules; a subsequent hot contact may change it under the stock law, not this proposal. This conditional relocation does not impose force or prove structural release, route clearance, or actor movement.

## Native implementation boundaries

[Shared prelude](../../../native/src/world_rule_prelude.inc) blob `ae4807c14f1985007fdeded56fea4dee1c781283` computes spatially staggered lifecycle lanes and exposes stock powder fall. A lifecycle-due check (existing 2-tick family) is a sensible starting seam; short-lived side openings may be missed, and stationary slots must reactivate only through verified local scheduling. Actual update timing is not asserted. Expansion's existing sequential `fresh/put` SlipGrout path and compound aperture helper are not proof of atomic full-tuple custody. Admit no sequential source deletion before successful output or guessed optimistic rollback. Revalidate the **backing** read alongside both writes as well as actual vacancies, epochs and owner masks; if two opposite shims compete for one outlet, at most one accepted transaction may consume that vacancy. No concurrent loser can erase a newly arrived Cullet or another material.

Scope first implementation to authored stationary ground Play. Exclude detached/foreign ObjectShard owners, background, foreground, moving obstacles, ambiguous masks and any temporarily unauthorized region. It is not an objectshard contact or structural feature without actual qualification. A disposable scratch ID may be selected only later after catalogue reconciliation, with consumers that store IDs in byte-sized fields separately qualified before use. Registry, serialization, World scheduling and native renderer are unchanged here.

## Test / adoption gate

Run `node tools/niche_material_lab/draw_shim/oracle.js` for the symbolic law. It exercises mirrored clean stock, exact tuple output, every authority veto with malformed/occupied states, unchanged backing, blocked/ambiguous controls, one rare outlet contended from two sources, stale observed backing and target refusal, denied commit and spent replay. The row event model evaluates independently of native physics and fixes neither native contention order nor exact Cullet trajectories. It demonstrates at most one successful move per initial shim and no stock creation. Ordinary actual engine tests required before adoption:

- Both sides retaining Wall for a prolonged start; remove one/each side vs both simultaneously; mirror orientation and deliberately wrong backing. Use actual coordinate census, not just screenshots. Confirm released origin is Empty and output is authentic stock Cullet.
- Actual local flowing Water or Sand above, catch geometry at outlet; compare blocked negative; count stock and confirm no hidden source/neighbor mutations. Do not treat this abstract sequence as proof of flow.
- Competing outlet cross-chunk, 1/4 worker repeat with matched snapshots, refusal at mask/out-of-bounds, ordinary edit leaving a stale snapshot, no double-accept.
- Current cell payload/thermal custody, chunk wake, actual movement and save/reopen in existing Workbench, real renderer and performance. Verify old Wall, Cullet, SlipGrout and shutters unchanged.

No native, shader, runtime, map or serialized-state patch is included.

Executed standalone Node evidence: `{"symbolicRows":125440,"checks":376339,"acceptedMatrixRows":2,"sequence":"blocked, mirrored, contended and fresh-only release"}`. Exit 0. Two mirrored accepted matrix rows; each modeled outlet competition accepts only one current transaction; repeated denied and stale observations remain unchanged, and a new independent accepted vacancy can later receive the remaining shim. Native release and material transport remain unimplemented.
