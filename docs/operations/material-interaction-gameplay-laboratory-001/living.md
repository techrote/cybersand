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
| `mig001_living_ruin` — The Living Ruin | A broken conservatory overlooks a finite canal, three damaged masonry spans and a smaller right-bank tower. Soil, masonry, wood, open windows and a wet margin create different local opportunities for growth. Can the native morphology create recognizable, different spaces, and what survives a canopy-support cut? | Broad Oak, Weeping Willow, Meadow Grass, Marsh Reed, Bramble Shrub, Climbing Vine, Carpet Moss, Floating Fern, Fern Bracken, Water Lily, Hanging Epiphyte; older Branch Vine and Bloom Climber | At completed tick 4096, erase a 43×6 strip at `(149,320)` across the conservatory oak. Observe dependent retirement and any subsequent funded growth. |
| `mig001_fungal_hollow` — The Fungal Hollow | A mineral cavern contains timber extraction galleries, a deadwood floor, an exposed rock island, high hanging growth and a flooded sump. Which forms spend actual deadwood, which use soil, and what remains after a local catwalk fire? | Myco Network, Tower Fungus, Shelf Fungus, Puffball Colony, Lantern Bloom, Hanging Epiphyte; Meadow Grass/Carpet Moss at the edges and older Mycelium, Living Spore, Tide Kelp and Branch Vine | At completed tick 4096, paint an 8×5 finite Fire dose immediately below the upper timber catwalk. Observe real combustion and exposed biological response. |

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
   universal exact continuation format. The separate native continuation ZIPs
   below preserve actual completed tick-8192 biological progress.

The registered oak cut removes existing native cells; it does not command a
fall or inject a response. Its final coordinates were selected after actual
native material-ID inspection confirmed the established tree position. The catwalk ignition similarly paints only a finite Fire
dose. Subsequent spread and extinction remain observations to be established.

Recipe version 2 moved the willow seed from beneath the timber walkway and
placed the catwalk Fire dose beneath the deck. The willow still formed a small
crowded plant, so version 3 retains that honest local result and directs the
main pruning experiment at the established conservatory oak. These authored
changes follow the retained adverse observations below. They change no
combustion, growth or support law.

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

### Experimental material laboratory IDs 161–166

These concrete descriptors and dispatched mechanisms are also present in the
admitted source. They remain explicitly experimental material designs; their
presence is not a claim of broad ecology. The source bodies are
[artistic matter](../../../native/src/material_renaissance002_artistic.inc) and
[living laboratory](../../../native/src/material_renaissance002_living.inc).
The supervising/other specialist coverage register owns their broader physical
and reactive scenario use.

| ID | Material | Actual source behavior | New living-habitat evidence |
|---:|---|---|---|
| 161 | Crystal Solution | Yielding liquid converts its own cells into Quartz Crystal beside admitted seeded facets; local directional stylization, no concentration model. | Not placed here. |
| 162 | Wick Fibre | One pore holds one removed Oil-cell equivalent and passes it upward to another empty pore; hot contact converts filled fibre to Fire and dry fibre to Ash. | Not placed here. |
| 163 | Reactive Foam | Finite initial expansion credit splits between daughter cells; carried cure age advances, Water contact accelerates cure, and exhausted/aged foam becomes Aerogel. | Not placed here. |
| 164 | Edge Weaver | Finite tip follows an eligible old hard boundary and leaves Scar Tissue; a local unrecorded Memory Mesh can gate it; exhausted tips can consume Nano Feed. | Not placed here. |
| 165 | Memory Mesh | One-shot pulse carrier retains a compact fired marker; local Inhibitor erases it. Spark is a signal input, not a destructive heat input in this kernel. | Not placed here. |
| 166 | Nutrient Vein | Painted conduit begins empty. Nano Feed charges a finite packet; each cardinal hop spends credit, and admitted receiver transfers debit it. Megaflora uptake is receiver-owned in its separate kernel. | Hollow includes an empty 36-cell ribbon and one nearby Nano Feed grain. Material-count presence does not prove that this packet reached a particular plant; no nutrient-transport assertion is made from these censuses. |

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
| 193 | Hanging Epiphyte | Supported hanging axis and leaf fans; a woody host supplies attachment, not an unlimited nutrient source. | Both |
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
This native Megaflora mechanism has no global plant owner, light field,
humidity field, photosynthesis, oxygen budget, reproductive population
controller or automatic species succession. Those absent systems must not be described as broken because a
scenario lacks their effects.

