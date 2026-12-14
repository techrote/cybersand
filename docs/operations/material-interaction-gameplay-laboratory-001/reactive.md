---
title: Material gameplay laboratory — reactive environments
status: Current
document-kind: guide
scope: Experimental authored reactive environments, admitted source behavior, reproducible interventions and execution boundaries
canonical-for: [material-gameplay-reactive-environments]
last-reviewed: 2026-12-13
related-documents: [../../systems/materials-and-rule-kernels.md, ../../systems/material-behaviour-primitives.md, ../../systems/water-design.md]
---

# Reactive environments

**Experimental / Draft / HOLD.** Cinderwater Foundry and Saltworks Reservoir are
finite authored starts for the ordinary integrated Workbench. They use the
admitted native material catalogue and kernels. No engine rule, Water default,
runtime publication policy or machinery subsystem changes in this contribution.

The final recipes have completed six actual native executions: two intervention
runs and one unassisted control for each environment. Foundry reached tick 4800
in all three runs; Saltworks reached tick 1200. Every recorded physical hash
matches between the two independent intervention runs. A smaller contact witness
adds 28 actual runs across seven material partners and two Water configurations.
The [evidence index](evidence/reactive-native-evidence-index.json) identifies the
source, runtime, configuration and raw receipts. These native measurements
complement the parent mission's integrated Workbench screenshots; they are not
themselves rendered application evidence or owner Windows acceptance.

## Playable starts

| Environment | Composition and question | Initial authoring |
| --- | --- | --- |
| **Cinderwater Foundry** | A hillside cooling reservoir discharges through an open spillway into a firebrick furnace. A closed gas bell and finite oil/filter trench occupy the service district. Can one intervention reshape the furnace while the adjoining material processes remain distinguishable? | 1024 × 512; 1,284 rectangles; 187,265 nonempty cells; 20,818 Water, 9,010 Lava, 1,896 MoltenGlass, 6,532 Oil, 4,644 FuelGas and 713 Aerogel cells. |
| **Saltworks Reservoir** | An elevated lake contains loose and solid salt, then drains through an abandoned settling hall and sludge basin. A separately retained acid charge can later breach onto the working structure. Which declared contacts actually occur under the selected solver? | 1024 × 512; 1,718 rectangles; 209,623 nonempty cells; 23,720 Water, 500 Salt, 3,540 Acid, 2,390 ToxicSludge and 2,050 RockSaltBlock cells. |

These counts are exact final material-ID rasterizations of the ordered authored
rectangles before native ticks. They are not active-cell counts, stored Water
mass measurements or runtime conservation evidence. Later stamps overwrite
earlier stamps. Both remain far below the 32,768-rectangle construction cap.

The recipe provider is
[material_gameplay_reactive_scenes.gd](../../../godot/scripts/material_gameplay_reactive_scenes.gd).
It implements the existing `Setup.fresh`/rectangle conventions and supplies
descriptions, metadata and named interventions to the shared laboratory gallery.
There are no private simulation loops, hidden emitters or replenishment scripts.
The authored geometry contains no procedural random choices. Metadata `seed: 0`
means that fixed starting condition, not an available native RNG override.

Use the ordinary gallery route documented by the parent laboratory guide. These
two starts recommend **WaveFlow**. Their provider retains the actual complete
policy passed by the Workbench; it never silently changes solver selection.
Record the acknowledged native policy and worker count before comparing runs.
Only deliberately matched alternative runs should use bounded PressureFlow.
PF-gas is not needed to observe the local FuelGas material in the bell.

## Reproducible intervention sequences

Begin paused, inspect the installed world and record tick zero. Observe without
intervention through completed tick 180. Each listed edit is applied **after**
the named completed tick, then subsequent evolution is observed. Capture the
pre-edit image, the installed edit and later consequences using the same camera.
The JSON-like rectangles below are `[x, y, width, height, material ID]`; material
zero is an explicit erasure, not a simulated disappearance.

### Cinderwater Foundry

