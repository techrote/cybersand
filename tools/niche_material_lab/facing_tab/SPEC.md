# 037 · Facing Tab (provisional)

**Status:** source-grounded fictional game material proposal and standalone transition/authority oracle; no native implementation, numeric ID, shader, real chemical process, physical performance or active catalogue entry. Exact cumulative parent `576f4591c8d38634843fc7b94a757520c940b09a`; admitted main `e05f658fb41845a35e2cb6573b4443c8fce071ca`; identical pinned descriptor blob `30bb93fa33b1a875a1ba3600050f703f64095dc9` (329 entries).

## Map-authoring gap

A single-use, fixed facing tab placed directly **above ordinary SteelPlate**, which transfers its fictional protective facing into the plate when the tab's upper face is actually uncovered. The tab becomes ordinary loose Cullet, while the existing SteelPlate cell becomes existing EnamelSteel. This is a deliberately discrete game-material identity transfer: not an enamel formulation, processing recipe, corrosion test, or model of real coatings.

Why it matters: a player can open a removable cover over a row of tabs, leave the bare plates in place, and see a finite strip of the game’s existing protected material emerge with ordinary loose spent stock. Build a salvage/repair gallery where opening a shutter makes a previously prepared surface ready, or use a short strip of tabs as a visible one-shot reward for clearing a chamber. The player can later dislodge the coating using the existing native gameplay behavior; no automatic refill, repair loop or new signal is provided. A tab placed on the wrong stock stays a tab, allowing explicit error cases without hidden fallback.

Source gaps:
- [Native registry](../../../native/include/cybersand/material.hpp): SteelPlate62 and EnamelSteel322 are distinct fixed solids, the former density 7850, the latter 6900, with EnamelSteel using the Expansion kernel. Cullet213 is ordinary mobile Powder, density 2300. Existing EnamelSteel is an authored starting material, not a consumable transfer tab.
- [Expansion rules](../../../native/src/world_expansion_kernels.inc), pinned blob `ccaf83a4187e45e29f1e2d4a552ba6f8ae4da6fe`: EnamelSteel has an existing game-specific protective behavior and can return to SteelPlate following the engine's native facing-loss condition. Preserve that existing game behavior instead of copying/replacing it in a new kernel. StitchPlate spends AlloyFilings to create SteelPlate in an existing groove under heat, whereas this proposal keeps the underlying exact plate present and changes its identity only once. SlipGrout fills an actual empty gap; Facing Tab never fills vacancies.
- [Compound rules](../../../native/src/world_compound_kernels.inc), blob `133a0b32e66284a9d968c050496709eb73b5b416`: FloodPatch reacts to wet/contact signal to change itself into GlazedLining; it does not transfer facing to a neighbouring extant plate. Siltprint Tile marks its own presence and Recession Seal releases its own cell after a history of wet/vacant observations. Facing Tab instead consumes one distinct solid stock and converts exactly one neighbouring extant solid; no previous occupancy or state-machine delay.

## Proposed descriptor and transition

No numeric reservation. Fixed solid, nonmobile, ordinary neutral state A=B=0, no fuel, extra heat emission, absorbency, charge, signal, pressure quantity or exchange in either direction. Suggested nominal placeholder density 2500 in game descriptor units (similar to a brittle facing stock, not a real density claim). Use existing default fixed-solid mechanical semantics pending profile qualification; no bespoke strength or custom rendering yet.

Three vertical stored Play slots, all within a verified authoritative domain:
```
(x,y-1)  Empty             <- read-only physical opening
(x,y)    FacingTab         <- consumed into ordinary Cullet
(x,y+1)  SteelPlate        <- exact ordinary bare stock becomes EnamelSteel
```

One candidate on a contact-due update (existing staggered contact lane is a possible scheduling seam). Require source and target fixed stored Play cells with same supported ownership domain, exact tab and SteelPlate identity and A=B=0 for both. Require actual stored ordinary Empty above with A=B=0, not a display-visible vacancy, movable obstacle overlay, unknown or masked cell. Revalidate all three snapshots and epochs and both write endpoints on actual native accepted transaction. This is a three-slot observation with **two writes**. The upper slot is strictly unchanged, including its sampled identity-associated data. The own and target cells retain their own temperatures and provenance markers in the model, both products start with their ordinary empty A/B state. Real engine metadata and thermal handling must be validated: if preserving the required state is impossible, the transaction must refuse. No material quantity silently reset.

