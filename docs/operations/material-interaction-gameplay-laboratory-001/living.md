---
title: Material gameplay laboratory — living environments
status: Current
document-kind: guide
scope: Admitted living-material inventory, authored ecological environments, reproducible disturbances and explicitly scoped observations
canonical-for: [material-gameplay-laboratory-living]
last-reviewed: 2026-12-13
related-documents: [../../systems/material-renaissance-living.md, ../../systems/materials-and-rule-kernels.md, ../microscenarios-programme.md]
---

# Living environments

**Experimental / Draft / HOLD.** These environments explore the admitted native
material mechanisms in coherent places. The source inventory below is an
inspection of foundation `521cf16d94e16e49811fd4707556b96fcc642c36`;
it is not an assertion that every material received new runtime qualification.
This mission adds authored starts and observations. It changes no native
botanical law, species allocation, Water law or runtime publication rule.

The [scenario provider](../../../godot/scripts/material_gameplay_living_scenes.gd)
supplies ordinary Workbench `Setup.fresh` starts. Its finite rectangle edits
contain terrain, resources and one-cell seeds. It never draws mature organisms,
refills food, writes a cell on every simulation tick or substitutes a second
growth implementation. The laboratory host owns installation, interventions,
completed-tick readback, captures and common navigation.

## Two explorable habitats

| Scenario | Composition and useful question | Starting biological material | Main disturbance |
|---|---|---|---|
| `mig001_living_ruin` — The Living Ruin | A broken conservatory overlooks a finite canal, three damaged masonry spans and a smaller right-bank tower. Soil, masonry, wood, open windows and a wet margin create different local opportunities for growth. Can the native morphology create recognizable, different spaces, and what survives a canopy-support cut? | Broad Oak, Weeping Willow, Meadow Grass, Marsh Reed, Bramble Shrub, Climbing Vine, Carpet Moss, Floating Fern, Fern Bracken, Water Lily, Hanging Epiphyte; older Branch Vine and Bloom Climber | At completed tick 4096, erase a 43×6 strip across the lower right-bank willow axis. Observe dependent retirement and any subsequent funded growth. |
| `mig001_fungal_hollow` — The Fungal Hollow | A mineral cavern contains timber extraction galleries, a deadwood floor, an exposed rock island, high hanging growth and a flooded sump. Which forms spend actual deadwood, which use soil, and what remains after a local catwalk fire? | Myco Network, Tower Fungus, Shelf Fungus, Puffball Colony, Lantern Bloom, Hanging Epiphyte; Meadow Grass/Carpet Moss at the edges and older Mycelium, Living Spore, Tide Kelp and Branch Vine | At completed tick 4096, paint an 8×5 finite Fire dose immediately above the upper timber catwalk. Observe real combustion and exposed biological response. |

Both starts use a 1024×512 canvas, deterministic geometry seed `2026121303`,
finite material resources and the existing WaveFlow gameplay solver for the
recommended run. The geometry seed identifies the authored terrain recipe; it
does not claim to change the native World construction seed. The host must
record that construction separately. Experimental material behaviour primitives
and PF-gas are not required. The recipes pass the selected liquid policy through
the existing setup interface and do not change global defaults.

These starts deliberately contain open traversal space, ledges, bridges and
architecture. They are editable places rather than individual species bays.
The small flooded sump and legacy-organism shelf provide contextually placed
comparisons; they do not replace the larger environments.

### Observation sequence

1. Load a fresh start, pause at tick 0 and retain a full-world frame, material
   census and the exact source/runtime/configuration receipt.
2. Run without edits through completed ticks 256 and 1024. These are early
   growth observations. Do not call a 256-tick frame a mature forest.
3. Continue to completed tick 4096, retaining the actual endpoint if the wall
   budget stops earlier. Inspect the expected intervention coordinates before
   applying the registered edit. Record an empty hit or a missed intended
   feature honestly.
4. Apply the named ordinary material edit and capture its immediate receipt.
   Continue to ticks 4352, 5120 and, if feasible, 8192. Compare the same camera
   and zoom. Native growth and damage need completed physical progress, not
   elapsed wall time alone.