| Completed tick | Intervention | Exact edits | Useful observation |
| --- | --- | --- | --- |
| 180 | Open cooling sluice | `[228,132,7,65,0]` | Follow the finite reservoir release into the hot basin. Distinguish quenched Stone/Glass, surviving Lava and steam condensation. Retain an obstructed cooling route if a crust prevents the intended flood. |
| 600 | Ignite gas bell | `[819,207,4,4,6]` | Follow FuelGas conversion and the bounded Fire/Smoke lifetimes. This is 16 deliberately painted Fire cells. A flash does not establish pressure-driven rupture or blast impulse. |
| 900 | Deluge service trench | `[752,370,100,8,3]` | Install exactly 800 authored full-Water cells at the oil/filter trench. The executed stamp replaces 682 Empty and 118 WroughtIron cells; that iron removal is an authoring action, not corrosion. Observe surviving Oil and Resin/CuredResin, with the altered geometry explicitly retained. |

The oil/filter process can start before tick 180. Its unassisted evolution is a
separate useful result, not an effect attributed to the later deluge. MoltenGlass
touching Lava may stay molten because its actual local hot-neighbour rule resets
cooling. A player can also place a small Fire brush at the remaining service-trench
oil, but that optional experiment must be logged as an additional intervention;
it is not part of the three-edit replay above.

### Saltworks Reservoir

| Completed tick | Intervention | Exact edits | Useful observation |
| --- | --- | --- | --- |
| 180 | Open saltworks sluice | `[281,191,7,54,0]` | Record Water and Brine separately as the mixed discharge passes erodible banks. Follow Paste/Sand products and any surviving unsupported static cells. |
| 600 | Breach acid drain | `[840,195,6,8,0]` | Follow the finite Acid charge through the vessel's real opening and onto chalk/marble, lower timber and ironwork. Distinguish specific pair products from broad destructive corrosion. |
| 900 | Cut lower silt bank | `[727,405,18,39,0]` | Open a second route into the sludge basin. Water and Brine are different native partners; only the documented Water/ToxicSludge pair should be expected to purify sludge. |

Recommended comparison frontiers are ticks 0, 180, 181, 360, 600, 601, 720, 900, 901
and 1200. Foundry also needs an ignition view around tick 720 and longer views
at ticks 2400, 3600 and 4800. Its corrected route had no quench products by tick
1200, then had 15 additional Glass cells and 15 Steam cells by tick 2400 in both
final runs. The [exploratory routing readback](evidence/reactive-native-routing-observations.json)
also preserves the completed progress that motivated this longer horizon.
A frontier is recorded only when that tick actually completes. The
small acid vessel has an inner native **Wall** liner. Its external ChemicalGlass
cladding is not treated as acid-resistant merely because of its name.

Reload the exact recipe, full solver configuration and worker count for the second
execution. One observed sequence is not evidence of repeatability. The retained
controls run through the same final tick as their intervention counterparts,
which separates spontaneous salt dissolution, firing and filter curing from
player effects.

## Actual outcomes and creative value

The following results come from the final
[native observation receipt](evidence/reactive-native-observations.json).
Counts describe material cells at the recorded frontier, not calibrated physical
mass. The two intervention repetitions agree on all 16 Foundry and 13 Saltworks
recorded physical states, including the installed edits. The controls each ran
once; do not label the controls independently repeated.

### Cinderwater Foundry: several distinct clocks in one environment

The initial reservoir remains contained in the unassisted control. Opening the
small gate creates a slow journey down the spillway. By tick 2400, MoltenGlass
has fallen from 1896 to 1881 while Glass rises from 256 to 271. At tick 4800,
MoltenGlass is 1735 and Glass is 417; 2 Lava cells have become Stone, while 9008
Lava cells remain. Steam is present at 945 cells. The unchanged control furnace
still has 1896 MoltenGlass, 256 Glass and 9010 Lava. The cooling route therefore
produces an observable local transformation, but this run does **not** demonstrate
complete furnace extinguishing or a blocked cooling gate caused by a crust.

The gas bell supplies a much faster consequence. After the 16-cell Fire stamp at
tick 600, all 4644 original FuelGas cells are absent by tick 720; the world has
690 Fire and 3954 Smoke cells at that frontier. Fire is gone by tick 1200 and
Smoke is gone by tick 3600. The closed control bell retains all 4644 FuelGas
cells through tick 4800. This makes a readable local ignition experiment without
needing pressure-gas machinery. No pressure-driven explosion, impulse or vessel
rupture has been established.

