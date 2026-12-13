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
| `mig001_sorting_works` — The Sorting Works, recipe 2 | An abandoned ore silo feeds a diagonal chute toward a warehouse bay. Flow retention and blockage are part of the observed behavior, not a promised efficient conveyor. Catwalks, a broken roof, stored Dust/Coal, mineral heaps and a side stockpile form one connected industrial environment. A genuine `reference_barrel` rests on a cuttable shelf. | Open the narrow hopper gate, remove the barrel shelf, then undercut the Stone stockpile. |

The code lives in
[material_gameplay_physical_scenes.gd](../../../godot/scripts/material_gameplay_physical_scenes.gd).
`descriptions`, `has_scene` and `create` follow the existing Workbench authored
start pattern. `metadata` and `interventions` retain the finite observation
recipe. The starting material plane can be recreated from the same ordered
rectangle edits without interpreting a screenshot.

Both worlds fit the existing 32,768-rectangle authoring limit. The authored
geometry seed is `13122026`; it governs deterministic geometry. Native material
randomness uses tick, cell coordinates and stream; the admitted diagnostic
constructor has no general native seed setter. Record actual configuration,
completed ticks and source identity. Editing an authored start is not a live
physical-state replay.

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

The ordinary gallery observations in this lane used wetting and every optional
absorption mechanism off, matching the tested defaults. The recipes preserve
the current experimental configuration rather than forcing it off. There is
no separate Wet Sand catalogue ID in this source.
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
The actual application runner and independently reviewed screenshots provide
those separate application records. The native observations below are scoped
to their material-only consumer.

For each run retain actual source/tree and local delta, native library hash,
Godot identity, platform/renderer, seed, solver/applied settings, workers,
completed ticks, render FPS/frame time, native tick time, active population,
edit acceptance, and original screenshot files. Use the same camera for initial
and evolved comparisons. A half-complete observation is retained with its
actual progress; it is never promoted to a complete horizon.

### Completed native material observations, 13 December 2026

The actual pinned Godot 4.7 process executed the admitted native library with
SHA-256 `e8ba4c7b494f7f977dd79472052b61c61f670b24857aafb4394cbe7090f3c885`.
Each observed World had one native worker, the full 1024 × 512 simulation
window, WaveFlow enabled, and the default liquid policy. The native random
function is keyed by tick, cell coordinates and stream; this diagnostic
constructor has no separately configurable native seed. Wetting and profiles
were confirmed off by native readback. No rigid actor was installed in this
diagnostic consumer.

The [original six-run record](evidence/physical-native-v1.json) includes an
unassisted 960-tick control and two 960-tick intervention executions for each
environment. All scheduled material edits were accepted and all six runs
completed their requested frontier. The two intervention repetitions match
material-plane, native state and physical hashes at every sampled frontier in
each scenario. This is repeatability for this fixed native consumer and worker
configuration; it is not a cross-worker or mounted-application replay claim.

| Finding | Actual observation | Gameplay implication |
| --- | --- | --- |
| Finite quarry spoil release | By tick 480, 2,348 Sand and all 666 ConductiveGranules occupy the region below the removed shelf. The unassisted control has neither there. Global Sand mean height changes from 352.55 at settled tick 240 to 427.85; all 3,656 Sand cells remain present. | A small local cut produces a large, finite terrain redistribution and changes the lower route without scripted replenishment. |
| Sump release | At tick 960, the defined region left of the lip contains 405 Water cells after intervention versus 7 in the control. Total stored Water quantity is exactly 1,212,525 native quantity units at every sampled frontier of these runs, while occupied Water-cell count changes. | There is actual flow into the altered route. Cell count alone would misdescribe quantity; the sampled quantity evidence is separate from appearance. |
| Quarry Stone seam | Mean Stone height changes from 399.64 to 428.62 after the undercut, while the control remains at 399.64. All 1,976 Stone cells remain. | This seam does progressively move; its behavior should not be summarized as universally suspended Stone. |
| Mill Stone stockpile | Mean Stone height changes only from 350.57 to about 350.65 after floor removal by tick 960. All 3,192 Stone cells remain in the stockpile observation region. | A different geometry retains a strongly braced pile. This is a useful contrast with Sand and the quarry seam, not proof of calibrated structure mechanics. |
| Original mill chute, adverse | No Sand or Rust reaches the defined loading bay by tick 960. Actual native material readback shows a vertical escape below the hopper throat and a growing pile at the silo foot. | This was an authored route failure. The original trajectory remains retained; it was not labelled an engine defect. |

