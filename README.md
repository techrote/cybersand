
# CyberSand

The owner-accepted RAMCACHE and Strata Theatre integration is documented in the [combined Workbench guide](docs/operations/ramcache-strata-integration.md). RAMCACHE remains an opt-in persistent-area mode; Strata starts in Classic and enhanced optical profiles remain optional.

<img width="1196" height="2644" alt="cybersand_material_tiles_preview" src="https://github.com/user-attachments/assets/f49ebc85-d2bc-4404-96f2-a4eac07b6deb" />

Desktop opens the [combined feature launcher](docs/operations/physical-actor-programme.md): showcase maps, the Deepworks exhibition, actor/material sandboxes, sampled and physical Thunderbowl, Strata Theatre depth studies, generation authoring and the retained barrel/Ripper Blacksite comparison. F2 returns to the launcher and closes the current session.

CyberSand is a C++20 cellular simulation engine hosted by Godot, with a material
lab and bounded Rapier2D/cellular coupling proof. The longer-term product intent
is a reusable foundation for cyberpunk RPG and exploration games.

F5 selects from **46 articulated Rapier actors** in the sandbox, Blacksite and all
four showcase districts, with keyboard, scripted-demo or external-policy control.
Applying restores the selected map and starts paused; R retains the actor.
WASD moves, mouse aims, Q/E trims, Z/X reels and Space/Shift/C invoke the selected
rig's abilities. M uses its tool, N releases a held item and U reattaches a nearby
item. Sampled rigs and the original physical hull trials remain reference choices.

New sandbox and Shared Workbench sessions start with Wave Flow, waterfall spill and ballistic release. Open **Water Lab** to tune the flat-ground surge or select an earlier Water law. [Water controls](docs/operations/workbench-water-lab.md)

## Player playground

Choose **Player playground** in the launcher or pass **`--player-playground`**
for seven human movement presets: a loose-jointed stunt buggy, trials bike,
momentum acrobat, arcade lander, real Sand cloud, real Water blob and jetpack
barrel. The shared course has a ramp, low tunnel, air slalom, landing decks and
material sieve. **1–7** selects, **Tab** cycles, **R** restarts, **P** pauses and
**F** switches overview/follow. A standard gamepad can supply movement and actions.

The acrobat chains slides, rolls, bullet jumps, double jumps, jump cancels and a
finite airglide. The material presets steer native cells through a bounded local
field; normal material simulation continues. The five mechanical presets also
appear in **F5 → SetP**. See the [player control guide](docs/systems/player-control-playground.md)
for every preset's controls, gamepad mapping, focus/reset behavior and current
qualification. `--player=acrobat` selects a preset at launch. These are experimental
controls; headless regressions do not establish target-PC human feel acceptance.