The stored parent direction names a neighboring cell coordinate, not a durable
organism identity. Losing Megaflora tissue at that coordinate retires unsupported
aerial tissue to depleted Wood or Dust, according to role. The source parent
predicate accepts Megaflora at that coordinate without tracking a whole-tree
owner; cross-species support is therefore a useful untested boundary. A supported funded root can pay to become a new anchor.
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

Actual application screenshots remain separately owned by the supervising
execution. The provider's expected behavior describes questions and source
mechanisms, not an automatic successful result. The first native-only runs
completed and exposed two authored intervention problems described below.
Retain the following high-value source boundaries in the interaction register:

| Finding / question | Classification at authoring checkpoint | Practical consequence |
|---|---|---|
| Nibblebyte has no Megaflora food entries. | Implemented negative interaction, source-inspected | Compare older and newer foliage before proposing grazer compatibility work. |
| Native woody support retirement is not rigid tree felling. | Implemented representation boundary | A visually suspended depleted trunk needs an explicitly scoped gameplay design, not an unsupported conservation claim. |
| Authored Wood and depleted cut Wood have different nutritional value. | Implemented finite-resource distinction | Save actual state in a reduced witness; material ID alone cannot explain every failed fungal feeding attempt. |
| Water Lily/Floating Fern do not drift. | Implemented growth behavior | They can build a stationary bank or pad feature; they are not floating debris. |
| Mossy Cobblestone and Moss Wall are not Carpet Moss. | Catalogue/meaning distinction | Appearance and material naming do not establish growth or ecology. |
| Tall crown formation can take thousands of completed ticks. | Known mechanism with source-specific historical examples | Preserve partial growth and actual completed horizon; do not silently shorten a maturity claim to fit a screenshot deadline. |
| Legacy flora and Megaflora differ under Inhibitor Cell. | Implemented configuration/interaction distinction | Use a paired intervention before recommending a unified law. |
| Native paid growth produces a large oak and several distinct fungal forms. | Native observations through tick 8192; graphical evidence separately scoped | Living scenery is possible without painting a mature silhouette. |
| Oak pruning retires a large dependent crown; catwalk ignition is local and small. | Native observations; final recipe repeat record follows | A small cut has a stronger demonstrated local consequence than this finite Fire dose. |
| Crowded Willow remains small after the seed moved clear of the deck. | Repeated adverse authoring observation; no established native defect | Do not label every planted species a mature specimen, and inspect actual tissue before promising a cut. |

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

### Retained version-1 native observations

The exact provider checkpoint `30b1c781b9757cf75868dec69284d45ebfabbee2`
(SHA-256 `a965298e6679f186560a86c56cc9118642f9a115400c61814c9e775f18a0b314`)
was executed through the admitted native extension
`e8ba4c7b494f7f977dd79472052b61c61f670b24857aafb4394cbe7090f3c885`
using pinned Godot 4.7, Linux x86-64, one native worker, WaveFlow and an explicit
full-canvas simulation window. Each scene completed 8,192 actual native ticks
twice. All eight sampled physical hashes and material-count dictionaries
matched between the two repeats of each scene. This establishes repeatability
only for those exact native diagnostic inputs, not application frame pacing,
other worker counts or owner acceptance.