The revised mill raises and steepens the existing chute, places its support
below the material route and closes a two-cell spout gap. It changes only
authored geometry. An [intermediate 960-tick pair](evidence/physical-native-v2-intermediate.json)
and a [single 4,800-tick continuation](evidence/physical-native-v2-intermediate-extended.json)
are preserved with their exact local-source patch. That intermediate version
still spilled material: only 120 Sand and 4 Rust were in the intended bay at
4,800, with 4,972 Sand and 1,068 Rust remaining in the hopper. The longer run was
executed once and is not called repeatable.

The [final recipe-2 pair](evidence/physical-native-v2.json) completed 960 ticks
twice with matching material and physical hashes throughout. The spout gap is
closed and some cargo arrives, but delivery remains limited: 84 Sand and 4 Rust
are in the bay at tick 960, while 9,835 Sand and 3,234 Rust remain in the hopper.
Keep this as a granular handling/retention playground. Do not present the
bounded authoring correction as an efficient material transport machine or
as a powder-law improvement. The shelf-removal edit is accepted in these
material-only runs; the barrel's actual motion requires the mounted Workbench
observation.

Native call timing is practical evidence for this headless consumer only:

| Repeated intervention run | Mean / p95 native call wall time | Maximum observed call |
| --- | --- | --- |
| Quarry 1 / 2 | 1.489 / 1.978 ms; 1.535 / 2.271 ms | 10.366 / 9.880 ms |
| Final mill 1 / 2 | 2.391 / 3.736 ms; 2.550 / 4.059 ms | 20.470 / 32.518 ms |

These measurements include synchronous `simulation_tick` call cost under the
shared Linux host; rendering and rigid actor work are absent. They are not
render FPS, owner-PC performance, a real-time guarantee or an engine speedup.

[Custody metadata](evidence/physical-native-custody.json) records original report
hashes, write timestamps, source boundaries and the intermediate source patch.
The first temporary probe used a nonexistent `worker_threads` property rather
than the exposed getter, so result recording aborted. It was corrected to
`get_worker_threads()` and all six original trials reran; no failed preparation
record is counted as a successful experiment.

### Paired Wet Sand shore witness

The separate [Wet Sand native report](evidence/physical-native-wet-shore.json)
records four completed runs on 2026-12-13, two repetitions in each mode, each
through **1,920 completed native ticks**. This is a literal `384 × 256` crop of
the Quarry, beginning at `(384, 256)`: its elevated spoil shelf, stepped banks,
sump, Sand lining and connecting shore remain intact. The crop contains 1,537
ordered rectangles, 3,280 initial Sand cells and 4,755 initial Water cells. It
is a bounded companion witness, not an additional mounted gallery environment.

The existing `create_material_primitives_world` factory constructs each mode
before the same diagnostic reset and recipe installation. Actual native
configuration is retained at factory creation and every observation frontier:

| Configuration | Ordinary comparison | Explicit opt-in comparison |
| --- | --- | --- |
| `sand_wetting_enabled` | `false` | `true` |
| `absorption_mechanisms` | `0` | `1`: cohesion only |
| Behavior profiles | Disabled; zero profiles | Disabled; zero profiles |
| `absorption_state_owned` | `false` | `true` |
| `physical_continuation_supported` | `true` | `false` |
| Water and workers | WaveFlow, default liquid policy, one native worker | Identical |

No heat drying, quench, slurry or evaluation profile was enabled. The same
shelf cut occurs at tick 240 and sump opening at tick 720. The probe records
the translated edit rectangles and acceptance receipts. This is a comparison
of **wetting plus cohesion together**; it cannot assign each effect separately
to those two mechanisms.

