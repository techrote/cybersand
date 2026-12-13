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

The initial authoring checkpoint is source-backed preparation, not a claim that
every interaction listed below has been observed. Actual execution receipts,
screenshots and repeated findings belong to the mission evidence register. A
source expectation remains an expectation until joined to that evidence.

## Playable starts

| Environment | Composition and question | Initial authoring |
| --- | --- | --- |
| **Cinderwater Foundry** | A hillside cooling reservoir discharges through an open spillway into a firebrick furnace. A closed gas bell and finite oil/filter trench occupy the service district. Can one intervention reshape the furnace while the adjoining material processes remain distinguishable? | 1024 × 512; 1,253 rectangles; 187,156 nonempty cells; 20,818 Water, 9,010 Lava, 1,896 MoltenGlass, 6,532 Oil, 4,644 FuelGas and 713 Aerogel cells. |
| **Saltworks Reservoir** | An elevated saline lake drains through weatherable earthworks into an abandoned settling hall and sludge basin. A separately retained acid charge can later breach onto the working structure. Does material conversion change the available route? | 1024 × 512; 1,717 rectangles; 209,623 nonempty cells; 24,220 Water, 3,540 Acid, 2,390 ToxicSludge and 2,050 RockSaltBlock cells. |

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
| 900 | Deluge service trench | `[752,370,100,8,3]` | Add exactly 800 authored full-Water cells above the oil/filter trench. Observe displacement, surviving Oil, Resin/CuredResin and water contact with the iron strip. This addition must appear in quantity accounting. |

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

Recommended comparison frontiers are ticks 0, 180, 181, 360, 600, 601, 900, 901
and 1200. A frontier is recorded only when that tick actually completes. The
small acid vessel has an inner native **Wall** liner. Its external ChemicalGlass
cladding is not treated as acid-resistant merely because of its name.

Reload the exact recipe, full solver configuration and worker count for the second
execution. One observed sequence is not evidence of repeatability. A useful
companion control is the same world through tick 1200 with no interventions,
which separates spontaneous salt dissolution/filter curing from player effects.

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
| Steam 22, Ice 9 | Steam rises and becomes Water when its lifetime expires; Ice has hot-neighbour melt and sampled Water freezing. | Steam expected from foundry quenching. Ice freezing and Steam/Ice condensation are untested here. |
| Lava 8, Glass 35, MoltenGlass 36 | Water/Lava → Steam/Stone; Water/MoltenGlass → Steam/Glass; Lava can melt Glass. MoltenGlass cooling depends on hot neighbours. | Foundry furnace and stock. These are discrete phase rules, not an admitted thermodynamics energy ledger. |
| Acid 12 | Specific pair products precede a broad finite-strength corrosion kernel. The latter can remove any target other than Empty, Wall or Acid. | Saltworks breach. A named decorative material is not automatically resistant. |
| Salt 23, Brine 24, RockSaltBlock 106 | Water/Salt → two Brine cells; Water/RockSaltBlock → Brine/Salt. Fire/Brine can create Steam/Salt. | Saltworks unassisted lake and release. No continuous solute-concentration model is asserted. |
| Sodium 25, Gunpowder 26, Coal 27 | Sodium reacts with Water/Brine; Gunpowder has hot/Spark ignition; Coal has burn/extinguish/byproduct logic. | Available in admitted source; not authored into these two environments. Existing material fixtures remain references. |
| ToxicSludge 32, Mercury 33, Paste 20, Slush 21 | Non-Water yielding-liquid behavior; Water/ToxicSludge converts both roles to Water. Density and viscosity differ by descriptor. | Sludge and Paste products in Saltworks. Mercury and Slush are untested. Do not infer their dynamics from Water. |
| Cement 30, Concrete 31, QuicklimeBlock 108 | Cement cures in air/Water/Brine/Concrete contexts; Water/Quicklime produces Steam/Cement. | Source-backed future repair/sealing opportunity, untested in these starts. |
| Metal 28, Spark 34 | Base Metal has charge propagation and a charged Water-to-Steam consequence. Spark can charge Metal or ignite selected neighbours. | Metal stock/ironwork is present; charge behavior is untested. Most themed metals do not inherit Metal's electrical kernel. |
| BareIron 117, RustedSteel 65, ZincSheet 113 | Water/BareIron and Brine/BareIron produce RustedSteel at different authored probabilities; Acid has explicit BareIron/Zinc products. | Foundry trench and Saltworks ironwork. Rusted appearance is not evidence of loss of bearing strength. |
| AdobeBrick 102, RawClay 103, GypsumBoard 107, RammedEarth 109 | Water contact can produce Paste or Sand. RawClay also has Fire/Lava firing conversions. | Both environments; useful erodible routes and changing flood geometry. Ordinary static structure still does not become a falling rigid object. |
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

## Finding classification and next investigations

| Priority | Question or opportunity | Established basis | Status at authoring checkpoint |
| --- | --- | --- | --- |
| High | Can quench products obstruct the cooling path enough to create a useful player tradeoff? | Native Water/Lava and Water/MoltenGlass products plus an open natural route. | Authored; runtime observation pending. |
| High | Does erosion produce a convincing alternate flood route rather than merely changing colors? | Water-to-earth conversion products are mobile Paste/Sand. | Authored; runtime observation pending. |
| High | Does finite Aerogel sorption create a useful self-limiting cleanup or clogging device? | One-neighbour sorption, Resin conversion and curing are implemented. | Authored; runtime observation pending. |
| Medium | Is the visible gas ignition readable while correctly separated from a pressure-blast claim? | FuelGas persistent buoyancy and hot conversion are implemented; blast mechanics are not inferred. | Authored; runtime observation pending. |
| Medium | How does mixed Water/Brine alter downstream cleanup? | Only the Water/ToxicSludge pair is defined; the saline route changes partner populations. | Authored; runtime observation pending. |
| Medium | Are chemical material names misleading for creator expectations? | Broad Acid corrosion includes themed glass; themed metals lack inherited electrical behavior. | Source-confirmed limitation; actual misleading gameplay examples pending. |
| Later | Repairable gates, dissolving barriers and one-shot material switches. | Quicklime/Cement, Resin/Aerogel, charge and finite feed mechanisms already exist. | Creative opportunities, not promised features or demonstrated combinations. |

A failed desired composition is retained as an authoring or gameplay observation.
It becomes a defect only after identifying the expected supported behavior and
reproducing the failure with actual native progress. Route any mechanical or
ObjectShard correction to the parallel owner-feedback programme. This laboratory
does not repair those subsystems or count a static unsupported wall as an
unexpected rigid-body failure.

## Checkpoint validation

The provider parsed and executed under **Godot 4.7.2 stable** in an isolated
authoring-only probe. Both recipes returned finite, in-bounds rectangles with
valid ID ranges, no reserved ID 10 and no geometry errors. A separate ordered
rasterization established the counts above and verified that every initial
material is listed in metadata. This probe used a small `Setup.fresh` shape stub;
it is explicitly not native runtime, integrated application, rendered screenshot,
performance or Windows qualification. The parent mission must join actual
application execution and authenticated runtime identity before advancing any
runtime claim.