| Observation | Living Ruin v1 | Fungal Hollow v1 |
|---|---:|---:|
| Actual Megaflora cells at tick 0 | 33 | 21 |
| At tick 256 | 8,077 | 10,816 |
| At tick 1,024 | 10,427 | 18,837 |
| Before intervention at tick 4,096 | 16,800 | 19,631 |
| At tick 8,192 | 18,685 | 19,631 |
| Stored Water `state_a` sum, all sampled endpoints | 3,138,795 | 599,760 |
| Native-call elapsed time for 8,192 ticks, repeats 1 / 2 | 22.876 / 22.424 s | 5.393 / 5.621 s |

The Water quantity numbers are the diagnostic's stored `state_a` sums, not
occupied Water pixel counts. Pixel counts changed in the Ruin as fractional
Water redistributed while the stored sum remained equal at the sampled
endpoints. This is a bounded measurement, not a complete conservation proof for
all possible interventions.

**Adverse authored observation LIVING-A01 — missed pruning target.** The v1
willow remained at 918 cells from tick 256 onward. The registered erase at tick
4096 removed no Megaflora cells, and the willow count remained 918 through tick
8192 in both repeats. The tree seed lay beneath the existing walkway; the
planned cut crossed empty space above that obstruction. This is an ineffective
authored experiment, not successful pruning or an established native defect.
Version 2 moves the seed clear of the deck and retargets the same-sized cut.
The version-2 execution below records its continued failure to intersect Willow.

**Adverse authored observation LIVING-A02 — transient Fire contact did not
ignite the catwalk.** The v1 Fire dose above the deck added 40 Fire cells, but
Wood stayed at 7,674 and Megaflora at 19,631 through tick 8192 in both repeats.
The Fire disappeared. The native Fire kernel samples ignition and can drift
upward, while unignited Wood does not independently poll heat. This source
inspection is a plausible explanation for the missed sustained contact; the
counts alone do not prove every internal attempted ignition. Version 2 puts
the same finite dose beneath the deck so that the existing obstacle can retain
contact. No ignition probability or material lifetime was changed.

Fungal Hollow reached zero visited cells at the sampled pre-intervention tick
4096 and final tick8192, while its native `active_chunks` readback remained one.
Those are distinct supported counters; the report does not invent per-cell
dormancy telemetry. Short 0.002ms median intervals after the world had rested
must not be presented as active-forest throughput. The parent application runs
provide actual framebuffer and render-cadence evidence separately.


### Retained version-2 observations and final intervention selection

The exact recipe-v2 checkpoint is
`f7f501aa3df592d15443bab6f0289d07fc8d02cf`. Both scenarios again completed 8192
ticks twice with identical sampled physical hashes and count dictionaries.
The receipts preserve the provider hash and exact executed observer source:
[version 1](evidence/living-native-v1.json),
[version 2](evidence/living-native-v2.json), and the
[one-run design alternatives](evidence/living-native-alternatives-v2.json).
These are native diagnostic records. They do not substitute for the supervising
application screenshots.

Moving Willow clear of the deck increased its final count from 918 to 1018,
but it remained at 1018 after tick 256. The v2 pruning strip erased 94 Fern
Bracken cells and no Willow. Material-ID readback located Willow at
`x=754..812,y=374..425`, with Meadow Grass directly above its central tip.
This demonstrates local crowding and an ineffective authored pruning target;
it does not establish a general Willow-growth defect. A single additional
clearance of competing grass/bracken above that tip still left Willow at 1018
through tick 8192. That experiment is retained as one run, without a claim
that it exhaustively identifies the cause or that clearance guarantees growth.

The below-deck Fire dose in Hollow produced smoke and reduced ordinary Wood
from 7674 to 7662 by tick 8192 in both repeats. Megaflora remained 19631.
The finite dose therefore demonstrated limited local ignition, **not** a
runaway forest fire, fungal habitat destruction or complete biological fire
resistance. Recipe v3 retains this modest result as the default disturbance.
The exposure geometry and actual affected tissue matter more than the presence
of a Fire palette entry.