| Measured outcome | Ordinary disabled mode | Wetting plus cohesion |
| --- | --- | --- |
| Sand cells with nonzero native wetness at ticks 120–1,920 | 0 | 932 at every sampled frontier |
| Sum of Sand wetness bytes at tick 1,920 | 0 | 196,392 |
| Total Sand cells at every sampled frontier | 3,280 | 3,280 |
| Final mean Sand y within the crop | 177.657317 | 177.659146 |
| Final Sand cells in the defined shore region | 749 | 749 |
| Final Water cells in that shore region | 745 | 736 |
| Stored Water quantity at every sampled frontier | 1,212,525 native units | 1,212,525 native units |

Within each mode, both repetitions match material-plane SHA256, native state
hash, physical hash, wetness histogram and sampled Water inventory at every
retained frontier. All four runs completed without a native failure and both
edits were accepted. The native Sand state is measured through the existing
`inspect_pressure_cell` binding's stored `state_a`, masked with `255`; the
binding returns that stored field for any in-bounds cell even when its
PressureFlow `available` flag is false. That flag is not treated as wetness
availability. The implementation is in
[cyber_native_cell_world.cpp](../../../godot/native_extension/cyber_native_cell_world.cpp);
the byte layout and supported material/liquid pairs are in
[absorption.hpp](../../../native/include/cybersand/absorption.hpp).

**The geometric effect is weak in this shore.** The enabled mode demonstrably
owns nonzero wet state, but its final Sand mean differs by only about 0.00183
cell, and the measured shore retains the same Sand population. Most released
spoil remains separated from the finite pool by the original quarry geometry.
Do not present these results as a dramatic sandcastle, bulk moisture uptake,
calibrated erosion or an isolated cohesion qualification. They establish that
the opt-in capability is actually available and configuration-dependent,
while showing that a flooded scene alone does not guarantee conspicuous
cohesion gameplay. A later targeted shoreline edition could place a small
undercut in the moderately damp band and observe drainage/drying; that has not
been executed in this mission.

The Water quantity result is a statement about the sampled native inventory,
not a measured physical volume or general moisture conservation. The admitted
absorption rule changes compact state without consuming Water. The opt-in
configuration explicitly reports that physical continuation is unsupported;
reconstruct the authored recipe and controls rather than claiming that an
ordinary save file preserves the live wet state.

Native call wall-time means were 1.112 and 1.067 ms in the disabled pair and
1.265 and 1.278 ms in the enabled pair. Their p95 values were 1.785/1.772 ms
and 2.129/2.126 ms respectively. These are shared-host native-only timings;
state sampling, rendering, rigid actors and application publication are
outside the measurement. The report and
[custody record](evidence/physical-native-wet-shore-custody.json) retain exact
source, recipe, probe and runtime identities. No native-only image is offered
as an application screenshot.

Repeat this bounded pair using
[probe_material_gameplay_wet_shore.gd](../../../godot/tests/probe_material_gameplay_wet_shore.gd)
with the same source-matched runtime and environment variables as the physical
companion below, substituting its script path. It emits
`physical-native-wet-shore.json`; its fixed horizon is 1,920 completed ticks
and its four trials cover two repetitions per mode.

### Repeating the native companion

[probe_material_gameplay_physical.gd](../../../godot/tests/probe_material_gameplay_physical.gd)
executes the current authored recipes and intervention lists through the native
diagnostic API, preserving a separate control and two repetitions. Run it from
the repository with the source-matched native runtime already materialized:

```sh
MIG_PHYSICAL_OUTPUT_DIR=/tmp/cybersand-physical-observation \
MIG_SOURCE_COMMIT=$(git rev-parse HEAD) \
MIG_SOURCE_TREE=$(git rev-parse HEAD^{tree}) \
godot --headless --audio-driver Dummy --path godot \
  --script res://tests/probe_material_gameplay_physical.gd
```

The default horizon is 960 completed ticks. Set `MIG_PHYSICAL_HORIZON=4800` for
a deliberately longer run; record it as a different observation horizon.
Without caller-supplied source identity, the report leaves it unknown rather
than guessing. Output paths contain actual JSON observations. The ordinary
gallery and its screenshots remain the route for player-facing evaluation.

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
