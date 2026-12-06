---
title: Material Renaissance 002 experimental ledger
status: Current
document-kind: evidence
scope: Implemented mechanisms, playable compositions, rejected investigations, measured costs and promotion decisions
canonical-for: [material-renaissance-002-experimental-ledger]
last-reviewed: 2026-12-01
related-documents: [mission.md, artistic-lab.md, living-lab.md, gallery-costs.md, crystal-valve-experiment.md, qualification-closure.md]
---

# Experimental ledger

**Draft/HOLD. No PROMOTE decisions.** Six native mechanisms are **CANDIDATE**.
Six built-in compositions and the separate crystal-valve investigation are
**GALLERY**. Three implemented alternative laws are **REJECT**. One weak early
Foam composition is also rejected as a layout, without rejecting its mechanism.

These dispositions separate an observed useful result from production
acceptance. The executed integrated runtime is
`76d8433f4cb49c8ea0702c97638c51df51d185d1`. Later evidence and receipt-audit
commits do not become a newly executed runtime by inheritance.

## Native mechanisms

All six use existing compact cell state, native World ownership, deterministic
coordinate streams, radius-one reads/writes and ordinary phased scheduling.
They add no global ecology pass, entity system, scripting machine or per-cell
allocation. IDs 161–166 are append-only; existing identities and invalid slot 10
retain their meanings.

| Mechanism / disposition | Interaction recipe and observed result | Implementation | Cost and containment | Limits before promotion |
|---|---|---|---|---|
| **Crystal Solution, 161 — CANDIDATE** | Solution + Quartz → directional Quartz growth. A closed native bath began with 1 Quartz + 1,139 solution cells and ended with 940 total Quartz + 200 solution by tick 768; an unseeded control stayed liquid. The actual graphical seeded bath later held 13,575 Quartz + 15,465 solution, conserving its 29,040 tracked cells. | [Artistic kernel](../../../native/src/material_renaissance002_artistic.inc), [native tests](../../../native/tests/material_renaissance002_artistic_tests.cpp). Four facet headings are carried by deposited Quartz. | One local conversion consumes one solution cell. No separate concentration field. Heat contact inhibits precipitation; an unseeded blocked bath can sleep. Mixed-scene costs appear below. | Stylised cell conversion, not chemical mass/solvent conservation or a concentration solver. Existing Quartz melting is an inherited law. |
| **Wick Fibre, 162 — CANDIDATE** | Oil + fibre → one occupied pore → local upward transport → wet/dry fire contrast. One Oil unit traversed a 30-cell fibre, rested, and resumed after extending the tip. | [Artistic kernel](../../../native/src/material_renaissance002_artistic.inc); native enum is WickFibre. The held unit occupies `state_a`. | Visible Oil + occupied pores is conserved in the isolated transport fixture. Only rising cardinal/diagonal transfer is admitted; terminals sleep. Wet heating produces finite Fire; dry heating produces Ash. | Held inventory does not contribute to body mass/density. No pressure, equilibrium capillary head, lateral pumping or general chemical delivery. Actual wet fibre darkens; one frozen preset-help adjective incorrectly says it brightens. |
| **Reactive Foam, 163 — CANDIDATE** | Finite foam → Aerogel → Oil uptake → Resin → Cured Resin. A one-cell 48-credit seed produced 42 cells under its 49-cell bound; Foundry produced 1,455 Resin and then 1,455 Cured Resin. | [Artistic kernel](../../../native/src/material_renaissance002_artistic.inc); existing Aerogel/Resin laws own subsequent stages. | Each daughter spends one credit and shares the remainder. Age is inherited; cure occurs by age 96. Water accelerates cure without consuming supported Water. Heat terminates expansion as Ash. | Expanding solid with precharged credit; no gas pressure, buoyancy, elasticity or structural-load qualification. |
| **Edge Weaver, 164 — CANDIDATE** | Supported old hard boundary + finite tip → Scar Tissue outline. A recorded Memory Mesh gate releases construction. The combined rail deposits 96 initial cells plus exactly 32 paid extension cells. | [Living kernel](../../../native/src/material_renaissance002_living.inc), [native tests](../../../native/tests/material_renaissance002_living_tests.cpp). Budget and heading use existing compact state fields. | One tip moves locally, spending one unit per added cell; initial budget 96. It cannot use its own Scar Tissue as substrate. Blocked tips sleep. Feed and conduit delivery have explicit debits. | Surface following is not autonomous crack detection, body attachment or general wound repair. Support vocabulary is old hard identities plus Cured Resin. |
| **Memory Mesh, 165 — CANDIDATE** | Real Pulse/Spark/conductor/Synaptech signal → brief excitation → persistent amber history → local Inhibitor reset. Remembered state also controls Weaver admission. | [Living kernel](../../../native/src/material_renaissance002_living.inc) and the additive receiver-owned signal predicate in the existing exotic kernel. | Four-phase excitation and one remembered bit; latched cells sleep. No automatic rearming or global history. The receiver retains its inhibition, mask and refractory decisions. | One-shot local memory, not a logic VM or energy-conserving electrical model. Reconnecting a branch after the front passed requires a new signal. |
| **Nutrient Vein, 166 — CANDIDATE** | Nano Feed → Nano Waste + 96-unit packet → paid cardinal transport → exhausted flora/Weaver/Branchite growth. A 40-cell conduit delivered enough resource to produce 52 Coral cells. | [Living kernel](../../../native/src/material_renaissance002_living.inc); packet quantity and ingress/bearing use existing compact state fields. | One unit per hop, donation at most 32 plus one transfer cost. No immediate reversal. Loops deplete; blocked packets rest. The full construction chain retains 29 units after its 128-cell scar. | Local routing can choose an unhelpful branch or hold a packet at a dead end. No global pathfinding, automatic irrigation, population scan or free ecology cycle. |