The Oak alternative at tick 4096 erased 103 actual Oak cells. Oak then changed
from 10209 before the edit to 10106 immediately after and 1538 at tick 4352.
Wood rose from 739 to 4655 and Dust from 212 to 5019. Those counts persisted
through tick 8192. This is a useful large consequence from a small intervention,
consistent with admitted exact-parent retirement. It is not evidence of a rigid
tree fall or completed regrowth. Recipe v3 registers that cut at
`[149,320,43,6,0]`; final repeated runs use the observer below.

A separate one-run Hollow alternative severed 45 Tower Fungus cells at
`[527,350,11,5,0]`. Tower Fungus fell from 10040 before the edit to 8249 at
4352; Wood rose from 7674 to 9225 and Dust from 1059 to 1301. This is a promising
manual fungal-support experiment. It remains distinct from the registered
catwalk ignition and is not described as independently repeated.

### Repeating the native observation

The standalone [observation script](../../../godot/tests/observe_material_gameplay_living.gd)
uses the admitted native adapter, the actual scenario provider, a full 1024×512
simulation window, one worker and WaveFlow. It performs two identical repeats
through completed tick 8192 and saves census, native/physical hashes, actual
interventions, adapter-call timings and source/runtime digests. This is an
optional research replay, not a new CI campaign or ordinary gallery access path.

From a source checkout with its admitted runtime installed:

```sh
MIG001_SOURCE_REVISION="$(git rev-parse HEAD)" \
MIG001_LIVING_OUTPUT=/tmp/living-intervention \
Godot --headless --audio-driver Dummy --path godot \
  --script res://tests/observe_material_gameplay_living.gd
```

Use the exact Godot version corresponding to the runtime provenance in place
of `Godot`. Set `MIG001_LIVING_CONTROL=1` and a separate output directory for
unassisted controls. `MIG001_LIVING_SCENE=mig001_living_ruin` restricts the run;
`MIG001_LIVING_PLANES=1` adds optional raw diagnostic tiles. Material-ID tiles
are not rendered Godot screenshots. The default observer does not alter engine
settings outside its newly constructed diagnostic World.


### Final version-3 repeated controls and disturbances

The final provider was frozen at source checkpoint
`e0bdb1a5081db96052ab0da32579f8cf2e982913`, SHA-256
`91db5db4e035d04f52494c7f04850d5bf52030167e2eab006e59874fda9c6f8a`.
The reusable observer's SHA-256 was
`5a1d2c8d2c822757c811e6b5bec221d263b824143626d16c1087660b02bfcd12`.
Both scenarios completed two intervention runs **and** two fresh unassisted
control runs through tick 8192 with the pinned runtime described above.
All eight sampled endpoints matched between intervention repeats; all seven
matched between control repeats. Material counts, physical/native hashes and
material-plane hashes matched independently. Control and intervention samples
were identical through the pre-edit tick 4096.

Retained receipts: [intervention executions](evidence/living-native-v3-intervention.json),
[unassisted controls](evidence/living-native-v3-control.json), and
[paired endpoint summary](evidence/living-native-v3-paired-summary.json).

| Completed tick | Ruin control: Megaflora | Ruin pruned: Megaflora | Hollow control: Megaflora | Hollow ignition: Megaflora |
|---:|---:|---:|---:|---:|
| 0 | 33 | 33 | 21 | 21 |
| 256 | 8103 | 8103 | 10816 | 10816 |
| 1024 | 10453 | 10453 | 18837 | 18837 |
| 4096, before edit | 16826 | 16826 | 19631 | 19631 |
| 4352 | 17261 | 8160 | 19631 | 19631 |
| 5120 | 18513 | 8160 | 19631 | 19631 |
| 8192 | 18711 | 8163 | 19631 | 19631 |

