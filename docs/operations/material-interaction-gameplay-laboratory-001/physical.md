---
title: Physical material gameplay laboratory
status: Current
document-kind: guide
scope: Experimental authored quarry and loading-mill scenarios; source-backed physical-material expectations and observation procedure
canonical-for: [material-gameplay-physical-001]
last-reviewed: 2026-12-13
related-documents: [../../systems/materials-and-rule-kernels.md, ../../systems/material-behaviour-primitives.md, ../microscenarios-programme.md]
---

# Physical material gameplay laboratory

**Experimental / Draft / HOLD.** These two 1024 × 512 environments are finite
ordinary Workbench authored starts. Existing native material rules and the
existing rigid actor own their subsequent behavior. The authoring provider adds
no material law, simulation loop, automatic replenishment or structural solver.

The admitted source inspected for this lane is
`521cf16d94e16e49811fd4707556b96fcc642c36` (the merge of #976). Statements below
headed **source expectation** describe inspected implementation. They do not
substitute for dated runtime observations in the mission evidence register.

## The environments

| Start | Composition and purpose | Intervention opportunities |
| --- | --- | --- |
| `mig001_flooded_quarry` — The Flooded Quarry | A stepped quarry cut into continuous mineral strata, connected old mine workings, a timber spoil deck, a flooded sump and a high-bank pump house. The geology provides stable paths while loose material can obstruct the lower routes. | Remove the timber spoil shelf, excavate beneath the grey Stone seam, then open the sump's spill lip. |
| `mig001_sorting_works` — The Sorting Works | An abandoned ore silo discharges through a diagonal chute into a warehouse bay. Catwalks, a broken roof, stored Dust/Coal, mineral heaps and a side stockpile form one connected industrial environment. A genuine `reference_barrel` rests on a cuttable shelf. | Open the narrow hopper gate, remove the barrel shelf, then undercut the Stone stockpile. |

The code lives in
[material_gameplay_physical_scenes.gd](../../../godot/scripts/material_gameplay_physical_scenes.gd).
`descriptions`, `has_scene` and `create` follow the existing Workbench authored
start pattern. `metadata` and `interventions` retain the finite observation
recipe. The starting material plane can be recreated from the same ordered
rectangle edits without interpreting a screenshot.

Both worlds fit the existing 32,768-rectangle authoring limit. The authored
geometry seed is `13122026`; it governs deterministic geometry, not the native
simulation random seed. A runtime record must identify the native seed/config
separately. Editing an authored start is not a live physical-state replay.

The quarry has no actors. The mill authors one ordinary `reference_barrel` at
`(722, 278)` with the existing default options, unchanged mass and gravity. The
barrel is an existing live rigid actor, while the mill's pipework, beams and
walls are fixed native terrain. No script pretends those fixed cells are moving
machinery. No ObjectShard extraction is required to play either start.

## Material coverage and source expectations

The native catalogue is the authority for identities, valid slots and motion
families. Names alone do not imply a physical property. In particular,
**Stone (13) and GraniteBlock (40) have different behavior**, and a decorative
steel or copper building material does not inherit base Metal's electrical
kernel. The authored Shadow catalogue is schema 5, with 198 allocated slots,
reserved invalid slot 10, and Empty at 0; material population and selectability
must be reported separately from allocated-slot count.

| Family / representative native IDs | Implemented behavior relevant here | Useful partners / meaningful question | Evidence status at authoring checkpoint |
| --- | --- | --- | --- |
| Sand 2, Salt 23, Rust 29, Ash 134, NanoFeed 139, NanoWaste 140 | Shared powder kernel uses gravity, diagonal fallback and permitted density exchange. Some members additionally participate in contact chemistry. | Does a small support opening release a finite pile, and do mixed densities produce useful sorting or blockage? | Source inspected. Sand/Rust/Salt authored; Ash/feed/waste not exercised by these two starts. |
| Stone 13 | Vertical-only movement. With ordinary `state_b == 0`, Stone can stop when both upper diagonals contain Stone. This differs from freely sliding Sand and from immutable rock. | Undercut the Stone seam/stockpile and inspect retained bridging, edge fall and access obstruction. | Source inspected; no realistic support claim inferred from the bracing rule. |
| Dust 14 | Powder fall/slide; becomes Fire on a due hot contact unless explicitly enabled absorption quenching prevents it. | Settling in protected warehouse bays; separately controlled ignition or wetting. | Settling authored; ignition is a cross-family follow-up. |
| Coal 27 | Mobile powder with its separate burning kernel. | Granular heap before ignition; fuel after a deliberate disturbance. | Finite stored deposits authored; no fire inserted by the automatic physical sequence. |
| ConductiveGranules 138 | Movable granular material handled by the Renaissance Exotic kernel, with electrical behavior distinct from an inert decorative metal. | Mixed spoil and discharge bays; add a controlled Spark only in a separately recorded electrical experiment. | Granular presence authored; conductivity not claimed tested. |
| Cement 30 → Concrete 31 | Cement flows as a yielding liquid and cures. On a due lifecycle step, Water/Brine contact advances cure by 4, Concrete by 2, otherwise air by 1; no qualifying contact means no cure decrement. | Cast a bridge or plug and verify real supported continuity before loading. | Source inspected. Concrete terrain authored; Cement conversion remains untested here. |
| Paste 20, Slush 21 | Yielding-liquid behavior retains lateral yield/heap limits distinct from freely leveling Water. | A cohesive-looking spoil or temporary obstruction; compare without calling it soil compaction. | Source inspected, not authored in this lane. |
| Wood 7, OakTimber 46, PinePlanks 81, Plywood 87 | Fixed terrain with the bounded combustible kernel. Removing its supporting cells does not automatically convert its remaining cells into falling rigid timber. | Cut an actual shelf to release loose cargo; later ignite a timber installation. | Used as removable shelves, ladders and mine props. |
| LimestoneBlock 38, SandstoneBlock 39, GraniteBlock 40, BasaltColumns 100 | Fixed terrain under their ordinary kernel; relevant authored pair rules and broad Acid corrosion may still change material. | Distinguish stable geological context from loose Stone and Sand during excavation. | Used as quarry strata and the mill's fixed stockpile surround. |
| RedBrick 43, IndustrialBrick 57, Concrete 31, ReinforcedConcrete 58 | Fixed architecture. Catalogue presence is not a general stress/support/failure simulation. | Stable navigation and containment; erosion/corrosion or genuine rigid conversion belongs to explicitly configured experiments. | Used as architectural context. |
| SteelPlate 62, PaintedSteel 63, CorrugatedSteel 64, RustedSteel 65, SteelGrating 66, SteelPipe 68 | Fixed building materials. Names such as Grating/Pipe do not create native porous grates or hidden transport devices. Openings and channels must be physically authored. | Discover geometric clogging and flow redirection without invisible conveyors. | Used as explicitly solid channel geometry and architectural framing. |
| PackedEarth 56, RammedEarth 109 | Fixed terrain under ordinary rules, not a calibrated compaction or soil-bearing model. | Compare with loose Sand; do not describe this color/material contrast as measured compaction. | Used as haul road and ground. |
| Water 3 | Selected existing Water solver supplies all transport; the laboratory recommends WaveFlow for the ordinary quarry. | Finite sump release into disturbed granular terrain. | Authored finite pool; no PressureFlow ocean or PF-gas stress workload. |

Implementation references:
[material definitions](../../../native/include/cybersand/material.hpp),
[base kernels](../../../native/src/world_base_kernels.inc),
[Renaissance Exotic kernels](../../../native/src/material_renaissance_exotic.inc),
[generated capability predicates](../../../native/include/cybersand/material_capabilities.hpp),
and [authored catalogue](../../../materials/catalogue/catalogue.json).
`hard_surface` and `granular_support` are explicit capability sets; they are not
inferred from numeric ID ranges, display names or a generic material phase.

## Reproducible intervention sequences

Run each sequence from a freshly installed authored start with the same applied
configuration. Preserve the initial environment, settled state and individual
intervention receipts. Tick numbers below are requested completed native
frontiers, not wall-clock delays or assumed achieved progress. If a frontier
cannot be reached, retain the actual last completed tick and failure context.

### Quarry sequence

| Requested tick | Operation | Question and interpretation |
| --- | --- | --- |
| 0 | Capture the installed world and inventory. | Does it match the selected authored recipe before native evolution? |
| 120 | Observe without editing. | Which grains settle, and is the finite Water basin stable enough for a meaningful intervention? |
| 240 | Erase rectangle `[438,330,118,5]` (the pale timber spoil shelf). | Does finite Sand/ConductiveGranules fall into the excavated gap and obstruct the lower route? Record residual material and any unexpected bridging. |
| 300 | Capture intermediate consequences. | Preserve the falling/distributing state rather than only its final pile. |
| 480 | Erase `[94,412,154,12]` beneath the lower grey Stone seam. | Compare Stone's explicit upper-diagonal bracing behavior with the released Sand. A suspended seam is not automatically a new defect. |
| 720 | Erase `[577,401,9,31]` in the sump's left spill lip. | Does the finite pool reach the altered route, and does contact with loose material make useful passage/blockage? |
| 960 | Capture evolved state and native/material counts. | Distinguish a visually attractive change from demonstrated transport/conversion. |

The registered sequence combines several interventions for discovery. To
attribute a particular consequence, repeat from a fresh world with only that
one edit and the same observation horizon. Do not call one run repeatable.

### Sorting Works sequence

| Requested tick | Operation | Question and interpretation |
| --- | --- | --- |
| 0 / 120 | Capture initial / unassisted settled state. | Establish both the cargo distribution and the actual barrel pose on its shelf. |
| 240 | Erase `[154,266,24,6]`, the narrow timber hopper gate. | How much finite Sand/Rust reaches the connected chute? Preserve clogging and retained pockets as findings. |
| 300 | Capture the discharge in progress. | Does the material follow the physically authored route into the loading bay? |
| 480 | Erase `[690,292,62,6]`, the barrel's shelf. | Does native terrain removal occur, and does the real rigid barrel then fall? Report edit refusal separately from failure to wake/fall. |
| 600 | Capture barrel and surrounding pile. | Record actual pose/contact consequences; do not infer forces from a still image. |
| 720 | Erase `[814,370,112,5]`, the Stone stockpile floor. | Compare loose Stone behavior with the surrounding fixed GraniteBlock. |
| 960 | Capture the evolved mill and counts. | Identify changed routes, useful obstructions and behavior that remains unconvincing. |

The ordinary eraser can reproduce these actions by selecting a fine brush and
cutting the indicated shelf/gate. The exact rectangular edits are retained for
bounded application-driven replay through normal native edit APIs. They are
not permission for an independent material simulator.

## Wetting and behavior-primitives boundary

These starts leave wetting and every optional absorption mechanism off, matching
ordinary defaults. There is no separate Wet Sand catalogue ID in this source.
The admitted implementation can explicitly enable behavioral wetness on
Sand/Dust/Gunpowder, with separate cohesion, heat-drying, quench and slurry
mechanisms. That state consumes no Water mass and changes no density or Water
solver law. It must not be described as measured physical moisture conservation.

Behavior profiles replace their material's ordinary kernel. They cannot share
the same compact-state ownership with wetting on those materials. Profiles or
wetting also make the ordinary CYPS/CYSD1 file persistence route refuse; a saved
authored material plane does not preserve that live experimental state. See the
[opt-in contract](../../systems/material-behaviour-primitives.md) before a
separate wet/dry comparison. The normal quarry remains useful without enabling
those controls.

## Observation ledger and follow-up priorities

At the initial authoring checkpoint, both providers pass the actual
`Setup.validate` with the admitted native bridge under the pinned
Godot `4.7.stable.official.5b4e0cb0f`: the quarry contains 4,354 rectangles and
zero actors; the mill contains 3,403 rectangles and one barrel. A separate
Godot 4.7.2 syntax/geometry execution with a minimal Setup stub checked that all
generated rectangles are in bounds and have valid ordinary material IDs.
These are authored-geometry and schema checks. They are **not** mounted
Workbench execution, native simulation, actor qualification, a screenshot
capture, or a Windows performance result.
The actual application runner and independently reviewed screenshots must
provide those separate records before any observed-behavior claim is made.

For each run retain actual source/tree and local delta, native library hash,
Godot identity, platform/renderer, seed, solver/applied settings, workers,
completed ticks, render FPS/frame time, native tick time, active population,
edit acceptance, and original screenshot files. Use the same camera for initial
and evolved comparisons. A half-complete observation is retained with its
actual progress; it is never promoted to a complete horizon.

Prioritize follow-ups by demonstrated gameplay impact:

- If ordinary shelf removal refuses or the barrel fails to fall, capture the
  actual edit result and actor/terrain state, then reduce it to one loaded
  shelf. Coordinate with the owner-feedback mechanical mission; do not rewrite
  ObjectShard or vehicle authority here.
- If the ore chute clogs, first inspect the actual geometric contact route and
  residual material. A narrow opening can intentionally make a good player
  obstacle; it is not automatically a powder-law defect.
- If Stone remains suspended, compare against its explicit bracing rule.
  Record the visual/gameplay limitation before proposing broader support laws.
- If Water does not affect the bank as imagined, distinguish actual density
  displacement from unimplemented erosion, absorption or structural failure.
- If static architecture persists after support removal, document ordinary
  terrain semantics. A future destructible architectural edition can use a
  separately qualified rigid/ObjectShard representation without blocking the
  present material exploration.

No observation in this lane admits a new friction, compaction, bearing-capacity,
conservation, full structural failure or Windows owner-acceptance claim.
