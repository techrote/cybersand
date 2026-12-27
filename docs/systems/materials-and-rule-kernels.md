---
title: Materials and rule kernels
document-kind: contract
canonical-for: [material-runtime-model, material-kernel-cadence, reactive-material-families]
status: Current
scope: Native material identity, descriptors, mutable state, kernel execution, current interactions, and extension boundaries
last-reviewed: 2026-12-27
related-documents: [themed-construction-materials.md, material-appearance-and-rendering.md, water-design.md, smoke-heat-pressure-roadmap.md, ../research/sandspiel-performance-and-material-port.md]
---

# Materials and rule kernels

## Parallel portfolio convergence — 2026-12-06, Draft/HOLD

The [material behaviour contract](material-behaviour-primitives.md) owns experimental default-off absorption and ten composable mechanisms. Existing IDs, Water laws, protected read bounds and default-off state/render streams remain. Compact-state collisions, occupied profile reinterpretation and unrepresented saves refuse atomically.


**Current:** native materials use immutable compiled descriptors and bounded
kernel families inside World. They do not own per-material threads or objects.
Every valid catalogue ID has implemented behavior, including intentional inert
`RuleKernel::None`. A type-enforced standalone rule context and external pack
loader are **Planned**.

This is the runtime contract for the [secured source checkpoint](../operations/source-checkpoint-and-recovery.md).
Test executions are scoped in the [evidence ledger](../reference/validation-evidence.md).

## Identity, descriptors, and state

[material.hpp](../../native/include/cybersand/material.hpp) defines byte-sized
`Material`, `MaterialDefinition`, `RuleKernel`, and constexpr descriptor lookup.
IDs 0–19 preserve the attributed Sandspiel numbering; 10 is invalid and
`Gas` aliases `Smoke` at 4. On the [Material Renaissance Draft/HOLD candidate](material-renaissance.md),
the predecessor appends IDs 132–160. The [experimental 002 successor](../operations/material-renaissance-002/mission.md) appends 161–166 (`kLastMaterial` = NutrientVein), retaining all predecessor descriptors. The building range remains 81–131. That checkpoint had 167 allocated slots. The 31 botanical materials occupy
167–197. The subsequent 37 expansion materials occupy 198–234.