At tick 8192 the unpruned Oak had 12086 cells and the pruned Oak 1538.
The control retained 739 Wood and 212 Dust; the pruned run had 4655 Wood and
5019 Dust. In Hollow, unassisted Wood remained 7674 while the fire run reached
7662. These are measured material-count differences, not proof that every
individual changed cell followed one inferred causal path.

The stored Water `state_a` sums remained 3138795 in Ruin and 599760 in Hollow
at all retained control and intervention endpoints. Neither registered edit
intersected Water. The result is useful bounded evidence for these scenes,
not a universal liquid-conservation qualification.

| Native-only timing for 8192 completed ticks | Intervention, repeats 1 / 2 | Unassisted, repeats 1 / 2 |
|---|---:|---:|
| Living Ruin: cumulative native adapter-call time | 21.559 / 21.706 s | 23.922 / 42.013 s |
| Fungal Hollow: cumulative native adapter-call time | 6.805 / 6.949 s | 6.294 / 5.596 s |

These timings were collected on a shared cloud Linux host while other mission
work proceeded. The same-input Ruin control time varied substantially despite
identical physical endpoints; it must not be read as an optimization result or
a stable owner-machine guarantee. Per-interval p50, p95 and maximum adapter-call
times are retained in each receipt. A first-control Ruin interval included a
158.177 ms call, and a first-control Hollow interval a 158.966 ms call. The
second Ruin control included a substantially larger 5664.430 ms adapter-call
outlier. It completed without a native failure and produced identical sampled
physical endpoints. No cause is assigned from wall-clock timing alone; the
outlier remains in the receipt and is not hidden in an average.

Hollow's unassisted state reached zero scanned cells at tick 4096, and its late
control intervals included 0.002–0.004 ms median calls. Those are resting-world
samples, not throughput for thousands of simultaneously active organisms.
The ignition reactivated a small region with smoke and combustion before it
rested again. Render FPS, graphical frame pacing and ordinary Workbench tick
scheduling remain the separate application-capture measurements.

### Actual completed progress retained as native Worlds

Four actual tick-8192 native states are now retained in
[the living-state archive collection](../../../examples/material_gameplay_lab/living-states/README.md):
one unassisted and one registered-intervention state for each habitat. Each ZIP
contains the exact native `state.cyps`, source/runtime/configuration custody and
replay instructions. All four ZIPs together are 268491 bytes; the underlying
native payloads total 33007012 bytes. Compression is only an outer ZIP package,
not a replacement native format.

The existing native `export_physical_state` / `import_physical_state` bridge
accepted **CYPS6** for the unchanged WaveFlow Worlds. After disk restoration into
fresh native owners, completed tick, material census, stored Water sum,
material-plane SHA-256, native/physical hashes and every reserialized native
byte matched. Each original/restored pair then continued for 256 more ticks,
with matching endpoints at 8256, 8320, 8384 and 8448. The archived file remains
the original tick-8192 state. Its biological credit, developmental state and
parent links are preserved, rather than reconstructed from visible IDs.

ZIP extraction reproduced the native bytes exactly. Fresh Godot processes then
reopened every extracted asset and matched the recorded uninterrupted witness
through tick 8448. See the
[continuation execution](evidence/living-native-v3-continuation.json),
[ZIP custody](evidence/living-native-v3-continuation-packaging.json) and
[fresh-process reopenings](evidence/living-native-v3-zip-reopen.json).
CYSD1 export was also attempted and genuinely refused all four Wave Worlds
without changing them. No Water-law switch or serializer extension was used.

There is an important access limitation: the ordinary Workbench **Load start**
route opens authored JSON/STRATA/generated/flattened starts and has no raw-CYPS
importer. Pixelboats and PixelTanks saves have separate host-state contracts;
these archives must not be renamed or wrapped as those formats. The existing
native bridge and the documented replay script can reopen the progressed Worlds.
Actual application screenshots remain separate evidence. An ordinary live
habitat save/open action is a useful future workflow improvement supported by
this successful native-continuation result.