5. Reset and repeat the identical sequence before describing an outcome as
   repeatable. A different native worker count is a separate comparison, not an
   automatic second repeat of the same configuration.
6. Save the authored start for ordinary reuse. An authored recipe reopens the
   original seed habitat; it is not a saved evolved biological state or a
   universal exact continuation format.

The registered willow cut is computed from the same deterministic bank profile
as the seed. It removes existing native cells; it does not command a fall or
inject a response. The catwalk ignition similarly paints only a finite Fire
dose. Subsequent spread and extinction remain observations to be established.

### Additional manual experiments

Use a reset for each comparison. Remove the soil below a plant as a different
intervention from pruning an aerial branch. Add one Nano Feed grain beside
connected depleted tissue, then compare with an unfed reset; ensure the grain
actually remains in contact. Paint Acid locally to compare chemical retirement
with combustion. Introduce one Nibblebyte beside older Mycelium and separately
beside Megaflora to inspect its explicit food-list boundary. These are useful
future experiments, not completed results merely because their procedures are
written here.

Do not expect visible tree felling from an ordinary terrain cut. The native
botanical parent chain controls viability; it does not create a rigid body for
the whole tree. Keep that limitation separate from the parallel mechanical and
ObjectShard correction programme.

## What is actually present in the admitted source

The [material enumeration and descriptors](../../../native/include/cybersand/material.hpp)
contain slots 0–197. Slot 10 is invalid; `Gas` is an alias of `Smoke` (ID 4), not
another material. This gives 197 valid identities including Empty, or 196
nonempty identities at the descriptor level. Accessible-picker coverage belongs
to the supervising catalogue inventory. The living species below are concrete
native descriptors and dispatched code, not names recovered from unintegrated
research branches.

The original living family uses
[world_living_kernels.inc](../../../native/src/world_living_kernels.inc).
The 31 Megaflora species use
[world_megaflora.inc](../../../native/src/world_megaflora.inc), with the
[common compact-state contract](../../../native/include/cybersand/megaflora.hpp)
and separate [woody](../../../native/include/cybersand/megaflora_woody.hpp),
[colony](../../../native/include/cybersand/megaflora_colonies.hpp) and
[fungal/geometric](../../../native/include/cybersand/megaflora_fungal.hpp)
planners. Current runtime availability must still be tied to the loaded
extension; a matching script name alone is insufficient.

### Older living pixels and their interaction boundaries

| Native ID | Name | Implemented mechanism and partners | Useful limitation or next experiment |
|---:|---|---|---|
| 11 / 18 / 19 / 15 | Plant / Fungus / Seed / Mite | Legacy dispatched native kernels retained in the admitted catalogue. | These are separate mechanisms from the newer named flora. Their full legacy interaction population is not requalified by this mission. |
| 150 | Branch Vine | Finite upward/diagonal stems; energy splits into unequal branches. Hot contact becomes Fire; Acid/Toxic Sludge becomes Nano Waste. | A finite branching colonizer for ruin gaps; not the attached Megaflora Climbing Vine. |
| 151 | Tide Kelp | Starts beside Water/Brine or existing Tide Kelp; makes a narrow frond in Empty. | Water is not consumed or displaced by this older kernel. The Fungal Hollow has a wet-margin seed. |
| 152 | Shore Creeper | Follows local solid/powder support; reverses at liquid obstacles; finite accents. | Useful for following an embankment; no tunnelling or path finder. Not in the two authored starts. |
| 153 | Bloom Climber | Uses adjacent side/basal support; finite upward stem and lateral blooms. Energetic cells donate pollen to Bloomboing. | An exhausted mature bloom is not an unlimited food source. |
| 154 | Lumen Coral | Finite alternating diagonal growth and unequal branching. | Decorative biological-looking growth is not a mineral or marine ecosystem. Not in the two authored starts. |
| 155 | Mycelium | Low finite network near supported substrates; paid stalk/cap stages release Living Spores. | Its food/cue set differs from Megaflora fungi; the lower-left Hollow shelf retains this mechanism. |
| 156 | Living Spore | Falls, ages with its carried state and germinates on eligible Sand/Packed Earth/Ash/Nano Feed/Mycelium/Wood/Oak Timber support. | Germination spends the carried budget. Nano Feed becomes Nano Waste without increasing the spore budget. |
| 157 | Nibblebyte | Finite-life one-cell grazer; consumes Plant, Fungus and IDs 150–155, leaving Nano Waste. | It does **not** include IDs 167–197 in its food list. Failure to eat a large tree is not by itself a defect. |
| 158 | Bloomboing | Finite-life diagonally moving pollinator; removes eight plant units when collecting pollen and later deposits a real genotype-3 spore. | Neither a flocking system nor perpetual pollination; verify actual collection before expecting delivery. |
| 159 | Lanternsnail | Finite-life crawler; transforms one Ash/Dust/Nano Waste target into a move with Nano Feed residue, paying extra life. | An authored recycling resource, not a perpetual closed ecological loop. |
| 160 | Coilviper | Finite-life selective predator of Nibblebyte and legacy Mite; leaves Nano Waste. | Ignores the pollinator and structural matter. No reproduction. |