The oil/filter trench begins operating without player action: at tick 180 it has
consumed 233 Oil and 233 Aerogel cells, leaving 12 Resin and 221 CuredResin.
The intervention run eventually reaches 419 CuredResin, 294 Aerogel and 6113
Oil; those counts are stable from tick 2400 through 4800. The no-intervention
control reaches only 350 CuredResin, 363 Aerogel and 6182 Oil at tick 4800.
The replay therefore changes the extent of a finite material cleanup process.
Its three edits were not separately ablated, and the Water stamp directly
replaces 118 WroughtIron cells in the trench. The additional conversion is
therefore not attributed exclusively to fluid displacement. Remaining Oil beside unused filter
capacity makes relocation, cutting a channel or disturbing the residue useful
player experiments. Clogging and recovery remain hypotheses until observed.

RawClay also changes from 672 to 640 cells in both the intervention and control
runs, with 32 cells of its fired product present. This is an unassisted local
heat-related conversion, not an effect of opening the reservoir.

### Saltworks Reservoir: success and a useful failure beside each other

The loose Salt charge makes 486 Brine cells by tick 180, leaving 257 of its
original 500 Salt cells. That conversion is also present in the control. The
solid RockSaltBlock lens remains at 2050 cells through tick 1200. AdobeBrick,
GypsumBoard, RawClay and BareIron also remain at their authored populations;
no Paste appears. These are the observations that led to the reduced contact
witness below. Material names and source pair definitions alone would have
overpromised the erosion gameplay in this particular configuration.

Opening the acid outlet changes the district: Acid falls from 3540 to 3122,
ChalkBlock from 2850 to 2666, and Marble from 639 to 532 by tick 1200. The
control preserves those populations. Tiny Salt and Dust products accompany the
destruction, while several other building materials lose cells. This is useful
finite corrosion gameplay; the evidence does not establish that each lost cell
followed a particular specific pair rather than the broad Acid kernel.

ToxicSludge falls from 2390 to 1691 in the intervention run and is unchanged in
the control. This mixed environment contains both incoming Water and Acid, so
that count alone does not establish successful Water purification. The smaller
Water/ToxicSludge witness confirms that the supported reaction can occur under
both tested Water configurations; the amount caused by it in Saltworks remains
unresolved. The 702-cell RammedEarth decrease exactly coincides with the explicit
18 × 39 bank cut and must not be presented as simulated erosion.

### Quantity accounting boundary

The Foundry's recorded `water_mass` rises from 5308590 at tick zero to 5512590
after the explicit 800-cell deluge, then reaches 6469364 at tick 4800. This field
is the diagnostic sum of `stored_state_a` over Water cells, as implemented in
[cyber_native_cell_world.cpp](../../../godot/native_extension/cyber_native_cell_world.cpp).
It excludes non-Water phases and is not a complete conservation ledger. Steam
expiry writes a Water cell at the configured maximum in
[world_base_kernels.inc](../../../native/src/world_base_kernels.inc), which makes
phase accounting a relevant follow-up investigation. The actual counter increase
is retained; neither the screenshots nor these discrete phase observations
qualify conserved water quantity or thermodynamic energy.

## Admitted reactive material families

