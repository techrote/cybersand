---
title: Getting started and advanced features
status: Current
document-kind: guide
scope: Source-inspected desktop navigation, ordinary authoring, Water, STRATA, vehicles, persistence and qualified limits after #976
canonical-for: [desktop-getting-started, ordinary-feature-navigation]
last-reviewed: 2026-12-15
related-documents: [../reference/status-and-roadmap.md, final-repository-admission-013.md, workbench-water-lab.md, pixelboats-cumulative-010c.md, ../architecture/overview.md, ../reference/level-saves-and-replay.md]
---

# Getting started and advanced features

This guide covers [desktop source 01433319](https://github.com/techrote/cybersand/commit/01433319c1e34079f2d46ea3a27ea1d2f4bc7860) and the [qualified Windows package](https://github.com/techrote/cybersand/actions/runs/49456423887/artifacts/16842196172).

This guide combines source inspection with the limited Windows check described below. Historical source links identify the revisions inspected.
The owner has accepted the cumulative development baseline with defects;
see [#983](https://github.com/techrote/cybersand/issues/983) and the [completed admission record](final-repository-admission-013.md).
Do not infer Web parity or universal physical correctness.

On 15 December 2026 the linked Windows package (application `47187adfda189c94a53bbb0fba375190cb158ca5`) displayed both M5 entry points. In **Persistent expedition**, a Wood mark in Industrial fire, a channel in Waterworks and a breached hopper with deposited sand in Mountain quarry survived **Save all areas**, **Save & Menu**, exit and relaunch. Simulation resumed on reopening. These checks apply to this package.

## Start the desktop application

Extract the complete inner archive of the linked Windows package into a
writable directory. Run **Open CyberSand Cumulative Workbench.cmd** for direct
editing. The qualified application is `47187adfda189c94a53bbb0fba375190cb158ca5`
with inner ZIP SHA-256 `8a069d1cda1c24552e6279a5883100b2466475514375bef837800caaea574d1f`.
The [historical #976 evaluator](https://github.com/techrote/cybersand/actions/runs/49049140728/artifacts/16650609385)
predates later admissions. Keep the packages separate.

For a matching source checkout use `launch-desktop.cmd`; materialize required
LFS runtime assets and follow [local build and validation](local-build-and-validation.md).
Do not substitute unrelated native DLLs or a different engine build.

The desktop project starts at the feature launcher. Choose **Development
workbench — blank canvas, flyer fleet, materials and solver controls** for the
ordinary creative environment. Other visible entries include PixelTanks,
Pixelboats and four expeditions, Materials Lab, Persistent areas, Player
playground, Deepworks, Blacksite Nine, Neon Reliquary, Actor sandbox, Liquid
comparison, Wave Flow, Physical Thunderbowl, 4LY Flight Lab, World generation
workbench, Semantic depth and the separate Strata Theatre depth lab.
[Launcher source](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/feature_launcher.gd#L107-L129).

Use **F2** to request return to the launcher; Workbench may ask for confirmation
and retire its native/mechanical session, while persistent areas must complete
writeback before leaving. A refused exit keeps the session available for recovery.
[Navigation source](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/feature_navigation.gd).

## Create, edit and inspect

For a first session, choose **New blank**, a paintable material and **Brush**. Paint a small patch of Wall and a little Water above it, then Play to observe movement. Pause before replacing or shaping the scene. Use Restore start to return to the authored arrangement. Material behaviour depends on the selected native/fallback backend and applied settings.


- **New blank** or **New from generator…** installs an authored canvas.
  Save existing work before replacing it. Choose materials and paint with
  Brush/Eraser. **Play / Pause [P]**, **Step [.]**, **Restore start** and
  **Details** are in the ordinary interface. The **Pilot** selector and
  **Configuration…** support authored actor placement/control where applicable.
- Pause before shapes, selection, Fill and Undo/Redo. Choose **Taper Line**
  and drag from full selected brush radius to a one-cell tip; it is a directed
  stroke. Brush and Eraser also work while running. Native authoring remains
  an explicit opt-in where offered; do not infer that every action uses it.
- **Materials Lab…** opens the native material inspector and authoring route.
  The launcher also exposes a dedicated Materials Lab. Inspect actual
  material definitions and capability/readback before assuming a material can
  execute every operation. Wet Sand and configurable material primitives are
  opt-in. See [Materials Lab guide](materials-lab-authoring.md) and
  [material primitives](../systems/material-behaviour-primitives.md).
- **Art batches**, **Batch Lab…**, **Architecture…**, **Reciprocal assembly…**
  and **New from generator…** are distinct creative routes. Use the
  [authoring contract](../architecture/shared-workbench-authoring-data.md)
  and [generation Workbench](../systems/generation-workbench-2.md) for their
  supported scope. They are not a completed general-purpose game logic editor.

Sources: [Workbench actions](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/shared_workbench.gd#L296-L329),
[paint tool names and help](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/workbench_paint_editor_controller.gd#L15-L77),
[directed line implementation](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/workbench_paint_editor_shapes.gd#L78-L115).

## Water and liquid experimentation

Open **Water Lab…** from the Workbench quick-action row (including boating).
The five tabs are **Solvers & scenes**, **Wave tuning**, **Transport & spray**,
**Equipment**, and **Advanced policy**. In Solvers & scenes choose the Water law:
**FreeMass · original**, **Wave Flow · default**, **PressureFlow · reference**,
**PressureFlow · cached**, **PressureFlow · dormant** or **Inertial cellular**.
Per-material policies remain in Advanced policy. Wave uses the FreeMass carrier;
it is not another entry in the native solver-family enum.

Choose a profile and **Stage Water profile** for **Gameplay Wave**,
**Wave Fast Lip · reference** or **Raw Wave · reference (spill off)** and the
other registered profiles. Then choose **Apply solver / tuning** and inspect
the native **Applied** readback. A staged request or visible selection is not
proof of activation. **Load / reset scene** installs an authored comparison
and replaces live progression; save existing work first.

Normal launcher-opened Workbench starts use Wave Flow with spill and ballistic
release; explicit `--workbench` uses the retained PF bulk/inertia profile with
pour 8, while `--workbench --claude-fast-lip` is the historical comparison
entry. Saved or explicit caller settings can take precedence. PF gas, Fast PF
gas, bulk transport, Pour rate and C2048 are separate choices; capacity changes
require a fresh World, not a live Apply. Fast PF gas and bulk transport are
approximate opt-in laws, not universally exact optimizations. Compare render FPS,
native completed ticks and worker/tick duration separately. Large active liquid
stress tests do not represent ordinary play. Known spiking, gas/capacity and
slowdown observations remain in #983 and the [Water Lab guide](workbench-water-lab.md).

Sources: [Water Lab tabs and save scope](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/workbench_water_lab.gd#L16-L25),
[solver selector and profile controls](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/workbench_water_spray_panel.gd#L209-L252),
[capacity and gas/transport tooltips](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/workbench_water_spray_panel.gd#L345-L385).

### Optional Wave Hybrid

In the [#1027](https://github.com/techrote/cybersand/pull/1027) build,
look for **Wave Hybrid · native discharge (#1015)** in the Water controls.
Use **Apply solver / tuning** to activate the staged profile. Choose **Wave
Hybrid showcase · 1024²** and **Load / reset scene** to compare the same
reservoir, plughole and receiving pools across profiles. Native discharge
does not depend on a shower of ballistic parcels. Leave Hybrid off for a
physical continuation save. It has no registered continuation format.
See [the admission record](wave-hybrid-phase4-admission.md) for the tested scope.

## Materials Lab and palette navigation

The paint selector presents native paintable materials as names plus IDs, with separators for Industrial & energetic, Programmable matter, Living flora, Living critters and Experimental laboratory. Brush radius zero paints one cell; [ and ] adjust the width. The 198-slot definition table is not the filtered paint list.

Open **Materials Lab…** in Workbench, or the standalone launcher entry. Search **Find a material by name or number…**, then select a material. The tabs are **Inspect**, **Edit copy**, **Reactions**, **Try originals**, **Compare edits**, **Current scene** and **Gameplay lab**. Use **Show technical details and reaction data** in Inspect. Edit copy and Compare edits are isolated candidate operations, not changes to compiled production definitions. The standalone Lab has no live Workbench scene. In an owned Workbench, Current scene exposes **Apply draft**, **Revert configuration** and a native transaction receipt; actual owner and capability determine support or refusal. Save a named profile separately.

Source: [palette construction](https://github.com/techrote/cybersand/blob/bd060b2c8da15a69c1f00b68fdb26e88c92591c5/godot/scripts/shared_workbench.gd#L448-L461), [Lab tabs](https://github.com/techrote/cybersand/blob/bd060b2c8da15a69c1f00b68fdb26e88c92591c5/godot/scripts/material_lab_panel.gd#L153-L203), [audition controls](https://github.com/techrote/cybersand/blob/bd060b2c8da15a69c1f00b68fdb26e88c92591c5/godot/scripts/material_lab_audition_panel.gd#L71-L110). See [Materials Lab guide](materials-lab-authoring.md).

The standalone Materials Lab shows the gallery with **Load environment…** disabled. For playable environments, use **Development workbench → Tools & settings → Materials Lab… → Gameplay lab**. Select
an environment and choose **Load environment…**. Confirm only after saving
any changes. **Back to World** returns to the canvas. **Reload / reset
environment…** reconstructs the initial geometry. See the
[gallery guide](material-interaction-gameplay-laboratory-001/README.md).

### Taper Line preview and application

Left-drag draws a directed taper. Paused right-drag erases the sampled curved stroke, rather than a tapered line. The #1002 correction on main also previews that curved eraser geometry and suppresses the extra straight line; the #976 package predates the correction. Running Brush/Eraser use their live-stroke path. A preview is not an edit receipt. Compare scalar and supported native authoring using the [shape contract](../systems/paint-editor-bounded-shapes.md); not every paint operation selects native execution.

Source: [overlay](https://github.com/techrote/cybersand/blob/bd060b2c8da15a69c1f00b68fdb26e88c92591c5/godot/scripts/workbench_paint_editor_overlay.gd#L86-L120), [#1002](https://github.com/techrote/cybersand/pull/1002).

## STRATA and generated worlds

In **Native GEN-007 district composition**, choose **Environment family**,
enable **Use native hierarchy (experimental)** and set **Seed**.
Use **Generate read-only material schematic** to compare layouts without
touching the canvas. Save your work first. **Install reviewed replacement…**
followed by **Replace authored scene** replaces the current start. The preview
shows material IDs. Check the rendered result after installation. Turn the
hierarchy off to compare legacy generation. Layer installation has its own
limits even when a large material baseline can be saved.


Open **Strata Theatre…** in ordinary Workbench (distinct from the launcher depth
lab). Enable **Layered presentation**, choose the edit plane, and inspect
**Visible**, **Locked**, **Solo** and **EDIT TARGET**. Hidden, solo-excluded and
locked planes do not receive edits. The Play plane runs physics; rear planes
are static presentation, without actors or cross-plane collisions.
Use **Procedural seed**, the complete-example selector and **Load selected
example…** to replace the authored scene; confirm **Replace authored scene**
only after saving. **Fit loaded scene** adjusts the camera. Toggling layered
presentation is not equivalent to loading a new scene. The ordinary Workbench
route refuses STRATA while using the persistent-area profile.

See [STRATA authoring](../systems/strata-authoring.md),
[STRATA Worldgen guide](strata-worldgen-renaissance-004.md) and
[panel implementation](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/depth/workbench_strata_panel.gd#L50-L178).

### Try a staged Water comparison

In **Water Lab… → Solvers & scenes**, choose **Wave Hybrid · native discharge (#1015)** under **Water solver** and click **Stage Water profile**. Return to **Solvers & scenes** if tuning opens. Under **Water comparison** select **Wave Hybrid showcase · 1024²**, then **Load / reset scene** and confirm replacement. Check **APPLIED** before closing Water Lab. Use **Play / Pause [P]** to compare the lip and plughole at matching tick counts.

## Mechanics, vehicles and destructible matter

The ordinary Structures panel is distinct from the standalone Physics Workshop and experimental M5 Destruction Workshop. Open **Structures / Mechanics…**, choose a specimen and **Load scene · Structures off**, then deliberately **Enable Structures in this World**. Use Play / Pause, Single native interval and Inspect first body. **Ownership / timing details** exposes diagnostics. **End mechanics / Restore start…** requests a guarded transition. The standalone mechanical-consumer workshop has a **Physics Workshop** button opening the Rapier synthesis scene; for M5 use **Tools & settings → Destruction Workshop (Experimental)…** or the second feature launcher entry, **Destruction Workshop (Experimental)**. Save your work before switching. See [launcher registration](../../godot/scripts/feature_launcher.gd) and [Workbench controls](../../godot/scripts/shared_workbench.gd). Source: [Structures panel](https://github.com/techrote/cybersand/blob/bd060b2c8da15a69c1f00b68fdb26e88c92591c5/godot/scripts/workbench_mechanical_controller.gd#L91-L158), [consumer workshop](https://github.com/techrote/cybersand/blob/bd060b2c8da15a69c1f00b68fdb26e88c92591c5/godot/scripts/mechanical_consumer_workshop.gd#L127-L147).


| Feature | Route and present limitation |
| --- | --- |
| Shared mechanics | Workbench **Structures / Mechanics…**; use the [mechanical guide](cumulative-mechanical-owner-evaluation.md) for the selected Mechanical authoring canvas and scenario controls. Source admission is not physical qualification for every assembly. |
| PixelTanks | Launcher **PixelTanks — tracked tanks, engineering vehicles, dry and wet terrain**. Owner found stair contact, granular climbing, rear-wheel catching and loaded stability defects. Amphibious travel was a useful positive comparison. The [vehicle workshop](../../godot/scripts/pixeltanks/pixeltanks_workshop.gd) includes brake latches and foot friction. Loaded stability still needs separate assessment. |
| Pixelboats | Launcher **Pixelboats — pilot Inlet Runner through simulated waves in the Workbench**, or a named adjacent expedition. **Boating…**, **Water Lab…**, **World / vessel…**, **Physics Lab**, **Save voyage** and **Open voyage** are described in the [maritime guide](pixelboats-cumulative-010c.md). Owner found unsatisfactory neutral flotation; downstream flooding, towing and salvage were deferred, not individually passed or failed. |
| ObjectShard M5 | The opt-in destruction, synthesis and workshop scenes exist, including `res://object_shard_m5_destruction.tscn`. The launcher now provides the destination missing from the historical owner playthrough. Access does not establish physical acceptance. Loaded footing removal, Acid Undercut presentation, Fragmentation Tower continuation and repeated recut remain adverse observations. |

In boating, choose the intended vessel before pilot/follow, flooding or towing
operations. Do not turn a successful material transfer, actuator response or
small-scene FPS reading into a claim that the downstream mechanical scenario
works. A refusal is not success; preserve its reason and the actual state.
See the [owner evaluation](https://github.com/techrote/cybersand/issues/983),
[mechanical consumers](../architecture/mechanical-consumers.md) and
[launcher scene map](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/feature_launcher.gd#L5-L18).

### Recover from a held Structures scene

When the toolbar shows **Structures HELD**, open **Structures / Mechanics**
and scroll down to **Ownership / timing details**. Read the last outcome
before retrying a brush edit. An edit can still say it is waiting for native
confirmation while the simulation is held. **End mechanics / Restore start**
opens a confirmation. **Restore start / Structures off** discards the live
motions and chemistry and recovers the authored layout.

In the [refinement evaluator](https://github.com/techrote/cybersand/actions/runs/49406683365),
**Timber and Acid** at one worker and four segments stopped at 337 completed
intervals, including on a hands-off replay. A Wood fragment passed through
the channel floor and reached the world boundary. See [#983](https://github.com/techrote/cybersand/issues/983)
for the reproduction. This scene is separate from M5 Acid Undercut.

### Flight and persistent navigation

The admitted launcher includes **4LY Flight Lab**, Player Playground and the Workbench flyer fleet. The existing PixelFlyers model contains bounded thrust, lumped and surface-force modes; the helper returns forces and does not own bodies or native cells. This does not establish the omitted atmospheric/Wind Lab recovery or all aircraft controls. In Player Playground, choose **4 / Vector Rush (Arcadelander)**: W or Space thrusts, S reverses, A/D or Q/E rotates, Shift airbrakes and C toggles damped flight/coast. Workbench flyer controls are model-specific; use its Pilot selector and Configuration rather than assuming these Playground bindings apply everywhere. Consult [player controls](../systems/player-control-playground.md) and [flight model source](https://github.com/techrote/cybersand/blob/bd060b2c8da15a69c1f00b68fdb26e88c92591c5/godot/scripts/pixelflyers/flight_model.gd#L1-L16).

For seven connected areas, choose **Persistent expedition — seven connected areas, persistent edits and predictive travel** in the feature launcher.
Use a disposable profile to edit a distinctive landmark, travel to another
area and return. Choose **Save all areas**, then **Save & Menu**. Relaunch
the same route to check the edit on disk. Travel uses explicit transitions
between actor-free 512 × 512 Current/FreeMass areas. Actors and flowing Water
do not cross the boundary. See the [expedition guide](persistent-expedition-evaluation.md).

For the legacy route, choose **Persistent areas — experimental three-area Workbench** in the launcher. Use the destination buttons, **Details / limits**, **RAM cache…**, **Pay catch-up debt**, **Save all areas**, **Retry safely** and **Save & Menu**. Strict durability is the default. Deferred writeback is explicit and may lose RAM-only changes after a crash. See [RAMCACHE guide](persistent-area-ramcache-evaluation.md) and [panel source](https://github.com/techrote/cybersand/blob/bd060b2c8da15a69c1f00b68fdb26e88c92591c5/godot/scripts/persistent_areas_panel.gd#L71-L103).

## Save, restore and leave a World

**Save start [Ctrl+S]** saves an authored starting setup; **Load start** or
**Restore start** is not a complete evolved-world snapshot or deterministic
replay. Flatten makes current stored materials the authored baseline, discards
earlier construction/Undo history and does not itself save or reset the live
World. Save separately. The Water Lab stores the applied material law including
PF gas on/off, rule radius and starting normalization; Wave settings, workers,
PF capacity/Fast gas/bulk/pour/inertia and many spray/ballistic settings are
session-only and must be reapplied after reopen. FreeMass files use the session's
Wave selection. Dedicated supported voyage checkpoints and experimental
persistent-area continuation have distinct native and application contracts;
consult [save and replay](../reference/level-saves-and-replay.md) before assuming
an arbitrary live session can be resumed.

In the owner refinement evaluator, successful RAM cache diagnostics exports
show a selectable path, **Copy path** and **Open containing folder**. If a process refuses, retain
the exact visible reason and source/artifact identity, and do not force a new
operation on a quarantined owner. Use F2 for the guarded navigation route.

### Record and export observations

**Start Recording / F10** captures simulation-state observations from a fixed camera ROI; **Stop Recording / F10** requests finalization. Wait for final status before treating a session as complete. The bounded writer may drop capture attempts rather than block simulation. Find its path in the tooltip/stdout under `user://recordings/`. It is not screen recording or exact replay.

On main, #1003 adds transactional per-file writes, exclusive new-session directories, refusal of unsafe explicit names, and acknowledgement only after required payloads commit. MicroScenario capture and Tower observations preserve prior target bytes on refusal. An interrupted recording may retain earlier committed payloads. See [recording contract](gameplay-recording.md), [MicroScenarios](microscenarios.md) and [Experiment Tower](experiment-tower.md). The launcher entry **Materials sandbox / Experiment Tower — F9** exposes that separate laboratory. The original #976 evaluator predates #1003.

### Read performance without confusing FPS and simulation rate

Read the Workbench performance strip: render FPS/frame ms, backend and completed tick Hz, tick and worker-step ms, Water identity, render exchange, snapshot copy, upload and requested/capacity workers. Open **Details** to sample observed worker participation. Paused/preparing reports zero; a fresh owner starts a fresh sample. FPS is not completed physics Hz and requested workers are not observed concurrency.

Source: [performance strip](https://github.com/techrote/cybersand/blob/bd060b2c8da15a69c1f00b68fdb26e88c92591c5/godot/scripts/shared_workbench.gd#L1627-L1666). Match canvas, profile, warmup and worker count for comparisons; pathological stress tests are not ordinary gameplay acceptance.

## Implementation boundaries and evidence

| Area | Current source or qualification boundary |
| --- | --- |
| Simulation | Native C++ World owns authoritative cells; phased jobs are available alongside serial/reference execution. Desktop simulation coordination and render pacing are separate. Live Godot/Rapier objects stay with the main-thread owner; copied values and immutable snapshots cross the boundary. [Architecture](../architecture/overview.md), [World configuration](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/native/include/cybersand/world.hpp#L49-L90). |
| Material storage | The native material enum is byte-sized; the definition table contains **198 slots**, including Empty. The cumulative contract retains the eight-byte Cell; the material ID is not the full cell or save format. Not every definition has identical physical or authoring capabilities. [Material header](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/native/include/cybersand/material.hpp#L307-L310), [definition checks](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/native/include/cybersand/material.hpp#L726-L729), [009 custody](cumulative-feature-reconciliation-009.md). |
| Mechanical ownership | Rapier2D is the selected Godot backend; owner-session generation/roster and thread checks fence physical commands. M5 compact/native representations have restricted experimental transitions and custody. [Rapier owner source](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/rapier_owned_session.gd#L209-L247), [mechanical consumers](../architecture/mechanical-consumers.md). |
| Publication and capacity | Godot project uses Compatibility rendering. Published material images are not mutable cell authority. The retained terrain-rectangle presentation cap is 32,768; a separate 32,768 ballistic pool is not the same cap. [Project settings](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/project.godot#L33-L41), [configuration reference](../reference/configuration-reference.md). |
| Desktop/Web | Web compatibility uses its own main-thread controller and capability/refusal routes; asynchronous Web ownership and complete desktop feature parity are not established. [Web controller](https://github.com/techrote/cybersand/blob/521cf16d94e16e49811fd4707556b96fcc642c36/godot/scripts/web_demo_controller.gd), [architecture](../architecture/overview.md). |
| Admission vs owner acceptance | Composite 4,170/4,170 reconciliation is a completed source/runtime gate, not an all-green monolithic run, new mainline CI or universal physical acceptance. The Windows evaluator has a separate application source identity. [Final admission](final-repository-admission-013.md), [owner backlog](https://github.com/techrote/cybersand/issues/983). |

Use the [status and roadmap](../reference/status-and-roadmap.md) for further
work. Source inspection, executed fixtures, portable delivery, physical-owner
assessment and planned features are different evidence classes.

## Remaining documentation verification

On 15 December the Windows application `2ebc532dac1ae76de8545d847a6b2be6f3c6e848`
confirmed a 1,981-cell Sand stroke in a paused 2048-square canvas. Save start,
Play, pause and Load start restored the stroke. A new process opened a blank
canvas and loaded the same stroke by its saved name. Moving the pointer off
Save or Load cleared a tooltip that obscured the performance line.

On 14 December 2026 the Windows cumulative evaluator built from
`55f6c7661ceb6ae067ce319c4639cc7dbdf3bb0e` opened from **Open CyberSand
Cumulative Workbench.cmd** on Godot 4.7, NVIDIA TITAN RTX, OpenGL Compatibility.
**Water Lab…** → **Solvers & scenes** → **Two crests** → **Load / reset scene**
showed a replacement confirmation, then native acknowledgement. Closing
the Lab and using **Play / Pause** ran the 512 × 512 PressureFlow scene.
This check covers that route only. The feature launcher and older packages
can expose different choices.

The dated [status and roadmap](../reference/status-and-roadmap.md) separates mainline and experimental work. Use [repository development and release](github-development-and-release.md) and [source-bound knowledge tools](../../tools/docs/README.md) for technical validation.
