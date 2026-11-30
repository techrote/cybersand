---
title: Material Renaissance bounded material portfolio
status: Current
document-kind: contract
scope: Draft/HOLD MATERIAL-RENAISSANCE-001 catalogue, existing-material correction, ordinary showcases and acceptance boundaries
canonical-for: [material-renaissance-portfolio, material-renaissance-catalogue, material-renaissance-acceptance]
last-reviewed: 2026-11-30
related-documents: [materials-and-rule-kernels.md, material-renaissance-living.md, material-audition-consumers.md, material-appearance-and-rendering.md, ../operations/material-renaissance/owner-evaluation.md, ../operations/material-renaissance/exotic-materials.md, ../operations/material-renaissance/performance-registration.md]
---

# Material Renaissance

**Draft/HOLD in [PR #813](https://github.com/techrote/cybersand/pull/813), commissioned by [#807](https://github.com/techrote/cybersand/issues/807).**
The candidate adds 29 append-only materials, four ordinary Workbench starts and
one narrow existing-material liveness correction. Accepted intake was main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`. ObjectShard #797 and the active
Rapier work remain separate. This page describes implemented source; execution
receipts, runtime publication and owner acceptance remain distinct gates.

Start with the [physical evaluation guide](../operations/material-renaissance/owner-evaluation.md).
The [exotic catalogue](../operations/material-renaissance/exotic-materials.md)
and [living-pixel contract](material-renaissance-living.md) specify every
material's actual inputs, products, cadence, state and limits.

## Catalogue and creative purpose

The catalogue now contains **161 allocated slots, 159 nonempty paintable
identities and Empty as the eraser**. IDs 0–131 retain their identities;
10 remains invalid and Gas remains an alias of Smoke at 4. The old construction
range ends at 131. The following IDs are source-implemented candidates, not
reservations for future work.

| IDs | Materials | Useful interaction |
|---|---|---|
| 132–134 | Fuel Gas, Flammable Vapour, Ash | Persistent rising fuel, finite heavy vapour and a distinct settling residue |
| 135–138 | Resin, Cured Resin, Aerogel, Conductive Granules | Slow sealing, contact-assisted cure, finite Oil/Vapour sorption and movable charge |
| 139–145 | Nano Feed, Nano Waste, Nano Seed, Morph Gel, Branchite, Repair Gel, Scar Tissue | Paid branching, anchored growth and one-cell repairs that leave explicit waste |
| 146–149 | Synaptech, Pulse Cell, Inhibitor Cell, Grey Goo | Traveling excitation, refractory suppression, finite pulse sources and bounded selective replication |
| 150–156 | Branch Vine, Tide Kelp, Shore Creeper, Bloom Climber, Lumen Coral, Mycelium, Living Spore | Six contrasting finite growth forms, fruiting caps and actual daughter spores |
| 157–160 | Nibblebyte, Bloomboing, Lanternsnail, Coilviper | Grazing, finite pollen transport, paid detritus recycling and selective predation |

Cured Resin and Scar Tissue are intentionally structural products. Ash, Feed
and Waste use existing granular transport with distinct reaction roles. Active
materials have real movement, conversion, resource spending or propagation;
shader motion alone does not qualify a behavior. The ordinary PAINT palette
has Industrial, Programmable, Flora and Critter group separators. Hovering a
new material, or selecting it in Materials Lab Inspect, supplies a compact
Try/Watch/Limit recipe.

## Existing-material quality

The accepted source already implements the requested old vine/flower and
fungal forms, iridescent Mite projection, activated Rocket glow, whiter Steam,
organic Rust, deeper Sludge and differentiated woods. This mission preserves
those accepted appearances and adds new material-specific projection and
shader treatments. The first 132 palette and program rows remain unchanged.

The production correction is a pending-cold-contact deadline for **Molten
Glass**. An isolated cooling cell previously could rest before its next
four-tick thermal opportunity. The candidate schedules that opportunity through
the existing block wake mechanism. A hot resting cell still rests; the change
does not keep every liquid awake, replace the heat law or solve all of #354.
The industrial bench places twelve isolated cold cells beside a hot pool so
the difference can be observed with the normal Workbench.

The [quality test](../../native/tests/test_material_renaissance_quality.cpp)
retains the failing accepted-baseline witness and checks cold countdowns,
negative coordinates, seams, heat/temperature/Spark controls, masks, region
pause and deterministic worker execution. A retained ten-material legacy
trajectory fingerprint is unchanged. Local and hosted execution identities
must accompany any performance or compatibility claim.

## State, authority and conservation

New kernels extend the existing dispatcher: RenaissanceExotic 27, LivingPlant
28, LivingSpore 29 and LivingCritter 30. Existing kernel numbers 0–26 remain
stable. The two byte-domain material state values retain their meanings per
material; the existing precision carrier, chunk geometry, epoch and byte ID
are not widened. New local queries and writes stay within radius one, below
the existing maximum radius two. There is no ecological scheduler, script VM,
per-plant object, new entity manager or global population pass.

Finite mobile lifetimes/cure/charge use counters that travel with a cell, so
movement cannot evade expiry by changing coordinate phase. Plants split and
spend existing growth energy. Spores transfer a bounded genotype/budget;
critters neither reproduce nor regain life. Snail recycling and pollen delivery
spend extra life. Nano growth and repairs spend Feed into Waste. Grey Goo
shares a decreasing budget and cannot eat Water or arbitrary terrain.

Pulse Cell fuel is finite. **An already circulating Synaptech wave may persist
in a closed loop after its source is exhausted.** The population is fixed;
erasing the path or placing Inhibitor breaks propagation. This is a local
excitable-medium behavior, not a claim that every circuit must extinguish when
the source runs out of fuel.

All operations use existing native write/movement helpers and mask-visible
contact authority. A masked or excluded cell follows existing World pause
semantics. None of the new flora, spores, critters or nano rules creates,
consumes or replaces Water. Water checks compare the exact quantity ledger,
including overfill and ballistic ownership; occupied cell count can change
when the same quantity spreads into partial cells.

## Authoring, profiles and persistence

The ordinary Workbench owns painting, camera, Play/Pause, Step, material history,
Undo/Redo and authored Save start/Load start. Demonstrations are ordinary
1024×512 authored rectangle recipes with no hidden replenishment or custom
simulation owner. They preserve the selected Water policy. An authored start
is distinct from an evolved full physical checkpoint.

Materials Lab still admits only actual native consumers. Generic density
exchange is exposed for 35 eligible IDs; generic lateral viscosity is exposed
for 11, including Resin, Morph Gel, Repair Gel and Grey Goo. The existing
immutable between-tick profile transaction owns changes. Vertical falling is
not a viscosity measurement. Water, Lava, Acid and Oil do not gain a generic
viscosity control. Reaction editing still addresses the original 56 slots.
See the [consumer map](material-audition-consumers.md).

The source authoring catalogue is schema 2, with explicit names and IDs through
160. The isolated non-hard powder example moves to **161**, outside production.
Six [current-source Lab examples](../../materials/catalogue/fixtures/renaissance/)
coexist with the original examples. Original exports retain their old source
identity and are deliberately refused by the new catalogue; they are never
silently interpreted as Fuel Gas or automatically rebased.

The native descriptors and pair source remain compiled authorities. Generated
shadow metadata does not become a dynamic runtime loader. The protected-source
[successor record](../audits/2026-11-30-material-renaissance-source-transition.md)
preserves the immutable historical compatibility lock and independently admits
the new source checkpoint. Old descriptors, all 56 pair rows and all 19 retained
specialized records are protected. Four-word capability masks, source schemas,
policy identities and presentation consumers are qualified together.

No save format is widened or migrated. New-material authored round trips and
supported same-source native continuation are tested. The
[persistence qualification](../operations/material-renaissance/persistence-qualification.md)
separates authored starts, complete native checkpoints, area reentry and actual
fresh-process continuation, and records the untested host-registry boundaries.
Changed catalogue/policy
identity is explicit: an old source-bound profile, preset or full native snapshot
is not promised cross-version admission. Existing unsupported full-save families
and nondefault-profile refusals remain. Fallback recognizes the appended IDs
and appearance/authoring bounds; the new behaviors require the native runtime.
No fallback physics parity is claimed.

## Provenance and scope decisions

Personal-context recovery confirms the original 25 October 2026 commission at
19:51:20 UTC and proposal at 19:51:31 UTC, including six creative families and
the first twelve named morphogenesis/signalling candidates. The complete
36-name bank is reproduced in canonical #807. No original public artifact or
repository implementation was independently recovered from that conversation.
The [36-concept ledger](../operations/material-renaissance/exotic-materials.md#historical-36-concept-disposition)
records nine literal historical names implemented here and 27 deferred names;
analogous living materials do not falsely count as those deferred implementations.

Xenocean inspiration is pinned to
`3f3f004fae46531e0566cec6fd6111bcaf650e57`. Its plant programs, contract and critter
catalogue informed silhouettes and local behavior. The implementation is an
independent adaptation to CyberSand's material cells. The pinned tree did not
supply a license for source reuse; no JavaScript implementation, sprite or table
was transplanted. The living contract records inspected files and distinctions.
Complex Hilbert/Peano/dragon paths, swarm managers, memory networks and broader
predator/ecology systems remain deferred.

## Qualification and acceptance

Native lane suites cover finite budgets, material-specific effects, masks,
protected boundaries, worker parity, rest/reawakening and same-source
continuation. The integrated Godot test exercises every new ID through native
inspection, paint, Undo/Redo, authored save/reopen and the mounted Lab, then
loads and plays all four ordinary demonstrations. Headless execution establishes
state and UI protocol evidence; actual graphical runs provide saved frames for
visual review. Linux software rendering and Windows hosted rendering do not
establish performance on the owner's physical GPU.

The [registered performance contract](../operations/material-renaissance/performance-registration.md)
compares accepted and candidate sources with the same apparatus at 512, 1024
and 2048, one/four workers, sparse rest and active liquids, and separately
profiles heavy growth/mature ecology. Unchanged workloads require at least
95% median throughput retention; tails need explicit review. Failed attempts
remain evidence. Default workloads cannot be excused by new-material workload
costs. The Draft PR records unresolved gates and the latest source-bound receipts.

The scoped workflow builds pinned Linux and Windows runtimes, runs native and
sanitized witnesses, executes the ordinary graphical application and qualifies a
freshly extracted portable Windows ZIP. Publication of matching runtime bytes
requires the explicit guarded publication request and passing source/performance
and package evidence. A produced ZIP may remain HOLD while performance is being
resolved. No workflow promotes Ready, merges main or declares owner acceptance.

### Recorded graphical campaign 3

[Campaign 3](https://github.com/techrote/cybersand/actions/runs/46471121778)
executed source `32ebf5c13f860a185b66c370e9387002185ab4fb` with pinned Godot
`4.7.stable.official.5b4e0cb0f` and Linux native runtime SHA256
`3abc7ab7ade89105c510a7c4c8d5b931d8e84eeb3f6a1ec22be6860d68fa9c9d`.
The ordinary Renaissance Workbench suite passed 185 headless checks and 207
graphical checks. Both executions also passed the separate 391-check RAMCACHE
suite. The [original Linux artifact](https://github.com/techrote/cybersand/actions/runs/46471121778/artifacts/15404930962)
retains all process receipts, four before/after pairs and three detail frames.
Its ZIP SHA256 is
`583081b086062438bd128d37578c3f758fd0190fe6dc50e83d592bf113699161`.

The principal and living-material lane independently inspected all eleven
1600×900 Workbench frames. The complete overview boundaries and essential
controls are visible. Before/after comparisons show rising gas, settling vapour,
forked growth and wet vegetation; detail frames resolve pink flower accents,
lilac mushroom caps and localized wire excitation. Sparse critters and early
pollen transfer still need pause, zoom and Step during owner evaluation; late
stills do not prove those interactions. X11/Mesa llvmpipe is a software renderer:
roughly 140 ms median frame intervals and p95 up to 180 ms are recorded without
a smooth-play or physical-GPU claim.

The separate 161-slot atlas process **failed** because its inherited building
stillness loop incorrectly extended beyond building ID 131 to the new animated
materials. Eight new gas/gel/critter finishes triggered that inappropriate
assertion. All 161 slots were captured and no shader compilation error or legacy
building failure was reported. The successor test restores the original
81–131 building boundary, retains all-slot coverage, and independently tests
repeatable animation for those eight new finishes. The original failed receipt
remains evidence; a new graphical process must qualify the correction before
the Windows and publication gates can pass.