For 150–155, budget is finite and blocked/dry/inhibited growth attempts consume
it. Mature hazard-free tissue can remain in place. Their six-form spore genotype
does not seed the 31 Megaflora species. The critters share an eight-tick selected
lifecycle lane, have nonrenewable life and do not reproduce. Masking and region
pause affect actual simulation progress; biological age is not wall-clock age.
These are source-backed game rules, not a claim of real biological fidelity.

### Megaflora: 31 native species

All rows below have a `Megaflora` native descriptor and a concrete planner branch.
The table establishes available behavior and useful partners. A species absent
from the two new starts is explicitly a coverage gap for this mission's new
game-like experiments, even when it already has a built-in ecological start.

| ID | Material | Implemented growth character / suitable use | In the new habitats |
|---:|---|---|---|
| 167 | Broad Oak | Paid roots, substantial trunk, lateral branches and foliage; soil-backed architectural overgrowth. | Living Ruin |
| 168 | Spire Tree | Tall leader and layered branches; needs a tall bay and adequate finite supply. | Untested here |
| 169 | Blue Conifer | Tiered conifer-like branches and blue-green canopy. | Untested here |
| 170 | Drywood Tree | Sparse ochre foliage and twisted open branches; its appearance is not climate simulation. | Untested here |
| 171 | Mangrove Tree | Spreading roots and multiple stems beside a bank; Water guides local opportunities but is not food. | Untested here |
| 172 | Lattice Tree | Geometric open woody crown with finite paid crossings. | Untested here |
| 173 | Meadow Grass | Shallow resource-fed runners and short variable blades. | Both |
| 174 | Marsh Reed | Wet-contact runners, upright culms and seed heads; Water displacement needs a vacancy. | Living Ruin |
| 175 | Bramble Shrub | Branching low thicket that competes for available space. | Living Ruin |
| 176 | Climbing Vine | Attached stems, bounded bridges and hanging continuations. | Living Ruin |
| 177 | Carpet Moss | Low local surface-following cover with finite resources. | Both |
| 178 | Giant Kelp | Wet fronts and tall stipes; only short dry gaps can be bridged; uses ordinary Water tuple movement. | Untested here |
| 179 | Floating Fern | Stationary surface runners, fans and hanging roots; requires real liquid support for new runners. | Living Ruin |
| 180 | Myco Network | Soil/deadwood network that can produce paid Tower Fungus fruiting sites. | Fungal Hollow |
| 181 | Tower Fungus | Upright stalk and broad cap; resource must remain available for the cap. | Fungal Hollow |
| 182 | Fan Coral | Paid divergent fan/spine; aquatic placement still has native displacement bounds. | Untested here |
| 183 | Prism Flora | Faceted crystalline-looking tissue around an upright axis. | Untested here |
| 184 | Weave Flora | Turning strands and geometric mesh; crossings do not create free support or energy. | Untested here |
| 185 | Lantern Bloom | Upright shoulders and hanging pendant tissue. | Fungal Hollow |
| 186 | Giant Redwood | Large tapered bole, cambium and substantial branches; thousands of actual ticks may be needed. | Untested here; deliberately not forced into a 512-high showcase |
| 187 | Banyan Tree | Broad multi-axis crown, collars and spreading supports. | Untested here |
| 188 | Weeping Willow | Wide limbs with long dependent hanging growth. | Living Ruin |
| 189 | Umbrella Acacia | Broad flatter elevated crown; appearance is not a drought model. | Untested here |
| 190 | Fern Bracken | Rhizomes, pinnate fronds and layered low colony. | Living Ruin |
| 191 | Bamboo Reed | Thick dry-land canes, nodes and leafy branches; does not inherit Marsh Reed's wet rule. | Untested here |
| 192 | Water Lily | Stationary surface pads, flowers and roots with finite supply. | Living Ruin |
| 193 | Hanging Epiphyte | Supported hanging axis and leaf fans; nearby finite food/humus or living woody host. | Both |
| 194 | Shelf Fungus | Deadwood-following brackets or low soil shelves; living trees/Oak Timber are not food hosts. | Fungal Hollow |
| 195 | Puffball Colony | Low network and substantial rounded fruits. | Fungal Hollow |
| 196 | Spiral Coral | Bounded curling arms and terminal branches with aquatic displacement limits. | Untested here |
| 197 | Living Lattice | Paid leaders and interwoven-looking structural/luminous tissue. | Untested here |