**Manual PLAY continuation, 31 October 2026:** the owner now prioritizes
qualification and integration of Claude's #326 shader improvement and replaces
historical short CI deadlines with generous shared watchdogs. The
[execution and performance contract](docs/operations/ci-execution-and-performance.md)
separates correctness, complete execution and advisory timing history. Accepted
main `adaaa37` has complete original post-merge gates; the active successors
require their own source-matched review and full Windows/Linux and Native gates.
Physical displays, controller devices and human feel remain unqualified. The
[development handover](docs/operations/cybersand-codex-development-handover.md)
and [#305 ledger](https://github.com/techrote/cybersand/issues/305) record active
ownership. Scheduswarm remains paused.

## Deepworks — the exhibition below

Choose **Deepworks** in the launcher or pass **`--deepworks`** to open a
**1024 × 1024 total map** of sixteen themed districts. Thirty-two native
exhibits pair foreground apparatus with independent rear reactions: grain
classifiers, charged Metal rails, salt thawing, corrosion, glass furnaces,
thermite, lime casting, timber burning, purification and living crypts. All four
material planes cover the full map, with local atmosphere, distant machinery
and the complete 51-material building catalogue worked into the architecture.

The exhibition starts paused. Choose a district, inspect either setup and press
**P** to run. **R** restores the entire exhibition while keeping the current
camera, then **P** replays the specimens. Pan, zoom, switch depth modes, hide
layers or paint the foreground and rear worlds. **T** takes a guided camera
tour; reactions keep running in every district, so reset before replaying a
late exhibit. This is a free-camera material viewer. See the
[Deepworks guide](docs/operations/deepworks-exhibition.md) for all districts,
controls, source schedules and reproducible captures.

![Deepworks rendered from its four full-size material planes](docs/images/deepworks/deepworks-atlas.png)

## Blacksite Nine

Press **Shift+F11** or click **Blacksite Nine** to open a continuous 3 × 3
industrial complex. A fortified research laboratory sits between two ruined
wastelands, above six dense underground districts: worker warrens, containment
galleries, condensate machinery, crushing works, an instrument vault and a flooded
pump terminus. All nine share one native world, with twelve connected passages.

Use the **3×3 tile map** to inspect a district, **Whole complex** for the atlas,
or **F** to follow the player through the narrow routes. The scene starts paused;
**P** runs it, **A/D** move, and holding **Space** rises through shafts. Camera
changes preserve the entire complex and its edits; **R** restores all nine
districts together. It is also available in the Web demo menu. See the
[Blacksite Nine guide](docs/operations/blacksite-nine-demo.md) for the route,
controls, construction and reproducible captures.

![Blacksite Nine rendered in CyberSand](docs/images/blacksite-nine/blacksite-nine.png)

## Neon Reliquary and the city below

Press **F11** or click **Neon Reliquary** in the desktop sandbox to open an
elaborate machine cathedral: a suspended cyan engine, stained glass, stacked
service buildings, cable runs and a flooded nave. It is also available in the Web
demo menu. From there, use **Below** to descend through **Middle Cyberberbia**,
**Sewertech Alley**, and **Industrial Underswamp**: stacked homes and a garden
bridge, a dense technological sewer ravine, then drowned and overgrown machinery.
Each tile opens in its original paused layout with five camera views. Press
**F8** for a clean view and **P** to animate the materials.
See the [four-tile scene guide](docs/operations/neon-reliquary-demo.md) for controls,
construction details and reproducible captures.

![Neon Reliquary rendered in CyberSand](docs/images/neon-reliquary/overview.png)

## World Art viewer and capture

The [unified World Art pipeline](docs/tools/art-pipeline-unification.md) provides
one standalone Godot 4.7 viewer and unattended capture path for fifteen original
collections and 120 reusable features. Open the
[portable Windows evaluator](docs/tools/world-art-evaluation.md) for its bundled
runtime, interactive viewer and offline gallery, or use the
[one-checkout launch instructions](docs/tools/world-art-preview.md).
Large/asymmetric art dimensions are independent of native playable World limits.
This integration remains Draft/HOLD pending explicit owner acceptance.

## Destructible Workbench structures — Draft/HOLD candidate

The [accepted-main convergence](docs/operations/objectshard-mainline-convergence.md)
integrates M4 with accepted PUBPRES, physical Actor Compose, RAMCACHE and Strata
boundaries on a dedicated Draft/HOLD branch. Its source-specific evidence and
Windows evaluator are separate from the preserved #754 delivery.

The [M4 resilience mission](docs/operations/objectshard-m4-resilience.md) addresses
the two motion holds in the owner's [physical report #803](https://github.com/techrote/cybersand/issues/803).
It adds bounded, material-conserving continuation and a focused evaluator route.
The corrected candidate remains Draft/HOLD; actual physical retesting precedes
the full final admission campaign. No merge is authorized during this mission.

The [2 December cumulative admission candidate](docs/audits/objectshard-m4-admission-closure-001/README.md)
continues PR #851 with the preserved #850 chemistry and #852 dynamics histories.
It adds native Lava ownership continuity, bounded overlap scratch clearing,
independent cleanup failure handling and six practical owner evaluation routes.
Its current-source Linux/Windows, complete application and extracted-package
gates are recorded separately. Draft/HOLD and explicit physical owner acceptance
remain mandatory; no merge is authorized.

The opt-in [ordinary Workbench candidate](docs/operations/objectshard-workbench-playtest.md)
adds a Structures panel, twenty authored demonstration starts and unified erasing
through terrain, collapse and sleeping fragments. Bounded native batches support
precision cuts, adjustable swept erasing, slices, drilling, seeded weathering and
area ignition through the ordinary World, worker and Main Rapier space. Its
[M4 integration contract](docs/research/objectshard-m4-workbench.md) defines
same-World ownership, composed occupancy, bounded structural admission, scoped
save/reopen and separate progression/render measurements. PR #754 remains
Draft/HOLD. The owner positively evaluated the frozen live-edit Windows application;
that physical acceptance does not transfer automatically to this reconciled source.
Ordinary launch defaults are unchanged.

### Retained ObjectShard laboratories

The separate [M3 continuous-play preflight](docs/operations/objectshard-m3-preflight-playtest.md) adds an opt-in exclusive-worker/Rapier rehearsal with live edits, eleven fixtures and bounded bug capture. It retains its separate experimental World and original evidence; it does not qualify the M4 ordinary Workbench integration.
Its [final qualification and Windows delivery](docs/audits/2026-11-22-objectshard-m3-final-qualification.md) bind repaired source `e034f229` to fresh Linux/Windows execution, the verified owner ZIP and independent reviews. PR #741 and the complete ObjectShard stack remain Draft/HOLD.

The independent [ObjectShard Lab](docs/operations/objectshard-lab-playtest.md)
evaluates genuine native Wood structures that detach into moving Rapier bodies,
continue selected combustion, emit real material and admit bounded Sand/Water
interactions. Its [M0–M2 implementation record](docs/research/objectshard-001.md)
separates staged source, exact runtime evidence and owner physical acceptance.
The [final delivery record](docs/audits/2026-11-22-objectshard-final-acceptance.md)
links the verified Windows evaluator, passing Linux/Windows campaign and retained
native timing failure. Physical owner acceptance remains outstanding.
The historical M0–M2 Lab does not claim fracture, general liquid transfer or
durable shard saves. Use the M4 contract for the current Workbench candidate.

## Reciprocal Workbench evaluation

The consolidated **SWARM-004/005/006** evaluator provides existing Gentek
compositions, reciprocal negotiation, final/provisional inspection and native
Apply in the ordinary Shared Workbench. Both independent controls and recovery
remain default OFF. The single [qualified portable Windows artifact](https://github.com/techrote/cybersand/actions/runs/45445188802/artifacts/14949325922)
contains the complete evaluator: extract its sealed Windows ZIP and open
**Open Workbench.cmd**. No compilation or assembly of predecessor packages is
required.

Use the [owner acceptance guide](docs/operations/swarm456-owner-acceptance.md)
with a copy of a populated authored map. Check a saved composition in a fresh
process before ordinary edits, then separately verify the edited authored map
survives Save/Reopen. Private maps remain local. The
[consolidated qualification record](docs/operations/swarm456-unified-mainline.md)
owns exact source/runtime identities and the remaining ordinary and physical
acceptance gates. The candidate remains **Draft/HOLD**; hosted qualification does
not establish physical Windows 11/NVIDIA appearance, sound or owner preference.

## Development

**Current source, reviewed 2026-09-08:** this checkout preserves the acquired
`web-demo-m11` history plus existing local work, checkpointed before the RAG
rewrite as `126175c`. Inspect current HEAD/status; historical M11 `BUILD_ID` and
Web export base fields are different identities. See
[source checkpoint](docs/operations/source-checkpoint-and-recovery.md).

Start with [AGENTS.md](AGENTS.md), the [handover](docs/operations/cybersand-codex-development-handover.md)
and [focused documentation](docs/README.md). Use the
[roadmap](docs/reference/status-and-roadmap.md) before foundational physics work:
failed ticks now quarantine the affected world, and phased interest re-entry
resumes retained activity. Their separate acceptance and remaining gaps are recorded.
The accepted main LCB-001 checkpoint's [native setup and receipt contract](docs/architecture/liquid-prepared-setup-and-receipts.md)
and [final acceptance evidence](docs/audits/2026-10-25-lcb001-shared-contract-acceptance.md)
record whole-cell Water, explicit normalization, exact accounting and physical
hash/CYPS2 with source-matched Windows/Linux acceptance. Full application-host
constructors, typed host evidence, UX and Web remain #202 work.
For current MicroScenarios/intermaterial-interaction sequencing, do **not**
infer order from GitHub issue numbers; use the
[canonical programme graph](docs/operations/microscenarios-programme.md).

[Current validation and retained M11 integrity](docs/operations/current-and-historical-validation.md)
explain the independent source/runtime and historical checks.

The [PUBPRES-PLAYABILITY-001 evaluation](docs/operations/pubpres-playability-evaluation.md)
routes the opt-in staging change, matched progression measurements and new
Windows evaluator. Draft/HOLD; graphical and physical NVIDIA acceptance remain pending.

The [PUBPRES physical playability successor](docs/operations/pubpres-playability-final-001.md)
continues frozen #757 with occupied-mask bounds, an explicit three-slot publication
experiment and source-exact physical comparisons. Qualification is in progress;
the recovered negative controls and physical NVIDIA acceptance remain separate.

The active Windows workspace is `C:/kybersand`; from there:

```text
dev.cmd doctor
dev.cmd native-test
dev.cmd godot-test
dev.cmd web
0Preview.cmd
```

A source-only checkout also has a repository-contained Windows desktop path:
`launch-desktop.cmd`. It validates the pinned Godot/runtime inputs, prints the
checkout/runtime identity and launches `godot/project.godot` without rebuilding
the retained DLL; see the build guide for overrides and identity-only use.

[Build instructions](docs/operations/local-build-and-validation.md) distinguish
native DLL compilation, tests, Web exports and browser execution. Godot uses the
exact 4.7 pin. Desktop has an asynchronous simulation owner; Web ticks are
synchronous even with internal pthreads. Rapier objects stay on the main thread.
The GDScript fallback has different material semantics.

The desktop sandbox includes 46 experimental
[articulated actors](docs/systems/physical-actor-rigs.md) in eight sets: the original **SetA**
Runner/Skimmer/Crawler controls, **SetB** ground machines, **SetF** flight and
 descent, **SetY** contact/rope/impulse traversal, **SetU** salvage-tool movers and
**SetV** fictional interface personas, plus twelve **SetX** machines including
multirotors, a suspended payload, a rocket blade and a concertina crawler, and
the five human movement presets in **SetP**.
Actual collider parts, joints and copied transforms define their appearance and
motion. Bounded gyro assistance and controlled joint play serve plausible game
behaviour; finite gyro momentum accounting is not required. Open **F5** to choose a rig and a keyboard,
scripted-demo or external-policy pilot, adjust power and compare the other rigs
in its set, up to eight actors. All physical producers share the version-2 leased
input/observation boundary and deterministic local feedback examples. Neural
inference is a future consumer. The [sampled rig](docs/systems/actor-rigs.md) and
[SetA contracts](docs/systems/actor-control-prototypes.md) retain their original
motor and policy compatibility details.

The internal [4LY free-flight family](docs/systems/physical-free-flight.md)
adds a single-chassis training plant with two desired-velocity outputs and
bounded physical assistance. Trainer has initial conformance tuning; Hauler,
Drifter and Dart are uncalibrated placeholders. Their ordinary-game selection
and measured handling differences are follow-up work, so the F5 roster remains
46 actors.

The [32-item usable catalogue](docs/systems/actor-usables.md) supplies material
tools, ballistic payloads and processors for the physical roster. Actors carry a
jointed chassis with bounded aim, recoil, release and nearby pickup. Processors
are placed as physical world objects with explicit blocked-output results. Every
rig has a default loadout and equipment policy; SetP starts with an empty mount.
Keyboard, scripts
and future policies share the same observed-identity action path. The
[ACT-005 checkpoint](docs/audits/2026-10-19-act005-physical-usables.md) records
integration progress and acceptance separately from the source feature list.

The standalone [Thunderbowl control reference](docs/systems/thunderbowl-control-reference.md)
adds a native battle/training test area, runnable controller scripts and eight
versioned JSON schemas. Compare assisted controls, direct actuator profiles,
oracle teams, independent and coordinating swarms, an untrained NCA-inspired
controller and an external smart-link adapter. The first arena uses explicit
virtual tag combat, with at most eight rigs and bounded local observations.
Run its separate scene or headless examples using the reference commands.

The separate [physical Thunderbowl v2](docs/systems/thunderbowl-control-reference.md#physical-thunderbowl-v2)
uses the same articulated rigs and producer contract as F5, with its own native
material world, Rapier space and bounded local observations. It is a manoeuvre
and usable test lab; virtual tag rewards, metal profiles, swarm experiments and
the sampled arena's model-link examples retain their version-1 scope.

[Dated validation](docs/reference/validation-evidence.md) records what actually
ran and which artifacts/platforms it covers. CYSD1 restores levels, not exact
replay continuation. Review [license status](LICENSE_STATUS.md) and
[third-party notices](THIRD_PARTY_NOTICES.md) before distribution.

## Semantic depth examples

The Semantic depth launcher entry / `--semantic-depth` opens two generated places: refinery service galleries and a flooded cavern. A single semantic hierarchy owns matching play, rear, atmosphere and frozen far projections, finite native-material fixtures and play-only actor placements. See the [authoring and controls guide](docs/operations/semantic-depth-authoring.md), [native contract](docs/systems/procedural-semantic-planes.md) and [dated validation ledger](docs/audits/2026-10-21-gen005-semantic-planes.md).

## Generation Workbench 2

The opt-in generation workbench adds a native **Why is this here?** inspector,
actual generation stages, typed graph and semantic hierarchy editing, four-plane
views and bounded seed/recipe comparison. Invalid changes preserve the accepted
preview; undo/redo restores recipe content with fresh request identities. See the
[workbench contract](docs/systems/generation-workbench-2.md) and
[procedural qualification guide](docs/operations/procedural-qualification.md).
The 61,845-byte qualification recipe generates four regions and eight galleries
across a 1024 × 1024 map. Retained captures, native reaction observations and the
candid Deepworks comparison are linked from the guide. Final acceptance is tracked in
[PR #198](https://github.com/techrote/cybersand/pull/198).