The [district draft](../audits/2026-12-27-material-district-source-transition.md)
retains those rows and adds Alloy Filings (235), Trellis Bud (236) and Latch
Relay (237). Of 238 allocated slots, 237 are valid including Empty. Palette
availability is a separate authoring decision. UI slots are not serialized IDs.
The [reaction notes](../operations/reaction-quality.md#district-materials) cover
the input order, dry and wet controls and fallbacks for broken surfaces.
Descriptor and pair-rule edits also change the LCB liquid-policy identity; see the
[regeneration sequence](../architecture/liquid-solver-family-policy.md#regenerating-identity-after-a-material-or-rule-edit).

Descriptors carry material state, density/direction, target-side exchange
permission, lateral-flow mode, viscosity, kernel, initial compact state, palette,
and maximum write radius. Numeric density and movability do not by themselves
permit exchange. Descriptor values are fixed during a tick.

World stores material identity, `state_a`, `state_b` and update epoch in an
eight-byte `detail::PrecisionStorage` carrier. The
[storage contract](../architecture/chunk-tile-and-buffer-model.md#what-is-stored-per-cell-and-per-chunk)
owns its source-qualified size and alignment. The two state fields hold
material-specific mass, lifetime, burn/growth, capture, heading, or projectile
state. Stone `state_b` distinguishes
brace-aware Stone from explosion-created granular falling Stone. When a
crumbled stone has B=2 and A above 2, A identifies the source stock for
presentation. B continues to govern motion. The same provenance field on
Ash, Cullet, Rust and Alloy Filings is zero on ordinary painted grains.
Dust needs A for absorption. No finish or new cell field is carried by
powder. Temperature
is a separate optional field; [its current uses](smoke-heat-pressure-roadmap.md)
do not constitute a heat solver.

The [Renaissance contract](material-renaissance.md) and its
[living-pixel detail](material-renaissance-living.md) define appended compact
state, finite resources and new material families. The four new kernel IDs are
27–30; no old enum, storage carrier or save format is widened.

## Kernel execution and cadence

[World::update_cell, update_rule_kernel, and rule_is_active](../../native/src/world.cpp)
dispatch compact families. Private methods still couple storage access,
traversal, movement, and wake/dirty handling; a public bounded `RuleContext`
does not yet enforce that separation by type.

Active descriptors declare at most radius two; inert descriptors declare zero.
Phased jobs must remain within exclusive write domains and use deterministic
coordinate/tick/rule streams. A material may not select behavior from worker
identity or completion timing.

| Work lane | Current period | Scope |
|---|---:|---|
| Eligible transport/density motion | Each selected tick, except Mercury/powder permeability | Empty movement and native Water transfer remain full rate; [granular policy](granular-interaction-policy.md) owns pair exclusions and deadlines |
| Selected burn/charge/lifecycle work | 2 ticks | Kernel-specific, not every lifetime; Fire/Foam have full-rate portions |
| Pair chemistry, thermal/growth/capture checks | 4 ticks | Persistent contacts can react; brief contacts can be missed |
| Smoke lifetime/crowding | 8 ticks | Coordinate-staggered decay |
| Ice freezing sample | 16 ticks | Specialized sub-lane after the four-tick thermal gate |
| Ambient Fire ignition sample | 40 ticks for fuel, 120 for Dust, Seed and Gunpowder | One sampled neighbor on the due lane; a cell lights once and is never restarted |
| Fuel-to-fuel spread | Every 4 burn steps (8 ticks), Coal every 32 | One random neighbor, accepted at the rate in `fuel_profile` |

Some waiting rules keep blocks active without a false render write. Persistent
compact-pair and Ice contacts use a scheduled block wake instead; other specialized
kernels retain their existing waiting behavior. Activity and contact persistence
therefore still matter outside that repaired scope. Material Renaissance adds
one narrow Molten Glass cold-deadline wake correction; hot resting glass and
other liquid scheduling remain unchanged.
This deterministic cadence is Current approximate runtime behavior; it is not
a selectable strict-every-contact mode or full replay capture.

### How do persistent reactions survive sleep?

**Current, MAT-001 / #158:** after ordinary source admission and kernel execution,
World checks an unchanged source for a possible compact-pair reaction, or Ice for
hot/Water neighbors. A registered pair schedules its next four-tick contact lane.
Ice schedules its next four-tick melting lane when heat is present, otherwise its
sixteen-tick freezing sample when Water is present. All use the original stable
coordinate phases. Products, probabilities, neighbor order and random streams are
unchanged; the repair preserves opportunities that quiet-block sleep used to lose.

A failed probability roll or an Ice sample that misses the eligible neighbor
retains another opportunity. A successful neighbor-only write also rechecks the
unchanged source, which matters when another contact remains across a block/core
boundary. Eligibility respects body masks. Removing a mask wakes the affected
resident block so its newly visible contacts can be reconsidered.

This does not force a reaction on every contact or prescribe a universal completion
time. The [activity contract](activity-dirty-regions-and-waking.md) owns bounded
deadline, pause/re-entry and render-dirty semantics. The
[MAT-001 evidence](../audits/2026-10-18-mat001-material-reaction-progress.md) records
the reproduced starvation, retained controls and platform limits.

## Material liveness investigation boundary — 2026-11-04

**Current source, revised by the [reaction quality pass](../operations/reaction-quality.md).** In
[`World::update_rule_kernel`](../../native/src/world.cpp), MoltenGlass decrements
`state_a` on its coordinate-staggered four-tick thermal lane and converts to Glass
at zero. Fire or Lava contact holds the countdown at 180, and that heat reaches
about 22 cells through other melt in `state_b` until the source goes. Melt alone no
longer keeps melt hot: exposed cells cool first and each deeper layer follows. This
predicate does not use stored temperature or include Spark. The investigation below
describes the earlier law.

The [#354 Phase A investigation](../operations/material-liveness-investigation.md)
demonstrates an isolated cooling opportunity lost after quiet-block sleep, using
actual World visits and quiet3/1024/active-neighbor controls. Its source-matched
[findings](../audits/2026-11-04-mat354-findings.md) distinguish that omission from
the pool's executed heating law. Generic CellularYield mobility can also stop
after failed rolls and sleep, but this is documented legacy rest; it does not
inherit Water-CY's separately implemented retry obligation. Preserve current
generic trajectories unless a versioned policy is separately approved.

Phase A admits tests, tooling and documentation only. #354 remains open, and
production deadline implementation and the #371 protected-source transition
remain pending. Exact execution and platform claims belong to the audit/PR ledger.

## Current material families

The table summarizes compiled behavior, not a complete pair-interaction matrix.
Exact triggering and writes are in `update_rule_kernel` and
[material_rules.cpp](../../native/src/material_rules.cpp).

| Family | Representative behavior |
|---|---|
| Sand, Stone, Dust | Gravity/settling; brace-aware or granular Stone; ignitable Dust |
| Water | Conserved pairwise mass; [Water contract](water-design.md) owns numeric semantics |
| Smoke, Steam, Foam | Buoyancy and distinct decay/phase behavior |
| Fire, Wood, Oil, Coal | One burn per cell, contact spread, per-fuel character, Ash, and damp or char after dousing |
| Lava, Ice, Glass, Molten Glass | Material/compact-state melting, freezing, cooling and quenching |
| Acid, Metal, Rust, Spark | Finite corrosion, charge over about 30 Metal cells, boiling Water and setting off volatile loads |
| Plant, Fungus, Seed | Bounded energy/growth, substrate rules, germination, combustion |
| Cloner, Mite, Rocket | Capture/emission, feeding/movement, payload/launch/trail/impact |
| Salt, Brine, Sodium, Gunpowder | Dissolution and energetic contact reactions |
| Cement, Concrete | Flowing wet Cement and environment-dependent cure |
| Toxic Sludge, Mercury | Purification reaction and high-density liquid exchange |
| Paste, Slush | Viscous whole-cell yield that can retain heaps |

Water alone uses `FreeMass`; `CellularYield` liquids retain whole-cell movement.
Viscosity is dimensionless gameplay tuning, separate from yield and adhesion.

## Why does burning Coal leave a purple layer?

**Current:** Coal's burn countdown ends by converting the cell to **Dust (ID 14)**.
Dust uses the pale-purple base color `(218, 198, 238, 255)`. It is the existing
powder material reused as combustion residue, not a distinct Ash material.
Fire/Smoke emissions happen during burning; the persistent purple residue is
Dust. This explanation is source inspection, not a change to combustion cadence.
See the Coal kernel in [world.cpp](../../native/src/world.cpp) and the
[material descriptor](../../native/include/cybersand/material.hpp).

### Project reactive IDs

| ID | Material | ID | Material | ID | Material |
|---:|---|---:|---|---:|---|
| 20 | Paste | 26 | Gunpowder | 32 | Toxic Sludge |
| 21 | Slush | 27 | Coal | 33 | Mercury |
| 22 | Steam | 28 | Metal | 34 | Spark |
| 23 | Salt | 29 | Rust | 35 | Glass |
| 24 | Brine | 30 | Cement | 36 | Molten Glass |
| 25 | Sodium | 31 | Concrete | 37 | Foam |

The [port ledger](../research/sandspiel-performance-and-material-port.md) owns
IDs 0–19 and attribution. The [construction catalogue](themed-construction-materials.md)
owns IDs 38–80: 41 inert hard surfaces plus combustible Oak Timber/Thatch. The
[building catalogue](building-material-catalogue.md) owns IDs 81–131: 17 combustible
woods/fibres/polymers, 25 materials with versioned pair reactions and 9 inert
surfaces (MAT-002, 2026-10-18).

## Boundaries and extension obligations

**Approved:** retain immutable descriptor data, World-owned mutable state,
bounded kernels, and explicit wake/dirty/conservation behavior. Coordinator-owned
explosions may exceed kernel radius only at the serialized tick boundary; that
does not enlarge worker write permission.

**Rejected in hot kernels:** growing containers, per-cell allocation, material
threads, Godot calls, schema parsing, and unbounded event creation. Lazy World
preparation can still allocate outside individual kernels during a tick; measure
that separately from kernel policy.

**Current duplication risk:** [CyberCellWorld](../../godot/scripts/cell_world.gd)
mirrors IDs manually and implements a narrower fallback. It treats themed and
building surfaces as static but does not reproduce native combustion or pair
reactions.
Native descriptors, fallback constants, and appearance tables are not generated
from one catalogue.

Before adding/changing a material, identify state-byte meaning, numeric units,
radii, conversion/source-sink accounting, cadence, wake/dirty, save/hash impact,
and fallback behavior. Add meaningful reference, edge, worker-parity, and
capacity tests; update controls only if the UI changes. Follow the
[documentation checklist](../../AGENTS.md#documentation-obligations).

**Planned:** validated/versioned external packs, schema migration, generated pair
tables, a bounded rule context, broader reaction accounting and complete
interaction coverage. The JSON attribution ledger is research/provenance input,
not a runtime modding format or proof that every pair has been tested.

## Which penetration explanations have been measured?

**Historical issue #9:** the [dated physics baseline](../audits/2026-09-09-physics-characterisation.md)
reproduces ordered powder density exchange in packed layers and Mercury's rapid
downward passage through Sand. Mercury viscosity 96/160/224/248 produces identical
states in the confined vertical controls; the gate affects lateral movement.
Oil's specialized path declines the otherwise density-eligible Dust exchange.
Lava/Dust and Water/Salt require reaction accounting, not a transport-only label.

The [bounded measurement API](../operations/physics-characterisation.md) records
actual stored pairs for swaps and kernel-visible sources for contact attempts.
Its immutable construction overrides leave the shared descriptor table and
production defaults unchanged. A diagnostic target-wide exchange veto proves
causality; issue #10 now implements the [versioned granular policy](granular-interaction-policy.md).
Barrel bearing and feedback correction remain **Planned** for #11.

## Sampled player support

**Current:** the [version 1 granular policy](granular-interaction-policy.md) separates
material support capability from density and hard terrain. All nine powders can
support the sampled player when locally packed and stable; side resistance uses
a separate neighbourhood. The separate exchange checkpoint rejects powder/powder density reordering and
schedules Mercury/powder eligibility independently of viscosity.


## Opt-in transport profiles

**Current:** the [profile contract](../systems/flow-transport-and-profiles.md)
owns schema, inheritance, units, immutable native tables and explicit owner restart.
The Tower applies validated profiles through restart. Actual powder falls and
lateral Water mass transport drive bounded optional mixing and grain pickup;
horizontal sampling and cadence are separate fixed experiments.
Ordinary gameplay keeps Baseline; chemistry cadence, compact cells and CYSD1
are unchanged. No unsynchronized live descriptor mutation is introduced.

## Completed liquid specialization evidence

The [eleven-liquid review](../audits/2026-09-11-issue-15-coverage.md#per-liquid-final-coverage)
distinguishes generic mobility from Oil/Acid/Lava exceptions, lifecycle cadence,
Water partial redistribution and exchange. [Controlled sleep evidence](../operations/liquid-characterization.md#does-keeping-water-awake-fix-residual-leveling-or-films)
does not establish a stress/yield law or approve liquid unification. Production
semantics are unchanged; observation counters remain on the research branch.