Existing ordinary starts remain available in
[Megaflora](../../../godot/scripts/megaflora_starts.gd) and
[Botanical Renaissance](../../../godot/scripts/megaflora002_starts.gd), including
larger woodland, stream-fed kelp, giant woody specimens and the megatransect.
Their existence does not turn historical screenshots or qualification into new
execution in this laboratory.

## Resource, support and environmental semantics

**Current source:** Megaflora keeps finite nutrient credit in the low byte of the
existing `state_a` carrier and bounded developmental state in its high byte.
`state_b` records role, exact local parent direction and morphology phase. This
mission does not widen the eight-byte Cell or create plant entities.

A successful new cell costs one credit. Root entry into Packed Earth carries 64
credits, Ash 16 and Nano Waste 8. An eligible receiver can consume a Nano Feed
cell for 192 credits, leaving Nano Waste, or receive a bounded finite packet from
Nutrient Vein (ID 166). Eligible fungi consume admitted Wood, Charred Timber or
Driftwood for 48 credits. Megaflora death marks resulting Wood as depleted;
that marker prevents repeatedly turning killed growth into rich new deadwood.
The attractive appearance of a stand does not establish global conservation.

Resource transfer follows local parent/child roles and exact supported ports.
Competition is competition for occupied cells and finite nearby resources.
There is no global plant owner, light field, humidity field, photosynthesis,
oxygen budget, reproductive population controller or automatic species
succession. Those absent systems must not be described as broken because a
scenario lacks their effects.

Losing an exact parent retires unsupported aerial tissue to depleted Wood or
Dust, according to role. A supported funded root can pay to become a new anchor.
An established anchor checks real substrate or its directed child roots; a fresh
unsupported painted seed may simply wait. This difference is important when
distinguishing failure to establish from death after excavation.

Hot neighbors are Fire, Lava, Spark and Molten Glass. Chemical hazard neighbors
are Acid and Toxic Sludge. Exposed tissue becomes Fire or Dust on the existing
contact lane. Local Water/Brine contact delays hot-only ignition to the specific
slower lane; it does not grant universal fire immunity. Inhibitor Cell suspends
Megaflora growth locally. This differs from the older flora, whose inhibited
attempts consume remaining growth budget.