Detailed laws, negative controls, source identities and original local execution
limits are retained in [Artistic Laboratory](artistic-lab.md) and
[Living Laboratory](living-lab.md). The
[qualification record](qualification-closure.md) distinguishes native,
application, graphical, continuation and owner claims.

## Playable compositions

The six integrated starts are ordinary editable rectangle recipes under
[artistic](../../../godot/data/material_renaissance002/artistic/) and
[living](../../../godot/data/material_renaissance002/living/), exposed through
**Workbench → Materials Lab → Current scene → Demonstration scene**.
Each has finite initial matter and no runtime scripted replenishment.

| Composition / disposition | Causal chain and useful control | What to do | Observation and limitation |
|---|---|---|---|
| **Crystal Garden — GALLERY** | Seed placement → directional conversion → persistent solid; one-seed, several-seed and no-seed baths. | Add one Quartz speck to the unseeded bath; erase a tip or apply a small hot contact. | Actual Workbench frames show white fronts while the unseeded cyan bath remains unchanged. No dissolved concentration model. |
| **Capillary Orchard — GALLERY** | Finite Oil → pore occupancy → rising transport; cut and dry trees are controls. | Repair the rising gap, extend a tip, compare wet and dry fire contact. | Native inventory and topology are observed. Wet contrast is subtle at overview scale. The revised 486-edit start has 816 fewer fibres than the rejected 894-edit layout; this is a disclosed geometry change. |
| **Foam Foundry — GALLERY** | Expansion → cure → sorption → resin → cured residue. | Change the Oil fall, put Water beside fresh foam, or ignite before cure. | The graphical bowl ends with 7,449 Oil and 1,455 Cured Resin from 8,904 Oil, with no remaining Foam/Resin/Aerogel there. No pressure or armour claim follows. |
| **Boundary Atelier — GALLERY** | Pulse → remembered gate → finite construction → paid nutrient extension → rest. | Inhibit a tip, remove feed before transport, or break support. | The paid rail has a 128-cell endpoint and 29 resource units remaining. Fine outlines benefit from zoom; scars are not an endless growth substrate. |
| **Remembering Arbor — GALLERY** | One excitation front → persistent route history; inherited repeating Synaptech provides a contrast. | Replace the pink Inhibitor with Memory Mesh before the front arrives; otherwise add Spark to the unreached branch. Reset a short segment locally. | The purple tree becomes amber history. Removing an inhibitor alone cannot fill a missing wire cell or summon a signal that already passed. |
| **Nutrient Conservatory — GALLERY** | Finite food → transport → old flora growth; matched unfed beds retain original plant budgets. | Cut and repair a pipe; add one Nano Feed pellet; inhibit a junction. | Observed fed row: 313 flora cells; unfed: 261. Both grow. Focused exhausted-receiver tests establish paid delivery; these row counts alone do not isolate food from position-dependent growth. |
| **Crystal valve — GALLERY, separate experiment** | Flow → seeded precipitation → obstruction → delivery plateau, with unseeded and presealed controls. | Compare optional narrow/wide seeded starts against unseeded counterparts. | Original native observations and a repeat campaign match exactly. First sampled closure: tick 48 for width 3, tick 96 for width 9. Five corrected ordinary authored exports are provided; full exported-file Workbench loading remains **NOT_OBSERVED**. |

