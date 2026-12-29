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

**Current delivery: functional qualification passed; registered performance remains
HOLD.** [Campaign 7](https://github.com/techrote/cybersand/actions/runs/46491451278)
passed source, Linux, Windows and freshly extracted portable-evaluator checks.
One of twelve unchanged median-throughput gates retained 94.3084%, below the
registered 95% floor. The overall workflow therefore failed and runtime
publication was skipped. Physical owner acceptance remains pending.

The [portable Windows evaluator](https://github.com/techrote/cybersand/actions/runs/46491451278/artifacts/15419886101)
is available for owner evaluation. Extract its entire inner ZIP and run
**Open Workbench.cmd**. Its exact archive identity and execution boundaries
appear in the current qualification section below. Candidate binaries are in
that evaluator and the source-bound artifacts; the repository's tracked runtime
paths were not promoted.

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
| 139–145 | Nano Feed, Nano Waste, Nano Seed, Morph Gel, Branchite, Repair Gel, Scar Tissue | Paid branching, anchored growth that leaves explicit waste, and repairs up to five cells wide |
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
spend extra life; a delivery restarts a spent flower before it drops a spore. Nano
growth spends Feed into Waste, and Repair Gel builds Feed into its scar. Grey Goo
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
remains evidence. Campaigns 4–6 subsequently passed the corrected atlas; their
separate delivery outcomes are recorded below.


### Retained qualification and delivery history

Every attempt retains its original source and failure or pass. A later correction
does not relabel an earlier receipt. Production native and shader inputs have
remained at the reviewed `6daaf1f3b9680778d0af2f5fff8c25318d6a2a96` checkpoint;
subsequent changes reconcile current fixtures or repair delivery tooling.

| Campaign | Original result | Correction or remaining boundary |
|---|---|---|
| [1](https://github.com/techrote/cybersand/actions/runs/46457407666) | Stale 132-slot core assertion failed | Current catalogue tests explicitly cover IDs through 160 and reject 161; old building bounds remain 81–131 |
| [2](https://github.com/techrote/cybersand/actions/runs/46463177218) | Passed 108 core groups before a stale current inertial vector failed | Current 15-liquid vectors and a current receipt successor coexist with immutable historical oracles |
| [3](https://github.com/techrote/cybersand/actions/runs/46471121778) | Core, normal/sanitized suites, ordinary Workbench and performance passed; atlas failed | Corrected the inherited stillness assertion while retaining all 161 slots and explicit animation checks |
| [4](https://github.com/techrote/cybersand/actions/runs/46475835140) | Source/Linux/atlas passed; initial Windows checkout refused source identity; two performance p99 flags | Canonical checkout pins LF for automatic text; explicit CRLF attributes remain. Both tail flags remain HOLD |
| [5](https://github.com/techrote/cybersand/actions/runs/46481541522) | Source/Linux/performance and actual Windows native/graphics/atlas passed; package assembly refused eleven frames | The successor requires the seven inherited frames plus exactly four Renaissance scenes, preserving all original image checks |
| [6](https://github.com/techrote/cybersand/actions/runs/46484050943) | Source/Linux/performance and actual Windows native/graphics/atlas passed; the offline package clone failed source identity | The fresh clone also needs explicit `core.eol=lf`; no portable ZIP or full relocated Lab qualification was produced by this attempt |
| [7](https://github.com/techrote/cybersand/actions/runs/46491451278) | Source/Linux/Windows and the complete freshly extracted evaluator passed; one registered median-throughput gate failed | Exact owner ZIP qualified; 94.3084% retention remains below 95%; runtime publication skipped; physical owner acceptance pending |

Campaign 6 used source `df087600128c8af038e84cd078b65d66a28f04f2`, tree
`e142d70037d17c2e7ee505fbc7d9f5b304b0ef24`. Independent review matched all
2,745 execution inputs and 117 native inputs. Its
[source artifact](https://github.com/techrote/cybersand/actions/runs/46484050943/artifacts/15409479047)
confirms 192 unfiltered core groups and all four material suites normally and
under ASan/UBSan. Its
[Linux artifact](https://github.com/techrote/cybersand/actions/runs/46484050943/artifacts/15408594864)
confirms 185 headless and 207 graphical Renaissance checks, separate 391-check
RAMCACHE invocations, all three native-qualified viscosity profiles and the
complete atlas. The
[Windows artifact](https://github.com/techrote/cybersand/actions/runs/46484050943/artifacts/15412625839)
confirms four actual native material executables, 207 graphical Workbench
checks, 391 RAMCACHE checks and the 161-slot atlas before assembly failed.
Its SHA256 is `867ac8a166046412d728e17c36cefeb20eb1e5907c7d4f53d88ce4665aa1c8bb`.

The second checkout defect is distinct from the initial runner checkout. Git's
`text=auto` attributes still choose native Windows line endings when only
`core.autocrlf=false` is set. Read-only filter reproduction identifies the same
seven strictly hashed text paths; explicit LF restores their candidate bytes
while declared PowerShell/Batch CRLF files remain respected. The verifier is
unchanged. Campaign 7 subsequently passed the corrected clone and complete
freshly extracted evaluator, while retaining its separate performance HOLD.

The [complete performance record](../operations/material-renaissance/performance-results.md)
retains all local and hosted measurements. Campaign 6 passes all 108 process
records, all 12 median gates and all strict tails, with minimum retention
98.417184% and maximum tail ratio 1.054652. These are standalone GCC 13/O2
World probes. Shipped O3 extension throughput and physical owner performance
remain separate; earlier local O3 failures and campaign 4 tail flags remain
unresolved. No host-noise or memory-layout cause is asserted without proof.

Windows graphics use ANGLE over Microsoft Basic Render Driver; Linux uses
llvmpipe. All reviewed scenes retain readable framing, growth forms and material
finishes, but software frame intervals are not a smooth physical-GPU claim.
All 29 physical samples and the evolved RAMCACHE capsule match across the
reviewed Windows/Linux runs. Authored-start saves and scoped evolved-state
continuation remain separate capabilities.


### Current source and delivered evaluator: campaign 7

The qualified source is `41da04299612101cebc5df9787a697329177d653`, tree
`12b5b1c76c00134ab9fef61b965444db068ef96a`, with Godot
`4.7.stable.official.5b4e0cb0f`. Closing edits to this page and the performance
record are documentation-only; they do not reidentify or modify the delivered
archive or any qualified native/application input.

| Evidence | Verified result |
|---|---|
| [Original source artifact](https://github.com/techrote/cybersand/actions/runs/46491451278/artifacts/15414140448) | 192 unfiltered core groups; 17 portable-clone guards; four material suites normally and four under ASan/UBSan |
| [Original Linux artifact](https://github.com/techrote/cybersand/actions/runs/46491451278/artifacts/15414226874) | All 2,745 execution and 117 native inputs matched; 185 headless and 207 graphical Renaissance checks; separate 391-check RAMCACHE process in each invocation; 4,008/4,030 inherited checks; exact frame contract; three native viscosity profiles; 161-slot atlas |
| [Original Windows/package artifact](https://github.com/techrote/cybersand/actions/runs/46491451278/artifacts/15419836141) | Four actual native material executables; 207 graphical Renaissance and 391 RAMCACHE checks; exact seven inherited plus four Renaissance frames; native profiles; 161-slot atlas |
| Fresh portable authoring | Complete isolated Materials Lab UI: 234 checks, zero failures; World Lab UI: 204 checks, zero failures; bundled native authoring tools exercised |
| Shipped launcher | The exact `Open Workbench.cmd` executed from the fresh writable extraction, with nonce-bound native startup receipt and actual graphical frame |
| Second fresh extraction | 207 graphical Renaissance checks and 391 scoped RAMCACHE checks; all four ordinary starts loaded and played |
| Registered performance | **HOLD_PERFORMANCE_GATE**: 11/12 median gates pass; one fails; zero strict tail flags; all source, repeat and worker-parity checks pass |
| Publication and acceptance | Runtime publisher **skipped**; repository tracked runtimes unpromoted; PR **Draft/HOLD**; owner acceptance **PENDING** |

The delivered inner `CyberSand-Material-Renaissance-Windows.zip` is exactly
**1,426,212,740 bytes**, SHA256
`12b528e9f7ec381d86f2ac44ad2eb2beb1437c04e002406bafe97d0ae5c3123e`.
This identity matches the original Windows fresh-extraction receipt. Its package
manifest SHA256 is
`83e67dec04aea39219ba69d8d6a2a0de2c1eb79a2d42b92cae55e463b30d8631`.
The Windows native DLL SHA256 is
`e8d1d11196e8b255fbbdfceaf2c3d3485a8120928b3863b279966cb10a0a1487`;
the Linux native library SHA256 is
`3abc7ab7ade89105c510a7c4c8d5b931d8e84eeb3f6a1ec22be6860d68fa9c9d`.
The original Windows evidence ZIP SHA256 is
`6eff91f727166ee1e1125db1f8ac87aa9a58788379a251f289185c69713def17`.
The downloadable GitHub artifact is an outer transport archive; the owner ZIP
identity above belongs to its inner evaluator, not that outer wrapper.

A separate [exact-byte transport run](https://github.com/techrote/cybersand/actions/runs/46503094260)
split the existing owner ZIP for transfer. Every part and the reassembled archive
were independently hashed against the original receipt. It did not rebuild,
repack, requalify or alter the evaluator. The package retains all seven original
performance files, its explicit HOLD, publication ineligibility and pending
owner acceptance.

The current performance failure is **2048-square sparse rest with four requested
workers and zero observed material workers**: baseline median 52,946.3013854
semantic ticks/s versus candidate 49,932.8223119, or **94.30842382820159%**
retention. All 108 processes and 156,672 measured semantic ticks are retained.
The p95/p99 ratios are 0.9957809467555481 and 1.0264900662251655. The cause is
unresolved. These standalone GCC 13/O2 World probes do not measure the shipped
O3 extension, application FPS or physical Windows/GPU throughput. Earlier
passing campaigns do not supersede this failure; earlier local O3 failures and
campaign 4 tail flags also remain. No threshold, interval or failed attempt was
removed to enable publication.

The full isolated Lab suites run headlessly and establish automated authoring
behavior, including real bundled compilation. They do not establish human
file-picker/focus/DPI or complete visual-layout acceptance. `Open Materials
Lab.cmd` was not separately invoked; its scene and tests were exercised. The
fresh evaluator carries the verified source atlas; no separate fresh-extraction
161-slot rerender is claimed. The principal inspected all four fresh mature
showcase frames, and the living-material lane reviewed all 22 source/fresh
Renaissance frames, the source atlas, shipped launcher and both fresh Current
scene Lab panels. Sparse organisms and early pollen still require pause, zoom
and Step for physical evaluation.

All 29 physical samples and the evolved RAMCACHE capsule match across the
reviewed Linux and Windows executions. RAMCACHE continuation is specifically the
actor-free 512-square, one-worker, FreeMass family; it is not a claim of complete
evolved-state saving for the 1024-by-512 showcase worlds. The existing owner guide
keeps authored Save start, native continuation and configuration Revert distinct.
Main remains untouched, and no Ready promotion or merge is authorized by these
receipts. Performance resolution and explicit physical owner acceptance remain
required before acceptance.