The initial foundation is
[`521cf16d94e16e49811fd4707556b96fcc642c36`](https://github.com/techrote/cybersand/commit/521cf16d94e16e49811fd4707556b96fcc642c36).
The actual schema-5 [catalogue](../../../materials/catalogue/catalogue.json)
contains 198 allocated entries: ID 10 is invalid, and Empty is a valid descriptor.
That gives 197 valid descriptors including Empty, or 196 nonempty identities.
`Gas` is an enum alias of Smoke, ID 4. These counts do not certify every identity
as a separately selectable dynamic material: kernel-free static materials can
still participate in shared pair reactions.

| Family and native identities | Implemented behavior and useful partners | Laboratory coverage and limits |
| --- | --- | --- |
| Water 3 | Selected Water solver; ordinary density/transport behavior plus authored contact reactions. | Both starts; WaveFlow recommended. No solver promotion. |
| Oil 16 | Specialized floating/density behavior, ignition, finite burn, Water-neighbour extinguishing. WaveFlow has explicit Oil exchange handling. | Foundry service trench; ignition is an optional separately logged experiment. |
| Fire 6, Smoke 4 | Local ignition and bounded lifecycle; Fire eventually becomes Smoke, which decays. | Foundry gas ignition. Smoke's appearance is not a measured gas pressure. |
| Steam 22, Ice 9 | Steam rises and becomes Water when its lifetime expires; Ice has hot-neighbour melt and sampled Water freezing. | Steam observed in the Foundry's later quench. Ice freezing and Steam/Ice condensation are untested here. |
| Lava 8, Glass 35, MoltenGlass 36 | Water/Lava → Steam/Stone; Water/MoltenGlass → Steam/Glass; Lava can melt Glass. MoltenGlass cooling depends on hot neighbours. | Foundry furnace and stock. These are discrete phase rules, not an admitted thermodynamics energy ledger. |
| Acid 12 | Specific pair products precede a broad finite-strength corrosion kernel. The latter can remove any target other than Empty, Wall or Acid. | Saltworks breach. A named decorative material is not automatically resistant. |
| Salt 23, Brine 24, RockSaltBlock 106 | Water/Salt → two Brine cells; Water/RockSaltBlock → Brine/Salt. Fire/Brine can create Steam/Salt. | Saltworks unassisted lake and release. No continuous solute-concentration model is asserted. |
| Sodium 25, Gunpowder 26, Coal 27 | Sodium reacts with Water/Brine; Gunpowder has hot/Spark ignition; Coal has burn/extinguish/byproduct logic. | Available in admitted source; not authored into these two environments. Existing material fixtures remain references. |
| ToxicSludge 32, Mercury 33, Paste 20, Slush 21 | Non-Water yielding-liquid behavior; Water/ToxicSludge converts both roles to Water. Density and viscosity differ by descriptor. | Sludge and Paste products in Saltworks. Mercury and Slush are untested. Do not infer their dynamics from Water. |
| Cement 30, Concrete 31, QuicklimeBlock 108 | Cement cures in air/Water/Brine/Concrete contexts; Water/Quicklime produces Steam/Cement. | Reduced contact witness produces Cement/Concrete under freemass and no conversion under WaveFlow. Repair/sealing gameplay remains untested. |
| Metal 28, Spark 34 | Base Metal has charge propagation and a charged Water-to-Steam consequence. Spark can charge Metal or ignite selected neighbours. | Metal stock/ironwork is present; charge behavior is untested. Most themed metals do not inherit Metal's electrical kernel. |
| BareIron 117, RustedSteel 65, ZincSheet 113 | Water/BareIron and Brine/BareIron produce RustedSteel at different authored probabilities; Acid has explicit BareIron/Zinc products. | Iron is unchanged in both WaveFlow starts. Reduced freemass witness makes 24 RustedSteel from 64 BareIron; WaveFlow makes none. Zinc is untested. Rusted appearance is not evidence of loss of bearing strength. |
| AdobeBrick 102, RawClay 103, GypsumBoard 107, RammedEarth 109 | Water contact can produce Paste or Sand. RawClay also has Fire/Lava firing conversions. | Static water-weathering gap observed; reduced Adobe witness succeeds under freemass. Foundry RawClay firing occurs unassisted. Ordinary static structure does not become a falling rigid object. |
| Marble 98, ChalkBlock 99 | Acid/Marble → Foam/Salt; Acid/Chalk → Foam/Dust; Water can soften Chalk into Paste. | Saltworks breach ledge. Broad acid corrosion can also compete with these specific products. |
| Wood 7 and admitted combustible building materials | Bounded native ignition/burn/extinguish semantics; name alone does not establish every botanical or conductive behavior. | Service planks and inspection route. Their burning remains native; static timber does not imply a structural mechanics model. |
| FuelGas 132, FlammableVapour 133 | FuelGas rises and persists in sealed space; Vapour pools downward and ages out. Both ignite on supported hot contact. | Foundry FuelGas; Vapour comparison remains untested. Neither requires importing PF-gas research. |
| Resin 135, CuredResin 136, Aerogel 137 | Aerogel sorbs one Oil/Vapour neighbour and becomes Resin. Resin cures, faster beside CuredResin, and can burn. Aerogel becomes Ash beside heat. | Foundry filter is a finite, potentially self-clogging material process. Not a hidden oil-mass store. |
| ConductiveGranules 138 | Mobile charge state follows powder. Does not emit Sparks or inherit Metal's Water-boiling branch. | Source-backed, untested future moving-contact experiment. |
| NanoFeed 139 through GreyGoo 149 | Bounded feed, inhibition, signal, repair and consumption mechanisms in the admitted exotic kernel. | Not required by these starts; candidate cross-family experiments belong in the shared coverage register, not claims of tested machinery. |
| CrystalSolution 161, WickFibre 162, ReactiveFoam 163 | Separate artistic native kernels; definitions alone do not establish a general absorption/thermal system. | Untested by these two starts; retain the admitted artistic gallery as an entry point. |

Authoritative behavior comes from
[interaction_rules.hpp](../../../native/include/cybersand/interaction_rules.hpp),
[world_base_kernels.inc](../../../native/src/world_base_kernels.inc),
[material_lifecycle.hpp](../../../native/include/cybersand/material_lifecycle.hpp),
[material_rules.cpp](../../../native/src/material_rules.cpp) and
[material_renaissance_exotic.inc](../../../native/src/material_renaissance_exotic.inc).
The current sparse interaction table has 56 authored pair rules. Its probability
values are gameplay tuning, not calibrated chemistry. Historical catalogue
`authority_path` strings may name `world.cpp`; current kernel bodies are split
into the included files linked above.

## Experimental controls and persistence

The admitted [material primitives contract](../../systems/material-behaviour-primitives.md)
contains opt-in Wet Sand/absorption and ten composable behavior mechanisms.
Wetting, all four optional absorption mechanisms and behavior profiles are off
by default. Supported wetting pairs include Sand/Water, Sand/Brine, Dust/Water
and Gunpowder/Water. Moisture changes behavioral state without consuming Water
mass; it is not pore-water conservation.

Cohesion, heat drying, quenching and slurry are explicit mechanism choices.
Configured profiles replace their material's ordinary kernel and have state
ownership restrictions, including refusal of conflicting wet/profile ownership.
Configure before painting, retain native acknowledgement, and record the full
mask/profile selection for an optional comparison. These two authored starts
require neither wetting nor profiles.

The existing CYPS/CYSD1 save paths refuse experimental state that they cannot
represent. Do not describe an ordinary saved setup as a physical continuation
of Wet Sand or a custom profile. Retain the authored recipe plus explicit
configuration and intervention sequence as the reproducible starting reference.
No unintegrated Salva or historical thermodynamic capability is assumed.

## Discovered solver-dependent static-contact gap

Actual initial Saltworks execution exposed a narrow interaction problem: Water remained
in permanent contact with RockSaltBlock for 1200 completed ticks without making
Brine. Two intervened runs and an unassisted control retained that adverse
outcome. The resulting 64 × 64 reduced witness tests seven partners under ordinary
freemass Water and WaveFlow, with two independent executions of every pairing.
All 28 runs complete 256 native ticks. Full native physical hashes match between
the two executions at ticks 0, 64 and 256 for all 14 solver/partner configurations.
The exact results and full configurations are retained in
[reactive-native-contact-witness.json](evidence/reactive-native-contact-witness.json).

| Submerged partner, initially 64 cells | Freemass result at tick 256 | WaveFlow result at tick 256 |
| --- | --- | --- |
| RockSaltBlock 106 | 1 remains; 183 Brine and 3 loose Salt | All 64 remain; no Brine or loose Salt |
| AdobeBrick 102 | None remains; 64 Paste | All 64 remain; no Paste |
| BareIron 117 | 40 remain; 24 RustedSteel | All 64 remain; no RustedSteel |
| QuicklimeBlock 108 | None remains; 21 Cement and 43 Concrete | All 64 remain; no Cement or Concrete |
| Loose Salt 23, active-partner control | None remains; 128 Brine | 2 remain; 124 Brine |
| ToxicSludge 32, active-partner control | None remains | None remains |
| Lava 8, active-partner control | None remains; 64 Stone | 1 remains; 63 Stone |

This is a **configuration-dependent gameplay defect candidate** with high value
for a focused engineering investigation: preferred gameplay Water does not
activate several advertised static-partner transformations, while active
partners still react. It does not establish that Water as a whole performs
poorly or that every Water reaction fails. In
[world.cpp](../../../native/src/world.cpp), the native source's
`World::rule_is_active` skips Water's per-cell kernel for WaveFlow and skips
kernel-None static partners. That is a supported causal hypothesis; this mission
does not change the dispatcher or claim to have proved the complete cause.
Bulk PressureFlow has a related eligibility condition in source but was not
executed by this witness; do not generalise the observed result to that solver.

**Reproduction:** use
[material_gameplay_reactive_contact_witness.gd](../../../godot/tests/material_gameplay_reactive_contact_witness.gd)
with the source-matched runtime. It installs an enclosed 64 × 64 basin, 1440 authored
Water cells before the partner overwrites 64, and an 8 × 8 partner patch at (26,40).
The test records the complete acknowledged liquid policy, WaveFlow status,
default-off primitive configuration, source/runtime hashes and actual physical
hashes. No UI, rendering or Windows result is implied by this native witness.

The revised Saltworks deliberately contains loose Salt beside the inert solid
lens so the environment retains an interesting successful process alongside
the adverse one. The guide therefore asks the player to compare those outcomes
instead of promising erosion that the selected solver did not deliver.

## Retained authoring failures and observation horizon

The first Foundry recipe, commit `42824e144`, completed two 1200-tick intervention
sequences with matching material-cell hashes at every recorded frontier, without
changing Lava or MoltenGlass populations. Its
façade crossed the spillway and the chute terminated short of the furnace.
The revision opens that passage and extends the chute. A short repeat still
showed no quench by tick 1200; regional readback then established genuine slow
progress along the route, requiring a longer observation interval. The failed
first recipe and its receipts remain part of the mission's adverse evidence:
the [initial provider](evidence/reactive-native-initial-provider.gd),
[executed initial probe](evidence/reactive-native-initial-probe.gd) and
[six initial trial receipts](evidence/reactive-native-initial-observations.json)
are retained byte-for-byte. The archived probe contains its original absolute
preload path; it is a custody copy, not a portable launcher. The canonical final
probe accepts `MIG001_REACTIVE_PROVIDER` for deliberate replay of either recipe.
No failed observation is relabelled as a pass and no solver was changed to make
the picture work.

## Finding classification and next investigations

| ID / priority | Question or opportunity | Established basis | Recommended next investigation |
| --- | --- | --- | --- |
| R-B01 / High | Static Water-contact chemistry is inactive in the tested WaveFlow configuration. | Four static partners fail to transform while their freemass equivalents do; three active partner controls react under both configurations. Each pairing repeats exactly. | Investigate pair dispatch eligibility and preservation of scheduling/conservation boundaries. Gameplay impact: dissolving barriers, erosion and corrosion can silently fail under a useful gameplay solver. No repair attempted here. |
| R-B02 / High | Finite sorption can be a useful player-operated material filter. | Actual Oil → empty and Aerogel → Resin → CuredResin process; intervention sequence increases conversion from 350 to 419 cells by tick 4800. The Water stamp also explicitly removes 118 WroughtIron cells. | Use a free-space-only inlet for a cleaner fluid intervention, isolate that intervention, then test relocation of remaining filter capacity. Do not yet promise clog removal or regeneration. |
| R-B03 / Medium | Long transport and fast ignition create different intervention timescales. | First short Foundry observation was insufficient; revised route quenches by 2400 and continues through 4800. Gas converts by 720 after ignition at 600. | Preserve the long observation horizon and use close-up cameras for the small early quench. Consider an additional short spillway recipe only if ordinary owner play finds the delay unhelpful. |
| R-B04 / Medium | Phase conversion needs quantity-accounting qualification. | Stored Water state sum increases beyond the explicit deluge during the later furnace sequence; Steam expiry creates a full Water cell in source. | Measure canonical solver Water quantity plus relevant phase state in a small repeated heat/cool witness. This is a bounded accounting question, not proof of a general Water defect. |
| R-B05 / Medium | Mixed Water/Brine and Acid complicate cleanup attribution. | Sludge disappears in the intervention run, while the control is unchanged; the Water-only reduced witness is positive. | Isolate acid release from the Water/bank interventions before assigning scene cleanup to purification. |
| R-B06 / Medium | Material names can overpromise resistance or inherited machinery behavior. | Broad Acid corrosion includes themed glass; themed metals lack inherited base-Metal electrical behavior. The vessel explicitly uses a Wall liner. | Improve discoverable material descriptions or targeted positive/negative comparison scenes. No full chemical-glass resistance test is claimed here. |
| Later | Repairable gates, dissolving barriers and one-shot material switches. | Quicklime/Cement, Resin/Aerogel, charge and finite feed mechanisms exist; the Quicklime witness is configuration-dependent. | Creative opportunities requiring a distinct playable trial, not promised features or demonstrated combinations. |

A failed desired composition is retained as an authoring or gameplay observation.
It becomes a defect only after identifying the expected supported behavior and
reproducing the failure with actual native progress. Route any mechanical or
ObjectShard correction to the parallel owner-feedback programme. This laboratory
does not repair those subsystems or count a static unsupported wall as an
unexpected rigid-body failure.

## Practical native performance observations

All final trials used a 1024 × 512 native World, one worker, the full observer
window, acknowledged `wave_flow_v1`, one WaveFlow substep, and default-off
material primitives. All requested native ticks completed. The scene's initial
nonempty populations are 187265 and 209623, but these are not counts of actively
simulating cells. Most architectural cells are static.

| Native trial | Completed ticks | Mean native tick time | Equivalent native tickrate |
| --- | ---: | ---: | ---: |
| Foundry interventions, repetition 1 | 4800 | 13.078 ms | 76.46 ticks/s |
| Foundry interventions, repetition 2 | 4800 | 11.859 ms | 84.33 ticks/s |
| Foundry unassisted control | 4800 | 7.195 ms | 138.99 ticks/s |
| Saltworks interventions, repetition 1 | 1200 | 4.370 ms | 228.84 ticks/s |
| Saltworks interventions, repetition 2 | 1200 | 4.129 ms | 242.17 ticks/s |
| Saltworks unassisted control | 1200 | 1.840 ms | 543.59 ticks/s |

These are measured sums of successful synchronous `simulation_tick()` calls
divided by actual completed ticks. Snapshot, hashing, painting and JSON writes
are outside the timer. Runs shared a Linux host with other laboratory work,
including graphical captures; the two timings are not an isolated benchmark or
a confidence interval. They establish actual execution cost for these finite
moderate scenes on that host. Native tickrate is not render FPS, frame pacing,
publication cost or owner-hardware performance. No giant PressureFlow ocean or
other pathological workload is part of this measurement.

## Source and validation receipt

The final canonical native probes ran with **Godot 4.7 stable**, build
`5b4e0cb0f`, and the source-matched admitted Linux library. The provider and probes
are identified by specialist commit
`35a0c1c4a192f4f066572871b052fdd14e46eb28`; the exact execution-project commits
are recorded separately because the shared parent worktree advanced between
commands. No native library changed during the scene execution.

The [independent identity receipt](evidence/reactive-native-identity.json)
compares all **228 of 228** native provenance inputs against the admitted
foundation, and checks the loaded native and Godot binary hashes against the
manifest. Native producer commit is
`5f588bd3814366ba01bdc3ed602711acd4841ceb`, with runtime SHA-256
`e8ba4c7b494f7f977dd79472052b61c61f670b24857aafb4394cbe7090f3c885`.
This distinguishes producer identity from scenario/application identity.

The six final scene trials and 28 final contact trials complete **25168 actual
native ticks** in total. Both result files report no apparatus or native-tick
failures; the adverse material outcomes remain explicitly recorded. Each final scene
intervention repeats with matching full native physical hashes at every retained
frontier, and every reduced partner/solver pairing matches at ticks 0, 64 and
256. This establishes repeatability for the specified initial state, one worker,
configuration and finite observation horizon; it is not a cross-platform or
different-worker determinism claim.

The earlier recipe-shape check used an isolated **Godot 4.7.2** authoring probe
and a small `Setup.fresh` stub. It checked finite in-bounds rectangles, valid
IDs, exact ordered counts and complete metadata. That preliminary check is
separate from the later native qualification. An early contact-harness attempt
incorrectly converted a Dictionary getter to an Array and completed zero trials;
it is explicitly excluded. The corrected canonical witness requires 28 trials
and was executed successfully.

The reproducible scripts are
[material_gameplay_reactive_probe.gd](../../../godot/tests/material_gameplay_reactive_probe.gd)
and
[material_gameplay_reactive_contact_witness.gd](../../../godot/tests/material_gameplay_reactive_contact_witness.gd).
They use the ordinary project extension, existing native diagnostics and the
same authored provider as the gallery. For a developer replay, launch the
source-matched Godot with `--headless --audio-driver Dummy --path godot --script`
and the absolute script path. `MIG001_EVIDENCE_DIR` selects a writable output
directory; `MIG001_SCENARIO_SOURCE_COMMIT` and `MIG001_EXECUTION_PROJECT_COMMIT`
record the relevant Git identities. Ordinary owner exploration uses the gallery
and supported painting controls, without a specialist command-line invocation.