The valve [write-up](crystal-valve-experiment.md), [plain authored files](../../../fixtures/material_renaissance002/artistic/crystal-valve/)
and [small owner ZIP](evidence/mr002-crystal-valve-authored-starts-1c4ca4.zip)
are separate from built-in scene qualification. Its harness is reproducible at
isolated experiment source `a88ea0241b38f6455b565b4010c6cba8244579b8`;
corrected exports are `1c4ca4fb299b6a1a0fa34f5fb50450fc9b498dd5`.
The experiment adds no native material law.

## Rejected investigations

| Investigation / disposition | Implementation or observation | Reason | Retained evidence and lesson |
|---|---|---|---|
| **Eight-heading precipitation — REJECT** | A separately compiled variant used all eight Moore directions and passed the same native assertions. | Faster dense stippling lost the clear crystal fingers. This is an artistic rejection. | [Artistic evidence](artistic-lab.md) retains the patch and comparison. More growth need not improve visual structure. |
| **Dissipative nutrient diffusion — REJECT for long conduits** | Local charge splitting and one-unit dissipation were implemented in an isolated native copy. | The unchanged 40-cell delivery witness failed: no charge reached its remote waypoint. | [Negative patch](../../../fixtures/material_renaissance002/living/nutrient-diffusion-negative.patch). A finite travelling packet better serves visible long-distance delivery here. |
| **Direct excitation of another material — REJECT** | The first Mesh output wrote Synaptech excitation directly. A counterexample placed Inhibitor beside the receiver but outside the sender's neighbourhood. | It bypassed receiver-owned inhibition. | [Negative patch](../../../fixtures/material_renaissance002/living/direct-output-negative.patch), adversarial test and corrected source. The receiver must admit signals through its own law. |
| **Foam buried directly in Oil — REJECT as the showcase layout** | The first composition demonstrated uptake but left little expansion space and only a weak amber line. | It hid the mechanism. | [Artistic evidence](artistic-lab-evidence.json). The revised finite Oil fall through an expanded structure exposes the useful chain. |

Two further engineering failures remain recorded: the original Orchard exceeded
the unchanged authored-edit bound, and the first optional valve export used a
shallow-shape-valid but natively invalid policy placeholder. Neither gate was
relaxed. Corrected exports use the exact 70-word policy from an authenticated
ordinary source-76d Save/reopen.

## Measured composition cost

These are medians of three complete-window mean native tick times from the
hosted Linux GCC 13.3/O2 source-76d campaign. Each recipe has three independent
processes at one and four requested workers. Early: ticks 1–256; late:
2,049–2,304. They measure the whole composition, not isolated kernel overhead,
application frame time or target Windows performance.

| Current recipe | Early 1 / 4 requested, ms per tick | Late 1 / 4 requested, ms per tick | Observed late material workers with 4 requested |
|---|---:|---:|---:|
| Crystal Garden | 6.071829 / 3.398058 | 2.746423 / 1.810291 | Up to 4 |
| Capillary Orchard | 2.322586 / 2.305784 | 2.251923 / 2.250589 | 1 |
| Foam Foundry | 2.645452 / 1.966921 | 1.400287 / 1.396331 | 1 |
| Boundary Atelier | 0.430954 / 0.428450 | 0.000990 / 0.000975 | 0 |
| Remembering Arbor | 0.686873 / 0.654953 | 0.001006 / 0.000950 | 0 |
| Nutrient Conservatory | 0.368067 / 0.336849 | 0.000934 / 0.000936 | 0 |

All twelve scene/phase comparisons have identical physical states across worker
requests. The three living compositions have zero visits/workers in all 256 late
ticks while preserving structure. The artistic compositions remain active.
[Full costs](gallery-costs.md) retain both hosted campaigns and earlier local
limits; the [registered performance gate](performance-closure.md) is independent.

## Curation and next-generation direction

The fertile shared primitive is finite state that another material can see and
consume: a facet changes future deposition, a pore changes fuel behaviour, a
recorded path opens a construction gate, and a paid packet restarts bounded
growth. These relationships create editor tools without another entity system.

Next research priorities are controlled damage-and-regrowth of the crystal plug,
explicit held-liquid accounting before body/boat use, readable conduit junctions,
and finite boundary repair with a concrete substrate rule. These are future work;
pressure valves, vehicle armour, ecological cycles and general construction are
not qualified here.

Promotion requires owner evaluation, resolution of the retained performance tail
review, explicit decisions about held inventory and cross-version authored
policy migration, and exact-source qualification of any further runtime change.