Aquatic growth can move an existing Water tuple into a nearby available Empty
cell. A completely filled sealed neighborhood can refuse growth. Neither that
refusal nor short kelp in a dry region demonstrates missing botanical code.
Floating Fern and Water Lily remain cellular tissue in place; they do not become
free-drifting actors. The wet-looking scenery is not evidence of a full thermal
or hydrological plant model.

## Findings and coverage discipline

At the initial authoring checkpoint, runtime screenshots, census changes,
elapsed native progress and performance are **pending** the supervising actual
application runs. The provider's metadata and expected behavior describe
questions and source mechanisms, not observed successes. Retain the following
high-value source boundaries in the interaction register:

| Finding / question | Classification at authoring checkpoint | Practical consequence |
|---|---|---|
| Nibblebyte has no Megaflora food entries. | Implemented negative interaction, source-inspected | Compare older and newer foliage before proposing grazer compatibility work. |
| Native woody support retirement is not rigid tree felling. | Implemented representation boundary | A visually suspended depleted trunk needs an explicitly scoped gameplay design, not an unsupported conservation claim. |
| Authored Wood and depleted cut Wood have different nutritional value. | Implemented finite-resource distinction | Save actual state in a reduced witness; material ID alone cannot explain every failed fungal feeding attempt. |
| Water Lily/Floating Fern do not drift. | Implemented growth behavior | They can build a stationary bank or pad feature; they are not floating debris. |
| Mossy Cobblestone and Moss Wall are not Carpet Moss. | Catalogue/meaning distinction | Appearance and material naming do not establish growth or ecology. |
| Tall crown formation can take thousands of completed ticks. | Known mechanism with source-specific historical examples | Preserve partial growth and actual completed horizon; do not silently shorten a maturity claim to fit a screenshot deadline. |
| Legacy flora and Megaflora differ under Inhibitor Cell. | Implemented configuration/interaction distinction | Use a paired intervention before recommending a unified law. |
| Fungal geometry, wetting, burning and support loss inside these authored places. | Untested at this checkpoint | Promote each to an observation only after the actual application receipt and corresponding frames exist. |

There is no claim here that the two environments cover every species. The new
gameplay coverage deliberately favours depth in architecture, support, limited
resources, wet margins and disturbance. Larger trees and the geometric exotic
families remain useful follow-up habitats. Any genuine defect should retain its
initial authored start, exact intervention and smaller native/application
witness. Do not open overlapping engine fixes in this scenario branch.

## Performance and evidence record

For each actual run retain application source, native library hash/provenance,
Godot version, platform/renderer, scenario/recipe identity, authored geometry
seed, native seed, canvas extent, worker count, liquid-policy identity and any
experimental switches. Record completed native ticks, active/occupied material
population when the supported interface provides it, native tick time and
render frame time separately. Count actual capture and census overhead outside
the principal native observation interval where possible.

No real-time or owner-machine result is asserted by the size of these recipes.
The modest finite canal/sump deliberately avoids treating a pathological
PressureFlow ocean as ordinary ecological gameplay. Software OpenGL, cloud
native timing, Windows/ANGLE and the owner's TITAN RTX are different measurement
contexts. A failed or truncated run remains failed or incomplete with its exact
progress preserved.

The initial local Godot 4.7.2 `--check-only` load reached the new provider but
dependency compilation stopped at the absent global class
`CyberRigidBodyCoupling` in the sparse worktree's `usable_runtime.gd`. That
apparatus/dependency failure is retained; it was not a botanical defect.

With the parent project's admitted native/Rapier libraries and exact pinned
Godot `4.7.stable.official.5b4e0cb0f`, the provider then parsed successfully.
A separate recipe-domain execution used actual `Setup.validate`, checked
deterministic reconstruction, all rectangle bounds and one-cell biological
placement, and reported no failures. Living Ruin has 2,644 authored rectangles
and 35 biological seed edits; Fungal Hollow has 3,391 rectangles and 27 biological
seed edits. These are comfortably below the unchanged 32,768-rectangle cap.
The recipe check does not simulate growth or qualify rendered appearance.
The parent integration run supplies the actual application captures; no
screenshot, video or completed native growth is claimed by this initial report.
