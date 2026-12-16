---
title: Material interaction and gameplay laboratory 001
status: Current
document-kind: guide
scope: Six experimental authored environments, actual material observations and reproducible interventions on the admitted post-976 foundation; Draft and not owner-accepted
canonical-for: [material-interaction-gameplay-laboratory-001]
last-reviewed: 2026-12-15
related-documents: [physical.md, reactive.md, living.md, ../../systems/materials-and-rule-kernels.md, ../../systems/material-behaviour-primitives.md]
---

# Material interaction and gameplay laboratory 001

**Experimental / Draft / HOLD — [PR 999](https://github.com/techrote/cybersand/pull/999).**
This branch adds six connected, half-megapixel environments to the ordinary
Materials Lab. Their movement, reactions and growth use the admitted native
World. It adds authored starts, bounded intervention buttons, observation tools
and evidence. Native material laws, Water solvers, accepted launch defaults,
mechanical authority and runtime publication records remain unchanged.

The admitted foundation is `521cf16d94e16e49811fd4707556b96fcc642c36`, tree
`d439bdd8d2e380bc6ef3feed17f3b437e688e8d8`, merged through
[PR 976](https://github.com/techrote/cybersand/pull/976). Exactly three actual
specialists owned physical, reactive and living materials in isolated worktrees;
the supervisor integrated the gallery and independently executed and reviewed
the application. No mainline merge or owner physical acceptance is claimed.

## Open and explore

Open **Development workbench**, expand **Controls** if necessary, then use
**Tools & settings → Materials Lab… → Gameplay lab**. Choose an environment,
press **Load environment…**, confirm replacement, and use **Back to World**.
Save any existing authored start before replacing it.

The worlds start paused. **Overview** frames the whole environment; the ordinary
Free camera, zoom and Focus controls remain available. Press **Play / Pause [P]**
to observe. Return to the Gameplay lab tab while paused to choose and apply an
intervention. Its status shows the completed native tick and the actual PAINT
completion. The suggested ticks are reproducible observation frontiers, not a
requirement to wait exactly that long during free exploration. Small local cuts,
water additions and ignition through ordinary tools remain useful alternatives.

**Water Lab remains accessible in the Workbench toolbar.** The recorded main
experiments use WaveFlow. Gallery loading preserves the applied Water policy and
experimental options. The accepted `--workbench` Windows launch can begin with
PressureFlow; select WaveFlow explicitly before reproducing the registered
WaveFlow experiments. Do not assume that selecting a gallery changes the solver.
For bounded PressureFlow experiments, record the actual policy and keep those
results separate. PF-gas and giant PressureFlow oceans are not the baseline here.

Reloading the same gallery entry reconstructs its finite authored start. The
**Reload / reset environment…** action is explicit and requires the same
replacement confirmation as another recipe. It never writes an authored save.
A pending replacement is not presented as complete until the matching native
request serial and new generation are acknowledged. A refused request can
leave the previous healthy World available; an old intervention receipt is not
carried to the newly installed World.

To preserve your edits, return to the ordinary Workbench, give the start a
distinct name and use **Save start**. Use **Load start** with that name in a fresh
Workbench to reconstruct the saved authored geometry. Gallery reload does not
overwrite that file. Saving an existing name is the ordinary explicit Workbench
save operation; use a new name if you want to preserve both versions. A named
authored start is not automatically rebound to a gallery recipe (its geometry
may have been edited). Load the original gallery recipe to enable its scripted
interventions again. This is authored-start persistence, not a saved live
simulation or biological continuation.

All
canvases are **1024 × 512**, below the existing **32,768-rectangle** Workbench cap.
The largest recipe uses 4,354 rectangles. No hidden emitter replenishes the
experiments and no script paints a simulated outcome.

## The six environments

| Environment | Structure and useful intervention | Registered observation horizon |
| --- | --- | --- |
| **The Flooded Quarry** | Terraced geology, connected mine passages, a timber spoil shelf and finite sump. Cut the shelf, undercut the grey Stone seam, then open the sump lip. | 960 ticks; interventions at 240, 480 and 720. |
| **The Sorting Works** | Finite Sand/Rust hopper, gravity chute, loading floors, Stone stockpile and one genuine rigid barrel. Open the gate, remove the barrel shelf, then cut the stockpile floor. | 960 ticks; interventions at 240, 480 and 720. |
| **Cinderwater Foundry** | A hillside cooling reservoir feeds a long spillway toward a furnace. A closed FuelGas bell and Oil/Aerogel trench provide distinct hazards and recovery processes. | 4,800 ticks; cooling release at 180, ignition at 600, deluge at 900. |
| **Saltworks Reservoir** | Elevated fresh Water, loose and solid salt, descending drainage, earth banks, sludge and a finite acid service vessel. Compare contact chemistry before breaching the acid drain. | 1,200 ticks; interventions at 180, 600 and 900. |
| **The Living Ruin** | A broken conservatory, canal crossing, finite soil, native tree and ground-cover seeds, and wetland margins. Grow the habitat, then prune the established conservatory oak. | 8,192 ticks; prune at 4,096. |
| **The Fungal Hollow** | A connected cavern with mineral architecture, catwalk, finite food/substrate and multiple fungal/living forms. Ignite the underside of the timber catwalk after establishment. | 8,192 ticks; ignition at 4,096. |

The Quarry, Foundry and Ruin are the strongest cross-family starting points.
The Sorting Works deliberately retains clogging and braced Stone as interesting
limitations. The Hollow's small fire produces a modest local change; it is not a
staged catastrophic forest fire. Exact rectangles, native identities, seeds and
interventions are in the three ordinary recipe providers:
[physical](../../../godot/scripts/material_gameplay_physical_scenes.gd),
[reactive](../../../godot/scripts/material_gameplay_reactive_scenes.gd) and
[living](../../../godot/scripts/material_gameplay_living_scenes.gd).

## What the experiments actually establish

The [physical report](physical.md), [reactive report](reactive.md) and
[living report](living.md) retain source expectations, completed observations,
controls, failed authoring attempts and exact reproduction instructions.
Native-only observations and mounted-application observations are distinct.

**Finite redistribution is immediately useful.** In the repeated Quarry native
experiments, the shelf cut moved 2,348 Sand and all 666 ConductiveGranules into the
region below the shelf by tick 480. At 960, the region left of the opened sump
contained 405 Water cells versus seven in the unassisted control. The measured
stored Water quantity remained 1,212,525 units at each sampled frontier; changing
occupied Water pixel counts alone is not a quantity ledger.

**The real barrel has a useful environmental consequence.** A complete mounted
Sorting Works run removed its supporting shelf at actual tick 481. The barrel
moved from its settled shelf center y=285.000366 to y=442.001526 at the lower
landing by tick 721 and stayed there through 961. That is one actual application
observation, separate from the native-only probes, which contain no rigid actor.
The initial chute failed to deliver cargo; after a bounded geometric refinement,
only 84 Sand and four Rust cells reached the intended bay by tick 960 while most
cargo remained in the hopper. A visually suspended Stone cap also remains after
its floor cut. These are retained limitations, not broad transport or structural
success claims.

**Reactive processes need appropriate horizons.** In Cinderwater Foundry, the
cooling release did not reach the hot region by tick 1,200. By 4,800, Glass grew
from 256 to 417 cells and MoltenGlass fell from 1,896 to 1,735; Lava produced only
two Stone cells. The ignition transformed the 4,644-cell FuelGas inventory into
Fire/Smoke by tick 720, followed by their ordinary lifetimes. This is not proof
of blast pressure. The finite filter reached 419 CuredResin cells versus 350 in
its control. Its deluge explicitly replaces 118 WroughtIron cells while adding
800 Water cells; those 118 removed cells are authoring, not simulated corrosion.

**A local biological cut can create a large change.** The following biological
census results come from paired native diagnostic runs with one Wave substep,
ballistic Water and spill disabled. The actual application uses its recorded
applied gameplay profile (two Wave substeps, ballistic Water and spill enabled)
and is a separate execution. The Ruin's registered native cut
removes 103 Oak cells at tick 4,096. By 4,352 the supported Oak population falls
from 10,209 to 1,538 while Wood and Dust increase. At 8,192 the unassisted habitat
has 18,711 Megaflora cells versus 8,163 in the pruned habitat. This is cellular
parent-link retirement, not rigid tree felling. No Oak regrowth completed within
the retained horizon. The Hollow reaches 19,631 Megaflora cells before ignition;
its small Fire dose burns 12 ordinary Wood cells while the Megaflora census stays
unchanged. The limited exposure does not establish biological fire resistance.

## The most useful failed expectation

The Saltworks scene exposed **configuration-dependent static-contact chemistry**.
Loose Salt makes Brine under WaveFlow, but its solid RockSalt lens and several
other stationary partners remain unchanged. A separate, repeated 64 × 64 witness
keeps the contact permanently present and compares the same source/configuration
with WaveFlow enabled or ordinary freemass Water:

| Initial 64-cell partner | WaveFlow at tick 256 | Freemass at tick 256 |
| --- | --- | --- |
| RockSaltBlock 106 | All 64 remain; no products | One remains; Brine and loose Salt appear. |
| AdobeBrick 102 | All 64 remain | 64 Paste cells. |
| BareIron 117 | All 64 remain; no rust product | 40 remain; 24 RustedSteel cells. |
| QuicklimeBlock 108 | All 64 remain; no products | 21 Cement and 43 Concrete cells. |

Active controls still react under WaveFlow: loose Salt makes Brine, ToxicSludge
converts, and Lava produces Stone. The source's active-rule dispatch is a
plausible next investigation, not a completed causal diagnosis. PressureFlow was
not executed by this witness. This is a narrow gameplay capability gap; it does
not characterize Water generally as poor or make pathological stress the
acceptance standard. The [reactive report](reactive.md) preserves all 28 contact
trials and distinguishes declared reaction presence from actual dispatch.

## Catalogue and interaction coverage

The actual native/PAINT inspection found **198 allocated slots, 197 valid
identities including Empty, and 196 non-empty identities**. Slot 10 is reserved;
Gas aliases Smoke 4. Definitions with no per-cell kernel can still be useful
terrain or reaction partners. Their presence does not imply rigid structure,
friction, calibrated bearing strength or electrical behavior.

The [198-row inventory](catalogue-inventory.csv) and
[machine-readable coverage register](coverage-register.json) record 87 distinct
initial nonempty IDs and 96 IDs present at retained native observation frontiers
in the six environments. The register groups the catalogue into 12 analytical
families; nine have observed presence. Sources/propelled cells, cellular critters,
and programmable/signalling matter remain untested in these six environments.
A presence count is not individual behavior qualification. Changes can also come
from deliberate interventions. The 16 represented Megaflora species grew before
tick 4,096; the other 15 remain untested in these habitats.

There are 19 principal native scene trials, 28 repeated contact-witness trials
and four paired Wet Sand shore trials. Earlier failed authoring versions,
exploratory alternatives and continuation checks remain separately identified.
Each retained experiment has a useful question; the catalogue is not represented
as a manufactured set of 198 successful material demonstrations.

## Wet Sand and other experimental controls

Wet Sand is optional state on existing Sand/Dust/Gunpowder, not a new material ID.
The admitted Workbench exposes its controls under the existing material options.
Wetting, cohesion and the other mechanisms remain explicit opt-ins; profiles
replace the configured material's kernel. Unsupported state ownership and
persistence combinations refuse. See the
[admitted primitive contract](../../systems/material-behaviour-primitives.md).

The paired shore witness uses a literal 384 × 256 Quarry crop. With ordinary
wetting disabled it has zero wet Sand cells. With wetting and cohesion enabled it
has 932 wet Sand cells at sampled ticks 120–1,920, while the stored Water quantity
remains 1,212,525 in both modes. The macroscopic change is weak: the final measured
shore contains 749 Sand cells in either mode. This proves that the opt-in state
operates in this witness; it does not demonstrate dramatic sandcastle behavior or
isolate wetting from cohesion. Ordinary physical continuation is refused for the
experimental state. No default was changed to obtain this result.

No unmerged thermodynamic energy model, Salva research or missing historical
Megaflora increment is imported or claimed. Heat-related observations here are
the implemented discrete contact and lifetime rules. The Foundry's stored Water
counter rises after phase reactions; it is not a complete cross-phase mass ledger
and is not used to claim global conservation.

## Reproduction and preserved biological progress

Each provider contains fixed geometry, a declared geometry seed and exact
intervention rectangles. Native randomness uses tick/cell/stream; no general
native seed setter is implied. The ordinary gallery supports manual replay
without a command line. Optional developer observers use the same providers:

- [Actual application observer](../../../godot/tests/material_gameplay_application_observation.gd)
  launches the ordinary feature menu/Workbench, loads through the mounted gallery,
  applies ordinary PAINT interventions, records actual tick overshoot, and waits
  for the matching native generation/revision before each framebuffer capture.
- [Physical](../../../godot/tests/probe_material_gameplay_physical.gd),
  [reactive](../../../godot/tests/material_gameplay_reactive_probe.gd),
  [contact](../../../godot/tests/material_gameplay_reactive_contact_witness.gd),
  [living](../../../godot/tests/observe_material_gameplay_living.gd) and
  [Wet Sand](../../../godot/tests/probe_material_gameplay_wet_shore.gd) probes are
  explicitly native-only companions. Their reports are not render-FPS evidence.

The [four evolved habitat ZIPs](../../../examples/material_gameplay_lab/living-states/README.md)
preserve actual tick-8,192 CYPS6 state from those native diagnostic runs: one
control and one intervention state per habitat. They are not the graphical
application's tick-8,194 endpoint. Fresh native imports reproduce every serialized byte and all retained
identities, and original/restored Worlds match through another 256 ticks.
The original states remain at tick 8,192. These are not painted approximations
of mature plants.

**Ordinary Save start / Load start stores an authored starting construction; it
is not a raw-CYPS live-habitat importer.** The preserved native states reopen with
the existing bridge replay script documented beside the ZIPs. Native CYSD1
export genuinely refused these WaveFlow states and that refusal is retained.
Adding an ordinary live-habitat save/open route is a demonstrated future workflow
opportunity, not functionality silently added by this mission.

## Application evidence, performance and limits

Screenshots are actual application framebuffers. Root-world and separate native
Materials Lab windows are captured from their own viewports. Every retained
world frame names its native generation, revision, completed tick and upload
receipt. The menu is not a world-state witness. Native-only material images or
generated artwork are not substituted for runtime evidence.

The observation host is Linux with **Mesa llvmpipe software OpenGL**, pinned Godot
`4.7.stable.official.5b4e0cb0f`, one requested native worker and the admitted Linux
library SHA-256 `e8ba4c7b494f7f977dd79472052b61c61f670b24857aafb4394cbe7090f3c885`.
Its genuine producer is `5f588bd3814366ba01bdc3ed602711acd4841ceb`; all 228 declared
native source inputs matched. These measurements are not the owner's Windows
11/TITAN RTX performance.

The first complete Sorting application run recorded 3.84–6.41 process FPS and
4.39–9.42 observed native ticks/s, including a 12.777-second frame stall. Several
other large-window attempts were killed with no application error after observed
process memory approached roughly 0.9–1.05 GiB. Their partial records remain
adverse host observations, with cause unestablished. A 1280 × 800 capture window
and ordinary 1024 × 512 initial blank subsequently completed Living Ruin through
actual tick 8,194 at peak observed process memory about 824 MiB. The scene itself,
material laws and experimental settings were unchanged. Native adapter timings,
process-frame timings, pauses and resting-world calls are reported separately.

The Windows evaluator is intentionally bounded: it reuses the authenticated,
unchanged admitted runtime, verifies a fresh extracted package, exercises the
owner's cold preparation path and a representative graphical sequence, and
retains its actual result alongside the exact ZIP. A constructed ZIP or successful
import alone is not Windows gameplay qualification. No complete-registry or owner
physical acceptance is implied. Consult the delivered artifact's `FINAL.json`
for its actual execution result.

## Successor integration and qualification

The completion branch incorporates admitted main
[`bd060b2c`](https://github.com/techrote/cybersand/commit/bd060b2c8da15a69c1f00b68fdb26e88c92591c5),
including [transactional storage #1003](https://github.com/techrote/cybersand/pull/1003)
and [evaluator lifecycle #1010](https://github.com/techrote/cybersand/pull/1010).
The original six providers and retained native/runtime evidence are unchanged.
The earlier successful
[Windows evaluator run 49072411386](https://github.com/techrote/cybersand/actions/runs/49072411386)
and [artifact 16658891624](https://github.com/techrote/cybersand/actions/runs/49072411386/artifacts/16658891624)
belong to source `68f72ea01a09aad382aeb7113fabdbee77ac647b`; they are not
new-source qualification. The outer GitHub artifact is 115,983,360 bytes,
SHA-256 `89db8a547794a07b42b1f83f73276dc36c371a15632d27ada249e6bf57447f46`.
Inspect the original archive's own FINAL.json for the inner product identity and
actual screenshots. Do not substitute an archive listing for a framebuffer or
a native observation.

The bounded paired [persistence fixture](../../../godot/tests/material_gameplay_persistence.gd)
uses the actual ordinary launcher, gallery, native PAINT, named Save start and
Load start. The writer removes the quarry shelf and saves, reloads the original
recipe and replaces it with Saltworks; a separate fresh application process
opens the saved edited quarry. Both verify bounded native cell readbacks and
exact save-file preservation, including after a further gallery reset. The
paired processes share an explicitly isolated user profile, never the owner's
files. These are authored-start witnesses, not live-state serialization.

The new lifecycle and persistence witnesses must pass on the resulting source
before any promotion. No mainline admission or owner hardware acceptance is
claimed.

## Engineering boundaries and next work

[Owner issue 983](https://github.com/techrote/cybersand/issues/983) and the parallel
owner-feedback mission own the existing vehicle/ObjectShard corrections. This
laboratory reports additional evidence without rewriting those systems. It also
leaves portfolio reconciliation and general CI consolidation to their respective
programmes. Its Windows job is restricted to an explicit marker on this mission
branch; routine documentation/evidence publication does not dispatch it.

One new-gallery defect was reproduced and corrected: cancelling a second PAINT
intervention during planning could display the previous successful operation's
receipt. The gallery now receives its own integer completion token through the
existing PAINT completion path. Actual Workbench checks cover cancellation with
no cell changes, a fresh no-effect completion, and closing during planning.
The underlying native queue, laws and history ownership are unchanged.

Prioritize demonstrated opportunities: repair the narrow Water/static-contact
capability gap after causal investigation; make evolved habitats practical to
save/open; improve the author-visible distinction between fixed terrain, braced
Stone and real rigid structures; and design material-handling scenarios around
observed retention rather than assumed conveyor behavior. A later dedicated
programmable-material/critters environment would add more coverage value than
another repetitive static sample grid.

## Integration qualification on 14 December 2026

Manual dispatch in techrote/cybersand also accepts the exact integration
branches `codex/admit-creative` and `codex/admit-refinement`. The original
push filters remain in effect. Run both Material gameplay laboratory workflows. Keep the paired named-save writer and independent reopening process on the same isolated profile.
Bind each result to the selected source, runtime and run attempt.
The broad Ready suite alone cannot establish this coverage. A successful
donor run remains evidence for its original application. This registration
does not promote a default or imply physical owner acceptance.

### Integrated Materials Lab tests, 14 December 2026

The broad Godot suite on creative 6b2baecedc (49364830255) and the UI test
on refinement 3455139368 (49385345403, Linux shard 2) exposed stale test
assumptions after the gallery was added. The UI check now requires all seven
titles in order. Current scene stays at index 5 and Gameplay lab follows it.
The layout fixture explicitly has no active gameplay World. Diagnostics cover
Load environment and Back to World at both existing sizes.

On Windows with headless Godot 4.7 and the 99419fe7ca evaluator in a disposable
copy, running the modified scripts with `--headless --path godot --script`
passed material audition (4183), diagnostics (205), layout (23) and audition
UI contract (127). The last two use a fake owner. These local checks do not
qualify graphical interaction or the full source-dependent authoring suite.

## Web and refinement qualification registration — 15 December 2026

The local `codex/admit-web` reconciliation registers that exact branch and
`codex/admit-wave` as additional manual-only qualification options alongside the
existing donor and admission branches. Actual
source/ref/provenance guards and all original populations and limits remain. The
[Web reconciliation](../web-cumulative-qualification-004.md#local-refinement-and-web-reconciliation--15-december-2026)
records the source join and retained failures; no resulting-source pass or browser
feature acceptance follows from registration.