| Accepted observed layout | Proposed result |
| --- | --- |
| Clean tab, directly underlying ordinary SteelPlate, actual Empty above, due update and coherent accepted same-domain pair | Tab -> stock Cullet; plate -> stock EnamelSteel |
| Wall, Water, any other actual occupancy above | No change to any slot |
| Empty, other metal, painted plate, already EnamelSteel or damaged/nonzero-state plate below | No change |
| Invalid source state, already spent product, diagonal/side target or absent/ambiguous/foreign endpoint | No change |

Side neighbours are not read by this special rule and receive no effect. An invalid observation or deferred non-due update is not an exposure, does not spend the tab and must not partially write. No same-material propagation, no radius expansion, no output signal, no source generation, no automatic reverse conversion. The ordinary stock Cullet movement and EnamelSteel behavior are delegated to the native material kernels after successful transition, never reimplemented or fast-forwarded by the tab. The special rule alone conserves occupied slot count (2 -> 2) and makes at most one conversion per authored tab, **not a physical mass conservation assertion**.

## Native seam and implementation limits

The [shared prelude](../../../native/src/world_rule_prelude.inc), blob `ae4807c14f1985007fdeded56fea4dee1c781283`, already computes contact_chemistry_due in a four-tick staggered lane and existing wake semantics. Actual scheduling may miss transient exposures, so neither one-tick guarantees nor inactive-chunk wake are claimed. Expansion uses cursor.visible for many tests and ordinary individual put/fresh calls. Here visual identity is insufficient and sequential writes are unsafe: need one checked atomic pair path (or an equivalent validated journal) and revalidate the read-only opening snapshot. A target changed by another rule must not be overwritten. No optimistic rollback from a partial accepted source mutation. No changes to World scheduling or mechanics in this draft.

A native prototype should first use unassigned symbolic or disposable scratch ID, validate authoritative stored Play ownership, exclude detached ObjectShard/adjacent hidden owner/blocked cells, and prove actual accepted full tuple writes with no stale state. No back/foreground changes, structural attachment or detached-body coating, no new sharding action, no host-driven controls. Surface protection and eventual native facing loss are inherited stock features; any effect on static structural supports, object sharding, contact and thermal behavior must be explicitly measured before admission; don't promise parity. Same-state and cross-chunk replay, protected masks, scheduling/activation on cover removal and Workbench save/reopen with actual stock products are mandatory. Reject uncertain native costs and authority, leave active palette unchanged.

## Validation plan and measured scope

Symbolic oracle `node tools/niche_material_lab/facing_tab/oracle.js`: matrix of source/target/cover identities, target alignment, and synthetic ownership/domain/epoch/coherence/acceptance/due flags. Includes immutable input and exact output tuples, nonzero-state refusal, absent/masked cover refusal, sequential matched covered versus uncovered row, partial-commit denial, replay/spent product, and one-shot upper bound. The operation does constant local work (three samples, at most two commits on acceptance); no global scan, hidden resource, persistent dose, per-tick journal of all tabs or search. Actual cost, Cullet motion, full stock reaction and native persistence remain unmeasured. Suggested native tests: same cover open/blocked and wrong plate controls, repeated next accepted opportunities, remove/recover cover before acceptance, exact coordinates and epoch when target becomes occupied, 1/4 worker cross-chunk equality, World save/reopen and native actual before/after product census. Verify one-row ordinary owner capture at equal camera zoom and actual Cullet release; keep preexisting material pairs unchanged.

No runtime, shader, registry, native patch, map or serialized state is modified.

Executed standalone Node evidence: `{"symbolicRows":768000,"checks":2304030,"acceptedMatrixRows":1,"sequenceConverted":7}`. Exit 0. One matrix row accepted; four tabs convert when exposed, three remaining valid tabs convert only after subsequent uncovering, wrong-stock tab never spends; all rejected or spent operations preserve exact observed tuples. This is symbolic only. No native claims.