The first fresh-process comparison reported false census differences from
JSON float versus native integer dictionary values. Physical hashes, material
hashes and native bytes matched already. The small replay-helper correction
compares each numeric count exactly, without rounding or tolerance. Its
[initial apparatus receipt](evidence/living-native-v3-zip-reopen-initial-apparatus.json)
is retained; it was not a native serialization defect and no saved native bytes
were changed.

### Coverage and claims review

The two authored starts place **16 of the 31 Megaflora species**. Each of those
16 has a larger material count at tick 4096 than at tick 0 in the native
observations. That establishes completed cellular growth in this configuration;
it does not establish full natural maturity, reproduction or species-wide
performance. The other 15 remain source-inventoried and untested in these new
habitats. Older Branch Vine, Bloom Climber and Mycelium also expanded. The
Hollow Tide Kelp stayed at one cell: the seed sits on the centre of a three-cell
soil pillar whose immediate neighbors do not include Water. A pool visible a
few pixels away is insufficient for this kernel's local wet cue. No source
change was made to turn that setup limitation into a successful specimen.

No completed Oak regrowth is claimed. In the final pruning run its count stayed
1538 from tick 4352 through 8192. A funded-root repair path exists in source, but
this observed horizon did not demonstrate it. The small late increase in the
whole Ruin's Megaflora total is Water Lily growth, not a recovering Oak crown.
Likewise, the catwalk experiment did not establish biological fire resistance:
its small local fire did not measurably remove the grown fungal population.

The initial habitats contain finite painted soil/deadwood and descriptor seed
credit. They are not self-sustaining ecological cycles. Growth-side consumption,
retirement products and terrain movement can coincide, so population changes
alone do not prove a complete resource or physical conservation law. The
separate resource and parent-direction state matters when reducing a witness.

### Prioritized gameplay opportunities

| Priority | Demonstrated basis | Recommended next work | Scope |
|---|---|---|---|
| High | Actual tick-8192 biological states survive native CYPS6 save/restore and further execution, but Workbench Load start does not open them. | Design a narrowly admitted ordinary live-habitat save/open workflow around the existing native continuation authority. Keep actor/host ownership explicit. | Demonstrated workflow gap; no new importer was added here. |
| High | A 103-cell Oak cut produced substantial dependent retirement by 256 further ticks. | Reuse the Ruin as an ordinary pruning/clearance reference and preserve its pre/post captures when botanical rules change. Make surviving living tissue and depleted debris visually understandable. | Scenario and inspection value; no new mechanical authority implied. |
| High | Two planned Willow cuts missed the intended plant; later clearance still did not restart it during the observed horizon. | Expose compact biological inspection such as tissue role, local credit and blocked/support state when future UI work is justified. This would help authors separate a blocked or exhausted plant from absent functionality. | Evidence-backed authoring need; exact cause of the small Willow remains unisolated. |
| Medium | Fungal forms became distinct native scenery, then settled; one small support-severing alternative changed a large cap. | Reuse the Hollow for resource-bounded fungal architecture and repeat the severing variant before registering it as a second automated disturbance. | Creative opportunity, not a repeated finding yet. |
| Medium | Above-deck Fire failed; the same finite below-deck dose burned only 12 Wood cells and produced smoke. | Keep exposure geometry and intermediate smoke captures in fire demonstrations. Investigate larger or sustained contact only as a separately declared intervention. | Existing combustion observation; no ignition-law change proposed. |
| Later | Native critter food lists exclude Megaflora; new species do not supply a complete ecological food web. | First run a paired older/newer-flora grazing scenario, then decide whether explicit compatibility adds worthwhile gameplay. | Source-backed coverage gap; not a demonstrated defect or implemented ecosystem. |

No native engine defect is established by these living experiments. Missed
cuts and the unmoistened kelp seed are authoring findings; limited ignition and
parent retirement are observed behavior with clear scope. A broader recovery,
grazing or ecological succession programme should be justified by new paired
experiments rather than inferred from the catalogue's names.
